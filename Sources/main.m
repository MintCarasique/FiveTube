#import "FTAuth.h"
#import "FTCore.h"
#import "FTFeedVC.h"
#import "FTSkin.h"
#import "FTStore.h"
#import "FTUI.h"

#pragma mark Tabs

// Its class marks the bars that get the silver look: bars inside popovers keep the system's own.
@interface FTNav : UINavigationController
@end
@implementation FTNav
@end

@interface FTTabs : UITabBarController
@end
@implementation FTTabs
- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)o { return YES; }

// On iOS 5 the pictures are exactly as high as the bars. The simulator's bars are higher, there they stretch.
static UIImage *FTBarImage(UIImage *i) {
#if TARGET_OS_SIMULATOR
    return [i stretchableImageWithLeftCapWidth:0 topCapHeight:0];
#endif
    return i;
}

+ (void)dress {
    UINavigationBar *bar = [UINavigationBar appearanceWhenContainedIn:[FTNav class], nil];
    [bar setBackgroundImage:FTBarImage([FTSkin navBar]) forBarMetrics:UIBarMetricsDefault];
    [bar setTitleTextAttributes:FTTextLook(20, NO)];
    UIBarButtonItem *key = [UIBarButtonItem appearanceWhenContainedIn:[FTNav class], nil];
    [key setBackgroundImage:[FTSkin key:0 pressed:NO height:30] forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
    [key setBackgroundImage:[FTSkin key:0 pressed:YES height:30] forState:UIControlStateHighlighted barMetrics:UIBarMetricsDefault];
    [key setBackButtonBackgroundImage:[FTSkin backButton:NO] forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
    [key setBackButtonBackgroundImage:[FTSkin backButton:YES] forState:UIControlStateHighlighted barMetrics:UIBarMetricsDefault];
    [key setTitleTextAttributes:FTTextLook(12, NO) forState:UIControlStateNormal];
    UITabBar *tabs = [UITabBar appearance];
    tabs.backgroundImage = FTBarImage([FTSkin glossBar]);
    tabs.selectionIndicatorImage = [FTSkin glow];
    tabs.selectedImageTintColor = [FTTheme accent];
#if TARGET_OS_SIMULATOR
    tabs.unselectedItemTintColor = [UIColor colorWithWhite:0.72f alpha:1];     // iOS 5 draws these grey by itself
#endif
}

- (void)fill {
    UIViewController *pages[] = {[FTFeedVC home], [FTFeedVC explore], [FTFeedVC subscriptions], [FTFeedVC history], [FTFeedVC saved],
                                 [[FTSearchVC alloc] init], [[FTAccountVC alloc] init]};
    NSString *titles[] = {FTStr(@"Home"), FTStr(@"Explore"), FTStr(@"Subscriptions"), FTStr(@"History"), FTStr(@"Saved"), FTStr(@"Search"), FTStr(@"Account")};
    FTIcon icons[] = {FTIconHome, FTIconExplore, FTIconHeart, FTIconClock, FTIconBookmark, FTIconSearch, FTIconPerson};
    NSMutableArray *a = [NSMutableArray array];
    for (int i = 0; i < 7; i++) {       // the iPad guidelines advise no more than seven
        FTNav *n = [[FTNav alloc] initWithRootViewController:pages[i]];
        n.tabBarItem = [[UITabBarItem alloc] initWithTitle:titles[i] image:FTIconImage(icons[i], 28, [UIColor whiteColor]) tag:i];
        [a addObject:n];
    }
    self.viewControllers = a;
}
@end

#pragma mark Application

@interface FTAppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation FTAppDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)options {
    [NSURLCache setSharedURLCache:[[NSURLCache alloc] initWithMemoryCapacity:512 * 1024 diskCapacity:20 * 1024 * 1024 diskPath:@"FiveTube"]];
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    self.window.backgroundColor = [UIColor blackColor];
    [FTTabs dress];
    FTTabs *tabs = [[FTTabs alloc] init];
    [tabs fill];
    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
    [self fadeSplashFrom:tabs.view];
    return YES;
}

// Continues the launch image over the first screen and lets it melt away.
- (void)fadeSplashFrom:(UIView *)view {
    BOOL wide = view.bounds.size.width > view.bounds.size.height;
    NSString *path = [[NSBundle mainBundle] pathForResource:wide ? @"Default-Landscape~ipad" : @"Default-Portrait~ipad" ofType:@"png"];
    UIImageView *splash = [[UIImageView alloc] initWithImage:[UIImage imageWithContentsOfFile:path]];
    splash.frame = view.bounds;
    splash.contentMode = UIViewContentModeScaleAspectFill;
    splash.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    splash.clipsToBounds = YES;
    [view addSubview:splash];
    [UIView animateWithDuration:0.4 delay:0.8 options:UIViewAnimationOptionAllowUserInteraction
                     animations:^{ splash.alpha = 0; } completion:^(BOOL finished) { [splash removeFromSuperview]; }];
}
- (void)applicationDidReceiveMemoryWarning:(UIApplication *)app {
    [FTImages purge];
    [[NSURLCache sharedURLCache] removeAllCachedResponses];
}
@end

int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"FTAppDelegate"); }
}
