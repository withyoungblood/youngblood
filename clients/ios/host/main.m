// Starts the app with Blood's view controller as its only screen.
#import <UIKit/UIKit.h>
#import "BloodViewController.h"

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end

@interface SceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic) UIWindow *window;
@end

@implementation AppDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)options {
    (void)app; (void)options;
    // SERVER in the Xcode project's build settings. A launch from Xcode can override it.
    NSString *server = [NSBundle.mainBundle objectForInfoDictionaryKey:@"YoungbloodServer"];
    if (server.length) setenv("YOUNGBLOOD_SERVER", server.UTF8String, 0);
    return YES;
}
@end

@implementation SceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    (void)session; (void)options;
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [BloodViewController new];
    [self.window makeKeyAndVisible];
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class)); }
}
