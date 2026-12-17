# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# Settings and helpers shared by the OTA programs. Meant to be sourced.

. /etc/ota/layout
. /etc/ota/ota.conf
if [ -r /data/ota/ota.conf ]; then
    . /data/ota/ota.conf
fi

OTA_KEY=/etc/ota/ota-public.key
OTA_RUN=/run/ota                        # work files, lost at reboot
PENDING=/data/ota/pending               # update installed but not confirmed yet

log() {
    echo "ota: $*" >&2
    logger -t ota "$*" 2>/dev/null
    return 0
}

die() {
    log "ERROR: $*"
    exit 1
}

# cmdline NAME: print the value of NAME=value from the kernel command line
cmdline() {
    for word in $(cat /proc/cmdline); do
        case "$word" in
            "$1="*) echo "${word#*=}"; return 0 ;;
        esac
    done
    return 1
}

SLOT=$(cmdline ota.slot)                        # running slot: A or B
DISK=/dev/mmcblk$(cmdline ota.media)            # boot medium: 0 = microSD, 1 = eMMC

other_slot() {
    if [ "$SLOT" = A ]; then echo B; else echo A; fi
}

slot_device() {     # slot_device A|B
    if [ "$1" = A ]; then echo "${DISK}p1"; else echo "${DISK}p2"; fi
}

current_version() {
    cat /etc/ota/version
}

# env_get NAME: print a U-Boot variable
env_get() {
    fw_printenv -n "$1" 2>/dev/null
}

# env_set "NAME VALUE" ...: change U-Boot variables, all in a single write
env_set() {
    printf '%s\n' "$@" | fw_setenv -s -
}

# True while the running slot is new and has not been confirmed
trial_running() {
    [ "$(env_get upgrade_available)" = 1 ] && [ "$(env_get ota_slot)" = "$SLOT" ]
}
