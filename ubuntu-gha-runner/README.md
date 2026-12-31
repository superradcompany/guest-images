# ubuntu-gha-runner

The platform Ubuntu runner image for GitHub Actions on Microsandbox Cloud
(`ghcr.io/superradcompany/ubuntu-gha-runner`).

- **Base:** `ubuntu:24.04` with Docker Engine (overlay2 + BuildKit), Buildx,
  Compose, Node.js LTS, Python 3, `git`/`git-lfs`, and common build tools.
- **Runner:** a pinned, checksum-verified `actions/runner`, run as the non-root
  `runner` user (docker group, passwordless sudo).
- **Boot contract:** the sandbox runs this image's `ENTRYPOINT` at boot
  (`run_startup_command`) and powers off when it exits. The single-use JIT
  config arrives only as the file `/run/msb-boot/ACTIONS_RUNNER_JITCONFIG` on a
  guest tmpfs, written atomically by the platform shortly after boot. The
  entrypoint waits up to 120s for it (`MSB_BOOT_SECRET_WAIT_SECS`), reads it,
  deletes it, and passes it only to `Runner.Listener` through its environment
  as `ACTIONS_RUNNER_INPUT_JITCONFIG`. It never appears on a command line, and
  dockerd and workflow steps never inherit it.
- **Docker:** storage settings live only in `/etc/docker/daemon.json`
  (dockerd refuses an option set both there and as a flag). The entrypoint
  checks that `docker info` reports `overlay2` and never falls back to `vfs`.
- **Signals:** `SIGTERM`/`SIGINT` are forwarded to `Runner.Listener` so GitHub
  marks the job cancelled; dockerd is then stopped (SIGKILL after 15s).
- **Exit codes:**
  - `0`: the runner finished its job (the job's own result is on GitHub), or
    a stop was requested and the runner exited `0`, `1` (its "terminated"
    code) or by signal.
  - `10`: dockerd did not become ready, or does not use `overlay2`.
  - `11`: no JIT config arrived in time.
  - anything else: the runner failed to launch (for example `127`) or
    `Runner.Listener` exited with an error code (`1` terminated, `2`
    retryable, `3`/`4` updating, `5` session conflict, `7` version
    deprecated), passed through so the platform records a failure.

Shared runner runtime scripts live in [`common/gha-runner/`](../common/gha-runner).
`test-entrypoint.sh` exercises the entrypoint hermetically with shimmed
`dockerd`, `docker`, `setpriv`, `timeout` and `Runner.Listener`:
`bash common/gha-runner/test-entrypoint.sh`.

Published tags follow the `guest-images` convention: `:24.04`, `:noble`,
`:latest`, `:24.04-runner-<version>-<YYYY-MM-DD>`, and `:sha-<commit>`.
Built and pushed by [`build-gha-runner.yml`](../.github/workflows/build-gha-runner.yml)
on changes here and weekly, so Ubuntu patches and runner updates land before
GitHub retires old runner versions. Pin deployments to the pushed digest.

Custom profile images must ship `actions/runner` at `/home/runner` and follow
the same boot contract.
