#import "Device.h"
#import <AppKit/AppKit.h>

#pragma mark Terminal

static NSString *Describe(Device *d) { return [NSString stringWithFormat:@"%@ (%@, iOS %@)", d.name, d.type ?: @"?", d.os ?: @"?"]; }

static int Terminal(NSArray<NSString *> *args) {
    NSString *file = nil, *udid = nil;
    BOOL list = NO, usage = NO;
    for (NSUInteger i = 0; i < args.count; i++) {
        if ([args[i] isEqual:@"--list"]) list = YES;
        else if ([args[i] isEqual:@"--device"] && i + 1 < args.count) udid = args[++i];
        else if ([args[i] hasPrefix:@"-"] || file) usage = YES;
        else file = args[i];
    }
    if (usage || (!list && !file)) {
        fprintf(stderr, "ipa-install [--device UDID] ФАЙЛ.ipa   установить на устройство\nipa-install --list                    показать подключённые устройства\n");
        return 2;
    }
    NSError *e = nil;
    Package *p = file ? [Package open:file error:&e] : nil;
    if (file && !p) { fprintf(stderr, "%s\n", e.localizedDescription.UTF8String); return 1; }

    __block NSArray<Device *> *found = @[];
    if (![Device watch:^(NSArray *d) { found = d; } error:&e]) { fprintf(stderr, "%s\n", e.localizedDescription.UTF8String); return 1; }
    // Connected devices are reported one by one right after the subscription.
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:3];
    while (until.timeIntervalSinceNow > 0) [NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
    if (udid) found = [found filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"udid ==[c] %@", udid]];
    if (!found.count) { fprintf(stderr, "Устройство не найдено. Подключите его кабелем и разблокируйте.\n"); return 1; }
    if (list || found.count > 1) {
        for (Device *d in found) printf("%s  %s\n", d.udid.UTF8String, Describe(d).UTF8String);
        if (list) return 0;
        fprintf(stderr, "Устройств несколько: выберите одно через --device.\n");
        return 1;
    }
    printf("%s %s → %s\n", p.name.UTF8String, p.version.UTF8String, Describe(found[0]).UTF8String);
    BOOL tty = isatty(1);
    BOOL ok = [found[0] install:p progress:^(double x, NSString *t) { if (tty) { printf("\r\033[K%3d%%  %s", (int)(x * 100), t.UTF8String); fflush(stdout); } } error:&e];
    if (tty) printf("\n");
    if (!ok) { fprintf(stderr, "%s\n", e.localizedDescription.UTF8String); return 1; }
    printf("Установлено.\n");
    return 0;
}

#pragma mark Window

@interface DropView : NSView
@property (nonatomic, copy) void (^dropped)(NSString *path);
@property (nonatomic) BOOL lit;
@end
@implementation DropView
- (NSString *)file:(id<NSDraggingInfo>)i {
    NSURL *u = [i.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey: @YES}].firstObject;
    return [u.pathExtension.lowercaseString isEqual:@"ipa"] ? u.path : nil;
}
- (void)setLit:(BOOL)lit { _lit = lit; self.needsDisplay = YES; }
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)i { self.lit = [self file:i] != nil; return self.lit ? NSDragOperationCopy : NSDragOperationNone; }
- (void)draggingExited:(id<NSDraggingInfo>)i { self.lit = NO; }
- (BOOL)performDragOperation:(id<NSDraggingInfo>)i { NSString *f = [self file:i]; self.lit = NO; if (f) _dropped(f); return f != nil; }
- (void)drawRect:(NSRect)r {
    NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 1.5, 1.5) xRadius:10 yRadius:10];
    [p setLineDash:(CGFloat[]){7, 5} count:2 phase:0];
    p.lineWidth = 2;
    if (_lit) { [[NSColor.controlAccentColor colorWithAlphaComponent:0.12] set]; [p fill]; }
    [(_lit ? NSColor.controlAccentColor : NSColor.tertiaryLabelColor) set];
    [p stroke];
}
@end

@interface App : NSObject <NSApplicationDelegate> {
    NSWindow *_window;
    NSPopUpButton *_picker;
    NSTextField *_title, *_status;
    NSProgressIndicator *_bar;
    NSButton *_choose, *_install;
    NSArray<Device *> *_devices;
    Package *_package;
    BOOL _busy;
}
@end

@implementation App
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    _devices = @[];
    [self window];
    NSError *e = nil;
    __weak App *weak = self;
    if (![Device watch:^(NSArray *d) { [weak devices:d]; } error:&e]) [self say:e.localizedDescription bad:YES];
    [self refresh];
    [_window center];
    [_window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return YES; }
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)a {
    if (!_busy) return NSTerminateNow;
    NSBeep();       // an interrupted installation leaves a half-installed app
    return NSTerminateCancel;
}
- (BOOL)application:(NSApplication *)a openFile:(NSString *)f { dispatch_async(dispatch_get_main_queue(), ^{ [self take:f]; }); return YES; }

- (void)window {
    _window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 440, 330) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
                                            backing:NSBackingStoreBuffered defer:NO];
    _window.title = @"IPA Installer";
    _window.releasedWhenClosed = NO;
    NSView *v = _window.contentView;
    _picker = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(20, 284, 400, 28) pullsDown:NO];
    DropView *drop = [[DropView alloc] initWithFrame:NSMakeRect(20, 118, 400, 152)];
    [drop registerForDraggedTypes:@[NSPasteboardTypeFileURL]];
    __weak App *weak = self;
    drop.dropped = ^(NSString *f) { [weak take:f]; };
    _title = [NSTextField wrappingLabelWithString:@""];
    _title.frame = NSMakeRect(20, 66, 360, 50);
    _title.alignment = NSTextAlignmentCenter;
    _title.font = [NSFont systemFontOfSize:14 weight:NSFontWeightMedium];
    _choose = [NSButton buttonWithTitle:@"Выбрать файл…" target:self action:@selector(choose)];
    _choose.frame = NSMakeRect(125, 24, 150, 32);
    [drop addSubview:_title];
    [drop addSubview:_choose];
    _bar = [[NSProgressIndicator alloc] initWithFrame:NSMakeRect(20, 92, 400, 16)];
    _bar.indeterminate = NO;
    _bar.maxValue = 1;
    _bar.hidden = YES;
    _status = [NSTextField wrappingLabelWithString:@""];
    _status.frame = NSMakeRect(20, 16, 270, 72);
    _status.selectable = YES;
    _install = [NSButton buttonWithTitle:@"Установить" target:self action:@selector(install)];
    _install.frame = NSMakeRect(300, 14, 124, 32);
    _install.keyEquivalent = @"\r";
    for (NSView *x in @[_picker, drop, _bar, _status, _install]) [v addSubview:x];
}

- (void)say:(NSString *)text bad:(BOOL)bad {
    _status.stringValue = text ?: @"";
    _status.textColor = bad ? NSColor.systemRedColor : NSColor.secondaryLabelColor;
}

- (void)devices:(NSArray<Device *> *)d {
    NSString *chosen = _picker.selectedItem.representedObject;
    _devices = d;
    [_picker removeAllItems];
    for (Device *x in d) {
        [_picker addItemWithTitle:@""];         // two devices may share a name
        _picker.lastItem.title = Describe(x);
        _picker.lastItem.representedObject = x.udid;
        if ([x.udid isEqual:chosen]) [_picker selectItem:_picker.lastItem];
    }
    [self refresh];
}

- (void)refresh {
    if (!_devices.count && !_picker.numberOfItems) [_picker addItemWithTitle:@"Подключите устройство кабелем"];
    _picker.enabled = _devices.count > 0 && !_busy;
    _title.stringValue = _package ? [NSString stringWithFormat:@"%@ %@\n%@", _package.name, _package.version, _package.bundleId] : @"Перетащите сюда файл .ipa";
    _choose.enabled = !_busy;
    _install.enabled = _package && _devices.count && !_busy;
}

- (void)choose {
    NSOpenPanel *o = [NSOpenPanel openPanel];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    o.allowedFileTypes = @[@"ipa"];
#pragma clang diagnostic pop
    [o beginSheetModalForWindow:_window completionHandler:^(NSModalResponse r) { if (r == NSModalResponseOK) [self take:o.URL.path]; }];
}

- (void)take:(NSString *)file {
    if (_busy) return;
    NSError *e = nil;
    _package = [Package open:file error:&e];
    _bar.hidden = YES;
    [self say:e.localizedDescription bad:YES];
    [self refresh];
}

- (void)install {
    NSInteger i = _picker.indexOfSelectedItem;
    if (_busy || !_package || i < 0 || i >= (NSInteger)_devices.count) return;
    Device *d = _devices[(NSUInteger)i];
    Package *p = _package;
    _busy = YES;
    _bar.doubleValue = 0;
    _bar.hidden = NO;
    [self say:@"Подключение…" bad:NO];
    [self refresh];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *e = nil;
        BOOL ok = [d install:p progress:^(double x, NSString *t) {
            dispatch_async(dispatch_get_main_queue(), ^{ self->_bar.doubleValue = x; [self say:[t stringByAppendingString:@"…"] bad:NO]; });
        } error:&e];
        dispatch_async(dispatch_get_main_queue(), ^{
            self->_busy = NO;
            self->_bar.hidden = !ok;
            [self say:ok ? [NSString stringWithFormat:@"«%@» установлено на %@.", p.name, d.name] : e.localizedDescription bad:!ok];
            [self refresh];
        });
    });
}
@end

int main(int argc, const char **argv) {
    @autoreleasepool {
        NSMutableArray *args = [NSMutableArray array];
        // Finder and Xcode add -psn_… and -NS… of their own.
        for (int i = 1; i < argc; i++) if (strncmp(argv[i], "-psn", 4) && strncmp(argv[i], "-NS", 3)) [args addObject:@(argv[i])];
        if (args.count) return Terminal(args);
        NSApplication *app = NSApplication.sharedApplication;
        app.activationPolicy = NSApplicationActivationPolicyRegular;
        NSMenu *bar = [[NSMenu alloc] init], *menu = [[NSMenu alloc] init];
        [menu addItemWithTitle:@"Завершить IPA Installer" action:@selector(terminate:) keyEquivalent:@"q"];
        [bar addItemWithTitle:@"" action:nil keyEquivalent:@""].submenu = menu;
        app.mainMenu = bar;
        static App *delegate;
        delegate = [[App alloc] init];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
