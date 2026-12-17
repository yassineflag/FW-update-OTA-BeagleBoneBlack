// SPDX-License-Identifier: GPL-2.0
/*
 * Copyright (C) 2026 Yassine El H. @yassineflag
 *
 * ota-verify: check the Ed25519 signature of an update manifest.
 *
 * Usage: ota-verify PUBLIC_KEY SIGNATURE FILE
 *   PUBLIC_KEY   raw 32-byte Ed25519 public key
 *   SIGNATURE    raw 64-byte signature, as made by "openssl pkeyutl -sign -rawin"
 *   FILE         signed file, 64 KiB at most
 *
 * Exit status: 0 if the signature is valid, 1 in every other case.
 */
#include <stdint.h>
#include <stdio.h>

#include "monocypher-ed25519.h"

#define KEY_SIZE	32
#define SIG_SIZE	64
#define MAX_FILE	(64 * 1024)

/* Returns the number of bytes read, or -1 on error or if the file is too big */
static long read_file(const char *path, uint8_t *buf, size_t max)
{
	FILE *f = fopen(path, "rb");
	size_t n;
	int bad;

	if (!f) {
		perror(path);
		return -1;
	}

	n = fread(buf, 1, max, f);
	bad = ferror(f) || fgetc(f) != EOF;
	fclose(f);

	if (bad) {
		fprintf(stderr, "ota-verify: %s: read error or file too big\n",
			path);
		return -1;
	}

	return (long)n;
}

int main(int argc, char **argv)
{
	static uint8_t key[KEY_SIZE], sig[SIG_SIZE], data[MAX_FILE];
	long len;

	if (argc != 4) {
		fprintf(stderr, "usage: ota-verify PUBLIC_KEY SIGNATURE FILE\n");
		return 1;
	}

	if (read_file(argv[1], key, sizeof(key)) != KEY_SIZE ||
	    read_file(argv[2], sig, sizeof(sig)) != SIG_SIZE) {
		fprintf(stderr, "ota-verify: bad key or signature file\n");
		return 1;
	}

	len = read_file(argv[3], data, sizeof(data));
	if (len < 0)
		return 1;

	if (crypto_ed25519_check(sig, key, data, (size_t)len) != 0) {
		fprintf(stderr, "ota-verify: signature is NOT valid\n");
		return 1;
	}

	return 0;
}
