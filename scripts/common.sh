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
JOBS="$(nproc)"

mkdir -p "$SRC" "$OUT"

log() { echo "[$(basename "$0" .sh)] $*"; }
die() { echo "[$(basename "$0" .sh)] ERROR: $*" >&2; exit 1; }

# need_file FILE TARGET: stop if FILE is missing, and say which target makes it
need_file() {
    [ -e "$1" ] || die "${1#"$TOP"/} is missing, run: make $2"
}
