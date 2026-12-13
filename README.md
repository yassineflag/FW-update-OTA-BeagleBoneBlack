# Over-the-air firmware updates on BeagleBone Black

A small embedded Linux system that can **update itself remotely and recover on its own when an update goes wrong**.

Everything is built from source by plain shell scripts: U-Boot, the Linux kernel and a BusyBox root filesystem. There is no Yocto, no Buildroot and no ready-made OTA framework, so each step of an update can be read and followed.

| | |
|---|---|
| **What is updated** | Kernel, device tree, root filesystem, and U-Boot |
| **How it arrives** | The board downloads it over HTTP, or you send it over SSH |
| **What protects it** | Ed25519 signature, SHA-256 check of the written data, automatic rollback |
| **Where it runs** | microSD card or on-board eMMC |

> **Status:** work in progress. The roadmap below shows what is done.

## Roadmap

- [x] Project skeleton and build helpers
- [x] Linux kernel build
- [x] BusyBox root filesystem
- [ ] U-Boot with A/B slot selection
- [ ] microSD image and first boot
- [ ] SSH access
- [ ] Signed updates
- [ ] Install an update into the free slot
- [ ] Health checks and automatic rollback
- [ ] Update delivery: pull over HTTP, push over SSH
- [ ] Safe U-Boot updates
- [ ] eMMC installer

## Components

| Component | Version | Role |
|---|---|---|
| U-Boot | v2024.01 | Starts the right slot and counts the attempts |
| Linux | v6.6.21 | Kernel, device tree and modules |
| BusyBox | 1.36.1 | Shell, init and all basic commands, in one static program |
| Dropbear | 2024.86 | SSH server |
| Monocypher | 4.0.2 | Checks the signatures |

Versions and checksums are set in [`config.env`](config.env). Put personal overrides in `config.local.env`, which git ignores.

## Prerequisites

On Ubuntu 22.04 or similar:

```bash
sudo apt-get install -y build-essential gcc-arm-linux-gnueabihf \
    bc bison flex swig python3-dev python3-setuptools libssl-dev \
    libgnutls28-dev git wget bzip2 xz-utils kmod fdisk e2fsprogs \
    fakeroot openssl openssh-client device-tree-compiler
```

Then check that nothing is missing:

```bash
make check
```

## Build the kernel

```bash
make kernel
```

[`scripts/build-kernel.sh`](scripts/build-kernel.sh) clones the stable kernel at `KERNEL_TAG`, starts from `omap2plus_defconfig` and merges [`kernel/kernel-ota.config`](kernel/kernel-ota.config) on top of it. That fragment builds in what the system needs before any module can be loaded:

| Options | Why built in |
|---|---|
| `EXT4_FS`, `DEVTMPFS`, `TMPFS` | The read-only root filesystem is mounted directly, with no initramfs |
| `OMAP_WATCHDOG`, `WATCHDOG_HANDLE_BOOT_ENABLED`, `WATCHDOG_NOWAYOUT` | U-Boot will start the hardware watchdog. The kernel must keep it fed from the start, so a frozen update resets the board instead of hanging |

Results:

```
output/kernel/zImage                  kernel
output/kernel/am335x-boneblack.dtb    device tree
output/modules/lib/modules/<version>/ modules, stripped
```

In this system the kernel is not stored in a separate boot partition. It goes into `/boot` of the root filesystem, so the kernel and its modules are always updated together.

`make clean` deletes `output/`. `make distclean` also deletes the downloaded sources in `src/`.

## Root filesystem

```bash
make busybox        # output/busybox/
make rootfs         # output/rootfs.ext4
```

- **BusyBox** provides the shell, init and all basic commands in one static program, so the board needs no shared libraries.
- **[`rootfs-overlay/`](rootfs-overlay)** holds the files that are copied as they are: the init configuration and the boot scripts.
- **[`scripts/make-rootfs.sh`](scripts/make-rootfs.sh)** puts BusyBox, the overlay, the kernel and its modules together in one ext4 image. `fakeroot` makes every file belong to root, without using `sudo`.

At boot, `init` runs [`rcS`](rootfs-overlay/etc/init.d/rcS), which mounts the virtual filesystems and then runs the `S*` scripts in order:

| Script | Role |
|---|---|
| `S20syslog` | Keeps the logs in memory, read them with `logread` |
| `S30network` | Ethernet, configured by DHCP |

The root filesystem is **read-only**, so a power cut cannot damage it. Files that change while the board runs, such as `resolv.conf` and the logs, are links to `/run`, which is in memory.

## License

GPL-2.0, see [LICENSE](LICENSE).
