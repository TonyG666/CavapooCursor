// Native AppKit entry point for the cross-compiled edition.
#import "PublicAPI.h"

typedef struct { double points[9]; } Silhouette;
extern void CavaSize(double *);
extern void CavaMeasure(const unsigned char *, long, long, long, const double *, int, double *);
extern int CavaPlace(const double *, const double *, const double *, double *);

static NSString *PNG(NSString *name) {
    return [[NSBundle mainBundle] pathForResource:name ofType:@"png"];
}

static NSRect dogRect(void) {
    double size[2];
    CavaSize(size);
    return (NSRect){{0, 0}, {size[0], size[1]}};
}

// Keep a missing setting distinct from an explicit 1x. In particular, an
// absent value in a cached defaults suite must not short-circuit the fallback.
static double validScale(id value) {
    double zoom = [value respondsToSelector:@selector(doubleValue)] ? [value doubleValue] : 0;
    return zoom >= 1 && zoom <= 4 ? zoom : 0;
}

static double pointerSetting(void) {
    NSString *key = @"mouseDriverCursorSize";
    CFStringRef name = (__bridge CFStringRef)key;
    CFStringRef domain = (__bridge CFStringRef)@"com.apple.universalaccess";
    CFPreferencesAppSynchronize(domain);
    // Ask for the current user's saved slider first, then allow the normal
    // search path (including host-specific settings).
    double zoom = validScale((__bridge_transfer id)CFPreferencesCopyValue(
        name, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    if (!zoom) zoom = validScale((__bridge_transfer id)CFPreferencesCopyAppValue(name, domain));
    if (zoom) return zoom;

    // Some systems don't expose this key through the preferences service.
    // Read the user's saved value if available. Never write or request access.
    NSString *path = [@"~/Library/Preferences/com.apple.universalaccess.plist" stringByExpandingTildeInPath];
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return 0;
    id plist = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL];
    return [plist respondsToSelector:@selector(objectForKey:)] ? validScale([plist objectForKey:key]) : 0;
}

// The alpha reader writes ARGB in network byte order so the Swift scanner can
// inspect the first byte of every pixel. Reuse its bitmap across mouse events.
static Silhouette measure(CGImageRef image, NSSize size, NSPoint spot, BOOL isCursor) {
    static CGContextRef buffer;
    NSUInteger w = image ? CGImageGetWidth(image) : 0;
    NSUInteger h = image ? CGImageGetHeight(image) : 0;
    const unsigned char *bytes = NULL;
    NSUInteger stride = 0;
    if (w && h && w <= 256 && h <= 256) {
        if (!buffer || CGBitmapContextGetWidth(buffer) != w || CGBitmapContextGetHeight(buffer) != h) {
            if (buffer) CGContextRelease(buffer);
            CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
            buffer = CGBitmapContextCreate(NULL, w, h, 8, 0, rgb,
                                         kCGBitmapByteOrder32Big | kCGImageAlphaPremultipliedFirst);
            CGColorSpaceRelease(rgb);
        }
        if (buffer) {
            CGContextSetBlendMode(buffer, kCGBlendModeCopy);
            CGContextDrawImage(buffer, (NSRect){{0, 0}, {w, h}}, image);
            bytes = CGBitmapContextGetData(buffer);
            stride = CGBitmapContextGetBytesPerRow(buffer);
        }
    }
    Silhouette result;
    double data[] = {size.width, size.height, spot.x, spot.y};
    CavaMeasure(bytes, w, h, stride, data, isCursor, result.points);
    return result;
}

@interface MollyPanel : NSPanel @end
@implementation MollyPanel
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
- (NSRect)constrainFrameRect:(NSRect)frame toScreen:(NSScreen *)screen { return frame; }
@end

@interface MollyView : NSView {
    NSBitmapImageRep *_one, *_two;
    Silhouette _standard, _retina;
    BOOL _useRetina;
}
- (const double *)outlineForDisplay:(CGFloat)scale zoom:(CGFloat)zoom;
@end

@implementation MollyView
- (instancetype)initWithFrame:(NSRect)rect {
    if ((self = [super initWithFrame:rect])) {
        _one = [NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:PNG(@"Molly")]];
        _two = [NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:PNG(@"Molly@2x")]];
        _standard = measure(_one.CGImage, rect.size, (NSPoint){0, 0}, NO);
        _retina = measure(_two.CGImage, rect.size, (NSPoint){0, 0}, NO);
    }
    return self;
}
- (const double *)outlineForDisplay:(CGFloat)scale zoom:(CGFloat)zoom {
    BOOL detailed = scale >= 1.5 || zoom >= 2;
    if (detailed != _useRetina) {
        _useRetina = detailed;
        [self setNeedsDisplay:YES];
    }
    return detailed ? _retina.points : _standard.points;
}
- (void)viewDidChangeBackingProperties {
    [super viewDidChangeBackingProperties];
    [self setNeedsDisplay:YES];
}
- (void)drawRect:(NSRect)dirty {
    CGContextRef ctx = [[NSGraphicsContext currentContext] CGContext];
    NSBitmapImageRep *sprite = _useRetina ? _two : _one;
    if (!ctx || !sprite.CGImage) return;
    CGContextSetInterpolationQuality(ctx, kCGInterpolationNone);
    CGContextSetShouldAntialias(ctx, NO);
    CGContextSetBlendMode(ctx, kCGBlendModeCopy);
    CGContextDrawImage(ctx, self.bounds, sprite.CGImage);
}
- (NSView *)hitTest:(NSPoint)point { return nil; }
@end

static BOOL contains(NSScreen *screen, NSPoint p, BOOL includeBottom) {
    if (!screen) return NO;
    NSRect r = screen.frame;
    return p.x >= r.origin.x && p.x < r.origin.x + r.size.width &&
           (includeBottom ? p.y >= r.origin.y : p.y > r.origin.y) && p.y <= r.origin.y + r.size.height;
}

@interface CavaCursor : NSObject <NSApplicationDelegate, NSMenuDelegate> {
    NSStatusItem *_item;
    NSMenuItem *_toggle;
    MollyPanel *_panel;
    MollyView *_dog;
    NSScreen *_screen;
    CADisplayLink *_link;
    NSCursor *_cursor;
    NSTimer *_settingsTimer;
    CGFloat _zoom;
    BOOL _usingDefault;
    unsigned _settlingReads;
    Silhouette _outline;
    id _global, _local;
    BOOL _enabled, _inMenu;
    NSPoint _last;
    unsigned _quiet;
}
@end

@implementation CavaCursor
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    _item = [[NSStatusBar systemStatusBar] statusItemWithLength:NSSquareStatusItemLength];
    NSImage *icon = [[NSImage alloc] initWithContentsOfFile:PNG(@"MenuDog")];
    [icon setTemplate:YES];
    [_item.button setImage:icon];
    [_item.button setAccessibilityLabel:@"CavaCursor"];
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"CavaCursor"];
    [menu setDelegate:self];
    _toggle = [[NSMenuItem alloc] initWithTitle:@"Hide Dog" action:@selector(toggle:) keyEquivalent:@""];
    [_toggle setTarget:self];
    [menu addItem:_toggle];
    NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:@"Quit CavaCursor"
                                                  action:@selector(terminate:) keyEquivalent:@"q"];
    [quit setTarget:[NSApplication sharedApplication]];
    [menu addItem:quit];
    [_item setMenu:menu];

    _dog = [[MollyView alloc] initWithFrame:dogRect()];
    _panel = [[MollyPanel alloc] initWithContentRect:dogRect()
              styleMask:NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    [_panel setReleasedWhenClosed:NO];
    [_panel setOpaque:NO];
    [_panel setBackgroundColor:[NSColor clearColor]];
    [_panel setHasShadow:NO];
    [_panel setHidesOnDeactivate:NO];
    [_panel setIgnoresMouseEvents:YES];
    [_panel setMovable:NO];
    [_panel setRestorable:NO];
    [_panel setExcludedFromWindowsMenu:YES];
    [_panel setAnimationBehavior:NSWindowAnimationBehaviorNone];
    [_panel setCollectionBehavior:NSWindowCollectionBehaviorCanJoinAllSpaces |
        NSWindowCollectionBehaviorCanJoinAllApplications | NSWindowCollectionBehaviorFullScreenAuxiliary |
        NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorIgnoresCycle];
    [_panel setLevel:NSPopUpMenuWindowLevel + 1];
    [_panel setContentView:_dog];
    [_dog setAccessibilityElement:NO];
    if ([_panel respondsToSelector:@selector(setAccessibilityElement:)]) [_panel setAccessibilityElement:NO];
    [self start];
}

- (void)moveToPointer:(NSPoint)mouse {
    _last = mouse;
    if (!contains(_screen, mouse, NO)) {
        NSScreen *next = nil;
        NSArray *screens = [NSScreen screens];
        for (NSUInteger i = 0; i < screens.count; i++) {
            NSScreen *screen = [screens objectAtIndex:i];
            if (contains(screen, mouse, NO)) { next = screen; break; }
            if (contains(screen, mouse, YES)) next = screen;
        }
        if (!next) { [_panel orderOut:nil]; return; }
        if (next != _screen) {
            [_link invalidate];
            _screen = next;
            _link = [_screen displayLinkWithTarget:self selector:@selector(tick:)];
            [_link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        }
    }
    NSCursor *current = [NSCursor currentSystemCursor] ?: [NSCursor arrowCursor];
    if (current != _cursor) {
        _cursor = current;
        NSImage *image = current.image;
        CGImageRef bitmap = [image CGImageForProposedRect:NULL context:nil hints:nil];
        _outline = measure(bitmap, image.size, current.hotSpot, YES);
    }
    NSRect f = _screen.frame;
    double scale = _screen.backingScaleFactor;
    double data[] = {mouse.x, mouse.y, f.origin.x, f.origin.y, f.size.width, f.size.height, scale, _zoom};
    double pos[4];
    if (!CavaPlace(data, _outline.points, [_dog outlineForDisplay:scale zoom:_zoom], pos)) {
        [_panel orderOut:nil];
        return;
    }
    NSRect previous = _panel.frame;
    if (pos[2] != previous.size.width || pos[3] != previous.size.height) {
        NSSize size = {pos[2], pos[3]};
        [_panel setFrame:(NSRect){{pos[0], pos[1]}, size} display:NO animate:NO];
        [_dog setFrameSize:size];
        [_dog setBoundsSize:size];
        [_dog setNeedsDisplay:YES];
        [_panel displayIfNeeded];
    } else if (pos[0] != previous.origin.x || pos[1] != previous.origin.y) {
        [_panel setFrameOrigin:(NSPoint){pos[0], pos[1]}];
    }
    if (!_panel.isVisible) [_panel orderFrontRegardless];
}

- (void)tick:(CADisplayLink *)link {
    if (!_enabled) return;
    NSPoint p = [NSEvent mouseLocation];
    const unsigned settle = 4;
    if (p.x != _last.x || p.y != _last.y) _quiet = 0;
    else if (_quiet <= settle) _quiet++;
    if (_quiet <= settle) [self moveToPointer:p];
    if (_quiet >= settle && !_inMenu && _global) [link setPaused:YES];
}
- (void)wake {
    if (!_enabled) return;
    _quiet = 0;
    if (!_link || _link.isPaused) {
        [self moveToPointer:[NSEvent mouseLocation]];
        [_link setPaused:NO];
    }
}
// The slider may change without an accessibility notification or mouse
// movement. Watch only while Settings is active, plus a short commit delay.
- (void)readPointerSize {
    double setting = pointerSetting();
    double next = setting ?: 1;
    BOOL fallback = setting == 0;
    if (_zoom == next && _usingDefault == fallback) return;
    _zoom = next;
    _usingDefault = fallback;
    NSString *version = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    [_item.button setToolTip:[NSString stringWithFormat:@"CavaCursor %@ · Pointer size %.0f%%%@",
                              version, _zoom * 100, fallback ? @" (default)" : @""]];
    _cursor = nil;
    [self moveToPointer:[NSEvent mouseLocation]];
}
- (void)sampleSettings:(NSTimer *)timer {
    if (!_enabled) return;
    [self readPointerSize];
    NSString *front = [NSWorkspace sharedWorkspace].frontmostApplication.bundleIdentifier;
    if ([front isEqualToString:@"com.apple.systempreferences"] || [front isEqualToString:@"com.apple.SystemSettings"]) {
        _settlingReads = 4;
    } else if (_settlingReads) {
        _settlingReads--;
    }
    if (_settlingReads && !_settingsTimer) {
        _settingsTimer = [NSTimer timerWithTimeInterval:0.2 target:self selector:@selector(sampleSettings:)
                                               userInfo:nil repeats:YES];
        [[NSRunLoop mainRunLoop] addTimer:_settingsTimer forMode:NSRunLoopCommonModes];
    } else if (!_settlingReads && _settingsTimer) {
        [_settingsTimer invalidate];
        _settingsTimer = nil;
    }
}
- (void)pointerSizeChanged:(NSNotification *)note {
    _settlingReads = 4;
    [self sampleSettings:nil];
}
- (void)refresh:(NSNotification *)note {
    if (!_enabled) return;
    [_link invalidate];
    _link = nil;
    _screen = nil;
    _cursor = nil;
    [self sampleSettings:nil];
    [self wake];
}
- (void)start {
    if (_enabled) return;
    _enabled = YES;
    NSUInteger mask = NSEventMaskMouseMoved | NSEventMaskLeftMouseDragged | NSEventMaskRightMouseDragged |
        NSEventMaskOtherMouseDragged | NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown |
        NSEventMaskOtherMouseDown | NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp |
        NSEventMaskOtherMouseUp | NSEventMaskScrollWheel;
    __weak CavaCursor *owner = self;
    _global = [NSEvent addGlobalMonitorForEventsMatchingMask:mask handler:^(NSEvent *event) { [owner wake]; }];
    _local = [NSEvent addLocalMonitorForEventsMatchingMask:mask handler:^NSEvent *(NSEvent *event) {
        [owner wake];
        return event;
    }];
    NSNotificationCenter *workspace = [[NSWorkspace sharedWorkspace] notificationCenter];
    [workspace addObserver:self selector:@selector(pointerSizeChanged:)
                      name:NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification object:nil];
    [workspace addObserver:self selector:@selector(refresh:) name:NSWorkspaceActiveSpaceDidChangeNotification object:nil];
    [workspace addObserver:self selector:@selector(refresh:) name:NSWorkspaceDidActivateApplicationNotification object:nil];
    [workspace addObserver:self selector:@selector(refresh:) name:NSWorkspaceScreensDidWakeNotification object:nil];
    [workspace addObserver:self selector:@selector(refresh:) name:NSWorkspaceDidWakeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refresh:)
                                   name:NSApplicationDidChangeScreenParametersNotification object:nil];
    [self refresh:nil];
}
- (void)stop {
    _enabled = NO;
    [_settingsTimer invalidate];
    _settingsTimer = nil;
    _settlingReads = 0;
    [_panel orderOut:nil];
    [_link invalidate];
    _link = nil;
    _screen = nil;
    _cursor = nil;
    if (_global) [NSEvent removeMonitor:_global];
    if (_local) [NSEvent removeMonitor:_local];
    _global = _local = nil;
    [[[NSWorkspace sharedWorkspace] notificationCenter] removeObserver:self];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}
- (void)menuWillOpen:(NSMenu *)menu { _inMenu = YES; [self wake]; }
- (void)menuDidClose:(NSMenu *)menu { _inMenu = NO; }
- (void)toggle:(id)sender {
    if (_enabled) [self stop]; else [self start];
    [_toggle setTitle:_enabled ? @"Hide Dog" : @"Show Dog"];
}
- (void)applicationWillTerminate:(NSNotification *)note { [self stop]; }
@end

int main(void) {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];
        NSArray *running = [NSRunningApplication runningApplicationsWithBundleIdentifier:bundleID];
        int pid = [[NSRunningApplication currentApplication] processIdentifier];
        for (NSUInteger i = 0; i < running.count; i++) {
            NSRunningApplication *other = [running objectAtIndex:i];
            if (!other.isTerminated && other.processIdentifier < pid) return 0;
        }
        __attribute__((objc_precise_lifetime)) CavaCursor *delegate = [CavaCursor new];
        [app setDelegate:delegate];
        [app run];
    }
    return 0;
}
