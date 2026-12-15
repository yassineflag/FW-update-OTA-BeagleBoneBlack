# BeagleBone Black A/B OTA updates: U-Boot + Linux + BusyBox, built by scripts.
# Run "make" or "make help" to list the targets.

.DEFAULT_GOAL := help
.PHONY: help check uboot kernel busybox rootfs image all flash clean distclean

help:
	@echo "First installation"
	@echo "  make check                    check that this PC has the needed tools"
	@echo "  make all                      build everything, up to the microSD image"
	@echo "  make flash DEV=/dev/sdX       write the image to a microSD card"
	@echo ""
	@echo "Single steps"
	@echo "  make uboot | kernel | busybox | rootfs | image"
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

# The next targets only assemble what the previous ones built.
rootfs:
	@scripts/make-rootfs.sh

image:
	@scripts/make-image.sh

all:
	$(MAKE) check
	$(MAKE) uboot
	$(MAKE) kernel
	$(MAKE) busybox
	$(MAKE) rootfs
	$(MAKE) image

flash:
	@scripts/flash-sd.sh "$(DEV)"

clean:
	rm -rf output

distclean: clean
	rm -rf src
