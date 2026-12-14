# BeagleBone Black A/B OTA updates: U-Boot + Linux + BusyBox, built by scripts.
# Run "make" or "make help" to list the targets.

.DEFAULT_GOAL := help
.PHONY: help check uboot kernel busybox rootfs clean distclean

help:
	@echo "Build"
	@echo "  make check                    check that this PC has the needed tools"
	@echo "  make uboot                    build U-Boot (two copies) and its tools"
	@echo "  make kernel                   build the kernel, device tree and modules"
	@echo "  make busybox                  build BusyBox"
	@echo "  make rootfs                   assemble the root filesystem image"
	@echo ""
	@echo "Cleaning"
	@echo "  make clean                    delete output/"
	@echo "  make distclean                delete output/ and src/"

check:
	@scripts/check-host.sh

uboot: check
	@scripts/build-uboot.sh

kernel: check
	@scripts/build-kernel.sh

busybox: check
	@scripts/build-busybox.sh

# Only assembles what the previous targets built.
rootfs:
	@scripts/make-rootfs.sh

clean:
	rm -rf output

distclean: clean
	rm -rf src
