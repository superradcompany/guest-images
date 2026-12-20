#!/usr/bin/env bash
# Shared VNC + lightweight X11 desktop + browser layer for Debian-based official images.
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends \
  arc-theme \
  chromium \
  dbus-x11 \
  feh \
  fonts-dejavu-core \
  fonts-jetbrains-mono \
  fonts-liberation \
  fonts-noto-color-emoji \
  openbox \
  papirus-icon-theme \
  pcmanfm \
  scrot \
  tigervnc-standalone-server \
  tint2 \
  x11-xserver-utils \
  xclip \
  xdotool \
  xfce4-terminal \
  xsettingsd \
  xterm
apt-get clean
rm -rf /var/lib/apt/lists/*

# Create dedicated non-root desktop user so VNC, Openbox, and Chromium run
# unprivileged with Chromium's native Linux namespace + seccomp sandbox active.
if ! id -u msb >/dev/null 2>&1; then
  useradd -m -s /bin/bash -G sudo msb
fi
mkdir -p /etc/sudoers.d
cat <<'EOF' >/etc/sudoers.d/msb
msb ALL=(ALL) NOPASSWD:ALL
EOF
chmod 0440 /etc/sudoers.d/msb

# Ensure unprivileged user namespaces remain enabled for Chromium's sandbox.
mkdir -p /etc/sysctl.d
cat <<'EOF' >/etc/sysctl.d/99-msb-userns.conf
kernel.unprivileged_userns_clone=1
EOF

# Debian's /usr/bin/chromium sources /etc/chromium.d/* and appends CHROMIUM_FLAGS.
# Desktop runs as non-root `msb` inside a real Linux microVM, so Chromium's
# native sandbox stays enabled (no --no-sandbox, no --disable-gpu-sandbox, and
# no --test-type warning suppression).
mkdir -p /etc/chromium.d
cat <<'EOF' >/etc/chromium.d/microsandbox
export CHROMIUM_FLAGS="$CHROMIUM_FLAGS --disable-dev-shm-usage --no-first-run --force-dark-mode --enable-features=WebUIDarkMode"
EOF
