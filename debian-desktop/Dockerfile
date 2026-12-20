ARG DEBIAN_VERSION=bookworm
FROM debian:${DEBIAN_VERSION}

LABEL org.opencontainers.image.source="https://github.com/superradcompany/guest-images"
LABEL org.opencontainers.image.description="Official Microsandbox Debian desktop image with systemd, VNC (Xtigervnc on :5900), Chromium, and GUI automation tools"
LABEL org.opencontainers.image.licenses="Apache-2.0"
LABEL dev.microsandbox.init="auto"
LABEL dev.microsandbox.vnc.port="5900"

ENV DEBIAN_FRONTEND=noninteractive
ENV DISPLAY=:0
ENV LANG=C.UTF-8
ENV GTK_THEME=Arc-Dark

# Base init system (matches debian-systemd).
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        systemd \
        systemd-sysv \
        dbus \
        ca-certificates \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Shared Microsandbox cloud base tools & VNC desktop stack.
COPY common/scripts/install-base-tools.sh /tmp/install-base-tools.sh
COPY common/scripts/install-desktop.sh /tmp/install-desktop.sh
RUN chmod +x /tmp/install-base-tools.sh /tmp/install-desktop.sh \
    && /tmp/install-base-tools.sh \
    && /tmp/install-desktop.sh \
    && rm -f /tmp/install-base-tools.sh /tmp/install-desktop.sh

# Launchers, systemd units, and desktop config (installed after apt so package
# conffiles never prompt dpkg during install).
COPY common/bin/msb-vnc-start /usr/local/bin/msb-vnc-start
COPY common/bin/msb-desktop-start /usr/local/bin/msb-desktop-start
COPY common/bin/msb-desktop-scale /usr/local/bin/msb-desktop-scale
COPY common/bin/msb-wallpaper /usr/local/bin/msb-wallpaper
COPY common/systemd/msb-vnc.service /etc/systemd/system/msb-vnc.service
COPY common/systemd/msb-desktop.service /etc/systemd/system/msb-desktop.service
COPY common/config/openbox-menu.xml /etc/xdg/openbox/menu.xml
COPY common/config/openbox-rc.xml /etc/xdg/openbox/rc.xml
COPY common/config/openbox-rc-2x.xml /etc/msb/openbox-rc-2x.xml
COPY common/config/openbox-theme/themerc /usr/share/themes/MicrosandboxDark/openbox-3/themerc
COPY common/config/openbox-theme-2x/themerc /usr/share/themes/MicrosandboxDark-2x/openbox-3/themerc
COPY common/config/gtk3-settings.ini /etc/gtk-3.0/settings.ini
COPY common/config/fontconfig-local.conf /etc/fonts/local.conf
COPY common/config/Xresources /etc/msb/Xresources
COPY common/config/xsettingsd-1x.conf /etc/msb/xsettingsd-1x.conf
COPY common/config/xsettingsd-2x.conf /etc/msb/xsettingsd-2x.conf
COPY common/config/terminalrc /etc/xdg/xfce4/terminal/terminalrc
COPY common/config/tint2rc /etc/msb/tint2rc
COPY common/config/tint2rc-2x /etc/msb/tint2rc-2x
COPY common/wallpapers /usr/share/backgrounds/msb

RUN chmod +x /usr/local/bin/msb-vnc-start /usr/local/bin/msb-desktop-start /usr/local/bin/msb-desktop-scale /usr/local/bin/msb-wallpaper \
    && fc-cache -f \
    && mkdir -p /etc/systemd/system/multi-user.target.wants \
    && ln -sf /etc/systemd/system/msb-vnc.service /etc/systemd/system/multi-user.target.wants/msb-vnc.service \
    && ln -sf /etc/systemd/system/msb-desktop.service /etc/systemd/system/multi-user.target.wants/msb-desktop.service

CMD ["/lib/systemd/systemd"]
