// The whole iPhone side. `NativeScreens` is from native_screens, and shows what the Blood code describes with SwiftUI.
#import <UIKit/UIKit.h>
#import "BloodApp.h"
#import "Screens.h"

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end
@implementation AppDelegate
@end

// After an error in the Blood code, the app's state is lost.
static void check(void) {
    if (!blood_last_trap_code()) return;
    NSLog(@"Blood stopped: %s", blood_last_trap_msg());
    abort();
}

@interface SceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic) UIWindow *window;
@end

@implementation SceneDelegate {
    uint64_t _app;
    NativeScreens *_screens;
}

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    _app = checklist_open();
    check();
    __weak SceneDelegate *weak = self;
    _screens = [[NativeScreens alloc] initWithUse:^(NSString *key, NSString *value) { [weak use:key value:value]; }];
    [self show];
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = _screens.controller;
    [self.window makeKeyAndVisible];
}

- (void)use:(NSString *)key value:(NSString *)value {
    NSData *k = [key dataUsingEncoding:NSUTF8StringEncoding], *v = [value dataUsingEncoding:NSUTF8StringEncoding];
    checklist_use(_app, k.bytes, k.length, v.bytes, v.length);
    check();
    [self show];
}

- (void)show {
    NSMutableData *json = [NSMutableData dataWithLength:checklist_read(_app, NULL, 0)];
    check();
    checklist_read(_app, json.mutableBytes, json.length);
    check();
    [_screens show:json];
}

- (void)sceneDidDisconnect:(UIScene *)scene { checklist_close(_app); }
@end

int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class)); }
}
