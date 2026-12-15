#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# scripts/flash-sd.sh: write output/sdcard.img to a microSD card
# Usage: scripts/flash-sd.sh /dev/sdX
source "$(dirname "$0")/common.sh"
DEV="${1:-}"
IMG="$OUT/sdcard.img"
need_file "$IMG" image

[ -n "$DEV" ] || die "no device given, use: make flash DEV=/dev/sdX (see lsblk)"
[ -b "$DEV" ] || die "$DEV is not a block device"
[ "$(lsblk -dno TYPE "$DEV")" = disk ] || die "$DEV is not a whole disk"

# Never touch a disk that this PC is running from.
if lsblk -nro MOUNTPOINT "$DEV" | grep -qxE '/|/boot|/boot/efi|/home|\[SWAP\]'; then
    die "$DEV is used by this PC"
fi

lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINT "$DEV"
read -r -p "Everything on $DEV will be ERASED. Type the device name to continue: " answer
[ "$answer" = "$DEV" ] || die "cancelled"

# Unmount what the desktop may have mounted automatically.
for part in $(lsblk -nro PATH,MOUNTPOINT "$DEV" | awk 'NF > 1 { print $1 }'); do
    sudo umount "$part"
done

sudo dd if="$IMG" of="$DEV" bs=4M conv=fsync status=progress
log "Done. You can remove the card."
