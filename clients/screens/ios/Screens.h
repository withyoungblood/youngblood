#import <UIKit/UIKit.h>

/// Every screen in SwiftUI, from Screens.swift, which an app compiles as the module NativeScreens.
@interface NativeScreens : NSObject
@property(nonatomic, readonly) UIViewController *controller;
/// `use` gets the key of what the person used, and what that holds now.
/// The controls are in the system's blue.
- (instancetype)initWithUse:(void (^)(NSString *key, NSString *value))use;
/// The controls are in the app's `accent`, and `button` is behind the white words of the main button.
- (instancetype)initWithAccent:(UIColor *)accent button:(UIColor *)button use:(void (^)(NSString *key, NSString *value))use;
/// Shows what `Screens.json` in the Blood code wrote.
- (void)show:(NSData *)json;
@end
