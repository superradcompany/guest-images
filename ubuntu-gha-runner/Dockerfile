# syntax=docker/dockerfile:1.7
#
# Microsandbox GitHub Actions runner: a lean Ubuntu 24.04 image with Docker
# Engine (overlay2 + BuildKit) and a pinned actions/runner. Booted as a
# one-shot microVM: the entrypoint runs exactly one job and exits.
ARG UBUNTU_VERSION=24.04
FROM ubuntu:${UBUNTU_VERSION}

ARG IMAGE_OS=ubuntu24
ARG RUNNER_VERSION=2.338.2
# sha256 of the runner tarball; the build workflow passes GitHub's published
# asset digest. Builds without it are refused.
ARG RUNNER_SHA256=""
ARG RUNNER_ARCH=x64
ARG NODE_MAJOR=22
ARG DEBIAN_FRONTEND=noninteractive

LABEL org.opencontainers.image.title="ubuntu-gha-runner" \
      org.opencontainers.image.description="Ephemeral Ubuntu GitHub Actions runner for Microsandbox Cloud" \
      org.opencontainers.image.source="https://github.com/superradcompany/guest-images" \
      org.opencontainers.image.licenses="Apache-2.0"

# Workflow tooling GitHub-hosted runners also ship, plus Docker prerequisites.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        curl \
        git \
        git-lfs \
        gnupg \
        gzip \
        iproute2 \
        iptables \
        jq \
        kmod \
        lsb-release \
        openssh-client \
        pkg-config \
        procps \
        python3 \
        python3-pip \
        python3-venv \
        sudo \
        tar \
        uidmap \
        unzip \
        util-linux \
        wget \
        xz-utils \
        zip \
        zstd \
    && rm -rf /var/lib/apt/lists/*

# Docker Engine, Buildx and Compose from Docker's signed apt repository.
RUN install -m 0755 -d /etc/apt/keyrings \
    && curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc \
    && chmod a+r /etc/apt/keyrings/docker.asc \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
        > /etc/apt/sources.list.d/docker.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        containerd.io \
        docker-buildx-plugin \
        docker-ce \
        docker-ce-cli \
        docker-compose-plugin \
    && rm -rf /var/lib/apt/lists/*

# Node.js LTS from NodeSource's signed apt repository.
RUN curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
        | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg \
    && echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_${NODE_MAJOR}.x nodistro main" \
        > /etc/apt/sources.list.d/nodesource.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/*

# Non-root runner user, as GitHub-hosted runners provide: docker group for the
# socket, passwordless sudo for workflow setup steps.
RUN useradd -m -s /bin/bash runner \
    && usermod -aG docker,sudo runner \
    && echo "runner ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/runner \
    && chmod 0440 /etc/sudoers.d/runner

# The GitHub Actions runner, checksum-verified, with its .NET dependencies.
WORKDIR /home/runner
RUN test -n "${RUNNER_SHA256}" || { echo "RUNNER_SHA256 is required" >&2; exit 1; } \
    && curl -fsSL -o actions-runner.tar.gz \
        "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-${RUNNER_ARCH}-${RUNNER_VERSION}.tar.gz" \
    && echo "${RUNNER_SHA256}  actions-runner.tar.gz" | sha256sum -c - \
    && tar xzf actions-runner.tar.gz \
    && rm actions-runner.tar.gz \
    && ./bin/installdependencies.sh \
    && chown -R runner:runner /home/runner \
    && rm -rf /var/lib/apt/lists/*

COPY common/gha-runner/msb_nondumpable.c /tmp/msb_nondumpable.c
RUN gcc -shared -fPIC -O2 -Wall -Werror \
        -o /usr/local/lib/libmsb_nondumpable.so /tmp/msb_nondumpable.c \
    && rm -f /tmp/msb_nondumpable.c \
    && chmod 0644 /usr/local/lib/libmsb_nondumpable.so

COPY common/gha-runner/daemon.json /etc/docker/daemon.json
COPY common/gha-runner/entrypoint.sh /usr/local/bin/msb-runner-entrypoint.sh
RUN chmod 0755 /usr/local/bin/msb-runner-entrypoint.sh

ENV ImageOS=${IMAGE_OS}

ENTRYPOINT ["/usr/local/bin/msb-runner-entrypoint.sh"]
