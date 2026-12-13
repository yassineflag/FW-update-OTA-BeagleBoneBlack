#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# scripts/build-busybox.sh: build a static BusyBox into output/busybox/
source "$(dirname "$0")/common.sh"
BB="$SRC/busybox"
fetch_tarball "https://busybox.net/downloads/busybox-$BUSYBOX_VERSION.tar.bz2" \
    "$BUSYBOX_SHA256" "$BB"

bb_make() { make -C "$BB" ARCH=arm CROSS_COMPILE="$CROSS_COMPILE" "$@"; }

bb_set() {  # bb_set OPTION y|n
    sed -i -e "/^CONFIG_$1=/d" -e "/^# CONFIG_$1 is not set/d" "$BB/.config"
    if [ "$2" = y ]; then
        echo "CONFIG_$1=y" >> "$BB/.config"
    else
        echo "# CONFIG_$1 is not set" >> "$BB/.config"
    fi
}

bb_make defconfig
bb_set STATIC y     # no shared libraries needed on the board
bb_set TC n         # does not compile against recent kernel headers
# Accept the default answer to any new question. "yes" ends with SIGPIPE, which
# is expected here, so pipefail is turned off in the subshell.
(set +o pipefail; yes '' | bb_make oldconfig >/dev/null)

bb_make -j"$JOBS"
rm -rf "$OUT/busybox"
bb_make CONFIG_PREFIX="$OUT/busybox" install

log "Done: output/busybox/"
