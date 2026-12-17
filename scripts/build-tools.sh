#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# scripts/build-tools.sh: build the SSH server and the signature checker
#
# Results: output/tools/{dropbear,ota-verify}, both static
source "$(dirname "$0")/common.sh"
HOST_TRIPLET="${CROSS_COMPILE%-}"
mkdir -p "$OUT/tools"

# ---- Dropbear: small SSH server ----------------------------------------------
DB="$SRC/dropbear"
fetch_tarball \
    "https://matt.ucc.asn.au/dropbear/releases/dropbear-$DROPBEAR_VERSION.tar.bz2" \
    "$DROPBEAR_SHA256" "$DB"

# SSH keys only: no password can be guessed if none is accepted.
echo '#define DROPBEAR_SVR_PASSWORD_AUTH 0' > "$DB/localoptions.h"
if [ ! -f "$DB/Makefile" ]; then
    (cd "$DB" && ./configure --host="$HOST_TRIPLET" --enable-static \
        --disable-zlib --disable-lastlog --disable-utmp --disable-utmpx \
        --disable-wtmp --disable-wtmpx)
fi
make -C "$DB" -j"$JOBS" PROGRAMS=dropbear
"${CROSS_COMPILE}strip" -o "$OUT/tools/dropbear" "$DB/dropbear"

# ---- ota-verify: checks Ed25519 signatures -----------------------------------
MC="$SRC/monocypher"
fetch_tarball \
    "https://monocypher.org/download/monocypher-$MONOCYPHER_VERSION.tar.gz" \
    "$MONOCYPHER_SHA256" "$MC"

"${CROSS_COMPILE}gcc" -std=c99 -Os -Wall -Wextra -static -s \
    -I"$MC/src" -I"$MC/src/optional" \
    -o "$OUT/tools/ota-verify" \
    "$TOP/tools/ota-verify/ota-verify.c" \
    "$MC/src/monocypher.c" "$MC/src/optional/monocypher-ed25519.c"

log "Done: output/tools/"
