// From Blood 0.0.23's pkg/ui/ios/BloodViewController.m. Copyright (c) 2026 Anomaly, MIT License:
// see LICENSE-Blood, beside this file.
//
// Changed for Youngblood, so compare with the original when Blood is updated:
// - a page keeps moving after the finger lifts (`coast`)
// - the keyboard's changes arrive as a selection and the words that replace it (`edited`)
// - an error in the Blood code closes the app (`stop`)
// - the keyboard doesn't learn or suggest passwords (`Secret`)
// - the Return key isn't labelled Done, because it can add a line (`returnKeyType`)
// - answers from the server arrive as events (`youngblood_send`, `deliver`), and so does its news (`WebLine`)
// - the keyboard fits what the field holds (`keyboardFor`)
// - text fields, headings and switches say what they are to VoiceOver (`a11yTraitsForNode`)
// - the page grows with the text size in Settings (`BloodPage`)
// - UIKit's own text view and date picker cover what Blood can't do (`BloodOver`)
// - a swipe from the left edge goes back (`goBack`)
// - SwiftUI shows every screen, unless the app is built without it (`NativeScreens`)
// - there are no snapshots, because the session is in the Keychain and the rest is on the server
#import "BloodViewController.h"
#import "BloodApp.h"
#import "BloodOver.h"
#ifdef YOUNGBLOOD_NATIVE_SCREENS_YES
#import "Screens.h"
#endif
#import "WebLine.h"
#import "ui_abi.h"
#import <QuartzCore/CAMetalLayer.h>

// HostEvent on the wire: points in sixteenths, time in monotonic ns.
enum { Tick = 1, Resize, Move, Down, Up, Scroll, Key };
// ui.ios.EV_SELECT: UTF-16 selection ends in a and b.
enum { Select = 256 };
// EV_ANSWERED in shell.blood.
enum { Answered = 4096 };
// EV_HEARD in shell.blood.
enum { Heard = 4103 };
// Bit 3 (8) is Blood's own. AtEnd is REQ_AT_END in shell.blood. Bits 5 to 7 are the keyboard, as KEYBOARD_SHIFT in shell.blood says.
enum { WantsFrame = 1, WantsKeyboard = 2, AtEnd = 4, Dragging = 16, KeyboardShift = 5 };
// The events in over.blood.
enum { OverText = 4097, OverEnded, OverPicked, OverClosed };
// EV_BACK in shell.blood.
enum { Back = 4101 };
// EV_ZONE in shell.blood.
enum { ZoneChanged = 4102 };
// EV_SHOWS_SCREENS and EV_USED in shell.blood.
enum { ShowsScreens = 4104, Used = 4105 };
// `keyboard_number` in shell.blood.
enum { KeyboardText = 0, KeyboardEmail, KeyboardPassword, KeyboardNumber };

@interface BloodSurface : UIView <UITextFieldDelegate, BloodOverDelegate>
@property(nonatomic) uint64_t handle;
@property(nonatomic) uint64_t field, mirrored;
@property(nonatomic, copy) NSString *fieldText;
@property(nonatomic) NSRange fieldSelection;
@property(nonatomic) UiMetal *renderer;
@property(nonatomic) uint32_t keyboard;
@property(nonatomic) BloodOver *over;
/// SwiftUI's screens, if the app is built with them.
@property(nonatomic) NativeScreens *screens;
@property(nonatomic) BOOL showsScreens;
/// How much room to give `youngblood_over`, so that one call is usually enough.
@property(nonatomic) uint64_t overRoom;
@property(nonatomic) CADisplayLink *link;
@property(nonatomic) UITextField *input;
@property(nonatomic) NSUInteger editorBytes;
@property(nonatomic) NSDictionary<NSNumber *, UIAccessibilityElement *> *elements;
@property(nonatomic) NSArray *ordered;
@property(nonatomic, weak) UITouch *finger;
@property(nonatomic) CGPoint origin, previous;
@property(nonatomic) BOOL dragging, controlDrag, wantsKeyboard, mirroring, replacing, suspended, zoneIsOld, retry, inFlight;
@property(nonatomic) CFTimeInterval movedAt, coastedAt;
@property(nonatomic) CGFloat speed;
/// The kind of each event that waits for the app, and its number.
@property(nonatomic) NSMutableArray<NSArray<NSNumber *> *> *answers;
/// Where to hear about changes, while someone is signed in.
@property(nonatomic) NSData *newsServer, *newsToken;
@property(nonatomic) WebLine *line;
@property(nonatomic) CGSize size;
@property(nonatomic) CGFloat scale;
/// How much larger than usual the page is, for the text size in Settings.
@property(nonatomic) CGFloat zoom;
- (BOOL)send:(uint32_t)kind mods:(uint32_t)mods a:(int32_t)a b:(int32_t)b text:(NSData *)text;
- (void)deliver;
- (void)openLine;
@end

@interface BloodElement : UIAccessibilityElement
@property(nonatomic) uint64_t node;
@property(nonatomic) BOOL isField;
@end

static UIAccessibilityTraits a11yTraitsForNode(const UiA11yNode *node) {
    UIAccessibilityTraits traits = UIAccessibilityTraitStaticText;
    if (node->role == UI_A11Y_ROLE_BUTTON || node->role == UI_A11Y_ROLE_SWITCH) {
        traits = UIAccessibilityTraitButton;
        if (node->role == UI_A11Y_ROLE_SWITCH) {
            if (@available(iOS 17.0, *)) {
                traits |= UIAccessibilityTraitToggleButton;
            }
        }
    }
    if (node->role == UI_A11Y_ROLE_HEADING) traits = UIAccessibilityTraitHeader;
    if (node->role == UI_A11Y_ROLE_TEXT_FIELD) traits = UIAccessibilityTraitNone;
    if (node->flags & UI_A11Y_FLAG_DISABLED) traits |= UIAccessibilityTraitNotEnabled;
    if (node->flags & (UI_A11Y_FLAG_SELECTED | UI_A11Y_FLAG_CHECKED)) traits |= UIAccessibilityTraitSelected;
    return traits;
}

@implementation BloodElement
- (BOOL)accessibilityActivate {
    if (self.accessibilityTraits & UIAccessibilityTraitNotEnabled) return NO;
    BloodSurface *surface = self.accessibilityContainer;
    if (surface.elements[@(_node)] != self) return NO;
    uint32_t action = _isField ? UI_A11Y_ACT_FOCUS : UI_A11Y_ACT_PRESS;
    if (!_isField && !(self.accessibilityTraits & UIAccessibilityTraitButton)) return NO;
    return [surface send:UI_EV_A11Y_ACTION mods:action a:(int32_t)_node b:(int32_t)(_node >> 32) text:nil];
}
@end

// Active synchronous borrows keyed by Blood handle (main thread only).
// Never interpret a Blood integer as a native pointer.
static NSMapTable<NSNumber *, BloodSurface *> *activeSurfaces(void) {
    static NSMapTable<NSNumber *, BloodSurface *> *table;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        table = [NSMapTable strongToWeakObjectsMapTable];
    });
    return table;
}

static BloodSurface *surface(uint64_t h) {
    if (!h || !NSThread.isMainThread) return nil;
    BloodSurface *s = [activeSurfaces() objectForKey:@(h)];
    return s && s.inFlight && s.handle == h ? s : nil;
}

float blood_ui_measure_text(uint64_t h, const uint8_t *p, uint64_t n, float pt, uint64_t weight,
                            const uint8_t *family, uint64_t len) {
    return ui_metal_measure_text(surface(h).renderer, p, n, pt, (uint32_t)weight, family, len);
}

uint64_t blood_ui_font_metrics(uint64_t h, float size_pt, uint64_t face, float *out, uint64_t out_cap) {
    BloodSurface *s = surface(h);
    if (!s || !s.renderer || !out || out_cap < 4u || face > UINT32_MAX) return 0;
    float m[4] = { 0 };
    if (!ui_metal_font_metrics(s.renderer, size_pt, (uint32_t)face, m)) return 0;
    memcpy(out, m, sizeof m);
    return 4;
}

uint64_t blood_ui_toggle_fullscreen(uint64_t h) { (void)h; return 0; }

uint64_t blood_ui_present_frame(uint64_t h, const QuadInst *q, uint64_t nq, const TriInst *tri, uint64_t nt,
    const IconRun *icons, uint64_t ni, const TextRun *runs, uint64_t nr, const uint8_t *bytes, uint64_t nb,
    const StrokeInst *lines, uint64_t nl, const ImageInst *images, uint64_t nm, const ClipRect *clips, uint64_t nc,
    uint64_t flags, uint64_t sidebar) {
    BloodSurface *s = surface(h);
    // Accept known PresentArgs.flags bits: active (0x1), frame kind (0x6), offscreen (0x8), sync tx (0x10).
    const uint64_t known_flags = 1uLL | 6uLL | (uint64_t)UI_PRESENT_OFFSCREEN | (uint64_t)UI_PRESENT_SYNC_TX;
    if (!s || (flags & ~known_flags) != 0uLL || sidebar || (nq | nt | ni | nr | nl | nc) > UINT32_MAX) return 0;
    bool offscreen = (flags & UI_PRESENT_OFFSCREEN) != 0uLL;
    bool sync_tx = ((flags & UI_PRESENT_SYNC_TX) != 0uLL) && [NSThread isMainThread];
    if (nm) NSLog(@"Blood iOS: image uploads unavailable");
    // Extend a solid root behind the safe area, using the same linear sRGB as Metal.
    if (!offscreen && nq && q[0].fill[3] == 1 && q[0].rect[2] >= s.size.width && q[0].rect[3] >= s.size.height) {
        CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceLinearSRGB);
        CGFloat rgba[] = {q[0].fill[0], q[0].fill[1], q[0].fill[2], 1};
        CGColorRef color = CGColorCreate(space, rgba);
        s.superview.superview.backgroundColor = [UIColor colorWithCGColor:color];
        CGColorRelease(color);
        CGColorSpaceRelease(space);
    }
    uint64_t dropped = ui_metal_dropped_frames(s.renderer);
    uint64_t us = ui_metal_render_frame(s.renderer, q, (uint32_t)nq, tri, (uint32_t)nt, icons, (uint32_t)ni,
        runs, (uint32_t)nr, bytes, nb, lines, (uint32_t)nl, images, (uint32_t)nm, clips, (uint32_t)nc,
        0, (sync_tx ? UI_METAL_FRAME_SYNC : 0u) | (offscreen ? UI_METAL_FRAME_OFFSCREEN : 0u));
    if (sync_tx) ui_metal_trace_sync_tx(s.renderer, 8u, false, 0uLL);
    s.retry = ui_metal_dropped_frames(s.renderer) != dropped;
    return us;
}

static NSString *span(const uint8_t *p, uint64_t n, uint32_t start, uint32_t size) {
    if (!size || start > n || size > n - start) return nil;
    return [[NSString alloc] initWithBytes:p + start length:size encoding:NSUTF8StringEncoding];
}

uint64_t blood_ui_a11y_update(uint64_t h, const UiA11yNode *nodes, uint64_t count,
    const uint64_t *removed, uint64_t removedCount, const uint8_t *p, uint64_t n, uint64_t focus, uint64_t focusChanged) {
    (void)removed; (void)focus; (void)focusChanged;
    BloodSurface *s = surface(h);
    // ui.ios.Surface.frame submits the full clipped visible() snapshot, so removed IDs are already absent from nodes.
    if (!s || count > UINT32_MAX || (count && !nodes) || (removedCount && !removed) || (n && !p)) return 0;
    // Focused single-line editor sync: a lone zero-area TextField pushed after visible(), never exposed to VoiceOver.
    BOOL editor = count == 1 && nodes[0].role == UI_A11Y_ROLE_TEXT_FIELD && nodes[0].w == 0.0f && nodes[0].h == 0.0f;
    if (editor) {
        s.field = nodes[0].id;
        s.fieldText = nodes[0].value_len ? (span(p, n, nodes[0].value_at, nodes[0].value_len) ?: @"") : @"";
        uint32_t lo = nodes[0].pos_in_set;
        uint32_t hi = nodes[0].set_size >= lo ? nodes[0].set_size : lo;
        s.fieldSelection = NSMakeRange(lo, hi - lo);
        return 1;
    }
    s.field = 0;
    s.fieldText = nil;
    s.fieldSelection = NSMakeRange(0, 0);
    NSArray *prevOrdered = s.ordered;
    BOOL layoutChanged = (prevOrdered == nil && count > 0) || (prevOrdered.count != count);
    NSMutableArray *ordered = [NSMutableArray arrayWithCapacity:(NSUInteger)count];
    NSMutableDictionary *next = [NSMutableDictionary dictionaryWithCapacity:(NSUInteger)count];
    for (uint64_t i = 0; i < count; i++) {
        const UiA11yNode *node = &nodes[i];
        NSNumber *key = @(node->id);
        BloodElement *existing = (BloodElement *)s.elements[key];
        BloodElement *e = existing ?: [[BloodElement alloc] initWithAccessibilityContainer:s];
        CGRect frame = CGRectMake(node->x, node->y, node->w, node->h);
        if (!layoutChanged && (!existing || prevOrdered[(NSUInteger)i] != e ||
            !CGRectEqualToRect(e.accessibilityFrameInContainerSpace, frame))) {
            layoutChanged = YES;
        }
        e.node = node->id;
        e.accessibilityLabel = span(p, n, node->label_at, node->label_len);
        e.accessibilityValue = span(p, n, node->value_at, node->value_len);
        e.accessibilityTraits = a11yTraitsForNode(node);
        e.isField = node->role == UI_A11Y_ROLE_TEXT_FIELD && !(node->flags & UI_A11Y_FLAG_READ_ONLY);
        e.accessibilityHint = e.isField ? @"Double tap to edit." : nil;
        e.accessibilityFrameInContainerSpace = frame;
        next[key] = e;
        [ordered addObject:e];
    }
    s.elements = next;
    s.ordered = ordered;
    if (layoutChanged) {
        UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, nil);
    }
    return 1;
}

uint64_t blood_ui_a11y_announce(uint64_t h, const uint8_t *p, uint64_t n, uint64_t polite) {
    BloodSurface *s = surface(h);
    if (!s || !p || !n || n > UINT32_MAX) return 0;
    NSString *msg = span(p, n, 0, (uint32_t)n);
    if (!msg.length) return 0;
    NSAttributedString *attr = [[NSAttributedString alloc]
        initWithString:msg
            attributes:@{UIAccessibilitySpeechAttributeQueueAnnouncement: @(polite != 0)}];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, attr);
    return 1;
}

uint64_t blood_ui_set_ime_cursor(uint64_t h, const UiImeCursor *cursor, uint64_t count) {
    BloodSurface *s = surface(h);
    if (!s || count != 1 || !cursor) return 0;
    if (cursor->active) {
        uint32_t lo = cursor->sel_start;
        uint32_t hi = cursor->sel_end >= lo ? cursor->sel_end : lo;
        s.fieldSelection = NSMakeRange(lo, hi - lo);
    }
    return 1;
}

// After an error in the Blood code, the app's state is lost and the screen would stay as it is for good.
// Closing the app lets people open it again, still signed in.
static void stop(const char *why) {
    NSLog(@"Blood stopped: %s", why ?: "");
    abort();
}

// Blood calls this from inside an event. The request waits for the server on another thread.
void youngblood_send(uint64_t handle, uint64_t job) {
    __weak BloodSurface *s = surface(handle);
    static NSOperationQueue *queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = [NSOperationQueue new];
        queue.qualityOfService = NSQualityOfServiceUserInitiated;
        queue.maxConcurrentOperationCount = 3; // the same as in the desktop app
    });
    [queue addOperationWithBlock:^{
        if (blood_thread_enter() != 0) stop("Blood can't run on this thread");
        uint64_t answer = youngblood_carry_out(job);
        if (!answer) stop(blood_last_trap_msg());
        blood_thread_leave();
        dispatch_async(dispatch_get_main_queue(), ^{
            BloodSurface *t = s;
            [t.answers addObject:@[@(Answered), @(answer)]];
            [t deliver];
        });
    }];
}

// Blood calls this from inside an event, when someone signs in or, without a token, when the session ends.
void youngblood_follow(uint64_t handle, const uint8_t *server, size_t serverLength, const uint8_t *token, size_t tokenLength) {
    BloodSurface *s = surface(handle);
    s.newsServer = [NSData dataWithBytes:server length:serverLength];
    s.newsToken = [NSData dataWithBytes:token length:tokenLength];
    [s openLine];
}

static int32_t fixed(CGFloat x) { return (int32_t)lrint(x * 16); }

@implementation BloodSurface
+ (Class)layerClass { return CAMetalLayer.class; }
- (BOOL)canBecomeFirstResponder { return YES; }

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _answers = [NSMutableArray array];
    _zoom = 1;
    _over = [[BloodOver alloc] initWithSurface:self];
    _over.delegate = self;
    // Only the system input session lives here. Blood paints the entire field.
    _input = [[UITextField alloc] initWithFrame:CGRectZero];
    _input.autocorrectionType = UITextAutocorrectionTypeNo;
    // Curly quotes in a password would stay hidden behind the bullets.
    _input.smartQuotesType = UITextSmartQuotesTypeNo;
    _input.smartDashesType = UITextSmartDashesTypeNo;
    _input.smartInsertDeleteType = UITextSmartInsertDeleteTypeNo;
    _input.spellCheckingType = UITextSpellCheckingTypeNo;
    _input.isAccessibilityElement = NO;
    _input.autocapitalizationType = UITextAutocapitalizationTypeSentences;
    _input.returnKeyType = UIReturnKeyDefault;
    _input.delegate = self;
    [self addSubview:_input];
    [self addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:self action:@selector(hover:)]];
    UIScreenEdgePanGestureRecognizer *edge = [[UIScreenEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(goBack:)];
    edge.edges = UIRectEdgeLeft;
    [self addGestureRecognizer:edge];
    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(edited:) name:UITextFieldTextDidChangeNotification object:_input];
    [nc addObserver:self selector:@selector(suspend:) name:UIApplicationWillResignActiveNotification object:nil];
    [nc addObserver:self selector:@selector(resume:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [nc addObserver:self selector:@selector(zoneChanged:) name:NSSystemTimeZoneDidChangeNotification object:nil];
    return self;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [_link invalidate];
    _link = nil;
    if (!self.window) { [self suspend:nil]; return; }
    _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
    _link.paused = YES;
    [_link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    [self resume:nil];
}

- (void)dealloc {
    [_line close];
    if (_handle) youngblood_close(_handle);
    if (_renderer) ui_metal_destroy(_renderer);
}

- (void)suspend:(NSNotification *)notification {
    (void)notification;
    _finger = nil;
    _controlDrag = NO;
    _dragging = NO;
    _suspended = YES;
    [self openLine]; // closes it
    _speed = 0;
    _link.paused = YES;
}

- (void)resume:(NSNotification *)notification {
    (void)notification;
    if (_suspended) {
        _suspended = NO;
        [self openLine];
    }
    _size = CGSizeZero;
    [self setNeedsLayout];
}

// A suspended page asks again when it is back.
- (void)zoneChanged:(NSNotification *)notification {
    (void)notification;
    _zoneIsOld = ![self send:ZoneChanged mods:0 a:0 b:0 text:nil];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size = CGSizeMake(floor(self.bounds.size.width), floor(self.bounds.size.height));
    CGFloat scale = self.window.screen.scale * _zoom;
    if (_suspended || !self.window || size.width < 1 || size.height < 1 || scale <= 0) return;
    if (_handle && _renderer && CGSizeEqualToSize(_size, size) && _scale == scale) return;
    _finger = nil;
    _controlDrag = NO;
    _dragging = NO;
    if (!_handle) {
        _handle = youngblood_open();
        if (!_handle) stop(blood_last_trap_msg());
    }
    if (!_renderer) {
        _renderer = ui_metal_create((__bridge void *)self.layer, size.width, size.height, scale, false);
        if (!_renderer) { NSLog(@"Cannot initialize Metal"); return; }
    } else {
        ui_metal_resize(_renderer, size.width, size.height, scale);
    }
    _size = size;
    _scale = scale;
    if (_screens && !_showsScreens) _showsScreens = [self send:ShowsScreens mods:0 a:0 b:0 text:nil];
    [self send:Resize mods:0 a:fixed(size.width) b:fixed(size.height) text:nil];
    if (_zoneIsOld) [self zoneChanged:nil];
    [self deliver];
}

// Listening starts with loading the page, so nothing is missed while the app is in the background.
- (void)openLine {
    [_line close];
    _line = nil;
    if (_suspended || !_newsToken.length) return;
    __weak BloodSurface *weak = self;
    _line = [[WebLine alloc] initWithServer:_newsServer token:_newsToken heard:^(uint64_t news) {
        [weak.answers addObject:@[@(Heard), @(news)]];
        [weak deliver];
    }];
}

// Answers that came while the app was in the background wait until it is back.
- (void)deliver {
    while (_answers.count) {
        uint32_t kind = _answers[0][0].unsignedIntValue;
        uint64_t answer = _answers[0][1].unsignedLongLongValue;
        if (![self send:kind mods:0 a:(int32_t)(uint32_t)answer b:(int32_t)(uint32_t)(answer >> 32) text:nil]) return;
        [_answers removeObjectAtIndex:0];
    }
}

- (void)tick:(CADisplayLink *)link {
    (void)link;
    if (_speed != 0) [self coast];
    [self send:_retry ? Resize : Tick mods:0 a:fixed(_size.width) b:fixed(_size.height) text:nil];
}

// Slows down like a UIScrollView with the normal deceleration rate.
- (void)coast {
    CFTimeInterval now = CACurrentMediaTime();
    double ms = MIN((now - _coastedAt) * 1000, 50);
    _coastedAt = now;
    double slowed = _speed * pow(UIScrollViewDecelerationRateNormal, ms);
    double moved = (_speed + slowed) / 2 * ms / 1000;
    _speed = fabs(slowed) < 20 ? 0 : slowed; // before `send`, which stops the page at its end
    [self send:Scroll mods:0 a:0 b:fixed(moved) text:nil];
}

- (NSRange)selection {
    NSString *current = _input.text ?: @"";
    UITextRange *r = _input.selectedTextRange;
    if (!r) return NSMakeRange(current.length, 0);
    NSInteger start = [_input offsetFromPosition:_input.beginningOfDocument toPosition:r.start];
    NSInteger len = [_input offsetFromPosition:r.start toPosition:r.end];
    if (start < 0) start = 0;
    if (len < 0) len = 0;
    NSUInteger uStart = MIN((NSUInteger)start, current.length);
    NSUInteger uLen = MIN((NSUInteger)len, current.length - uStart);
    return NSMakeRange(uStart, uLen);
}

// Mirrors Blood's focused field text and selection into the hidden UITextField.
- (void)mirror:(BOOL)edited {
    if (!_fieldText) return;
    BOOL switched = _mirrored != _field;
    if (!switched && _input.markedTextRange) return;
    NSString *current = _input.text ?: @"";
    NSRange at = _fieldSelection;
    if (edited && !switched) {
        // Keep UIKit's caret after an edit; if the app filtered the text, preserve distance from the end.
        at = [self selection];
        if (![current isEqualToString:_fieldText]) {
            NSUInteger tail = current.length >= NSMaxRange(at) ? current.length - NSMaxRange(at) : 0;
            at = NSMakeRange(_fieldText.length > tail ? _fieldText.length - tail : 0, 0);
        }
    }
    BOOL replaced = switched || ![current isEqualToString:_fieldText];
    if (replaced) _input.text = _fieldText;
    _mirrored = _field;
    NSUInteger n = _fieldText.length;
    NSUInteger start = MIN(at.location, n);
    NSUInteger end = MIN(NSMaxRange(at), n);
    NSRange clamped = NSMakeRange(start, end >= start ? end - start : 0);
    if (!replaced && NSEqualRanges(clamped, [self selection])) return;
    UITextPosition *a = [_input positionFromPosition:_input.beginningOfDocument offset:(NSInteger)clamped.location];
    UITextPosition *b = [_input positionFromPosition:_input.beginningOfDocument offset:(NSInteger)NSMaxRange(clamped)];
    if (a && b) _input.selectedTextRange = [_input textRangeFromPosition:a toPosition:b];
}

// Defers opening/closing the software keyboard while a touch is active so
// keyboardLayoutGuide resizes never cancel an in-flight button press or drag.
- (void)syncKeyboard:(BOOL)edited {
    if (_wantsKeyboard) {
        _mirroring = YES;
        if (_input.isFirstResponder) {
            [self mirror:edited];
        } else if (!_finger) {
            [self mirror:NO];
            if ([_input becomeFirstResponder]) [self mirror:NO];
        }
        _mirroring = NO;
    } else if (!_finger && (_input.isFirstResponder || _input.hasText || _mirrored)) {
        _mirroring = YES;
        if (_input.isFirstResponder) [_input resignFirstResponder];
        _input.text = @"";
        _mirrored = 0;
        _mirroring = NO;
    }
}

- (BOOL)send:(uint32_t)kind mods:(uint32_t)mods a:(int32_t)a b:(int32_t)b text:(NSData *)text {
    if (_suspended || !_renderer || !_handle || _inFlight || !NSThread.isMainThread) return NO;
    uint64_t handle = _handle;
    NSNumber *key = @(handle);
    NSMapTable<NSNumber *, BloodSurface *> *active = activeSurfaces();
    if ([active objectForKey:key]) return NO;
    _inFlight = YES;
    [active setObject:self forKey:key];
    uint32_t requests = youngblood_event(handle, kind, mods, a, b, (uint64_t)(CACurrentMediaTime() * 1e9),
                                        UIAccessibilityIsReduceMotionEnabled(), text.bytes, text.length);
    if ([active objectForKey:key] == self) [active removeObjectForKey:key];
    _inFlight = NO;
    if (blood_last_trap_code()) stop(blood_last_trap_msg());
    // Otherwise the next touch would stop a page that isn't moving, rather than press what is under it.
    if (kind == Scroll && !_finger && (requests & AtEnd)) _speed = 0;
    _link.paused = !_retry && !(requests & WantsFrame) && _speed == 0;
    if (kind == Down && _finger) _controlDrag = (requests & Dragging) != 0;
    else if (!_finger) _controlDrag = NO;
    _editorBytes = requests >> 8;
    _wantsKeyboard = (requests & WantsKeyboard) != 0;
    [self showOver];
    [self keyboardFor:requests >> KeyboardShift & 7];
    if (!_replacing) [self syncKeyboard:kind == UI_EV_COMMIT || kind == UI_EV_PREEDIT];
    return YES;
}

// What UIKit shows over the page. The page's own events never wait for it.
- (void)showOver {
    NSMutableData *wire = [NSMutableData dataWithLength:MAX(_overRoom, 1024)];
    uint64_t length = youngblood_over(_handle, wire.mutableBytes, wire.length);
    if (length > wire.length) { // it wrote nothing
        _overRoom = length + length / 4;
        wire.length = _overRoom;
        length = youngblood_over(_handle, wire.mutableBytes, wire.length);
    }
    if (blood_last_trap_code()) stop(blood_last_trap_msg());
    wire.length = length;
    [_over show:wire mayFocus:!_finger];
#ifdef YOUNGBLOOD_NATIVE_SCREENS_YES
    if (_screens) showScreens(_screens, wire);
#endif
}
- (void)overIsReady { if (_handle) [self showOver]; }
- (void)overChangedText:(NSString *)text {
    [self send:OverText mods:0 a:0 b:0 text:[text dataUsingEncoding:NSUTF8StringEncoding]];
}
- (void)overEndedText { [self send:OverEnded mods:0 a:0 b:0 text:nil]; }
- (void)overPicked:(NSNumber *)seconds {
    uint64_t at = (uint64_t)seconds.longLongValue;
    [self send:OverPicked mods:seconds != nil a:(int32_t)(uint32_t)at b:(int32_t)(uint32_t)(at >> 32) text:nil];
}
- (void)overClosedPicker { [self send:OverClosed mods:0 a:0 b:0 text:nil]; }

// VoiceOver reads the text view in place of the field that it covers.
- (NSArray *)accessibilityElements {
    UITextView *text = _over.textView;
    UIAccessibilityElement *covered = text ? _elements[@(_over.field)] : nil;
    if (!covered) return _ordered;
    NSMutableArray *all = [_ordered mutableCopy];
    [all replaceObjectAtIndex:[all indexOfObjectIdenticalTo:covered] withObject:text];
    return all;
}

- (void)keyboardFor:(uint32_t)keyboard {
    if (_keyboard == keyboard) return;
    _keyboard = keyboard;
    _mirroring = YES;
    _input.secureTextEntry = keyboard == KeyboardPassword;
    // The plain number keyboard has no minus sign.
    _input.keyboardType = keyboard == KeyboardEmail ? UIKeyboardTypeEmailAddress
        : keyboard == KeyboardNumber ? UIKeyboardTypeNumbersAndPunctuation : UIKeyboardTypeDefault;
    // Offers the passwords that the phone has saved.
    _input.textContentType = keyboard == KeyboardEmail ? UITextContentTypeUsername
        : keyboard == KeyboardPassword ? UITextContentTypePassword : nil;
    _input.autocapitalizationType = keyboard == KeyboardText ? UITextAutocapitalizationTypeSentences
        : UITextAutocapitalizationTypeNone;
    if (_input.isFirstResponder) [_input reloadInputViews];
    _mirroring = NO;
}

- (void)point:(uint32_t)kind at:(CGPoint)p {
    [self send:kind mods:0 a:fixed(p.x) b:fixed(p.y) text:nil];
}
- (void)hover:(UIHoverGestureRecognizer *)recognizer {
    if (!_finger) [self point:Move at:recognizer.state == UIGestureRecognizerStateEnded ? CGPointMake(-1, -1) : [recognizer locationInView:self]];
}
- (void)goBack:(UIScreenEdgePanGestureRecognizer *)edge {
    if (edge.state == UIGestureRecognizerStateEnded) [self send:Back mods:0 a:0 b:0 text:nil];
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    _finger = touches.anyObject;
    BOOL wasMoving = _speed != 0;
    _speed = 0;
    _movedAt = _finger.timestamp;
    _origin = _previous = [_finger locationInView:self];
    _dragging = _controlDrag = NO;
    [self point:Down at:_origin];
    if (!wasMoving) return;
    // This touch stops the page, and doesn't press what is under the finger.
    _dragging = YES;
    _controlDrag = NO;
    [self point:UI_EV_BLUR at:_origin];
}
- (void)track:(UITouch *)touch {
    CGPoint p = [touch locationInView:self];
    if (_controlDrag) {
        if (!CGPointEqualToPoint(p, _previous)) {
            _previous = p;
            [self point:Move at:p];
        }
        return;
    }
    if (!_dragging && hypot(p.x - _origin.x, p.y - _origin.y) > 7) {
        _dragging = YES;
        [self point:UI_EV_BLUR at:_origin];
    }
    if (_dragging) {
        // EV_SCROLL uses content-motion sign (+b moves content down, matching AppKit scrollingDeltaY).
        CFTimeInterval now = touch.timestamp; // moves can wait in a queue, and then arrive together
        CGFloat moved = p.y - _previous.y;
        if (moved != 0 && now > _movedAt) {
            _speed = 0.6 * moved / (now - _movedAt) + 0.4 * _speed;
            _speed = MAX(-8000, MIN(_speed, 8000));
            _movedAt = now;
        }
        [self send:Scroll mods:0 a:0 b:fixed(moved) text:nil];
        _previous = p;
    }
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    if (_finger && [touches containsObject:_finger]) [self track:_finger];
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    if (!_finger || ![touches containsObject:_finger]) return;
    UITouch *touch = _finger;
    [self track:touch];
    BOOL wasDragging = _dragging;
    _finger = nil;
    _controlDrag = NO;
    _dragging = NO;
    if (!wasDragging) { [self point:Up at:[touch locationInView:self]]; return; }
    // A finger that rested before it lifted leaves the page where it is.
    if (touch.timestamp - _movedAt > 0.1 || fabs(_speed) < 50) _speed = 0;
    _coastedAt = CACurrentMediaTime();
    if (_speed != 0) _link.paused = NO;
    [self syncKeyboard:NO];
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    if (!_finger || (touches && ![touches containsObject:_finger])) return;
    _finger = nil;
    _controlDrag = NO;
    _dragging = NO;
    _speed = 0;
    [self point:UI_EV_BLUR at:_origin];
}
- (BOOL)accessibilityScroll:(UIAccessibilityScrollDirection)direction {
    if (direction != UIAccessibilityScrollDirectionDown && direction != UIAccessibilityScrollDirectionUp) return NO;
    [self point:Move at:CGPointMake(_size.width / 2, _size.height / 2)];
    CGFloat delta = _size.height / 3 * (direction == UIAccessibilityScrollDirectionDown ? -1 : 1);
    [self send:Scroll mods:0 a:0 b:fixed(delta) text:nil];
    UIAccessibilityPostNotification(UIAccessibilityPageScrolledNotification, nil);
    return YES;
}
- (void)textFieldDidChangeSelection:(UITextField *)field {
    if (_mirroring || _inFlight || !_wantsKeyboard || _mirrored != _field || !_fieldText || field.markedTextRange) return;
    NSString *current = field.text ?: @"";
    if (![current isEqualToString:_fieldText]) return;
    NSRange r = [self selection];
    if (!NSEqualRanges(r, _fieldSelection)) {
        _fieldSelection = r;
        [self send:Select mods:0 a:(int32_t)r.location b:(int32_t)NSMaxRange(r) text:nil];
    }
}
- (void)edited:(NSNotification *)notification {
    (void)notification;
    if (_mirroring || !_wantsKeyboard) return;
    // Selects what the keyboard changed, and sends only the words that replace it. A password field shows
    // bullets, so its whole text would lose what was typed before.
    NSString *old = _fieldText ?: @"", *new = _input.text ?: @"";
    if ([old isEqualToString:new]) return;
    // The caret is after the change. Comparing the texts can't show which of several bullets was deleted.
    NSUInteger tail = new.length - MIN(NSMaxRange([self selection]), new.length);
    if (tail > old.length || ![[old substringFromIndex:old.length - tail] isEqualToString:[new substringFromIndex:new.length - tail]]) tail = 0;
    NSUInteger most = MIN(old.length, new.length) - tail, head = 0;
    while (head < most && [old characterAtIndex:head] == [new characterAtIndex:head]) head++;
    // Never splits an emoji.
    if (head < old.length) head = MIN(head, [old rangeOfComposedCharacterSequenceAtIndex:head].location);
    if (head < new.length) head = MIN(head, [new rangeOfComposedCharacterSequenceAtIndex:head].location);
    NSString *words = [new substringWithRange:NSMakeRange(head, new.length - tail - head)];
    _replacing = YES; // the keyboard's own text stays as it is until the words have arrived too
    [self send:Select mods:0 a:(int32_t)head b:(int32_t)(old.length - tail) text:nil];
    _replacing = NO;
    [self send:UI_EV_COMMIT mods:0 a:0 b:0 text:[words dataUsingEncoding:NSUTF8StringEncoding]];
    [self textFieldDidChangeSelection:_input];
}
- (BOOL)textField:(UITextField *)field shouldChangeCharactersInRange:(NSRange)range replacementString:(NSString *)replacement {
    NSString *current = field.text ?: @"";
    if (NSMaxRange(range) > current.length) return NO;
    NSString *value = [current stringByReplacingCharactersInRange:range withString:replacement];
    NSUInteger oldBytes = [current lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
    NSUInteger newBytes = [value lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
    return (newBytes <= _editorBytes || newBytes < oldBytes) &&
           [value rangeOfCharacterFromSet:NSCharacterSet.newlineCharacterSet].location == NSNotFound;
}
- (BOOL)textFieldShouldReturn:(UITextField *)field {
    if (!field.markedTextRange) [self send:Key mods:0 a:UI_KEY_ENTER b:0 text:nil];
    return NO;
}
- (void)pressesBegan:(NSSet<UIPress *> *)presses withEvent:(UIPressesEvent *)event {
    UIKey *key = presses.anyObject.key;
    if (key && (key.keyCode == UIKeyboardHIDUsageKeyboardEscape || key.keyCode == UIKeyboardHIDUsageKeyboardTab ||
                key.keyCode == UIKeyboardHIDUsageKeyboardReturnOrEnter)) {
        int code = key.keyCode == UIKeyboardHIDUsageKeyboardEscape ? UI_KEY_ESCAPE :
            key.keyCode == UIKeyboardHIDUsageKeyboardTab ? UI_KEY_TAB : UI_KEY_ENTER;
        [self send:Key mods:key.modifierFlags & UIKeyModifierShift ? 2 : 0 a:code b:0 text:nil];
    } else [super pressesBegan:presses withEvent:event];
}
@end

// Holds the surface. Blood's text has fixed sizes, so with larger text in Settings the surface gets fewer points and
// is drawn larger, like a web page that is zoomed in. Touches and VoiceOver follow, because it is a view transform.
@interface BloodPage : UIView
@property(nonatomic) BloodSurface *surface;
@end

@implementation BloodPage
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat zoom = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody] scaledValueForValue:16 compatibleWithTraitCollection:self.traitCollection] / 16;
    zoom = MAX(1, MIN(zoom, 1.6)); // beyond that, a form has too little room beside the keyboard
    CGSize size = self.bounds.size;
    _surface.transform = CGAffineTransformIdentity;
    _surface.zoom = zoom;
    _surface.bounds = CGRectMake(0, 0, size.width / zoom, size.height / zoom);
    _surface.center = CGPointMake(size.width / 2, size.height / 2);
    _surface.transform = CGAffineTransformMakeScale(zoom, zoom);
    [_surface setNeedsLayout];
}
@end

@implementation BloodViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    BloodPage *page = [BloodPage new];
    page.surface = [[BloodSurface alloc] initWithFrame:CGRectZero];
    [page addSubview:page.surface];
    page.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:page];
    [page registerForTraitChanges:@[UITraitPreferredContentSizeCategory.class] withAction:@selector(setNeedsLayout)];
#ifdef YOUNGBLOOD_NATIVE_SCREENS_YES
    __weak BloodSurface *surface = page.surface;
    // ACCENT and BUTTON in draw.blood.
    UIColor *accent = [UIColor colorWithRed:1 green:0x4b / 255.0 blue:0x45 / 255.0 alpha:1];
    UIColor *button = [UIColor colorWithRed:0xd4 / 255.0 green:0x2a / 255.0 blue:0x25 / 255.0 alpha:1];
    NativeScreens *screens = [[NativeScreens alloc] initWithAccent:accent button:button use:^(NSString *key, NSString *value) {
        NSString *text = [NSString stringWithFormat:@"%@\n%@", key, value];
        [surface send:Used mods:0 a:0 b:0 text:[text dataUsingEncoding:NSUTF8StringEncoding]];
    }];
    page.surface.screens = screens;
    [self addChildViewController:screens.controller];
    screens.controller.view.frame = self.view.bounds;
    screens.controller.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:screens.controller.view];
    [screens.controller didMoveToParentViewController:self];
#endif
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [page.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [page.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [page.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [page.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor]
    ]];
}
@end
