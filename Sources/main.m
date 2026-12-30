#import "FTAuth.h"
#import "FTCore.h"
#import "FTFeedVC.h"
#import "FTNet.h"
#import "FTQueue.h"
#import "FTShortsVC.h"
#import "FTSkin.h"
#import "FTStore.h"
#import "FTUI.h"
#import "FTUpdate.h"

#pragma mark Tabs

// Its class marks the bars that get the silver look: bars inside popovers keep the system's own.
@interface FTNav : UINavigationController
@end
@implementation FTNav
- (void)viewDidLoad {
    [super viewDidLoad];
    UIImageView *shade = [[UIImageView alloc] initWithImage:[FTSkin barShade]];
    CGSize bar = self.navigationBar.bounds.size;
    shade.frame = CGRectMake(0, bar.height, bar.width, 4);
    shade.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    [self.navigationBar addSubview:shade];
}
@end

@interface FTTabs : UITabBarController
@end
@implementation FTTabs { FTNav *_shorts; }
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
    UIViewController *pages[] = {[FTFeedVC home], [FTFeedVC explore], [FTFeedVC subscriptions], [FTFeedVC library]};
    NSString *titles[] = {FTStr(@"Home"), FTStr(@"Explore"), FTStr(@"Subscriptions"), FTStr(@"Library")};
    FTIcon icons[] = {FTIconHome, FTIconExplore, FTIconHeart, FTIconBookmark};
    NSMutableArray *a = [NSMutableArray array];
    for (int i = 0; i < 4; i++) [a addObject:[self tab:pages[i] title:titles[i] icon:icons[i]]];
    self.viewControllers = a;
    [self shortsChanged];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(shortsChanged) name:FTShortsChanged object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(queueChanged) name:FTQueueChanged object:nil];
    [self queueChanged];
}
// How many videos were added since the queue was last looked at.
- (void)queueChanged {
    NSUInteger n = [FTQueue shared].unseen;
    [[[self.viewControllers lastObject] tabBarItem] setBadgeValue:n ? [NSString stringWithFormat:@"%d", (int)n] : nil];
}
- (FTNav *)tab:(UIViewController *)page title:(NSString *)title icon:(FTIcon)icon {
    FTNav *n = [[FTNav alloc] initWithRootViewController:page];
    n.tabBarItem = [[UITabBarItem alloc] initWithTitle:title image:FTIconImage(icon, 28, [UIColor whiteColor]) tag:0];
    return n;
}
// The setting brings the tab in the middle and takes it away.
- (void)shortsChanged {
    BOOL show = [[NSUserDefaults standardUserDefaults] boolForKey:@"showShorts"];
    if (show == (_shorts != nil)) return;
    UIViewController *now = self.selectedViewController;
    NSMutableArray *a = [NSMutableArray arrayWithArray:self.viewControllers];
    if (show) [a insertObject:_shorts = [self tab:[[FTShortsVC alloc] init] title:FTStr(@"Shorts") icon:FTIconTV] atIndex:2];
    else { [a removeObject:_shorts]; _shorts = nil; }
    self.viewControllers = a;
    if ([a containsObject:now]) self.selectedViewController = now;
}
@end

#pragma mark Application

@interface FTAppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation FTAppDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)options {
    [NSURLCache setSharedURLCache:[[NSURLCache alloc] initWithMemoryCapacity:512 * 1024 diskCapacity:20 * 1024 * 1024 diskPath:@"FiveTube"]];
    [FTNet setBusyBlock:^(BOOL busy) { app.networkActivityIndicatorVisible = busy; }];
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
    [UIView animateWithDuration:0.4 delay:0 options:UIViewAnimationOptionAllowUserInteraction
                     animations:^{ splash.alpha = 0; } completion:^(BOOL finished) { [splash removeFromSuperview]; }];
}
- (void)applicationDidBecomeActive:(UIApplication *)app {
    // Not among the first requests: the home page goes first.
    [NSObject cancelPreviousPerformRequestsWithTarget:[FTUpdate shared] selector:@selector(checkDaily) object:nil];
    [[FTUpdate shared] performSelector:@selector(checkDaily) withObject:nil afterDelay:8];
}
- (void)applicationDidReceiveMemoryWarning:(UIApplication *)app {
    [FTImages purge];
    [[NSURLCache sharedURLCache] removeAllCachedResponses];
}
@end

int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"FTAppDelegate"); }
}
