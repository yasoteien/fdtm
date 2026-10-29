// This file is part of FDTM (File & Directory Tool for macOS).
// SPDX-FileCopyrightText: 2026 yasoteien
// SPDX-License-Identifier: AGPL-3.0-or-later
/* The bridge between ime_mac.m (ime.h for the fields) and the macOS window's
 * view (fdtp_mac_main.m). Objective-C; only the two .m files include it.
 *
 * The view keeps each key's NSEvent; the main loop names it with
 * ime_mac_event() while app_key runs. A field's ime_key() then hands that
 * event to the view's input context (interpretKeyEvents), and the view's
 * NSTextInputClient methods report back here, before ime_key returns. */
#ifndef FDTP_IME_MAC_H
#define FDTP_IME_MAC_H
#import <Cocoa/Cocoa.h>

void ime_mac_attach(NSView<NSTextInputClient> *view);
/* The key event being handled by app_key, or nil. */
void ime_mac_event(NSEvent *event);
/* From the view's NSTextInputClient methods. */
void ime_mac_marked(id string, NSRange selected);
void ime_mac_insert(id string);
void ime_mac_command(void);
void ime_mac_unmark(void);
NSRange ime_mac_marked_range(void);
NSRange ime_mac_selected_range(void);
NSAttributedString *ime_mac_substring(NSRange range);
/* The caret a field drew (ime_caret), canvas pixels, top-left origin. */
NSRect ime_mac_caret(void);
/* 1 once after the preedit or the Mac's input source changed outside a
 * key (the window redraws). */
int ime_mac_take_changed(void);
#endif
