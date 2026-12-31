# Guest images

Official base and platform images for [microsandbox](https://github.com/superradcompany/microsandbox) and Microsandbox Cloud — covering both bare init-system bases (`systemd`, `OpenRC`) and batteries-included cloud images (`desktop`, with shared platform layers under `common/`).

## Official cloud images

| Image | Base | Init | Bundled | Primary tag | Pull |
|-------|------|------|---------|-------------|------|
| [`debian`](./debian) | `debian:bookworm-slim` | agent (PID 1) | Node.js 22, Python 3, `git`, `curl`, `ripgrep`, `fd`, `jq`, `build-essential` | `:12`, `:bookworm` | `microsandbox/debian:12` |
| [`debian-desktop`](./debian-desktop) | `debian:12` | systemd | `debian:12` plus `Xtigervnc` (:5900), Openbox, tint2, Chromium, `xdotool`, `scrot`, `xclip` | `:12`, `:bookworm` | `microsandbox/debian-desktop:12` |
| [`ubuntu-gha-runner`](./ubuntu-gha-runner) | `ubuntu:24.04` | entrypoint (one-shot) | Docker Engine (`overlay2` + BuildKit), Compose, Buildx, Node.js 22, Python 3, pinned `actions/runner` | `:24.04`, `:noble` | `ghcr.io/superradcompany/ubuntu-gha-runner:24.04` |

## Bare init base images

You don't need these to run microsandbox. Its default agent-as-PID-1 is enough for one-shot processes and most workloads. Reach for these when you specifically need `systemctl`, `loginctl`, dbus, or a workload that ships only as a `.deb` / `.rpm` with a service unit.

| Image | Base | Init | Primary tag | Pull |
|-------|------|------|-------------|------|
| [`debian-systemd`](./debian-systemd) | `debian:bookworm` | systemd | `:12`, `:bookworm` | `microsandbox/debian-systemd:12` |
| [`ubuntu-systemd`](./ubuntu-systemd) | `ubuntu:24.04` | systemd | `:24.04`, `:noble` | `microsandbox/ubuntu-systemd:24.04` |
| [`fedora-systemd`](./fedora-systemd) | `fedora:40` | systemd | `:40` | `microsandbox/fedora-systemd:40` |
| [`alpine-openrc`](./alpine-openrc) | `alpine:3.20` | OpenRC + BusyBox | `:3.20` | `microsandbox/alpine-openrc:3.20` |

All images are published as `linux/amd64` + `linux/arm64` multi-arch manifests on Docker Hub (`microsandbox/<name>:<tag>`) and mirrored to GHCR (`ghcr.io/superradcompany/<name>:<tag>`).

## Use

```bash
msb run microsandbox/debian-systemd:12 \
  --memory 1G --cpus 2 \
  --init auto \
  -- bash
```

See the [Custom init system](https://microsandbox.dev/sandboxes/customize#custom-init-system) docs and the [Booting Under systemd](https://microsandbox.dev/recipes/systemd-services) recipe for the full mechanic.

## Tags

Each image carries four kinds of tags:

- **Primary** (`:<distro-version>`, e.g. `debian-systemd:12`): the canonical pin most callers use. Mutable, rebuilt weekly.
- **Distro alias** (`:<codename>`, e.g. `:bookworm`): mirror of the primary, friendlier for humans. Mutable.
- **Latest** (`:latest`): newest supported distro version. Mutable.
- **Dated** (`:<distro-version>-YYYY-MM-DD`, e.g. `:12-2026-05-12`): immutable digest pin for reproducible builds.

For reproducible builds, prefer a dated tag or a digest (`@sha256:…`).

## Rebuild cadence

Rebuilt weekly (Monday 06:00 UTC) so each image picks up its upstream base's security patches without us having to do anything. The same Dockerfiles drive every rebuild, and each rebuild is gated by a smoke test verifying the image's expected binaries (init binary for `init`/`desktop` images, VNC/desktop stack for `desktop`, and the core dev toolchain for `base`). Failed rebuilds leave the previous `:latest` digest in place rather than poisoning the tag.

## Adding a new image

1. Add a directory `<name>/` at the repo root with `Dockerfile` and `README.md`.
2. Add a matrix entry in `.github/workflows/build.yml` (both the `build` and `manifest` jobs).
3. Open a PR. CI builds and smoke-tests every image on every PR; pushes to Docker Hub (requires `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN` repo secrets) and GHCR happen on `workflow_dispatch` and the weekly rebuild.
