#import "BloodOver.h"
#ifdef YOUNGBLOOD_NATIVE_SCREENS_YES
// Older apps have a build-blood that doesn't copy this from native_screens.
#import "Screens.h"
#endif

// The layout that over.blood writes, in little-endian like every iPhone.
typedef struct {
    uint32_t kind, flags;
    uint64_t field;
    int64_t seconds;
    float text[4], clip[4];
    float ink[4], paper[4]; // linear RGBA
    float size;
    uint32_t labelLength;
} OverHead;
_Static_assert(sizeof(OverHead) == 96, "over.blood writes 96 bytes before the label");
enum { ShowsText = 1, ShowsDate = 2, ShowsDescribed = 3 };
enum { HasDate = 1, MayBeEmpty = 2 };

static UIColor *color(const float rgba[4]) {
    CGFloat parts[] = {rgba[0], rgba[1], rgba[2], rgba[3]};
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceLinearSRGB);
    CGColorRef made = CGColorCreate(space, parts);
    UIColor *result = [UIColor colorWithCGColor:made];
    CGColorRelease(made);
    CGColorSpaceRelease(space);
    return result;
}

static CGRect rect(const float r[4]) { return CGRectMake(r[0], r[1], r[2], r[3]); }

#ifdef YOUNGBLOOD_NATIVE_SCREENS_YES
void showScreens(NativeScreens *screens, NSData *wire) {
    OverHead head = {0};
    if (wire.length >= sizeof head) memcpy(&head, wire.bytes, sizeof head);
    if (head.kind == ShowsDescribed) [screens show:[wire subdataWithRange:NSMakeRange(sizeof head, wire.length - sizeof head)]];
}
#endif

@interface BloodOver () <UITextViewDelegate, UIAdaptivePresentationControllerDelegate>
@end

@implementation BloodOver {
    __weak UIView *_surface;
    UIView *_window; // cuts the text view off where the page scrolls out of sight
    UITextView *_text;
    BOOL _hiding;
    UINavigationController *_sheet;
    UIDatePicker *_picker;
}

- (instancetype)initWithSurface:(UIView *)surface {
    if ((self = [super init])) _surface = surface;
    return self;
}

- (UITextView *)textView { return _field ? _text : nil; }

- (void)show:(NSData *)wire mayFocus:(BOOL)mayFocus {
    OverHead head = {0};
    NSString *label = @"", *value = @"";
    if (wire.length >= sizeof head) {
        memcpy(&head, wire.bytes, sizeof head);
        NSUInteger rest = wire.length - sizeof head;
        NSUInteger length = MIN((NSUInteger)head.labelLength, rest);
        const uint8_t *words = (const uint8_t *)wire.bytes + sizeof head;
        label = [[NSString alloc] initWithBytes:words length:length encoding:NSUTF8StringEncoding] ?: @"";
        value = [[NSString alloc] initWithBytes:words + length length:rest - length encoding:NSUTF8StringEncoding] ?: @"";
    }
    if (head.kind == ShowsText) [self showText:&head label:label value:value mayFocus:mayFocus]; else [self hideText];
    if (head.kind == ShowsDate) [self showPicker:&head label:label]; else [self hidePicker];
}

// The text view.

- (void)makeText {
    _window = [UIView new];
    _window.clipsToBounds = YES;
    _text = [UITextView new];
    _text.delegate = self;
    _text.textContainerInset = UIEdgeInsetsZero;
    _text.textContainer.lineFragmentPadding = 0;
    // The Return key adds a line here, so the keyboard needs another way to close.
    UIToolbar *bar = [[UIToolbar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
    bar.items = @[
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:NULL],
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(endText)],
    ];
    [bar sizeToFit];
    _text.inputAccessoryView = bar;
    [_window addSubview:_text];
}

- (void)showText:(const OverHead *)head label:(NSString *)label value:(NSString *)value mayFocus:(BOOL)mayFocus {
    UIView *surface = _surface, *page = surface.superview;
    if (!page) return;
    if (!_text) [self makeText];
    if (_window.superview != page) [page addSubview:_window];
    BOOL isNew = _field != head->field;
    _field = head->field;

    CGRect at = [surface convertRect:rect(head->text) toView:page];
    CGRect shown = [surface convertRect:rect(head->clip) toView:page];
    CGFloat zoom = head->text[2] > 0 ? at.size.width / head->text[2] : 1;
    if (!CGRectEqualToRect(_window.frame, shown)) _window.frame = shown;
    at = CGRectOffset(at, -shown.origin.x, -shown.origin.y);
    if (!CGRectEqualToRect(_text.frame, at)) _text.frame = at;
    if (_text.font.pointSize != head->size * zoom) _text.font = [UIFont systemFontOfSize:head->size * zoom];
    _text.textColor = _text.tintColor = color(head->ink);
    _text.backgroundColor = _window.backgroundColor = color(head->paper);
    _text.accessibilityLabel = label;
    // The keyboard can still be putting a character together, and replacing the text would end that.
    if (isNew || (!_text.markedTextRange && ![_text.text isEqualToString:value])) {
        NSRange selected = _text.selectedRange;
        _text.text = value;
        NSUInteger end = _text.text.length;
        _text.selectedRange = isNew ? NSMakeRange(end, 0) : NSMakeRange(MIN(selected.location, end), 0);
    }
    if (!_text.isFirstResponder && mayFocus) [_text becomeFirstResponder];
}

- (void)hideText {
    if (!_field) return;
    _field = 0;
    _hiding = YES;
    if (_text.isFirstResponder) [_text resignFirstResponder];
    _hiding = NO;
    [_window removeFromSuperview];
    _text.text = @"";
}

- (void)endText { [_text resignFirstResponder]; }

- (void)textViewDidChange:(UITextView *)view {
    if (_field) [_delegate overChangedText:view.text];
}

- (void)textViewDidEndEditing:(UITextView *)view {
    (void)view;
    if (!_hiding && _field) [_delegate overEndedText];
}

// The date picker. It uses the phone's own time zone and calendar.

- (UIViewController *)host {
    return _surface.window.rootViewController;
}

- (void)showPicker:(const OverHead *)head label:(NSString *)label {
    if (_sheet) return;
    UIViewController *host = self.host;
    if (!host || host.presentedViewController) return; // `hidePicker` calls back once the last one is gone
    UIViewController *page = [UIViewController new];
    page.title = label;
    page.view.backgroundColor = UIColor.systemBackgroundColor;
    page.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancelDate)];
    page.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(pickDate)];

    _picker = [UIDatePicker new];
    _picker.datePickerMode = UIDatePickerModeDateAndTime;
    _picker.preferredDatePickerStyle = UIDatePickerStyleInline;
    if (head->flags & HasDate) _picker.date = [NSDate dateWithTimeIntervalSince1970:head->seconds];
    UIStackView *parts = [[UIStackView alloc] initWithArrangedSubviews:@[_picker]];
    parts.axis = UILayoutConstraintAxisVertical;
    parts.spacing = 12;
    if ((head->flags & MayBeEmpty) && (head->flags & HasDate)) {
        UIButton *none = [UIButton buttonWithType:UIButtonTypeSystem];
        [none setTitle:@"Remove date" forState:UIControlStateNormal];
        none.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        [none.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
        [none addTarget:self action:@selector(removeDate) forControlEvents:UIControlEventTouchUpInside];
        [parts addArrangedSubview:none];
    }
    parts.translatesAutoresizingMaskIntoConstraints = NO;
    // Scrolls, because the calendar is taller than a small phone in landscape or with large text.
    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:parts];
    [page.view addSubview:scroll];
    UILayoutGuide *safe = page.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [parts.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:8],
        [parts.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-8],
        [parts.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:16],
        [parts.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-16],
        [parts.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32],
    ]];
    _sheet = [[UINavigationController alloc] initWithRootViewController:page];
    _sheet.presentationController.delegate = self;
    [host presentViewController:_sheet animated:YES completion:nil];
}

- (void)hidePicker {
    if (!_sheet) return;
    UINavigationController *sheet = _sheet;
    _sheet = nil;
    _picker = nil;
    __weak BloodOver *weak = self;
    [sheet dismissViewControllerAnimated:YES completion:^{ [weak.delegate overIsReady]; }];
}

// The minutes are what people choose. A picker that started at the current time also has its seconds.
- (void)pickDate { [_delegate overPicked:@((int64_t)floor(_picker.date.timeIntervalSince1970 / 60) * 60)]; }
- (void)removeDate { [_delegate overPicked:nil]; }
- (void)cancelDate { [_delegate overClosedPicker]; }

// The sheet was swiped away, so it is gone already.
- (void)presentationControllerDidDismiss:(UIPresentationController *)controller {
    if (controller.presentedViewController != _sheet) return;
    _sheet = nil;
    _picker = nil;
    [_delegate overClosedPicker];
}
@end
