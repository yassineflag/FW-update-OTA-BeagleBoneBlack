#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# scripts/make-bundle.sh: turn output/rootfs.ext4 into a signed update
#
# Results in output/ota/, the folder to share over HTTP:
#   manifest, manifest.sig             description of the update, and its signature
#   rootfs-VERSION.ext4.gz             the update itself
# and output/bbb-ota-VERSION.tar        the same three files in one archive
source "$(dirname "$0")/common.sh"
OTA="$OUT/ota"
IMAGE="$OUT/rootfs.ext4"
PAYLOAD="rootfs-$FW_VERSION.ext4.gz"

check_version
need_file "$IMAGE" rootfs
need_file "$KEYS/ota-private.pem" keys
[ "$(cat "$OUT/rootfs/etc/ota/version")" = "$FW_VERSION" ] ||
    die "output/rootfs.ext4 is not version $FW_VERSION, run: make release VERSION=$FW_VERSION"

mkdir -p "$OTA"
WORK="$(mktemp -d "$OUT/bundle.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

log "Compressing the image"
gzip -9 -n -c "$IMAGE" > "$WORK/$PAYLOAD"

# The size and checksum are those of the uncompressed image: the board compares
# them with what it reads back from the slot, after writing it.
cat > "$WORK/manifest" <<END
format=1
compatible=beaglebone-black
version=$FW_VERSION
file=$PAYLOAD
size=$(stat -c %s "$IMAGE")
sha256=$(sha256sum "$IMAGE" | cut -d' ' -f1)
END

log "Signing the manifest"
openssl pkeyutl -sign -rawin -inkey "$KEYS/ota-private.pem" \
    -in "$WORK/manifest" -out "$WORK/manifest.sig"

tar -cf "$OUT/bbb-ota-$FW_VERSION.tar" -C "$WORK" manifest manifest.sig "$PAYLOAD"

# Publish the payload first: a board that sees the new manifest must find it.
mv "$WORK/$PAYLOAD" "$OTA/"
mv "$WORK/manifest.sig" "$WORK/manifest" "$OTA/"

log "Update $FW_VERSION is ready:"
sed 's/^/    /' "$OTA/manifest"
