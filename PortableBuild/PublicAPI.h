// Public API declarations used by the cross-build. All implementations are
// supplied by the Mac's native frameworks. Use Apple's headers when available.
#if __has_include(<AppKit/AppKit.h>)
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#else
typedef _Bool BOOL;
typedef unsigned long NSUInteger;
typedef long NSInteger;
typedef double CGFloat;
typedef struct CGPoint { double x, y; } NSPoint;
typedef struct CGSize { double width, height; } NSSize;
typedef struct CGRect { NSPoint origin; NSSize size; } NSRect;
typedef struct CGImage *CGImageRef;
typedef struct CGContext *CGContextRef;
typedef struct CGColorSpace *CGColorSpaceRef;
typedef const struct __CFString *CFStringRef;
typedef const void *CFPropertyListRef;
extern const CFStringRef kCFPreferencesCurrentUser, kCFPreferencesAnyHost;
extern unsigned char CFPreferencesAppSynchronize(CFStringRef);
extern CFPropertyListRef CFPreferencesCopyAppValue(CFStringRef, CFStringRef);
extern CFPropertyListRef CFPreferencesCopyValue(CFStringRef, CFStringRef, CFStringRef, CFStringRef);
#define YES ((BOOL)1)
#define NO ((BOOL)0)
#define nil ((id)0)
#define NULL ((void *)0)

enum {
    NSApplicationActivationPolicyAccessory = 1, NSSquareStatusItemLength = -2,
    NSWindowStyleMaskNonactivatingPanel = 1 << 7, NSBackingStoreBuffered = 2,
    NSWindowAnimationBehaviorNone = 2, NSPopUpMenuWindowLevel = 101,
    NSWindowCollectionBehaviorCanJoinAllSpaces = 1 << 0,
    NSWindowCollectionBehaviorStationary = 1 << 4,
    NSWindowCollectionBehaviorIgnoresCycle = 1 << 6,
    NSWindowCollectionBehaviorFullScreenAuxiliary = 1 << 8,
    NSWindowCollectionBehaviorCanJoinAllApplications = 1 << 18,
    NSEventMaskLeftMouseDown = 1 << 1, NSEventMaskLeftMouseUp = 1 << 2,
    NSEventMaskRightMouseDown = 1 << 3, NSEventMaskRightMouseUp = 1 << 4,
    NSEventMaskMouseMoved = 1 << 5, NSEventMaskLeftMouseDragged = 1 << 6,
    NSEventMaskRightMouseDragged = 1 << 7, NSEventMaskScrollWheel = 1 << 22,
    NSEventMaskOtherMouseDown = 1 << 25, NSEventMaskOtherMouseUp = 1 << 26,
    NSEventMaskOtherMouseDragged = 1 << 27, kCGInterpolationNone = 1,
    kCGBlendModeCopy = 17, kCGImageAlphaPremultipliedFirst = 2,
    kCGBitmapByteOrder32Big = 4 << 12
};

__attribute__((objc_root_class))
@interface NSObject { Class isa; }
+ (instancetype)alloc;
+ (instancetype)new;
- (instancetype)init;
- (BOOL)respondsToSelector:(SEL)selector;
@end
@interface NSString : NSObject
+ (instancetype)stringWithFormat:(NSString *)format, ...;
- (BOOL)isEqualToString:(NSString *)name;
- (NSString *)stringByExpandingTildeInPath;
- (double)doubleValue;
@end
@interface NSDictionary : NSObject
- (id)objectForKey:(id)key;
@end
@interface NSArray : NSObject
- (NSUInteger)count;
- (id)objectAtIndex:(NSUInteger)index;
@end
@interface NSBundle : NSObject
+ (instancetype)mainBundle;
- (NSString *)pathForResource:(NSString *)name ofType:(NSString *)ext;
- (NSString *)bundleIdentifier;
- (id)objectForInfoDictionaryKey:(NSString *)key;
@end
@interface NSData : NSObject
+ (instancetype)dataWithContentsOfFile:(NSString *)path;
@end
@interface NSPropertyListSerialization : NSObject
+ (id)propertyListWithData:(NSData *)data options:(NSUInteger)options format:(NSUInteger *)format error:(id *)error;
@end
@interface NSTimer : NSObject
+ (instancetype)timerWithTimeInterval:(double)time target:(id)target selector:(SEL)selector
                             userInfo:(id)info repeats:(BOOL)repeats;
- (void)invalidate;
@end
@interface NSRunLoop : NSObject
+ (instancetype)mainRunLoop;
- (void)addTimer:(NSTimer *)timer forMode:(NSString *)mode;
@end
@interface NSNotification : NSObject @end
@interface NSNotificationCenter : NSObject
+ (instancetype)defaultCenter;
- (void)addObserver:(id)object selector:(SEL)selector name:(NSString *)name object:(id)sender;
- (void)removeObserver:(id)object;
@end
extern NSString * const NSRunLoopCommonModes;
extern NSString * const NSWorkspaceActiveSpaceDidChangeNotification;
extern NSString * const NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification;
extern NSString * const NSWorkspaceDidActivateApplicationNotification;
extern NSString * const NSWorkspaceDidWakeNotification;
extern NSString * const NSWorkspaceScreensDidWakeNotification;
extern NSString * const NSApplicationDidChangeScreenParametersNotification;
@class NSRunningApplication;
@interface NSWorkspace : NSObject
+ (instancetype)sharedWorkspace;
- (NSNotificationCenter *)notificationCenter;
- (NSRunningApplication *)frontmostApplication;
@end
@interface NSRunningApplication : NSObject
+ (instancetype)currentApplication;
+ (NSArray *)runningApplicationsWithBundleIdentifier:(NSString *)bundle;
- (NSString *)bundleIdentifier;
- (int)processIdentifier;
- (BOOL)isTerminated;
@end
@interface NSResponder : NSObject @end
@protocol NSApplicationDelegate @end
@protocol NSMenuDelegate @end
@interface NSApplication : NSResponder
+ (instancetype)sharedApplication;
- (BOOL)setActivationPolicy:(NSInteger)policy;
- (void)setDelegate:(id)delegate;
- (void)run;
- (void)terminate:(id)sender;
@end
@interface NSImage : NSObject
- (instancetype)initWithContentsOfFile:(NSString *)path;
- (void)setTemplate:(BOOL)value;
- (NSSize)size;
- (CGImageRef)CGImageForProposedRect:(NSRect *)dest context:(id)context hints:(id)hints;
@end
@interface NSBitmapImageRep : NSObject
+ (instancetype)imageRepWithData:(NSData *)data;
- (CGImageRef)CGImage;
@end
@interface NSGraphicsContext : NSObject
+ (instancetype)currentContext;
- (CGContextRef)CGContext;
@end
@interface NSColor : NSObject
+ (instancetype)clearColor;
@end
@interface NSCursor : NSObject
+ (instancetype)currentSystemCursor;
+ (instancetype)arrowCursor;
- (NSImage *)image;
- (NSPoint)hotSpot;
@end
@interface CADisplayLink : NSObject
- (void)addToRunLoop:(NSRunLoop *)loop forMode:(NSString *)mode;
- (void)setPaused:(BOOL)paused;
- (BOOL)isPaused;
- (void)invalidate;
@end
@interface NSScreen : NSObject
+ (NSArray *)screens;
- (NSRect)frame;
- (CGFloat)backingScaleFactor;
- (CADisplayLink *)displayLinkWithTarget:(id)target selector:(SEL)selector;
@end
@interface NSEvent : NSObject
+ (NSPoint)mouseLocation;
+ (id)addGlobalMonitorForEventsMatchingMask:(NSUInteger)events handler:(void (^)(NSEvent *))block;
+ (id)addLocalMonitorForEventsMatchingMask:(NSUInteger)events handler:(NSEvent *(^)(NSEvent *))block;
+ (void)removeMonitor:(id)monitor;
@end
@class NSWindow;
@interface NSView : NSResponder
- (instancetype)initWithFrame:(NSRect)frame;
- (NSWindow *)window;
- (NSRect)bounds;
- (void)setFrameSize:(NSSize)size;
- (void)setBoundsSize:(NSSize)size;
- (void)setToolTip:(NSString *)text;
- (void)viewDidChangeBackingProperties;
- (void)setNeedsDisplay:(BOOL)needed;
- (void)setAccessibilityElement:(BOOL)flag;
@end
@interface NSWindow : NSResponder
- (instancetype)initWithContentRect:(NSRect)r styleMask:(NSUInteger)style backing:(NSUInteger)store defer:(BOOL)flag;
- (void)setReleasedWhenClosed:(BOOL)value;
- (void)setOpaque:(BOOL)value;
- (void)setBackgroundColor:(NSColor *)color;
- (void)setHasShadow:(BOOL)value;
- (void)setHidesOnDeactivate:(BOOL)value;
- (void)setIgnoresMouseEvents:(BOOL)value;
- (void)setMovable:(BOOL)value;
- (void)setRestorable:(BOOL)value;
- (void)setExcludedFromWindowsMenu:(BOOL)value;
- (void)setAnimationBehavior:(NSInteger)animation;
- (void)setCollectionBehavior:(NSUInteger)behavior;
- (void)setLevel:(NSInteger)level;
- (void)setContentView:(NSView *)view;
- (void)setAccessibilityElement:(BOOL)flag;
- (NSRect)frame;
- (void)setFrameOrigin:(NSPoint)origin;
- (void)setFrame:(NSRect)frame display:(BOOL)display animate:(BOOL)animate;
- (void)displayIfNeeded;
- (CGFloat)backingScaleFactor;
- (void)orderFrontRegardless;
- (void)orderOut:(id)sender;
- (BOOL)isVisible;
@end
@interface NSPanel : NSWindow @end
@interface NSMenuItem : NSObject
- (instancetype)initWithTitle:(NSString *)title action:(SEL)action keyEquivalent:(NSString *)key;
- (void)setTarget:(id)target;
- (void)setTitle:(NSString *)title;
@end
@interface NSMenu : NSObject
- (instancetype)initWithTitle:(NSString *)title;
- (void)setDelegate:(id)delegate;
- (void)addItem:(NSMenuItem *)item;
@end
@interface NSStatusBarButton : NSView
- (void)setImage:(NSImage *)icon;
- (void)setAccessibilityLabel:(NSString *)label;
@end
@interface NSStatusItem : NSObject
- (NSStatusBarButton *)button;
- (void)setMenu:(NSMenu *)menu;
@end
@interface NSStatusBar : NSObject
+ (instancetype)systemStatusBar;
- (NSStatusItem *)statusItemWithLength:(CGFloat)width;
@end
extern NSUInteger CGImageGetWidth(CGImageRef);
extern NSUInteger CGImageGetHeight(CGImageRef);
extern CGColorSpaceRef CGColorSpaceCreateDeviceRGB(void);
extern void CGColorSpaceRelease(CGColorSpaceRef);
extern CGContextRef CGBitmapContextCreate(void *, NSUInteger, NSUInteger, NSUInteger, NSUInteger, CGColorSpaceRef, unsigned);
extern void *CGBitmapContextGetData(CGContextRef);
extern NSUInteger CGBitmapContextGetBytesPerRow(CGContextRef);
extern NSUInteger CGBitmapContextGetWidth(CGContextRef);
extern NSUInteger CGBitmapContextGetHeight(CGContextRef);
extern void CGContextSetInterpolationQuality(CGContextRef, int);
extern void CGContextSetShouldAntialias(CGContextRef, BOOL);
extern void CGContextSetBlendMode(CGContextRef, int);
extern void CGContextDrawImage(CGContextRef, NSRect, CGImageRef);
extern void CGContextRelease(CGContextRef);
#endif
