# This file is part of FDTM (File & Directory Tool for macOS).
# SPDX-FileCopyrightText: 2026 yasoteien
# SPDX-License-Identifier: AGPL-3.0-or-later
# FDTM (File & Directory Tool for macOS): FDTP's source (the fdtp/
# submodule, https://github.com/yasoteien/fdtp) with the macOS window here
# (src/, mk/macos.mk, packaging/macos/).
#
#   make          build/FDTM.app
#   make zip      build/FDTM-VERSION-macOS.zip (the app, README, LICENSE, NOTICE)
#   make check    FDTP's own tests
#   make clean
BUILD ?= $(CURDIR)/build
FDTP := $(CURDIR)/fdtp
VERSION = $(shell sed -n 's/^.define FDTP_VERSION "\(.*\)"/\1/p' $(FDTP)/src/version.h)
FDTP_MAKE = $(MAKE) -C $(FDTP) -f Makefile -f $(CURDIR)/mk/macos.mk MAC_DIR=$(CURDIR) BUILD=$(BUILD)
all: mac
$(FDTP)/Makefile:
	@echo "fdtp/ is empty: git submodule update --init (or clone with --recursive)" >&2; exit 1
mac: $(FDTP)/Makefile
	$(FDTP_MAKE) mac
check: $(FDTP)/Makefile
	$(FDTP_MAKE) check
zip: mac
	rm -rf $(BUILD)/zip && mkdir -p $(BUILD)/zip/FDTM-$(VERSION)
	ditto $(BUILD)/FDTM.app $(BUILD)/zip/FDTM-$(VERSION)/FDTM.app
	cp README.md README.en.md LICENSE NOTICE.md $(BUILD)/zip/FDTM-$(VERSION)/
	mkdir -p $(BUILD)/zip/FDTM-$(VERSION)/docs/images && cp docs/images/icon.png $(BUILD)/zip/FDTM-$(VERSION)/docs/images/
	cd $(BUILD)/zip && ditto -c -k --norsrc --noextattr --noacl --keepParent FDTM-$(VERSION) $(BUILD)/FDTM-$(VERSION)-macOS.zip
	@echo "$(BUILD)/FDTM-$(VERSION)-macOS.zip"
clean:
	rm -rf $(BUILD)
.PHONY: all mac check zip clean
