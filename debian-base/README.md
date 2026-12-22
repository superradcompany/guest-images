# `debian-base`

Official Microsandbox base image for coding agents and general dev sandboxes: Debian 12 (`bookworm-slim`) with Node.js 22 LTS, Python 3, `git`, `ripgrep`, `fd`, C/C++ build tools, and standard CLI utilities.

Runs directly under microsandbox's fast agent-as-PID-1 boot (no `systemd` / `--init auto` required).

## Use

```bash
msb run ghcr.io/superradcompany/debian-base:12 \
  --memory 2G --cpus 2 \
  -- bash
```

Also published to Docker Hub as `microsandbox/debian-base:12` when Docker Hub credentials are configured.

## What's inside

`debian:bookworm-slim` plus:

- **Runtimes:** Node.js 22 LTS (`node`, `npm`, `npx`, `corepack`), Python 3 (`python3`, `pip3`, `venv`).
- **Build & search tools:** `build-essential` (`gcc`, `g++`, `make`), `pkg-config`, `ripgrep` (`rg`), `fd-find` (`fd`), `patch`, `file`.
- **Base CLI tools:** `bash`, `ca-certificates`, `curl`, `wget`, `git`, `gnupg`, `iproute2`, `jq`, `less`, `openssh-client`, `procps`, `sudo`, `unzip`, `vim-tiny`, `xz-utils`.
- **Workspace:** pre-created `/workspace` directory.

apt lists are cleaned to keep the image lean.

## Tags

| Tag | Description |
|-----|-------------|
| `:12`, `:bookworm` | Debian 12 base image, mutable, rebuilt weekly |
| `:12-YYYY-MM-DD` | Immutable date pin |
| `:latest` | Alias for `:12` |

For reproducible builds, pin to a dated tag or a digest (`@sha256:…`).
