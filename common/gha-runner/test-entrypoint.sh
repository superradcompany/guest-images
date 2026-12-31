#!/usr/bin/env bash
# Hermetic tests for entrypoint.sh. Shims dockerd, docker, setpriv, timeout and
# Runner.Listener on PATH and in a temporary runner home, so no Docker, root or
# GitHub access is needed. Usage: bash test-entrypoint.sh
set -euo pipefail

ENTRYPOINT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/entrypoint.sh"
readonly ENTRYPOINT
readonly SECRET="jit-${RANDOM}${RANDOM}-c2VjcmV0LWNvbmZpZw=="
readonly LEAK_MARKER="MSB_TEST_LEAK_MARKER"

WORK="$(mktemp -d)"
readonly WORK
trap 'rm -rf "$WORK"' EXIT

FAILURES=0
CASE_COUNT=0
CASE=""
RC=0

pass() { printf '  ok   %s\n' "$1"; }

fail() {
  printf '  FAIL %s\n' "$1"
  FAILURES=$((FAILURES + 1))
}

expect_rc() {
  if ((RC == $1)); then pass "exits $1"; else fail "exits $1 (got ${RC})"; fi
}

expect_file() {
  if [[ -e "$1" ]]; then pass "$2"; else fail "$2"; fi
}

expect_no_file() {
  if [[ ! -e "$1" ]]; then pass "$2"; else fail "$2"; fi
}

# Passes when FILE contains LINE as a whole line.
expect_line() {
  if grep -qxF -- "$2" "$1" 2>/dev/null; then pass "$3"; else fail "$3"; fi
}

# Passes when FILE does not contain TEXT anywhere.
expect_absent() {
  if ! grep -qF -- "$2" "$1" 2>/dev/null; then pass "$3"; else fail "$3"; fi
}

# Writes the shims for one test case. Shims find their case directory from
# their own location because the entrypoint runs dockerd and the runner with
# a scrubbed environment.
new_case() {
  printf '%s\n' "$1"
  CASE="${WORK}/case-$((++CASE_COUNT))"
  mkdir -p "$CASE"/bin "$CASE"/secret "$CASE"/run "$CASE"/home/bin "$CASE"/out
  : >"$CASE/libmsb_nondumpable.so"
  printf 'exit:0\n' >"$CASE/runner.mode"
  printf 'overlay2\n' >"$CASE/driver"

  cat >"$CASE/bin/dockerd" <<'EOF'
#!/bin/bash
out="$(cd "$(dirname "$0")/.." && pwd)/out"
printf '%s\n' "$@" >"$out/dockerd.argv"
env >"$out/dockerd.env"
trap 'touch "$out/dockerd.stopped"; exit 0' TERM
touch "$out/dockerd.ready"
while true; do sleep 0.05; done
EOF

  cat >"$CASE/bin/docker" <<'EOF'
#!/bin/bash
case_dir="$(cd "$(dirname "$0")/.." && pwd)"
[[ -e "$case_dir/out/dockerd.ready" ]] || exit 1
for arg in "$@"; do
  if [[ "$arg" == "--format" ]]; then
    cat "$case_dir/driver"
    exit 0
  fi
done
EOF

  cat >"$CASE/bin/timeout" <<'EOF'
#!/bin/bash
shift
exec "$@"
EOF

  cat >"$CASE/bin/setpriv" <<'EOF'
#!/bin/bash
out="$(cd "$(dirname "$0")/.." && pwd)/out"
printf '%s\n' "$@" >"$out/setpriv.argv"
env >"$out/setpriv.env"
while [[ "$1" != "--" ]]; do shift; done
shift
exec "$@"
EOF

  cat >"$CASE/home/bin/Runner.Listener" <<'EOF'
#!/bin/bash
case_dir="$(cd "$(dirname "$0")/../.." && pwd)"
out="$case_dir/out"
printf '%s\n' "$0" "$@" >"$out/runner.argv"
env >"$out/runner.env"
mode="$(cat "$case_dir/runner.mode")"
case "$mode" in
  exit:*)
    exit "${mode#exit:}"
    ;;
  wait-signal)
    trap 'touch "$out/runner.got-term"; trap - TERM; kill -TERM $$' TERM
    touch "$out/runner.started"
    while true; do sleep 0.05; done
    ;;
esac
EOF

  chmod +x "$CASE"/bin/* "$CASE/home/bin/Runner.Listener"
}

put_secret() {
  printf '%s\n' "$SECRET" >"$CASE/secret/.tmp"
  mv "$CASE/secret/.tmp" "$CASE/secret/ACTIONS_RUNNER_JITCONFIG"
}

# Replaces the calling (sub)shell with the entrypoint for the current case, so
# a background call's $! is the entrypoint itself. Extra NAME=VALUE arguments
# are added to its environment.
exec_entrypoint() {
  exec env \
    PATH="$CASE/bin:$PATH" \
    MSB_BOOT_SECRET_DIR="$CASE/secret" \
    MSB_BOOT_SECRET_WAIT_SECS=3 \
    MSB_RUNNER_HOME="$CASE/home" \
    MSB_DOCKER_RUN_DIR="$CASE/run" \
    MSB_DOCKERD_LOG="$CASE/out/dockerd.log" \
    MSB_DOCKERD_READY_SECS=3 \
    MSB_DOCKERD_STOP_SECS=2 \
    MSB_LISTENER_PRELOAD="$CASE/libmsb_nondumpable.so" \
    ACTIONS_RUNNER_JITCONFIG="$SECRET" \
    "${LEAK_MARKER}=1" \
    "$@" \
    bash "$ENTRYPOINT"
}

run_entrypoint() {
  RC=0
  (exec_entrypoint "$@") >"$CASE/out/entrypoint.log" 2>&1 || RC=$?
}

# Polls for a file for up to 5 seconds.
await_file() {
  local i
  for ((i = 0; i < 100; i++)); do
    [[ -e "$1" ]] && return 0
    sleep 0.05
  done
  return 1
}

test_runs_job_with_isolated_secret() {
  new_case "runs one job and hands the secret only to the runner"
  put_secret
  run_entrypoint

  expect_rc 0
  expect_line "$CASE/out/runner.env" "ACTIONS_RUNNER_INPUT_JITCONFIG=${SECRET}" \
    "runner gets ACTIONS_RUNNER_INPUT_JITCONFIG with the exact config"
  expect_line "$CASE/out/runner.env" "LD_PRELOAD=${CASE}/libmsb_nondumpable.so" \
    "runner loads libmsb_nondumpable.so"
  expect_absent "$CASE/out/setpriv.env" "LD_PRELOAD=" \
    "setpriv does not load libmsb_nondumpable.so before execing runner"
  expect_absent "$CASE/out/runner.argv" "$SECRET" "secret is not in the runner argv"
  expect_absent "$CASE/out/setpriv.argv" "$SECRET" "secret is not in the setpriv argv"
  expect_absent "$CASE/out/runner.env" "ACTIONS_RUNNER_JITCONFIG=" "runner does not inherit ACTIONS_RUNNER_JITCONFIG"
  expect_absent "$CASE/out/runner.env" "$LEAK_MARKER" "runner environment is scrubbed"
  expect_line "$CASE/out/runner.argv" "run" "runner is started with 'run'"
  expect_file "$CASE/out/dockerd.env" "dockerd started"
  expect_absent "$CASE/out/dockerd.env" "$SECRET" "dockerd environment does not hold the secret"
  expect_absent "$CASE/out/dockerd.env" "LD_PRELOAD=" "dockerd does not inherit LD_PRELOAD"
  expect_absent "$CASE/out/dockerd.env" "$LEAK_MARKER" "dockerd environment is scrubbed"
  expect_absent "$CASE/out/dockerd.argv" "$SECRET" "secret is not in the dockerd argv"
  expect_absent "$CASE/out/dockerd.argv" "--storage-driver" "dockerd argv has no --storage-driver"
  expect_no_file "$CASE/secret/ACTIONS_RUNNER_JITCONFIG" "boot-secret file is deleted"
  expect_file "$CASE/out/dockerd.stopped" "dockerd is stopped on exit"
}

test_picks_up_late_secret() {
  new_case "picks up a boot secret that arrives late"
  (sleep 1 && put_secret) &
  local writer=$!
  run_entrypoint
  wait "$writer"

  expect_rc 0
  expect_line "$CASE/out/runner.env" "ACTIONS_RUNNER_INPUT_JITCONFIG=${SECRET}" "runner gets the late config"
  expect_no_file "$CASE/secret/ACTIONS_RUNNER_JITCONFIG" "boot-secret file is deleted"
}

test_missing_secret() {
  new_case "fails when no boot secret arrives"
  run_entrypoint MSB_BOOT_SECRET_WAIT_SECS=1

  expect_rc 11
  expect_no_file "$CASE/out/runner.argv" "runner is not started"
  expect_file "$CASE/out/dockerd.stopped" "dockerd is stopped on exit"
}

test_wrong_storage_driver() {
  new_case "fails when dockerd does not use overlay2"
  printf 'vfs\n' >"$CASE/driver"
  put_secret
  run_entrypoint

  expect_rc 10
  expect_no_file "$CASE/out/runner.argv" "runner is not started"
}

test_runner_failure_propagates() {
  new_case "propagates a runner failure"
  printf 'exit:1\n' >"$CASE/runner.mode"
  put_secret
  run_entrypoint

  expect_rc 1
  expect_file "$CASE/out/dockerd.stopped" "dockerd is stopped on exit"
}

test_sigterm_is_forwarded() {
  new_case "forwards SIGTERM to the runner and exits cleanly"
  printf 'wait-signal\n' >"$CASE/runner.mode"
  put_secret
  exec_entrypoint >"$CASE/out/entrypoint.log" 2>&1 &
  local pid=$!

  if ! await_file "$CASE/out/runner.started"; then
    fail "runner started"
    kill -KILL "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    return 0
  fi
  kill -TERM "$pid"
  RC=0
  wait "$pid" || RC=$?

  expect_rc 0
  expect_file "$CASE/out/runner.got-term" "runner received SIGTERM"
  expect_file "$CASE/out/dockerd.stopped" "dockerd is stopped"
}

test_missing_preload_refuses_launch() {
  new_case "fails closed when listener hardening library is missing"
  put_secret
  run_entrypoint MSB_LISTENER_PRELOAD="$CASE/does-not-exist.so"

  expect_rc 12
  expect_no_file "$CASE/out/runner.argv" "runner is not started without hardening library"
  expect_file "$CASE/out/dockerd.stopped" "dockerd is stopped on exit"
}

main() {
  test_runs_job_with_isolated_secret
  test_picks_up_late_secret
  test_missing_secret
  test_wrong_storage_driver
  test_runner_failure_propagates
  test_sigterm_is_forwarded
  test_missing_preload_refuses_launch

  if ((FAILURES > 0)); then
    printf '%d check(s) failed\n' "$FAILURES"
    exit 1
  fi
  printf 'all checks passed\n'
}

main "$@"
