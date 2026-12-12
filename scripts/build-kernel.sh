#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# scripts/build-kernel.sh: build the kernel, device tree and modules
#
# Results: output/kernel/{zImage,am335x-boneblack.dtb} and output/modules/
source "$(dirname "$0")/common.sh"
KERNEL="$SRC/linux"
DTB=ti/omap/am335x-boneblack.dtb

fetch_git https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git \
    "$KERNEL_TAG" "$KERNEL"

k_make() { make -C "$KERNEL" ARCH=arm CROSS_COMPILE="$CROSS_COMPILE" "$@"; }

k_make omap2plus_defconfig
# Run merge_config.sh from the kernel tree: it writes .config where it is run.
(cd "$KERNEL" && scripts/kconfig/merge_config.sh -m .config "$TOP/kernel/kernel-ota.config")
k_make olddefconfig

log "Building zImage, device tree and modules"
k_make -j"$JOBS" zImage modules "$DTB"

mkdir -p "$OUT/kernel"
cp "$KERNEL/arch/arm/boot/zImage" "$KERNEL/arch/arm/boot/dts/$DTB" "$OUT/kernel/"

rm -rf "$OUT/modules"
k_make INSTALL_MOD_PATH="$OUT/modules" INSTALL_MOD_STRIP=1 modules_install
# These links point into the build PC and mean nothing on the board.
rm -f "$OUT"/modules/lib/modules/*/build "$OUT"/modules/lib/modules/*/source

log "Done: output/kernel/ and output/modules/"
