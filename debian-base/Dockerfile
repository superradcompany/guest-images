ARG DEBIAN_VERSION=bookworm
ARG NODE_MAJOR=22

FROM node:${NODE_MAJOR}-${DEBIAN_VERSION}-slim AS node-runtime

FROM debian:${DEBIAN_VERSION}-slim

LABEL org.opencontainers.image.source="https://github.com/superradcompany/guest-images"
LABEL org.opencontainers.image.description="Official Microsandbox Debian base image for coding agents and dev sandboxes (Node.js 22, Python 3, git, ripgrep, build tools)"
LABEL org.opencontainers.image.licenses="Apache-2.0"

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=C.UTF-8

# Shared Microsandbox cloud base tools (bash, curl, git, jq, openssh-client, sudo, etc.).
COPY common/scripts/install-base-tools.sh /tmp/install-base-tools.sh
RUN chmod +x /tmp/install-base-tools.sh \
    && /tmp/install-base-tools.sh \
    && rm -f /tmp/install-base-tools.sh

# Lean coding/agent toolchain: Python 3, C/C++ build essentials, ripgrep, fd, and common CLI utilities.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        fd-find \
        file \
        gnupg \
        patch \
        pkg-config \
        python3 \
        python3-pip \
        python3-venv \
        ripgrep \
        wget \
    && ln -sf /usr/bin/fdfind /usr/local/bin/fd \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Node.js 22 LTS + npm/npx/corepack from the matching Debian bookworm-slim runtime layer.
COPY --from=node-runtime /usr/local/bin/node /usr/local/bin/node
COPY --from=node-runtime /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -sf ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -sf ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx \
    && ln -sf ../lib/node_modules/corepack/dist/corepack.js /usr/local/bin/corepack \
    && mkdir -p /workspace

CMD ["/bin/bash"]
