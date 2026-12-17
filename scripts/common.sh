#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# scripts/common.sh: settings and helpers, sourced by the other scripts
set -euo pipefail
umask 022

TOP="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$TOP/config.env"
if [ -f "$TOP/config.local.env" ]; then
    source "$TOP/config.local.env"
fi

SRC="$TOP/src"          # downloaded sources
OUT="$TOP/output"       # build results
KEYS="$TOP/keys"        # signing and SSH keys
JOBS="$(nproc)"
FW_VERSION="${FW_VERSION:-$(cat "$TOP/VERSION")}"

mkdir -p "$SRC" "$OUT"

log() { echo "[$(basename "$0" .sh)] $*"; }
die() { echo "[$(basename "$0" .sh)] ERROR: $*" >&2; exit 1; }

# need_file FILE TARGET: stop if FILE is missing, and say which target makes it
need_file() {
    [ -e "$1" ] || die "${1#"$TOP"/} is missing, run: make $2"
}

check_version() {
    [[ "$FW_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
        die "version '$FW_VERSION' must look like 1.2.3"
}

# fetch_tarball URL SHA256 DIRECTORY: download, verify and unpack once
fetch_tarball() {
    local url="$1" sha="$2" dir="$3" file
    if [ -d "$dir" ]; then
        return
    fi
    file="$SRC/$(basename "$url")"
    log "Downloading $url"
    wget -q -O "$file" "$url"
    echo "$sha  $file" | sha256sum --check --quiet || die "bad checksum: $file"
    mkdir "$dir.tmp"
    tar -xf "$file" -C "$dir.tmp" --strip-components=1
    mv "$dir.tmp" "$dir"
}

# fetch_git URL TAG DIRECTORY: shallow clone once
fetch_git() {
    if [ ! -d "$3" ]; then
        log "Cloning $1 ($2)"
        git clone --depth=1 --branch "$2" "$1" "$3"
    fi
}
