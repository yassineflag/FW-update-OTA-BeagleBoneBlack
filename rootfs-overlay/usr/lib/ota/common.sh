# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# Helpers shared by the programs of the board. Meant to be sourced.

log() {
    echo "ota: $*" >&2
    logger -t ota "$*" 2>/dev/null
    return 0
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

DISK=/dev/mmcblk$(cmdline ota.media)            # boot medium: 0 = microSD, 1 = eMMC
