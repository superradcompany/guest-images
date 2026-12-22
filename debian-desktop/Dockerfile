ARG BASE_IMAGE=ghcr.io/superradcompany/debian:12
FROM ${BASE_IMAGE}

LABEL org.opencontainers.image.source="https://github.com/superradcompany/guest-images"
LABEL org.opencontainers.image.description="Official Microsandbox Debian desktop image: debian:12 plus systemd, VNC (Xtigervnc on :5900), Chromium, and GUI automation tools"
LABEL org.opencontainers.image.licenses="Apache-2.0"
LABEL dev.microsandbox.init="auto"
LABEL dev.microsandbox.vnc.port="5900"

ENV DEBIAN_FRONTEND=noninteractive
ENV DISPLAY=:0

# Init system (systemd for --init auto) on top of ghcr.io/superradcompany/debian:12,
# which already bundles base CLI tools, Node.js 22, Python 3, git, ripgrep, and build-essential.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        systemd \
        systemd-sysv \
        dbus \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Shared VNC desktop & browser stack.
COPY common/scripts/install-desktop.sh /tmp/install-desktop.sh
RUN chmod +x /tmp/install-desktop.sh \
    && /tmp/install-desktop.sh \
    && rm -f /tmp/install-desktop.sh

# Launchers, systemd units, and desktop config (installed after apt so package
# conffiles never prompt dpkg during install).
COPY common/bin/msb-vnc-start /usr/local/bin/msb-vnc-start
COPY common/bin/msb-desktop-start /usr/local/bin/msb-desktop-start
COPY common/bin/msb-desktop-scale /usr/local/bin/msb-desktop-scale
COPY common/bin/msb-wallpaper /usr/local/bin/msb-wallpaper
COPY common/systemd/msb-vnc.service /etc/systemd/system/msb-vnc.service
COPY common/systemd/msb-desktop.service /etc/systemd/system/msb-desktop.service
COPY common/config/openbox-menu.xml /etc/xdg/openbox/menu.xml
COPY common/config/xsettingsd-1x.conf /etc/msb/xsettingsd-1x.conf
COPY common/config/xsettingsd-2x.conf /etc/msb/xsettingsd-2x.conf
COPY common/config/tint2rc /etc/msb/tint2rc
COPY common/config/tint2rc-2x /etc/msb/tint2rc-2x
COPY common/wallpapers /usr/share/backgrounds/msb

RUN chmod +x /usr/local/bin/msb-vnc-start /usr/local/bin/msb-desktop-start /usr/local/bin/msb-desktop-scale /usr/local/bin/msb-wallpaper \
    && mkdir -p /etc/systemd/system/multi-user.target.wants \
    && ln -sf /etc/systemd/system/msb-vnc.service /etc/systemd/system/multi-user.target.wants/msb-vnc.service \
    && ln -sf /etc/systemd/system/msb-desktop.service /etc/systemd/system/multi-user.target.wants/msb-desktop.service

CMD ["/lib/systemd/systemd"]
