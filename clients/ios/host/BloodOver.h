#import <UIKit/UIKit.h>

@class NativeScreens;

@protocol BloodOverDelegate
/// The whole text, after each change.
- (void)overChangedText:(NSString *)text;
/// The person is done writing.
- (void)overEndedText;
/// `seconds` is `nil` for no date.
- (void)overPicked:(NSNumber *)seconds;
- (void)overClosedPicker;
/// UIKit was busy with another sheet, and can show this one now.
- (void)overIsReady;
@end

/// UIKit's text view and date picker, over the page that Blood draws. `over.blood` says when to show them.
@interface BloodOver : NSObject
@property(nonatomic, weak) id<BloodOverDelegate> delegate;
/// The text view while it is showing, for VoiceOver, and the field that it stands in for.
@property(nonatomic, readonly) UITextView *textView;
@property(nonatomic, readonly) uint64_t field;

/// The page's points become the points of `surface.superview`, where the text view goes.
- (instancetype)initWithSurface:(UIView *)surface;
/// Shows what `youngblood_over` wrote, or hides everything if it wrote nothing.
- (void)show:(NSData *)wire mayFocus:(BOOL)mayFocus;
@end

/// Shows what `youngblood_over` wrote, if that is about the screens. Only in apps that are built with NATIVE_SCREENS=YES.
void showScreens(NativeScreens *screens, NSData *wire);
