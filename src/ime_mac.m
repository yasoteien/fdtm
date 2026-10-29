// This file is part of FDTM (File & Directory Tool for macOS).
// SPDX-FileCopyrightText: 2026 yasoteien
// SPDX-License-Identifier: AGPL-3.0-or-later
/* ime.h on the Mac's own input method (docs/FDTP_MACOS.md). One shared
 * state: only one field takes keys at a time, every Ime handle is a token.
 * The Mac draws the candidate window at the caret the field reports
 * (ime_caret); ime_candidates is never active. Built only into fdtp-mac
 * (mk/macos.mk), in place of ime_none. */
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
#include "ime.h"
#include "ime_mac.h"
#include "i18n.h"
#include <stdlib.h>
#include <string.h>

struct Ime { int unused; };

static NSView<NSTextInputClient> *view;
static NSEvent *event;
static NSMutableAttributedString *marked;   /* the preedit, nil when none */
static NSRange selected;                    /* in marked (UTF-16) */
static NSMutableString *committed;
static char *commit_utf8, *preedit_utf8;
static int inserted, commanded, changed;
static NSRect caret = {{0, 0}, {12, 24}};

void ime_mac_attach(NSView<NSTextInputClient> *v)
{
    view = v; committed = [NSMutableString new];
    [[NSNotificationCenter defaultCenter] addObserverForName:NSTextInputContextKeyboardSelectionDidChangeNotification
        object:nil queue:nil usingBlock:^(NSNotification *n) { (void)n; changed = 1; }];
}
void ime_mac_event(NSEvent *e) { event = e; }
void ime_mac_marked(id string, NSRange sel)
{
    NSAttributedString *a = [string isKindOfClass:[NSAttributedString class]] ? string
                          : [[NSAttributedString alloc] initWithString:string];
    marked = a.length ? [a mutableCopy] : nil;
    selected = sel; changed = 1;
}
void ime_mac_insert(id string)
{
    NSString *s = [string isKindOfClass:[NSAttributedString class]] ? [string string] : string;
    [committed appendString:s];
    marked = nil; selected = NSMakeRange(0, 0); inserted = 1; changed = 1;
}
void ime_mac_command(void) { commanded = 1; }
void ime_mac_unmark(void)
{
    if (marked) [committed appendString:marked.string];
    marked = nil; changed = 1;
}
NSRange ime_mac_marked_range(void) { return marked ? NSMakeRange(0, marked.length) : NSMakeRange(NSNotFound, 0); }
NSRange ime_mac_selected_range(void) { return marked ? selected : NSMakeRange(0, 0); }
NSAttributedString *ime_mac_substring(NSRange r)
{
    if (!marked || r.location >= marked.length) return nil;
    if (NSMaxRange(r) > marked.length) r.length = marked.length - r.location;
    return [marked attributedSubstringFromRange:r];
}
NSRect ime_mac_caret(void) { return caret; }
int ime_mac_take_changed(void) { int c = changed; changed = 0; return c; }

/* The Mac's current input source: "" for a plain layout (ABC, U.S.). */
static NSString *input_mode(void)
{
    TISInputSourceRef source = TISCopyCurrentKeyboardInputSource();
    if (!source) return @"";
    CFStringRef mode = TISGetInputSourceProperty(source, kTISPropertyInputModeID);
    NSString *m = mode ? [(__bridge NSString *)mode copy] : @"";
    CFRelease(source);
    return m;
}

Ime *ime_open(void) { return calloc(1, sizeof(Ime)); }
void ime_close(Ime *ime) { free(ime); }
int ime_available(const Ime *ime) { (void)ime; return view != nil; }
const char *ime_label(const Ime *ime)
{
    (void)ime;
    NSString *m = input_mode();
    if (!m.length || [m hasSuffix:@".Roman"] || [m containsString:@"Alphanumeric"]) return "A";
    if ([m containsString:@"HalfWidthKana"]) return "ｱ";
    if ([m containsString:@"Katakana"]) return "ア";
    if ([m containsString:@"FullWidthRoman"]) return "Ａ";
    return "あ";
}
int ime_on(const Ime *ime) { return strcmp(ime_label(ime), "A") != 0; }

/* A key the field would have handled the same way itself: no preedit before
 * or after, and the input method gave back the key's own character or a
 * command (Return, arrows, Backspace...). */
int ime_key(Ime *ime, const Key *key)
{
    (void)ime;
    if (!view || !event || !key) return 0;
    int had = marked != nil;
    if (!had && (key->mods & (MOD_CTRL | MOD_ALT))) return 0;
    NSUInteger before = committed.length;
    inserted = commanded = 0;
    [view interpretKeyEvents:@[event]];
    event = nil;   /* one key, one interpretation */
    if (had || marked) return 1;
    if (commanded && !inserted) return 0;
    if (inserted && committed.length == before + 1 && key->key == KCHAR &&
        [committed characterAtIndex:before] == key->ch) {
        [committed deleteCharactersInRange:NSMakeRange(before, 1)];   /* the field inserts it */
        return 0;
    }
    return inserted;
}
const char *ime_commit(Ime *ime)
{
    (void)ime;
    free(commit_utf8);
    commit_utf8 = strdup(committed.UTF8String ? committed.UTF8String : "");
    return commit_utf8 ? commit_utf8 : "";
}
void ime_commit_done(Ime *ime) { (void)ime; [committed setString:@""]; }
int ime_busy(const Ime *ime) { (void)ime; return marked != nil; }
static size_t utf8_at(NSString *s, NSUInteger utf16)
{
    if (utf16 > s.length) utf16 = s.length;
    return strlen([s substringToIndex:utf16].UTF8String);
}
void ime_preedit(const Ime *ime, ImePreedit *out)
{
    (void)ime;
    if (!marked) { *out = (ImePreedit){"", 0, 0, 0}; return; }
    NSString *s = marked.string;
    free(preedit_utf8); preedit_utf8 = strdup(s.UTF8String);
    /* The clause being converted: the thick underline the Mac marks it with,
     * else the selection. */
    NSRange hl = NSMakeRange(0, 0);
    for (NSUInteger i = 0; i < marked.length;) {
        NSRange run;
        NSNumber *u = [marked attribute:NSUnderlineStyleAttributeName atIndex:i effectiveRange:&run];
        if (u && (u.integerValue & 0xff) == NSUnderlineStyleThick) { hl = run; break; }
        i = NSMaxRange(run);
    }
    if (!hl.length && selected.length) hl = selected;
    out->text = preedit_utf8 ? preedit_utf8 : "";
    out->caret = utf8_at(s, NSMaxRange(selected));
    out->hl_start = utf8_at(s, hl.location);
    out->hl_end = utf8_at(s, NSMaxRange(hl));
}
void ime_candidates(const Ime *ime, ImeCandidates *out) { (void)ime; *out = (ImeCandidates){0}; }
void ime_reset(Ime *ime)
{
    (void)ime;
    if (marked && view) [view.inputContext discardMarkedText];
    marked = nil; selected = NSMakeRange(0, 0); [committed setString:@""];
}
void ime_caret(Ime *ime, int x, int y, int h) { (void)ime; caret = NSMakeRect(x, y, 2, h); }
