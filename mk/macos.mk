# This file is part of FDTM (File & Directory Tool for macOS).
# SPDX-FileCopyrightText: 2026 yasoteien
# SPDX-License-Identifier: AGPL-3.0-or-later
# macOS window, FDTM (src/fdtp_mac_main.m, docs/FDTP_MACOS.md): make mac
# builds build/FDTM.app. Not in all: make check stays as before. Kept out of
# FDTP's public copy (tools/make_public.sh); FDTM's public copy
# (packaging/macos/make_fdtm_public.sh) has these files at its own top,
# FDTP's public copy under fdtp/, and runs make -C fdtp -f Makefile -f
# ../mk/macos.mk MAC_DIR=.. so the Mac files are found at MAC_DIR.
MAC_DIR ?= $(APP_DIR)
ifeq ($(UNAME),Darwin)
.SECONDEXPANSION:
$(BUILD)/fdtp_mac_main.o: $(MAC_DIR)/src/fdtp_mac_main.m $$(BUILD)/icon_data.inc
	@mkdir -p $(@D) $(BUILD)/tmp
	$(CC) -x objective-c -fobjc-arc $(CFLAGS_ALL) $(INCLUDES) -I$(MAC_DIR)/src -c $< -o $@
# The Mac's input method (src/ime_mac.m) in place of ime_none, which the
# preview and the tests keep.
$(BUILD)/ime_mac.o: $(MAC_DIR)/src/ime_mac.m
	@mkdir -p $(@D) $(BUILD)/tmp
	$(CC) -x objective-c -fobjc-arc $(CFLAGS_ALL) $(INCLUDES) -I$(MAC_DIR)/src -c $< -o $@
$(BUILD)/fdtp-mac: $$(filter-out $$(BUILD)/ime_none.o,$$(COMMON_OBJS)) $(BUILD)/ime_mac.o $(BUILD)/fdtp_mac_main.o
	$(CC) -o $@ $^ $(MODULE_LIBS) $(LDFLAGS) -framework Cocoa -framework QuartzCore -framework Carbon
# The icon: packaging/macos/gen_icns.py (letters, the dot Pomeranian, and
# art/pomeranian.png from 256 up; docs/FDTP_MACOS.md), with FDTP's
# tools/gen_icon.py and tools/gen_web_art.py.
$(BUILD)/FDTM.icns: $(MAC_DIR)/packaging/macos/gen_icns.py $(MAC_DIR)/packaging/macos/art/pomeranian.png $(APP_DIR)/tools/gen_icon.py $(APP_DIR)/tools/gen_web_art.py
	rm -rf $(BUILD)/FDTM.iconset
	python3 -B $(MAC_DIR)/packaging/macos/gen_icns.py --tools $(APP_DIR)/tools --iconset $(BUILD)/FDTM.iconset
	iconutil -c icns -o $@ $(BUILD)/FDTM.iconset
# The window and, when OpenSSL 3 is there, the LocalSend helper beside it
# in Contents/MacOS (localsend_ui.c looks beside the executable first: a
# Finder launch has no Homebrew in PATH). The libraries from outside macOS
# (Homebrew's OpenSSL, libjpeg ...) go into Contents/Frameworks
# (packaging/macos/bundle_dylibs.py), so that the app runs without
# Homebrew. The version comes from src/version.h. The book mode's pictures
# (BOOK_ART_DIR) go to Contents/share/fdtp/book, where book_art.c's
# book_art_dir looks from Contents/MacOS/fdtm (PREFIX/share/fdtp/book).
$(BUILD)/FDTM.app: $(BUILD)/fdtp-mac $(LOCALSEND_EXE) $(BUILD)/FDTM.icns $(MAC_DIR)/packaging/macos/Info.plist $(MAC_DIR)/packaging/macos/bundle_dylibs.py $(APP_DIR)/src/version.h
	rm -rf $@ $(BUILD)/FDTP.app && mkdir -p $@/Contents/MacOS $@/Contents/Resources
	sed "s/@VERSION@/$$(sed -n 's/^#define FDTP_VERSION "\(.*\)"/\1/p' $(APP_DIR)/src/version.h)/" $(MAC_DIR)/packaging/macos/Info.plist >$@/Contents/Info.plist
	cp $(BUILD)/fdtp-mac $@/Contents/MacOS/fdtm
	cp $(BUILD)/FDTM.icns $@/Contents/Resources/FDTM.icns
	$(if $(LOCALSEND_EXE),cp $(LOCALSEND_EXE) $@/Contents/MacOS/fdtp-localsend)
	$(if $(BOOK_ART_DIR),mkdir -p $@/Contents/share/fdtp/book && cp $(BOOK_ART_DIR)/*.rgba $@/Contents/share/fdtp/book/)
	python3 -B $(MAC_DIR)/packaging/macos/bundle_dylibs.py $@
	codesign --force --sign - $@
mac: $(BUILD)/FDTM.app
.PHONY: mac
endif
