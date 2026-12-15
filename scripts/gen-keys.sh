#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# scripts/gen-keys.sh: create the SSH key, once
source "$(dirname "$0")/common.sh"
mkdir -p "$KEYS"
chmod 700 "$KEYS"

# SSH key to log in to the board. Its public half goes into the root filesystem.
if [ ! -f "$KEYS/ssh_ed25519" ]; then
    log "Creating the SSH key"
    ssh-keygen -q -t ed25519 -N "" -C "bbb-ota" -f "$KEYS/ssh_ed25519"
fi

log "Keys are in keys/"
