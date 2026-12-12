# BeagleBone Black A/B OTA updates: U-Boot + Linux + BusyBox, built by scripts.
# Run "make" or "make help" to list the targets.

.DEFAULT_GOAL := help
.PHONY: help check kernel clean distclean

help:
	@echo "Build"
	@echo "  make check                    check that this PC has the needed tools"
	@echo "  make kernel                   build the kernel, device tree and modules"
	@echo ""
	@echo "Cleaning"
	@echo "  make clean                    delete output/"
	@echo "  make distclean                delete output/ and src/"

check:
	@scripts/check-host.sh

kernel: check
	@scripts/build-kernel.sh

clean:
	rm -rf output

distclean: clean
	rm -rf src
