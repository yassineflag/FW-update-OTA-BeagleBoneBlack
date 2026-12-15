#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# scripts/make-image.sh: build the microSD image for the first installation
#
# Result: output/sdcard.img. Uses plain files only, so it does not need sudo.
source "$(dirname "$0")/common.sh"
IMG="$OUT/sdcard.img"
BL="$OUT/bootloader"
need_file "$OUT/rootfs.ext4"     rootfs
need_file "$OUT/host/mkenvimage" uboot

SLOT_B_START_MIB=$((SLOT_A_START_MIB + SLOT_SIZE_MIB))
DATA_START_MIB=$((SLOT_B_START_MIB + SLOT_SIZE_MIB))
TOTAL_MIB=$((DATA_START_MIB + DATA_SIZE_MIB))

put_sector() {  # put_sector FILE SECTOR
    dd if="$1" of="$IMG" bs=512 seek="$2" conv=notrunc status=none
}
put_mib() {     # put_mib FILE MIB (skips zero blocks: the image starts empty)
    dd if="$1" of="$IMG" bs=1M seek="$2" conv=notrunc,sparse status=none
}

log "Creating an empty image of $TOTAL_MIB MiB"
rm -f "$IMG"
truncate -s "${TOTAL_MIB}M" "$IMG"

log "Writing the partition table"
sfdisk --quiet "$IMG" <<END
label: dos
start=${SLOT_A_START_MIB}MiB, size=${SLOT_SIZE_MIB}MiB, type=83
start=${SLOT_B_START_MIB}MiB, size=${SLOT_SIZE_MIB}MiB, type=83
start=${DATA_START_MIB}MiB, size=${DATA_SIZE_MIB}MiB, type=83
END

log "Writing both bootloader copies"
put_sector "$BL/mlo-a.bin"    "$MLO_A_SECTOR"
put_sector "$BL/mlo-b.bin"    "$MLO_B_SECTOR"
put_sector "$BL/u-boot-a.img" "$UBOOT_A_SECTOR"
put_sector "$BL/u-boot-b.img" "$UBOOT_B_SECTOR"

log "Writing the U-Boot environment"
printf 'ota_slot=A\nupgrade_available=0\nbootcount=0\n' > "$OUT/env.txt"
"$OUT/host/mkenvimage" -r -s "$ENV_SIZE" -o "$OUT/env.bin" "$OUT/env.txt"
put_sector "$OUT/env.bin" $((ENV_1_OFFSET / 512))
put_sector "$OUT/env.bin" $((ENV_2_OFFSET / 512))

log "Writing the root filesystem to both slots"
put_mib "$OUT/rootfs.ext4" "$SLOT_A_START_MIB"
put_mib "$OUT/rootfs.ext4" "$SLOT_B_START_MIB"
put_mib "$OUT/data.ext4"   "$DATA_START_MIB"

log "Done: output/sdcard.img"
log "Write it to a card with: make flash DEV=/dev/sdX"
