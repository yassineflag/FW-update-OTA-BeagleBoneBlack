# BeagleBone Black A/B OTA updates: U-Boot + Linux + BusyBox, built by scripts.
# Run "make" or "make help" to list the targets.

VERSION ?= $(shell cat VERSION)

# The scripts read the firmware version from here.
export FW_VERSION := $(VERSION)

.DEFAULT_GOAL := help
.PHONY: help check keys uboot kernel busybox tools rootfs image all release \
        bundle flash clean distclean

help:
	@echo "First installation"
	@echo "  make check                    check that this PC has the needed tools"
	@echo "  make all                      build everything, up to the microSD image"
	@echo "  make flash DEV=/dev/sdX       write the image to a microSD card"
	@echo ""
	@echo "Updates"
	@echo "  make release VERSION=1.1.0    create a signed update"
	@echo ""
	@echo "Single steps"
	@echo "  make keys | uboot | kernel | busybox | tools | rootfs | image | bundle"
	@echo ""
	@echo "Cleaning"
	@echo "  make clean                    delete output/"
	@echo "  make distclean                delete output/ and src/ (keys/ is kept)"

check:
	@scripts/check-host.sh

keys:
	@scripts/gen-keys.sh

uboot: check
	@scripts/build-uboot.sh

kernel: check
	@scripts/build-kernel.sh

busybox: check
	@scripts/build-busybox.sh

tools: check
	@scripts/build-tools.sh

# The next targets only assemble what the previous ones built.
rootfs:
	@scripts/make-rootfs.sh

image:
	@scripts/make-image.sh

bundle:
	@scripts/make-bundle.sh

all:
	$(MAKE) check
	$(MAKE) keys
	$(MAKE) uboot
	$(MAKE) kernel
	$(MAKE) busybox
	$(MAKE) tools
	$(MAKE) rootfs
	$(MAKE) image

# Reuses the programs already built: run "make kernel" or similar before it if
# their sources changed.
release:
	$(MAKE) rootfs
	$(MAKE) bundle

flash:
	@scripts/flash-sd.sh "$(DEV)"

clean:
	rm -rf output

distclean: clean
	rm -rf src
