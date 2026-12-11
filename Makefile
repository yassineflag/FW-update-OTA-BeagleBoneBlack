# BeagleBone Black A/B OTA updates: U-Boot + Linux + BusyBox, built by scripts.
# Run "make" or "make help" to list the targets.

.DEFAULT_GOAL := help
.PHONY: help check

help:
	@echo "  make check                    check that this PC has the needed tools"

check:
	@scripts/check-host.sh
