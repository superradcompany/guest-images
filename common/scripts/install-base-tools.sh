#!/usr/bin/env bash
# Shared Debian/Ubuntu base tooling for official Microsandbox cloud images.
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends \
  bash \
  ca-certificates \
  curl \
  git \
  iproute2 \
  jq \
  less \
  openssh-client \
  procps \
  sudo \
  unzip \
  vim-tiny \
  xz-utils
apt-get clean
rm -rf /var/lib/apt/lists/*
