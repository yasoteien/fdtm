// This file is part of FDTM (File & Directory Tool for macOS).
// SPDX-FileCopyrightText: 2026 yasoteien
// SPDX-License-Identifier: AGPL-3.0-or-later
/* The macOS adapter, FDTM (docs/FDTP_MACOS.md): an AppKit window instead of
 * the rmp platform (KMS / X11 + GLES2). The canvas is shown as the layer's
 * picture, sampled sharp; keys come from the view and become Key directly
 * (the characters of the Mac's own layout, not evdev positions). The loop
 * is fdtp_main.c's, without the GPU keep-awake and the KMS hand-over. The
 * mouse selects as in the Finder and drags files to and from it; another
 * window is another process (Cmd+N), the screen size being global. */
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include "i18n.h"
#include "filer.h"
#include "version.h"
#include "fileops.h"
#include "config.h"
#include "app.h"
#include "headless.h"
#include "raster.h"
#include "ime_mac.h"
#include "fileops.h"
#include "fdscreen.h"
#include <math.h>
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

/* What the view hands to the loop, in order. */
/* event: the NSEvent of a key (retained), for the input method (ime_mac.h). */
typedef struct { int is_key; Key key; int mods; void *event; } MacEvent;
static MacEvent queue[256];
static int queue_count;
static int quit_requested;
static App *app;   /* the one App of this process, for the view's mouse */
/* A drop waits for the loop (performDragOperation runs inside sendEvent). */
static struct { char *directory, *destination, **names; size_t count; int move; } drop;
/* FDTM_DEBUG=1: what the drag and drop sees, on stderr. */
static int debug_on(void) { static int on=-1; if(on<0) on=getenv("FDTM_DEBUG")!=NULL; return on; }
#define DEBUG(...) do { if(debug_on()) { fprintf(stderr,"fdtm[%d]: ",(int)getpid()); fprintf(stderr,__VA_ARGS__); fputc('\n',stderr); } } while(0)

static void push(const MacEvent *e)
{
    if(queue_count<(int)(sizeof queue/sizeof queue[0])) queue[queue_count++]=*e;
    else if(e->event) CFRelease(e->event);
}
static int mods_of(NSEventModifierFlags f)
{
    int m=0;
    if(f & NSEventModifierFlagShift) m|=MOD_SHIFT;
    if(f & NSEventModifierFlagControl) m|=MOD_CTRL;
    if(f & NSEventModifierFlagOption) m|=MOD_ALT;   /* Option is the Alt of FD */
    return m;
}
static double now_seconds(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC,&t); return (double)t.tv_sec+t.tv_nsec/1e9; }

/* Carbon's kVK_* (Events.h), here because Carbon's Cell clashes with cells.h. */
enum { kVK_Return=0x24, kVK_Tab=0x30, kVK_Delete=0x33, kVK_Escape=0x35, kVK_ANSI_KeypadEnter=0x4c,
       kVK_F1=0x7a, kVK_F2=0x78, kVK_F3=0x63, kVK_F4=0x76, kVK_F5=0x60, kVK_F6=0x61, kVK_F7=0x62,
       kVK_F8=0x64, kVK_F9=0x65, kVK_F10=0x6d, kVK_F11=0x67, kVK_F12=0x6f, kVK_Help=0x72,
       kVK_Home=0x73, kVK_PageUp=0x74, kVK_ForwardDelete=0x75, kVK_End=0x77, kVK_PageDown=0x79,
       kVK_JIS_Eisu=0x66, kVK_JIS_Kana=0x68, kVK_LeftArrow=0x7b, kVK_RightArrow=0x7c, kVK_DownArrow=0x7d, kVK_UpArrow=0x7e };

/* The view's point to the cell under it, through the layer's aspect fit. */
static int cell_at(NSView *v,NSPoint p,int *col,int *row)
{
    NSSize b=v.bounds.size;
    double k=fmin(b.width/CANVAS_W,b.height/CANVAS_H);
    double ox=(b.width-CANVAS_W*k)/2,oy=(b.height-CANVAS_H*k)/2;
    double x=(p.x-ox)/k-CANVAS_GRID_X,y=(p.y-oy)/k;
    if(k<=0 || x<0 || y<0) return 0;
    *col=(int)(x/12); *row=(int)(y/24);
    return *col<FD_COLS && *row<FD_ROWS;
}
static Screen *filer_screen(void) { return app && app->depth ? app->screens[0] : NULL; }
static void reload_filers(void) { if(app) { for(int i=0;i<app->depth;++i) filer_reload(app->screens[i],app); app->changed=1; } }

@interface FDTPView : NSView <NSTextInputClient, NSDraggingSource>
@end
@implementation FDTPView {
    NSPoint down;   /* where the button went down on an entry */
    int col, row, pressed, dragging, deselect;
}
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { (void)event; return YES; }
/* Finder's clicks: a click selects the entry alone, Cmd+click adds or
 * removes it, Shift+click marks the range, a double click opens (Return).
 * A plain click on a marked entry keeps the marks until the button comes
 * up without a drag, so that they can be dragged together. */
- (void)mouseDown:(NSEvent *)event
{
    pressed=dragging=deselect=0;
    Screen *s=filer_screen();
    if(!cell_at(self,[self convertPoint:event.locationInWindow fromView:nil],&col,&row) || !s || app_top(app)!=s) return;
    NSEventModifierFlags f=event.modifierFlags;
    int marked=filer_mouse_marked(s,app,col,row);
    int action=(f & NSEventModifierFlagCommand) ? FILER_TOGGLE : (f & NSEventModifierFlagShift) ? FILER_RANGE : marked ? FILER_POINT : FILER_SELECT;
    if(!filer_mouse(s,app,col,row,action)) return;
    pressed=1; deselect=action==FILER_POINT; down=event.locationInWindow;
    if(event.clickCount==2 && action!=FILER_TOGGLE && action!=FILER_RANGE) {
        pressed=0; Key k={KRET,0,0}; app_key(app,&k);
    }
}
- (void)mouseUp:(NSEvent *)event
{
    (void)event;
    if(pressed && deselect && !dragging) filer_mouse(filer_screen(),app,col,row,FILER_SELECT);
    pressed=0;
}
- (void)mouseDragged:(NSEvent *)event
{
    if(!pressed || dragging) return;
    NSPoint p=event.locationInWindow;
    if(hypot(p.x-down.x,p.y-down.y)<4) return;
    FileSelection sel;
    if(filer_drag_selection(filer_screen(),app,col,row,&sel)<0) { pressed=0; return; }
    NSMutableArray<NSDraggingItem *> *items=[NSMutableArray array];
    NSPoint at=[self convertPoint:down fromView:nil];
    for(size_t i=0;i<sel.count;++i) {
        NSString *path=[[NSString stringWithUTF8String:sel.directory] stringByAppendingPathComponent:[NSString stringWithUTF8String:sel.names[i]]];
        NSDraggingItem *item=[[NSDraggingItem alloc] initWithPasteboardWriter:[NSURL fileURLWithPath:path]];
        NSImage *icon=[[NSWorkspace sharedWorkspace] iconForFile:path];
        [item setDraggingFrame:NSMakeRect(at.x-16+8*(double)(i%4),at.y-16+8*(double)(i%4),32,32) contents:icon];
        [items addObject:item];
    }
    if(!items.count) { pressed=0; return; }
    dragging=1;
    NSDraggingSession *session=[self beginDraggingSessionWithItems:items event:event source:self];
    session.animatesToStartingPositionsOnCancelOrFail=YES;
}
/* The Finder's own: within FDTM copy or move, elsewhere also link (aliases). */
- (NSDragOperation)draggingSession:(NSDraggingSession *)session sourceOperationMaskForDraggingContext:(NSDraggingContext)context
{
    (void)session;
    return context==NSDraggingContextWithinApplication ? NSDragOperationCopy|NSDragOperationMove :
        NSDragOperationCopy|NSDragOperationMove|NSDragOperationLink|NSDragOperationGeneric;
}
/* The Finder may have moved them away (or another FDTM: it reloads too). */
- (void)draggingSession:(NSDraggingSession *)session endedAtPoint:(NSPoint)point operation:(NSDragOperation)operation
{
    (void)session; (void)point; dragging=0; pressed=0;
    DEBUG("drag ended: operation %lx",(unsigned long)operation);
    /* Taken: the marks are done with. The other side may still be moving
     * them one by one, which the loop's look at the directory catches. */
    if(operation!=NSDragOperationNone) { filer_unmark(filer_screen(),app); reload_filers(); }
}
- (void)scrollWheel:(NSEvent *)event
{
    Screen *s=filer_screen();
    if(!s || app_top(app)!=s || (app->widgets.kind!=WIDGET_NONE && app->widgets.kind!=WIDGET_NOTICE)) return;
    static double rest; rest+=event.scrollingDeltaY*(event.hasPreciseScrollingDeltas ? 1.0/24 : 1);
    while(rest>=1) { Key k={KUP,0,0}; app_key(app,&k); rest-=1; }
    while(rest<=-1) { Key k={KDOWN,0,0}; app_key(app,&k); rest+=1; }
}

/* Drops: the URLs' directory (all must share one) to the directory under the
 * cell, or the pane's. As the Finder: the same volume moves, another copies;
 * Option copies, Cmd moves. */
static NSString *canonical(NSString *path) { return path.stringByStandardizingPath.precomposedStringWithCanonicalMapping; }
static NSArray<NSURL *> *dropped_urls(id<NSDraggingInfo> info)
{
    return [info.draggingPasteboard readObjectsForClasses:@[[NSURL class]] options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
}
- (NSDragOperation)dropOperation:(id<NSDraggingInfo>)info destination:(char **)out
{
    if(out) *out=NULL;
    int c,r; Screen *s=filer_screen();
    if(!s || !cell_at(self,[self convertPoint:info.draggingLocation fromView:nil],&c,&r)) return NSDragOperationNone;
    char *dest=filer_drop_directory(s,app,c,r);
    NSArray<NSURL *> *urls=dropped_urls(info);
    DEBUG("drop at %d,%d to %s: %lu urls, mask %lx",c,r,dest ? dest : "(none)",(unsigned long)urls.count,(unsigned long)info.draggingSourceOperationMask);
    if(!dest || !urls.count) { free(dest); return NSDragOperationNone; }
    /* Compared composed: a file URL's path comes decomposed (ダ as タ and ゛),
     * the directory list's as it is on the disk (composed from the Finder),
     * so フォルダA did not equal フォルダA. */
    NSString *parent=canonical(urls[0].path.stringByDeletingLastPathComponent);
    NSString *target=canonical([NSString stringWithUTF8String:dest]);
    for(NSURL *u in urls) {
        NSString *path=canonical(u.path);
        if(![canonical(u.path.stringByDeletingLastPathComponent) isEqualToString:parent] ||   /* one directory at a time */
           [target isEqualToString:path] || [target hasPrefix:[path stringByAppendingString:@"/"]]) { free(dest); return NSDragOperationNone; }
    }
    if([parent isEqualToString:target]) { free(dest); return NSDragOperationNone; }
    NSDragOperation allowed=info.draggingSourceOperationMask,op;
    NSEventModifierFlags f=NSEvent.modifierFlags;
    struct stat a,b;
    int same=!stat(parent.fileSystemRepresentation,&a) && !stat(dest,&b) && a.st_dev==b.st_dev;
    if(f & NSEventModifierFlagOption) op=NSDragOperationCopy;
    else if(f & NSEventModifierFlagCommand) op=NSDragOperationMove;
    else op=same ? NSDragOperationMove : NSDragOperationCopy;
    if(!(allowed & op)) op=(allowed & NSDragOperationCopy) ? NSDragOperationCopy : (allowed & NSDragOperationMove) ? NSDragOperationMove : NSDragOperationNone;
    DEBUG("  from %s: %s",parent.fileSystemRepresentation,op==NSDragOperationMove ? "move" : op==NSDragOperationCopy ? "copy" : "none");
    if(out && op!=NSDragOperationNone) *out=dest; else free(dest);
    return op;
}
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)info { return [self dropOperation:info destination:NULL]; }
- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)info { return [self dropOperation:info destination:NULL]; }
- (BOOL)performDragOperation:(id<NSDraggingInfo>)info
{
    char *dest; NSDragOperation op=[self dropOperation:info destination:&dest];
    DEBUG("perform: %s",op==NSDragOperationNone ? "refused" : drop.destination ? "busy" : "taken");
    if(op==NSDragOperationNone || drop.destination) { free(dest); return NO; }
    NSArray<NSURL *> *urls=dropped_urls(info);
    drop.names=calloc(urls.count,sizeof(char *));
    drop.directory=strdup(urls[0].path.stringByDeletingLastPathComponent.fileSystemRepresentation);
    if(!drop.names || !drop.directory) { free(drop.names); free(drop.directory); free(dest); drop.names=NULL; drop.directory=NULL; return NO; }
    for(NSURL *u in urls) drop.names[drop.count++]=strdup(u.path.lastPathComponent.fileSystemRepresentation);
    drop.destination=dest; drop.move=op==NSDragOperationMove;
    [self.window makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES];
    return YES;
}
- (BOOL)isFlipped { return YES; }
- (void)flagsChanged:(NSEvent *)event { MacEvent e={0}; e.mods=mods_of(event.modifierFlags); push(&e); }
- (void)keyUp:(NSEvent *)event { (void)event; }
- (void)keyDown:(NSEvent *)event
{
    int mods=mods_of(event.modifierFlags);
    if(event.modifierFlags & NSEventModifierFlagCommand) {
        /* Cmd belongs to the Mac: Cmd+Q quits, Cmd+M minimises, the rest go to the menus. */
        [super keyDown:event]; return;
    }
    static const struct { unsigned short code; int key; } special[]={
        {kVK_Escape,KESC},{kVK_Delete,KBS},{kVK_Tab,KTAB},{kVK_Return,KRET},{kVK_ANSI_KeypadEnter,KRET},
        {kVK_Home,KHOME},{kVK_End,KEND},{kVK_PageUp,KPGUP},{kVK_PageDown,KPGDN},
        {kVK_UpArrow,KUP},{kVK_DownArrow,KDOWN},{kVK_LeftArrow,KLEFT},{kVK_RightArrow,KRIGHT},
        {kVK_ForwardDelete,KDEL},{kVK_Help,KINS},
        {kVK_F1,KF1},{kVK_F2,KF2},{kVK_F3,KF3},{kVK_F4,KF4},{kVK_F5,KF5},{kVK_F6,KF6},
        {kVK_F7,KF7},{kVK_F8,KF8},{kVK_F9,KF9},{kVK_F10,KF10},{kVK_F11,KF11},{kVK_F12,KF12}
    };
    /* 英数 and かな switch the Mac's input source themselves. */
    if(event.keyCode==kVK_JIS_Eisu || event.keyCode==kVK_JIS_Kana) { [self.inputContext handleEvent:event]; return; }
    MacEvent e={0}; e.is_key=1; e.mods=mods; e.event=(void *)CFBridgingRetain(event);
    for(size_t i=0;i<sizeof special/sizeof special[0];++i) if(special[i].code==event.keyCode) {
        e.key=(Key){special[i].key,0,mods}; push(&e); return;
    }
    /* The character the key gives with Shift alone: the Mac's layout (JIS or
     * US) decides the symbols, Ctrl and Option stay modifiers as on Linux. */
    NSString *s=[event charactersByApplyingModifiers:event.modifierFlags & NSEventModifierFlagShift];
    uint32_t ch=s.length ? [s characterAtIndex:0] : 0;
    if(ch<0x20 || ch==0x7f || (ch>=0xf700 && ch<=0xf8ff)) { CFRelease(e.event); return; }   /* function-key private use */
    e.key=(Key){KCHAR,ch,mods}; push(&e);
}
/* NSTextInputClient: only while a field hands a key to ime_key (ime_mac.m). */
- (void)insertText:(id)string replacementRange:(NSRange)range { (void)range; ime_mac_insert(string); }
- (void)doCommandBySelector:(SEL)selector { (void)selector; ime_mac_command(); }
- (void)setMarkedText:(id)string selectedRange:(NSRange)selected replacementRange:(NSRange)range { (void)range; ime_mac_marked(string,selected); }
- (void)unmarkText { ime_mac_unmark(); }
- (NSRange)selectedRange { return ime_mac_selected_range(); }
- (NSRange)markedRange { return ime_mac_marked_range(); }
- (BOOL)hasMarkedText { return ime_mac_marked_range().location!=NSNotFound; }
- (NSAttributedString *)attributedSubstringForProposedRange:(NSRange)range actualRange:(NSRangePointer)actual { if(actual) *actual=range; return ime_mac_substring(range); }
- (NSArray<NSAttributedStringKey> *)validAttributesForMarkedText { return @[NSUnderlineStyleAttributeName]; }
- (NSUInteger)characterIndexForPoint:(NSPoint)point { (void)point; return NSNotFound; }
/* The caret the field drew, through the layer's aspect fit, on the screen. */
- (NSRect)firstRectForCharacterRange:(NSRange)range actualRange:(NSRangePointer)actual
{
    if(actual) *actual=range;
    NSRect c=ime_mac_caret(); NSSize b=self.bounds.size;
    double k=fmin(b.width/CANVAS_W,b.height/CANVAS_H);
    double ox=(b.width-CANVAS_W*k)/2,oy=(b.height-CANVAS_H*k)/2;
    NSRect r=NSMakeRect(ox+c.origin.x*k,oy+c.origin.y*k,c.size.width*k,c.size.height*k);
    return [self.window convertRectToScreen:[self convertRect:r toView:nil]];
}
@end

@interface FDTPDelegate : NSObject <NSApplicationDelegate, NSWindowDelegate>
@end
@implementation FDTPDelegate
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender { (void)sender; quit_requested=1; return NSTerminateCancel; }
- (BOOL)windowShouldClose:(NSWindow *)sender { (void)sender; quit_requested=1; return NO; }
@end

static NSWindow *window;
static FDTPView *view;
static int mac_is_fullscreen(void) { return window && (window.styleMask & NSWindowStyleMaskFullScreen)!=0; }
static void mac_set_fullscreen(int on) { if(window && (mac_is_fullscreen()!=!!on)) [window toggleFullScreen:nil]; }

/* Cmd+N: another FDTM at this pane's directory. Another process, not another
 * window of this one: the screen size (cells.h, canvas.h) is one per process. */
static void new_window(void)
{
    FileSelection sel; const char *dir=NULL;
    if(filer_screen() && !filer_selection(filer_screen(),&sel)) dir=sel.directory;
    NSString *where=[NSString stringWithUTF8String:dir ? dir : (getenv("HOME") ? getenv("HOME") : "/")];
    NSBundle *bundle=NSBundle.mainBundle;
    if([bundle.bundlePath hasSuffix:@".app"]) {
        NSWorkspaceOpenConfiguration *c=[NSWorkspaceOpenConfiguration configuration];
        c.createsNewApplicationInstance=YES; c.arguments=@[where];
        [[NSWorkspace sharedWorkspace] openApplicationAtURL:bundle.bundleURL configuration:c completionHandler:nil];
        return;
    }
    pid_t child=fork();   /* build/fdtp-mac from a terminal: the same executable */
    if(child==0) {
        setsid();
        if(fork()==0) { execl(bundle.executablePath.fileSystemRepresentation,"fdtm",where.fileSystemRepresentation,(char *)NULL); _exit(127); }
        _exit(0);
    }
    if(child>0) waitpid(child,NULL,0);
}
@interface FDTMMenu : NSObject
@end
@implementation FDTMMenu
- (void)newWindow:(id)sender { (void)sender; new_window(); }
@end
static FDTMMenu *menu_target;
/* The official LocalSend app (its bundle identifier in localsend's
 * app/macos/Runner/Configs/AppInfo.xcconfig). */
static int official_localsend(void)
{
    return [NSRunningApplication runningApplicationsWithBundleIdentifier:@"org.localsend.localsendApp"].count>0;
}
static void make_menu(void)
{
    NSMenu *bar=[NSMenu new]; NSMenuItem *item=[NSMenuItem new]; [bar addItem:item];
    NSMenu *menu=[NSMenu new];
    [menu addItemWithTitle:@"FDTM を隠す" action:@selector(hide:) keyEquivalent:@"h"];
    [menu addItem:[NSMenuItem separatorItem]];
    [menu addItemWithTitle:@"FDTM を終了" action:@selector(terminate:) keyEquivalent:@"q"];
    item.submenu=menu;
    menu_target=[FDTMMenu new];
    NSMenuItem *fitem=[NSMenuItem new]; [bar addItem:fitem];
    NSMenu *fmenu=[[NSMenu alloc] initWithTitle:@"ファイル"];
    NSMenuItem *open=[fmenu addItemWithTitle:@"新しいウインドウ" action:@selector(newWindow:) keyEquivalent:@"n"];
    open.target=menu_target;
    fitem.submenu=fmenu;
    NSMenuItem *witem=[NSMenuItem new]; [bar addItem:witem];
    NSMenu *wmenu=[[NSMenu alloc] initWithTitle:@"ウインドウ"];
    [wmenu addItemWithTitle:@"しまう" action:@selector(performMiniaturize:) keyEquivalent:@"m"];
    NSMenuItem *full=[wmenu addItemWithTitle:@"フルスクリーン" action:@selector(toggleFullScreen:) keyEquivalent:@"f"];
    full.keyEquivalentModifierMask=NSEventModifierFlagCommand|NSEventModifierFlagControl;
    witem.submenu=wmenu; NSApp.windowsMenu=wmenu;
    NSApp.mainMenu=bar;
}
static void output_size(int *w,int *h)
{
    NSSize s=view.bounds.size; *w=(int)s.width; *h=(int)s.height;
    if(*w<1) *w=1;
    if(*h<1) *h=1;
}
/* fdtp_main.c fit_screen without GL: the canvas follows the window. */
static void fit_screen(App *a,int cols,int rows,Canvas *canvas,Cells *cells,int *have)
{
    int ow,oh; output_size(&ow,&oh);
    ScreenSize want=app_screen_choice(a,cols,rows,ow,oh);
    if(*have && !app_screen_differs(want)) return;
    screen_apply(want); *have=1;
    canvas_init(canvas); cells_invalidate(cells); a->changed=1; canvas->full_dirty=1;
}
static void show_canvas(const Canvas *canvas)
{
    size_t row=(size_t)CANVAS_W*4;
    CFDataRef data=CFDataCreate(NULL,canvas->rgba,(CFIndex)(row*CANVAS_H));
    CGDataProviderRef provider=CGDataProviderCreateWithCFData(data);
    CGColorSpaceRef space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGImageRef image=CGImageCreate(CANVAS_W,CANVAS_H,8,32,row,space,
                                   kCGImageAlphaNoneSkipLast|kCGBitmapByteOrderDefault,provider,NULL,false,kCGRenderingIntentDefault);
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    view.layer.contents=(__bridge id)image;
    [CATransaction commit];
    CGImageRelease(image); CGColorSpaceRelease(space); CGDataProviderRelease(provider); CFRelease(data);
}
/* An App request: started beside the window (as under X11). A command that
 * wants a terminal runs in Terminal.app through a .command file. */
static int run_external(App *a,pid_t *child_out)
{
    ExternalRequest *r=&a->external;
    int wrap=(r->flags & APP_EXTERNAL_TERMINAL)!=0;
    char *args[APP_EXTERNAL_ARGS+8]; int n=0;
    char script[PATH_MAX]="";
    if(wrap) {
        const char *tmp=getenv("TMPDIR"); if(!tmp || !*tmp) tmp="/tmp";
        snprintf(script,sizeof script,"%s/fdtp-XXXXXX.command",tmp);
        int fd=mkstemps(script,8); if(fd<0) { app_external_clear(a); app_notice(a,T("外部コマンドを起動できません")); return 0; }
        FILE *f=fdopen(fd,"w");
        fprintf(f,"#!/bin/sh\nrm -f \"$0\"\n");
        if(r->cwd) { fputs("cd '",f); for(const char *p=r->cwd;*p;++p) { if(*p=='\'') fputs("'\\''",f); else fputc(*p,f); } fputs("' || exit 1\n",f); }
        for(int i=0;r->argv[i];++i) { fputs(" '",f); for(const char *p=r->argv[i];*p;++p) { if(*p=='\'') fputs("'\\''",f); else fputc(*p,f); } fputc('\'',f); }
        fputc('\n',f);
        if(r->flags & APP_EXTERNAL_PAUSE) fputs(i18n_lang()==I18N_EN ? "printf '\\nPress Return'; read x\n" : "printf '\\nReturn キーを押してください'; read x\n",f); /* i18n:keep */
        fputs("exit\n",f); fclose(f); chmod(script,0700);
        args[n++]="/usr/bin/open"; args[n++]="-a"; args[n++]="Terminal"; args[n++]=script;
    } else for(int i=0;r->argv[i];++i) args[n++]=r->argv[i];
    args[n]=NULL;
    pid_t child=fork();
    if(child==0) {
        if(!wrap && r->cwd && chdir(r->cwd)<0) { perror(r->cwd); _exit(126); }
        execvp(args[0],args); perror(args[0]); _exit(127);
    }
    app_external_clear(a);
    if(child<0) { perror("fork external"); app_notice(a,T("外部コマンドを起動できません")); return 0; }
    *child_out=child;
    return 0;
}
int main(int argc,char **argv)
{
    for(int i=1;i<argc;++i) if(!strcmp(argv[i],"--headless")) return headless_main(argc,argv);
    const char *directory=NULL; int size_cols=-1,size_rows=-1;
    for(int i=1;i<argc;++i) {
        if(!strcmp(argv[i],"-v")) { puts("FDTM Version " FDTP_VERSION); return 0; }
        else if(!strcmp(argv[i],"--size") && i+1<argc && !screen_parse(argv[i+1],&size_cols,&size_rows)) ++i;
        else if(!strncmp(argv[i],"-psn_",5)) continue;   /* old Finder launches */
        else if(argv[i][0]=='-' || directory) { fprintf(stderr,"usage: fdtm [--size auto|COLSxROWS] [DIRECTORY]\n"); return 2; }
        else directory=argv[i];
    }
    /* From the Finder (FDTP.app) the working directory is /: start at home. */
    if(!directory) { char cwd[PATH_MAX]; directory=getcwd(cwd,sizeof cwd) && strcmp(cwd,"/") ? "." : getenv("HOME"); if(!directory) directory="."; }
    signal(SIGPIPE,SIG_IGN);
    @autoreleasepool {
        App a; app_init(&a); fileops_tree_install(&a);
        screen_apply(app_screen_choice(&a,size_cols,size_rows,0,0));
        Screen *screen=filer_create(directory);
        if(!screen) { perror(directory); return 1; }
        app_push(&a,screen);
        config_first_run(&a,0);
        Canvas *canvas=malloc(sizeof(*canvas)); Cells cells; cells_init(&cells);
        if(!canvas) { app_destroy(&a); return 1; }
        canvas_init(canvas);

        [NSApplication sharedApplication];
        NSApp.activationPolicy=NSApplicationActivationPolicyRegular;
        FDTPDelegate *delegate=[FDTPDelegate new]; NSApp.delegate=delegate;
        make_menu();
        NSRect frame=NSMakeRect(0,0,CANVAS_W,CANVAS_H);
        window=[[NSWindow alloc] initWithContentRect:frame
                styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable
                backing:NSBackingStoreBuffered defer:NO];
        window.delegate=delegate;
        window.backgroundColor=[NSColor colorWithSRGBRed:0 green:0 blue:0x55/255.0 alpha:1];
        window.collectionBehavior=NSWindowCollectionBehaviorFullScreenPrimary;
        view=[[FDTPView alloc] initWithFrame:frame];
        view.wantsLayer=YES;
        view.layer.magnificationFilter=kCAFilterNearest;
        view.layer.minificationFilter=kCAFilterLinear;
        view.layer.contentsGravity=kCAGravityResizeAspect;
        view.layer.backgroundColor=window.backgroundColor.CGColor;
        [view registerForDraggedTypes:@[NSPasteboardTypeFileURL]];
        window.contentView=view; [window center];
        /* Each FDTM is a process of its own. The first is in the middle, the
         * second at the right of the screen, the third at the left, then lower
         * down: as much of the others as the screen allows stays in view to
         * drop on (28 dots aside left only the title bar, which takes no drop). */
        NSString *bundle_id=NSBundle.mainBundle.bundleIdentifier;
        NSUInteger others=bundle_id ? [NSRunningApplication runningApplicationsWithBundleIdentifier:bundle_id].count : 1;
        if(others>1) {
            NSRect screen=window.screen ? window.screen.visibleFrame : NSScreen.mainScreen.visibleFrame, f=window.frame;
            double left=NSMinX(screen),right=fmax(left,NSMaxX(screen)-NSWidth(f));
            double down=fmin(48.0*((others-1)/3),fmax(0,NSHeight(screen)-NSHeight(f)));
            NSUInteger i=(others-1)%3;
            double x=i==1 ? right : i==2 ? left : NSMinX(f);
            [window setFrameTopLeftPoint:NSMakePoint(x,NSMaxY(f)-(i==0 ? 48 : 0)-down)];
        }
        [window makeKeyAndOrderFront:nil];
        [window makeFirstResponder:view];
        ime_mac_attach(view);
        [NSApp finishLaunching]; [NSApp activateIgnoringOtherApps:YES];

        fdscreen_program="FDTM";
        a.output="macOS"; a.open_native=1; a.localsend_official=official_localsend; app=&a;
        a.is_fullscreen=mac_is_fullscreen; a.set_fullscreen=mac_set_fullscreen;
        int have=0;
        fit_screen(&a,size_cols,size_rows,canvas,&cells,&have);
        const char *script=getenv("FDTP_TEST_KEYS"),*prefix=getenv("FDTP_SNAPSHOT_PREFIX");
        ScriptRunner runner; headless_script_init(&runner,script ? script : "",prefix ? prefix : "fdtp-snap",now_seconds());
        pid_t children[32]={0}; int result=0;
        while(!a.quit && !quit_requested) {
            @autoreleasepool {
                NSEvent *event=[NSApp nextEventMatchingMask:NSEventMaskAny untilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]
                                inMode:NSDefaultRunLoopMode dequeue:YES];
                while(event) {
                    [NSApp sendEvent:event];
                    event=[NSApp nextEventMatchingMask:NSEventMaskAny untilDate:nil inMode:NSDefaultRunLoopMode dequeue:YES];
                }
            }
            for(int i=0;i<32;++i) if(children[i]) {
                int status; pid_t p=waitpid(children[i],&status,WNOHANG);
                if(p>0) { children[i]=0; app_external_done(&a,status); }
            }
            app_tick(&a,(double)time(NULL));
            if(ime_mac_take_changed()) a.changed=1;   /* the preedit, or [あ] / [A] in the status */
            int handled=0;
            for(;handled<queue_count;++handled) {
                MacEvent *e=&queue[handled];
                app_modifiers(&a,e->mods);
                if(e->is_key) {
                    a.last_key=(double)time(NULL);
                    ime_mac_event((__bridge NSEvent *)e->event); app_key(&a,&e->key); ime_mac_event(nil);
                }
                if(e->event) { CFRelease(e->event); e->event=NULL; }
                if(a.external.pending || a.quit) { ++handled; break; }
            }
            memmove(queue,queue+handled,(size_t)(queue_count-handled)*sizeof queue[0]); queue_count-=handled;
            if(script && !runner.ended && !a.external.pending && !a.quit) {
                unsigned snapshots=runner.snapshots;
                int step=headless_script_step(&runner,&a,canvas,&cells,now_seconds());
                if(step<0) { result=1; break; }
                if(snapshots!=runner.snapshots) cells_invalidate(&cells);
            }
            if(a.external.pending) {
                int slot=0; while(slot<32 && children[slot]) ++slot;
                if(slot==32) { app_external_clear(&a); app_notice(&a,T("外部コマンドが多すぎます")); }
                else run_external(&a,&children[slot]);
                app_modifiers(&a,0);
            }
            if(drop.destination) {
                if(app_top(&a)==filer_screen() && (a.widgets.kind==WIDGET_NONE || a.widgets.kind==WIDGET_NOTICE)) {
                    if(a.widgets.kind==WIDGET_NOTICE) a.widgets.kind=WIDGET_NONE;
                    FileSelection sel={drop.directory,drop.names[0],(const char *const *)drop.names,drop.count};
                    fileops_transfer_to(&a,&sel,drop.destination,drop.move);
                }
                for(size_t i=0;i<drop.count;++i) free(drop.names[i]);
                free(drop.names); free(drop.directory); free(drop.destination); memset(&drop,0,sizeof drop);
            }
            if(a.quit || quit_requested) break;
            {   /* the title: FDTM and the directory, as a Finder window's */
                FileSelection sel; static char shown[PATH_MAX+1];
                if(filer_screen() && !filer_selection(filer_screen(),&sel) && strcmp(shown,sel.directory)) {
                    snprintf(shown,sizeof shown,"%s",sel.directory);
                    NSString *d=[NSString stringWithUTF8String:shown];
                    window.title=d ? [NSString stringWithFormat:@"FDTM — %@",[d stringByAbbreviatingWithTildeInPath]] : @"FDTM";
                    window.representedURL=d ? [NSURL fileURLWithPath:d] : nil;
                }
            }
            fit_screen(&a,size_cols,size_rows,canvas,&cells,&have);
            int changed=a.changed; Screen *top=app_top(&a);
            if(changed) app_draw(&a,canvas,&cells);
            int dirty=0;
            if(top && top->pixel) dirty=changed || canvas->full_dirty;
            else { FDRect damage[FD_ROWS_MAX]; dirty=raster_update(canvas,&cells,damage) || canvas->full_dirty; }
            canvas->full_dirty=0;
            if(dirty) show_canvas(canvas);
        }
        free(canvas); app_destroy(&a);
        return result;
    }
}
