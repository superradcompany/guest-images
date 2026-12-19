#!/usr/bin/env bash
# Shared VNC + lightweight X11 desktop + browser layer for Debian-based official images.
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends \
  autocutsel \
  chromium \
  dbus-x11 \
  fonts-dejavu-core \
  fonts-liberation \
  fonts-noto-color-emoji \
  openbox \
  scrot \
  tigervnc-standalone-server \
  tint2 \
  x11-xserver-utils \
  xclip \
  xdotool \
  xfce4-terminal \
  xterm
apt-get clean
rm -rf /var/lib/apt/lists/*

# Debian's /usr/bin/chromium sources /etc/chromium.d/* and appends CHROMIUM_FLAGS.
# Ensure Chromium launches cleanly as root or with modest /dev/shm inside microVMs.
mkdir -p /etc/chromium.d
cat <<'EOF' >/etc/chromium.d/microsandbox
export CHROMIUM_FLAGS="$CHROMIUM_FLAGS --no-sandbox --disable-dev-shm-usage --no-first-run --disable-gpu-sandbox"
EOF
