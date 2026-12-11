#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# scripts/check-host.sh: check that the build PC has every tool it needs
source "$(dirname "$0")/common.sh"
missing=()
for tool in "${CROSS_COMPILE}gcc" make git wget bc bison flex awk gzip tar \
            openssl ssh-keygen fakeroot sfdisk mke2fs depmod python3; do
    command -v "$tool" >/dev/null || missing+=("$tool")
done

if [ ${#missing[@]} -gt 0 ]; then
    echo "Missing tools: ${missing[*]}"
    echo "On Ubuntu or Debian, install everything with:"
    echo "  sudo apt-get install -y build-essential gcc-arm-linux-gnueabihf \\"
    echo "      bc bison flex swig python3-dev python3-setuptools libssl-dev \\"
    echo "      libgnutls28-dev git wget bzip2 xz-utils kmod fdisk e2fsprogs \\"
    echo "      fakeroot openssl openssh-client device-tree-compiler"
    exit 1
fi
log "All required tools are installed."
