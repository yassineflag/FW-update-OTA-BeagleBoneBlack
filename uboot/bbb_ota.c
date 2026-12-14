// SPDX-License-Identifier: GPL-2.0+
/*
 * Copyright (C) 2026 Yassine El H. @yassineflag
 *
 * BeagleBone Black OTA support: tell U-Boot which medium it was loaded from.
 *
 * On AM335x only SPL knows whether the boot ROM used the microSD card or the
 * eMMC. SPL leaves that answer at a fixed RAM address, and U-Boot proper reads
 * it to pick the right environment and the right slots. The same U-Boot binary
 * therefore works on both media.
 *
 * scripts/build-uboot.sh copies this file to board/ti/am335x/.
 */
#include <common.h>
#include <blk.h>
#include <command.h>
#include <cpu_func.h>
#include <env.h>
#include <mmc.h>
#include <spl.h>
#include <asm/io.h>

/* Unused RAM, far from U-Boot, the kernel and the device tree load addresses */
#define OTA_HANDOFF_ADDR	0x8fffff00
#define OTA_HANDOFF_SIZE	64		/* one cache line */
#define OTA_HANDOFF_MAGIC	0x4f544142

#define OTA_MAGIC_REG		(OTA_HANDOFF_ADDR + 0)
#define OTA_DEV_REG		(OTA_HANDOFF_ADDR + 4)
#define OTA_CHECK_REG		(OTA_HANDOFF_ADDR + 8)

#ifdef CONFIG_SPL_BUILD

/* Called by SPL just before it reads U-Boot from raw sectors */
unsigned long board_spl_mmc_get_uboot_raw_sector(struct mmc *mmc,
						 unsigned long raw_sect)
{
	u32 dev = mmc_get_blk_desc(mmc)->devnum;

	writel(OTA_HANDOFF_MAGIC, OTA_MAGIC_REG);
	writel(dev, OTA_DEV_REG);
	writel(~dev, OTA_CHECK_REG);
	flush_dcache_range(OTA_HANDOFF_ADDR,
			   OTA_HANDOFF_ADDR + OTA_HANDOFF_SIZE);

	return raw_sect;
}

#else /* U-Boot proper */

/* 0 = microSD, 1 = eMMC */
static int ota_boot_mmc(void)
{
	u32 dev = readl(OTA_DEV_REG);

	if (readl(OTA_MAGIC_REG) != OTA_HANDOFF_MAGIC ||
	    readl(OTA_CHECK_REG) != ~dev || dev > 1) {
		printf("OTA: unknown boot medium, assuming microSD\n");
		return 0;
	}

	return dev;
}

/* Overrides the weak default: use the environment of the boot medium */
int mmc_get_env_dev(void)
{
	return ota_boot_mmc();
}

static int do_otadev(struct cmd_tbl *cmdtp, int flag, int argc,
		     char *const argv[])
{
	env_set_ulong("mmcdev", ota_boot_mmc());

	return CMD_RET_SUCCESS;
}

U_BOOT_CMD(otadev, 1, 0, do_otadev,
	   "set mmcdev for the OTA boot script",
	   "");

#endif
