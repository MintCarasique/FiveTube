#import "FTModels.h"
#import <UIKit/UIKit.h>

// The app's pages. Each tab holds them in a navigation controller; `heading` is the title in its bar and on back buttons.
@interface FTPageVC : UIViewController
@property (nonatomic, copy) NSString *heading;
- (void)openItem:(FTItem *)item;
@end

// A grid of videos: a feed, a channel, a playlist or a local list. Its bar has the search field on the right.
// On the left are the account, on the first page of a tab, and "Refresh".
@interface FTFeedVC : FTPageVC
+ (FTFeedVC *)feed:(NSString *)browseId heading:(NSString *)heading;
+ (FTFeedVC *)home;
+ (FTFeedVC *)explore;        // music, games, news and sport behind a segmented control
+ (FTFeedVC *)subscriptions;
+ (FTFeedVC *)library;        // history and saved videos
+ (FTFeedVC *)results:(NSString *)query;
@end

// Text attributes for labels pressed into metal (dark) or into a red key (white).
NSDictionary *FTTextLook(CGFloat size, BOOL white);
UISegmentedControl *FTSegments(NSArray *titles, id target, SEL action);

extern NSString *const FTShortsChanged;     // the setting; loaded feeds are out of date then

// Opens in a window over the page.
@interface FTAccountVC : FTPageVC
+ (FTAccountVC *)showFrom:(UIViewController *)page;
- (void)signIn;
@end
