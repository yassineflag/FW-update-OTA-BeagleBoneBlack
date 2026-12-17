#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# scripts/make-rootfs.sh: assemble the root filesystem image
#
# Result: output/rootfs.ext4, the image that fills a slot. It holds the kernel,
# the device tree and the programs.
source "$(dirname "$0")/common.sh"
R="$OUT/rootfs"
check_version

need_file "$OUT/busybox/bin/busybox"         busybox
need_file "$OUT/kernel/zImage"               kernel
need_file "$OUT/modules/lib/modules"         kernel
need_file "$OUT/bootloader/fw_printenv"      uboot
need_file "$OUT/tools/ota-verify"            tools
need_file "$KEYS/ota-public.key"             keys

log "Assembling version $FW_VERSION"
rm -rf "$R"
mkdir -p "$R"/{boot,data,dev,etc,lib,mnt,proc,root,run,sys,tmp,usr/lib/ota,usr/sbin,var}
cp -a "$OUT/busybox/." "$R/"
cp -a "$TOP/rootfs-overlay/." "$R/"
cp -a "$OUT/modules/lib/." "$R/lib/"

# ---- Programs ----------------------------------------------------------------
install -m 755 "$OUT/tools/dropbear" "$OUT/tools/ota-verify" \
               "$OUT/bootloader/fw_printenv" "$R/usr/sbin/"
ln -sf fw_printenv "$R/usr/sbin/fw_setenv"      # same program, two names

# ---- Kernel ------------------------------------------------------------------
install -m 644 "$OUT/kernel/zImage" "$OUT/kernel/am335x-boneblack.dtb" "$R/boot/"

# ---- OTA settings ------------------------------------------------------------
echo "$FW_VERSION" > "$R/etc/ota/version"
install -m 644 "$KEYS/ota-public.key" "$R/etc/ota/ota-public.key"

cat > "$R/etc/ota/layout" <<END
# Generated from config.env
ENV_1_OFFSET=$ENV_1_OFFSET
ENV_2_OFFSET=$ENV_2_OFFSET
ENV_SIZE=$ENV_SIZE
END

# ---- The root filesystem is read-only: changing files live in /run or /data --
ln -sf /proc/mounts      "$R/etc/mtab"
ln -sf /run/resolv.conf  "$R/etc/resolv.conf"
ln -sf /run/fw_env.config "$R/etc/fw_env.config"
ln -sf /data/dropbear    "$R/etc/dropbear"
ln -sf /run              "$R/var/run"
ln -sf /run/lock         "$R/var/lock"
ln -sf /run/log          "$R/var/log"
ln -sf /tmp              "$R/var/tmp"

# ---- SSH access --------------------------------------------------------------
mkdir -p "$R/root/.ssh"
install -m 600 "$KEYS/ssh_ed25519.pub" "$R/root/.ssh/authorized_keys"

# ---- Empty data partition, for make-image.sh ---------------------------------
rm -f "$OUT/data.ext4"
truncate -s "${DATA_SIZE_MIB}M" "$OUT/data.ext4"
mke2fs -q -F -t ext4 -L data -m 0 "$OUT/data.ext4"

# ---- Permissions -------------------------------------------------------------
chmod -R go-w "$R"
chmod 755 "$R"/etc/init.d/* \
          "$R"/usr/share/udhcpc/default.script \
          "$R"/usr/sbin/ota-update
chmod 700 "$R/root" "$R/root/.ssh"

for dir in "$R"/lib/modules/*/; do
    depmod -b "$R" "$(basename "$dir")"
done

# ---- Image -------------------------------------------------------------------
# fakeroot makes every file belong to root in the image, without using sudo.
# No journal: the filesystem is never written after this point. The other two
# features are left out because U-Boot does not need to know about them.
log "Creating rootfs.ext4 (${ROOTFS_SIZE_MIB} MiB)"
[ "$ROOTFS_SIZE_MIB" -le "$SLOT_SIZE_MIB" ] || die "ROOTFS_SIZE_MIB does not fit in a slot"
rm -f "$OUT/rootfs.ext4"
truncate -s "${ROOTFS_SIZE_MIB}M" "$OUT/rootfs.ext4"
fakeroot -- bash -c '
    chown -R 0:0 "$1" &&
    mke2fs -q -F -t ext4 -L rootfs -m 0 \
        -O ^has_journal,^metadata_csum,^64bit -d "$1" "$2"
' _ "$R" "$OUT/rootfs.ext4"

log "Done: output/rootfs.ext4 (version $FW_VERSION)"
