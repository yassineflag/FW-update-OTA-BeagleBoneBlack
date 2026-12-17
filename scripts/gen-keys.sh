#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 Yassine El H. @yassineflag
# scripts/gen-keys.sh: create the update signing key and the SSH key, once
source "$(dirname "$0")/common.sh"
mkdir -p "$KEYS"
chmod 700 "$KEYS"

# Ed25519 key that signs updates. The private half stays on this PC.
if [ ! -f "$KEYS/ota-private.pem" ]; then
    log "Creating the update signing key"
    (umask 077; openssl genpkey -algorithm ed25519 -out "$KEYS/ota-private.pem")
fi

# The board only needs the raw public key: the last 32 bytes of the DER form.
openssl pkey -in "$KEYS/ota-private.pem" -pubout -outform DER |
    tail -c 32 > "$KEYS/ota-public.key"

# SSH key to log in to the board. Its public half goes into the root filesystem.
if [ ! -f "$KEYS/ssh_ed25519" ]; then
    log "Creating the SSH key"
    ssh-keygen -q -t ed25519 -N "" -C "bbb-ota" -f "$KEYS/ssh_ed25519"
fi

log "Keys are in keys/. Back up keys/ota-private.pem: without it, boards in"
log "the field can no longer be updated."
