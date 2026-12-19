# `debian-desktop`

Official Microsandbox desktop image: Debian 12 with `systemd`, `Xtigervnc` on `127.0.0.1:5900`, Openbox + tint2 taskbar, Chromium, and GUI automation utilities (`xdotool`, `scrot`, `xclip`).

Ready out of the box for the Microsandbox Cloud **Desktop** tab and computer-use / browser-agent workloads.

## Use

```bash
msb run microsandbox/debian-desktop:12 \
  --memory 1G --cpus 1 \
  --init auto \
  -- bash
```

Also mirrored at `ghcr.io/superradcompany/debian-desktop:12`.

Once running, open the **Desktop** tab in the Microsandbox dashboard (or forward `:5900` over SSH: `ssh -L 5900:127.0.0.1:5900 <slug>@msb.run`).

## What's inside

`debian:bookworm` plus:

- **Init & services:** `systemd` (`/sbin/init` -> `/lib/systemd/systemd`) with `msb-vnc.service` and `msb-desktop.service` enabled (`Restart=always`).
- **VNC server:** `Xtigervnc` bound to `127.0.0.1:5900` with dynamic browser resize (`AcceptSetDesktopSize=1`) and bidirectional clipboard sync (`autocutsel`).
- **Desktop & browser:** `openbox`, `tint2`, `xfce4-terminal`, `chromium` (pre-configured for microVM execution), and DejaVu / Liberation / Noto Emoji fonts.
- **Automation & CLI tools:** `xdotool`, `scrot`, `xclip`, `bash`, `curl`, `git`, `jq`, `sudo`, `iproute2`, `procps`.

### Configuration environment variables

| Variable | Default | Purpose |
|----------|---------|---------|
| `VNC_RESOLUTION` | `1280x800` | Initial framebuffer geometry (also resizes dynamically to match the browser viewer) |
| `VNC_PORT` | `5900` | Loopback RFB port |
| `VNC_DEPTH` | `24` | Color depth |

## Tags

| Tag | Description |
|-----|-------------|
| `:12`, `:bookworm` | Debian 12 desktop image, mutable, rebuilt weekly |
| `:12-YYYY-MM-DD` | Immutable date pin |
| `:latest` | Alias for `:12` |

For reproducible builds, pin to a dated tag or a digest (`@sha256:…`).
