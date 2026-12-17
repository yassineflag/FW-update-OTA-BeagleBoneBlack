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
- [x] U-Boot with A/B slot selection
- [x] microSD image and first boot
- [x] SSH access
- [x] Signed updates
- [x] Install an update into the free slot
- [ ] Health checks and automatic rollback
- [ ] Update delivery: pull over HTTP, push over SSH
- [ ] Safe U-Boot updates
- [ ] eMMC installer

## OTA in a few words

**OTA** (over-the-air) means replacing the software of a device remotely. Copying the new files is the easy part. The hard part is that nobody is next to the device if something goes wrong, so an OTA system has to answer four questions:

| Question | Answer in this project |
|---|---|
| What if the power is cut during the update? | The running system is never modified. The new one is written next to it. |
| What if the new version does not work? | It starts on trial. If it does not prove that it works, the old one comes back. |
| What if someone sends a fake update? | The board only installs what is signed with your private key. |
| What if the download is damaged? | What was written is read back and compared with a signed checksum. |

### The A/B method

The storage has two places for the system, called **slots**: A and B. One is running, the other is free.

```
  1. Running A           2. Write to B          3. Try B               4. Keep B, or return to A

  [A: v1.0] running      [A: v1.0] running      [A: v1.0]              [A: v1.0]  <- if B is bad
  [B: ....]              [B: v1.1] writing      [B: v1.1] on trial     [B: v1.1]  <- if B is good
```

The price is storage, since the system is stored twice. The other usual methods cost less space, but are weaker when something fails:

| Method | Survives a power cut | Can roll back | Service stops for |
|---|---|---|---|
| Overwrite the running system | No | No | The whole update |
| Single system + small recovery system | Yes, after starting again | No | The whole update |
| **A/B slots (this project)** | **Yes** | **Yes** | **One reboot** |

## Storage layout

The microSD card and the eMMC use the same layout:

```
 Offset     Content
 ---------  ---------------------------------------------------------------
 0          Partition table
 128 KiB    MLO, copy A          \
 256 KiB    MLO, copy B           |  Bootloader, in two copies
 1 MiB      u-boot.img, copy A    |
 3 MiB      u-boot.img, copy B   /
 5 MiB      U-Boot environment, in two copies     <- says which slot to start
 8 MiB      Partition 1: SLOT A   (256 MiB)  kernel + device tree + root filesystem
 264 MiB    Partition 2: SLOT B   (256 MiB)  kernel + device tree + root filesystem
 520 MiB    Partition 3: /data    (256 MiB)  settings and keys, kept across updates
```

- **The kernel is inside the slot**, in `/boot`. The kernel, its modules and the programs always change together, so they always match.
- **The root filesystem is read-only.** A slot holds exactly what was released. Anything that must change goes to `/data`.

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
| `S10data` | Mounts `/data`, the partition for settings and keys |
| `S20syslog` | Keeps the logs in memory, read them with `logread` |
| `S30network` | Ethernet, by DHCP or with the address in `/data/network.conf` |
| `S40dropbear` | SSH server |

The root filesystem is **read-only**, so a power cut cannot damage it. Files that change while the board runs, such as `resolv.conf` and the logs, are links to `/run`, which is in memory.

## U-Boot

```bash
make uboot          # output/bootloader/
```

[`scripts/build-uboot.sh`](scripts/build-uboot.sh) adds three files to the standard `am335x_evm` configuration:

| File | Role |
|---|---|
| [`uboot/uboot-ota.config`](uboot/uboot-ota.config) | U-Boot options |
| [`uboot/bbb-ota.env`](uboot/bbb-ota.env) | Boot script: starts the right slot, returns to the old one after 3 failed attempts |
| [`uboot/bbb_ota.c`](uboot/bbb_ota.c) | Tells U-Boot if it was loaded from the microSD card or the eMMC, so the same binary works on both |

Only three variables, stored in the U-Boot environment, connect U-Boot and Linux:

| Variable | Meaning |
|---|---|
| `ota_slot` | Slot to start: `A` or `B` |
| `upgrade_available` | `1` while a new version is on trial, `0` otherwise |
| `bootcount` | Number of times the version on trial was started |

These three are the only variables loaded from storage. The boot script always comes from the running U-Boot, so an old saved script can never hide a new one.

U-Boot is built twice, as copy A and copy B. The AM335x boot ROM uses copy B when copy A is not valid. The two copies differ only in the place where MLO looks for `u-boot.img`.

## First boot

```bash
make all        # builds everything, then output/sdcard.img
```

The build itself does not need `sudo`. `make help` lists the single steps.

```bash
lsblk                       # find your card
make flash DEV=/dev/sdX     # asks for confirmation, then erases the card
```

Insert the card, connect the Ethernet cable, and **hold S2 while plugging in the power**. S2 makes the board prefer the microSD card over the eMMC. It is only read at power-up, so later reboots keep the same choice.

For the serial console (3.3 V adapter on J1):

```bash
picocom -b 115200 /dev/ttyUSB0
```

The boot script prints the slot it starts: `OTA: starting slot A from mmc 0:1`. Press Enter on the console to get a shell.

## SSH access

`make keys` creates an SSH key in `keys/`, which git ignores. The public half is built into the root filesystem, so you can log in as soon as the board has an address:

```bash
ssh -i keys/ssh_ed25519 root@<board-ip>
```

- **Keys only.** Password login is turned off when Dropbear is compiled.
- **The host key is in `/data`.** It is created at the first connection and stays the same when the system is replaced.

To use a fixed address instead of DHCP, create `/data/network.conf` on the board:

```
IPADDR=192.168.1.20
NETMASK=255.255.255.0
GATEWAY=192.168.1.1
```

## Signed updates

```bash
make release VERSION=1.1.0
```

This builds a root filesystem with that version number, then signs it. `release` puts together what is already built: if you changed the kernel configuration, run `make kernel` before it.

### What is inside an update

| File | Content |
|---|---|
| `manifest` | Description of the update, a short text file |
| `manifest.sig` | Ed25519 signature of the manifest |
| `rootfs-1.1.0.ext4.gz` | Compressed image of the slot |

```
format=1
compatible=beaglebone-black
version=1.1.0
file=rootfs-1.1.0.ext4.gz
size=134217728
sha256=<checksum of the uncompressed image>
```

Only the manifest is signed. It contains the checksum of the image, so the signature protects the image too.

On the board, [`ota-verify`](tools/ota-verify/ota-verify.c) checks the signature with the public key stored in `/etc/ota/`.

## Install an update

[`ota-update`](rootfs-overlay/usr/sbin/ota-update) runs on the board and writes the update to the slot that is not running. The system keeps working during the installation.

Share the update from the PC:

```bash
python3 -m http.server 8000 --directory output/ota
```

Then, on the board:

```sh
ota-update install http://192.168.1.10:8000     # address of the PC
reboot
ota-update status
```

> **For now, confirm the new version by hand**, once you have checked that it works:
>
> ```sh
> fw_setenv upgrade_available 0
> ```
>
> Until then it is on trial: U-Boot counts each start, and returns to the old version when it is about to make the 4th attempt.

### An update, step by step

```mermaid
sequenceDiagram
    participant PC as PC (web server)
    participant L as Board: running slot (A)
    participant S as Board: free slot (B)
    participant U as U-Boot

    L->>PC: Get manifest and manifest.sig
    L->>L: Check signature, board type and version
    L->>PC: Get the image
    PC-->>S: Download, decompress, write (no temporary file)
    L->>S: Read back and compare SHA-256
    L->>U: ota_slot=B, upgrade_available=1, bootcount=0
    L->>L: Reboot
    U->>S: Start slot B, count 1 attempt
```

Setting the variables is the **switch**. All three are changed in one write, and U-Boot keeps two copies of its environment, so a power cut leaves either the old state or the new one, never a mix.

## Security

- **Only your updates are accepted.** `make keys` creates a key pair. The private key stays on your PC in `keys/` (ignored by git), and the public key is built into the root filesystem. The signature is checked before anything else in the manifest is used.
- **Old versions are refused**, so nobody can replay an old signed update with known bugs. Only `--force`, used on the board or over SSH, allows it.
- **HTTP is enough** for authenticity, because the board trusts the signature and not the server. Updates are not secret, though: anyone on the network can read them.
- **SSH accepts keys only**, no passwords.

Back up `keys/ota-private.pem`. Without it you cannot update your boards any more, and anyone who steals it can.

Not covered: there is no secure boot, and the serial console gives a root shell. Someone with the board in hand can change its software.

## License

GPL-2.0, see [LICENSE](LICENSE).
