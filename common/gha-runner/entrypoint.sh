#!/usr/bin/env bash
# One-shot GitHub Actions runner for a Microsandbox microVM.
#
# Starts dockerd (overlay2 only), takes the single-use JIT runner config from
# the boot-secret file, runs exactly one job as `runner`, then stops dockerd.
#
# Exit codes:
#   0   the runner finished its job, or a stop was requested (the job's own
#       result lives on GitHub)
#   10  dockerd did not start, or did not use overlay2
#   11  no JIT config arrived
#   12  the listener hardening library is missing
#   other  the runner failed to launch or exited with an error; its status
#       is passed through so the platform records the job as failed
#
# Paths and waits read MSB_* variables with production defaults.
set -euo pipefail

readonly JIT_SECRET_NAME="ACTIONS_RUNNER_JITCONFIG"
readonly BOOT_SECRET_DIR="${MSB_BOOT_SECRET_DIR:-/run/msb-boot}"
readonly JIT_FILE="${BOOT_SECRET_DIR}/${JIT_SECRET_NAME}"
readonly BOOT_SECRET_WAIT_SECS="${MSB_BOOT_SECRET_WAIT_SECS:-120}"
readonly RUNNER_HOME="${MSB_RUNNER_HOME:-/home/runner}"
readonly DOCKER_RUN_DIR="${MSB_DOCKER_RUN_DIR:-/var/run}"
readonly DOCKER_SOCK="${DOCKER_RUN_DIR}/docker.sock"
readonly DOCKERD_LOG="${MSB_DOCKERD_LOG:-/var/log/dockerd.log}"
readonly DOCKERD_READY_SECS="${MSB_DOCKERD_READY_SECS:-20}"
readonly DOCKERD_STOP_SECS="${MSB_DOCKERD_STOP_SECS:-15}"
readonly DOCKER_PROBE_SECS=5
readonly POLL_SECS=0.2
readonly CLEAN_PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
readonly LISTENER_PRELOAD="${MSB_LISTENER_PRELOAD-/usr/local/lib/libmsb_nondumpable.so}"

readonly EXIT_DOCKER_FAILED=10
readonly EXIT_NO_JIT_CONFIG=11
readonly EXIT_HARDENING_FAILED=12

# Runner.Listener reports a stop it was asked for as TerminatedError.
readonly RUNNER_TERMINATED_ERROR=1

DOCKERD_PID=""
RUNNER_PID=""
STOP_REQUESTED=0
SIGNALS_TRAPPED=0

log() {
  printf '[msb-runner %s] %s\n' "$(date -u +%H:%M:%S)" "$*" >&2
}

# Replaces the current subshell with a command whose environment holds only
# the given NAME=VALUE pairs. Function arguments never reach a process
# command line, so a secret passed here is visible only in the new process's
# own environment. Usage: exec_with_env NAME=VALUE... -- COMMAND [ARGS...]
exec_with_env() {
  local name
  for name in $(compgen -e); do
    export -n "${name?}"
  done
  while [[ "$1" != "--" ]]; do
    export "${1?}"
    shift
  done
  shift
  exec "$@"
}

# Stops dockerd, escalating to SIGKILL after DOCKERD_STOP_SECS.
# shellcheck disable=SC2317,SC2329  # Invoked by the EXIT trap.
stop_dockerd() {
  if [[ -z "$DOCKERD_PID" ]] || ! kill -0 "$DOCKERD_PID" 2>/dev/null; then
    return 0
  fi

  log "stopping dockerd"
  kill -TERM "$DOCKERD_PID" 2>/dev/null || true
  local deadline=$((SECONDS + DOCKERD_STOP_SECS))
  while kill -0 "$DOCKERD_PID" 2>/dev/null && ((SECONDS < deadline)); do
    sleep "$POLL_SECS"
  done
  if kill -0 "$DOCKERD_PID" 2>/dev/null; then
    log "dockerd did not stop within ${DOCKERD_STOP_SECS}s; killing it"
    kill -KILL "$DOCKERD_PID" 2>/dev/null || true
  fi
  wait "$DOCKERD_PID" 2>/dev/null || true
  DOCKERD_PID=""
}

# Records the stop and forwards it to the runner so GitHub marks the job
# cancelled cleanly.
# shellcheck disable=SC2317,SC2329  # Invoked by the TERM and INT traps.
on_signal() {
  local signal="$1"
  STOP_REQUESTED=1
  SIGNALS_TRAPPED=$((SIGNALS_TRAPPED + 1))
  log "received SIG${signal}; stopping"
  if [[ -n "$RUNNER_PID" ]]; then
    kill "-${signal}" "$RUNNER_PID" 2>/dev/null || true
  fi
}

docker_probe() {
  timeout "$DOCKER_PROBE_SECS" docker -H "unix://${DOCKER_SOCK}" "$@"
}

start_dockerd() {
  local dockerd_bin
  dockerd_bin="$(command -v dockerd)"
  rm -f "${DOCKER_RUN_DIR}/docker.pid" "$DOCKER_SOCK"

  # Storage settings come only from /etc/docker/daemon.json: dockerd refuses
  # to start when an option is set both there and on its command line.
  (
    exec_with_env PATH="$CLEAN_PATH" -- "$dockerd_bin" \
      --host="unix://${DOCKER_SOCK}" \
      --pidfile="${DOCKER_RUN_DIR}/docker.pid"
  ) >"$DOCKERD_LOG" 2>&1 &
  DOCKERD_PID=$!
}

# Waits for dockerd to answer and checks it runs overlay2. Never degrades to
# the slow vfs driver: fails loudly instead.
await_dockerd() {
  local deadline=$((SECONDS + DOCKERD_READY_SECS))
  while ((SECONDS < deadline)) && ((STOP_REQUESTED == 0)); do
    if docker_probe info >/dev/null 2>&1; then
      local driver
      driver="$(docker_probe info --format '{{.Driver}}' 2>/dev/null || true)"
      if [[ "$driver" == "overlay2" ]]; then
        log "dockerd ready (overlay2)"
        return 0
      fi
      log "dockerd is using storage driver '${driver}', not overlay2"
      return 1
    fi
    if ! kill -0 "$DOCKERD_PID" 2>/dev/null; then
      break
    fi
    sleep "$POLL_SECS"
  done

  if ((STOP_REQUESTED)); then
    return 0
  fi
  log "dockerd failed to start with overlay2; last log lines:"
  tail -n 40 "$DOCKERD_LOG" >&2 || true
  return 1
}

# Waits for the boot-secret file until `deadline` (a SECONDS value), reads it
# into JIT_CONFIG in this shell, and deletes it so workflow steps cannot read
# it from disk. Leaves JIT_CONFIG empty when nothing arrives.
take_jit_config() {
  local deadline="$1"
  JIT_CONFIG=""
  while [[ ! -f "$JIT_FILE" ]]; do
    if ((SECONDS >= deadline)) || ((STOP_REQUESTED)); then
      return 0
    fi
    sleep "$POLL_SECS"
  done

  IFS= read -r -d '' JIT_CONFIG <"$JIT_FILE" || true
  rm -f -- "$JIT_FILE"
  if [[ -e "$JIT_FILE" ]]; then
    log "could not delete ${JIT_FILE}; refusing to start the runner"
    JIT_CONFIG=""
    return 0
  fi
  while [[ "$JIT_CONFIG" == *[[:space:]] ]]; do
    JIT_CONFIG="${JIT_CONFIG%[[:space:]]}"
  done
}

# Launches Runner.Listener directly (not run.sh) so signals reach it and its
# exit status is not rewritten. The config travels only in its environment as
# ACTIONS_RUNNER_INPUT_JITCONFIG, which actions/runner reads as `--jitconfig`.
# libmsb_nondumpable.so marks Runner.Listener non-dumpable before main() runs
# so same-UID workflow steps cannot read /proc/<listener_pid>/environ, and
# clears LD_PRELOAD so Runner.Worker and workflow steps stay clean.
start_runner() {
  local setpriv_bin env_bin
  setpriv_bin="$(command -v setpriv)"
  env_bin="$(command -v env)"
  local -a extra_env=()
  if [[ -n "$LISTENER_PRELOAD" ]]; then
    if [[ ! -r "$LISTENER_PRELOAD" ]]; then
      log "listener hardening library missing at ${LISTENER_PRELOAD}; refusing to start"
      return 1
    fi
    extra_env+=(LD_PRELOAD="$LISTENER_PRELOAD")
  fi
  (
    cd "$RUNNER_HOME"
    # Set LD_PRELOAD through env *after* setpriv so libmsb_nondumpable.so loads
    # into Runner.Listener itself (not setpriv, whose execve would reset
    # PR_SET_DUMPABLE and lose the unset LD_PRELOAD). The secret stays only in
    # the environment, never on any argv.
    exec_with_env \
      HOME="$RUNNER_HOME" \
      USER=runner \
      PATH="$CLEAN_PATH" \
      LANG=C.UTF-8 \
      ImageOS="${ImageOS:-ubuntu24}" \
      ACTIONS_RUNNER_INPUT_JITCONFIG="$JIT_CONFIG" \
      -- "$setpriv_bin" --reuid=runner --regid=runner --init-groups -- \
      "$env_bin" "${extra_env[@]}" \
      "${RUNNER_HOME}/bin/Runner.Listener" run
  ) &
  RUNNER_PID=$!
}

# Waits until the runner has exited and sets RUNNER_STATUS to its status.
# A trapped signal makes `wait` return early with 128+signal while the runner
# is still alive, so wait again until the status is the runner's own.
await_runner() {
  local seen status again
  while true; do
    seen=$SIGNALS_TRAPPED
    status=0
    wait "$RUNNER_PID" || status=$?
    if ((status <= 128)) || ((SIGNALS_TRAPPED == seen)); then
      break
    fi
    if kill -0 "$RUNNER_PID" 2>/dev/null; then
      continue
    fi
    # The runner exited around the signal. If the interrupted wait did not
    # collect it, the shell still holds its status; 127 means it already did.
    again=0
    wait "$RUNNER_PID" 2>/dev/null || again=$?
    if ((again != 127)); then
      status=$again
    fi
    break
  done
  RUNNER_STATUS=$status
}

main() {
  local secret_deadline=$((SECONDS + BOOT_SECRET_WAIT_SECS))

  # The config arrives only as a file; never let an inherited copy reach a
  # child process.
  unset "$JIT_SECRET_NAME"

  trap stop_dockerd EXIT
  trap 'on_signal TERM' TERM
  trap 'on_signal INT' INT

  start_dockerd
  if ! await_dockerd; then
    exit "$EXIT_DOCKER_FAILED"
  fi

  take_jit_config "$secret_deadline"
  if ((STOP_REQUESTED)); then
    log "stop requested before the runner started"
    exit 0
  fi
  if [[ -z "$JIT_CONFIG" ]]; then
    log "no JIT config arrived at ${JIT_FILE} within ${BOOT_SECRET_WAIT_SECS}s"
    exit "$EXIT_NO_JIT_CONFIG"
  fi

  log "starting the ephemeral runner"
  local launch_status=0
  start_runner || launch_status=$?
  unset JIT_CONFIG
  if ((launch_status != 0)); then
    exit "$EXIT_HARDENING_FAILED"
  fi
  # A stop that landed before RUNNER_PID was set has not been forwarded yet.
  if ((STOP_REQUESTED)); then
    kill -TERM "$RUNNER_PID" 2>/dev/null || true
  fi

  await_runner
  log "runner exited with status ${RUNNER_STATUS}"

  if ((RUNNER_STATUS == 0)); then
    exit 0
  fi
  if ((STOP_REQUESTED)) && { ((RUNNER_STATUS > 128)) || ((RUNNER_STATUS == RUNNER_TERMINATED_ERROR)); }; then
    exit 0
  fi
  exit "$RUNNER_STATUS"
}

main "$@"
