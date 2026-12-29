#import "FTModels.h"
#import <UIKit/UIKit.h>

// The app's pages. Each tab holds them in a navigation controller; `heading` is the title in its bar and on back buttons.
@interface FTPageVC : UIViewController
@property (nonatomic, copy) NSString *heading;
- (void)openItem:(FTItem *)item;
@end

// A grid of videos: a feed, a channel, a playlist or a local list.
@interface FTFeedVC : FTPageVC
+ (FTFeedVC *)feed:(NSString *)browseId heading:(NSString *)heading;
+ (FTFeedVC *)home;
+ (FTFeedVC *)explore;        // music, games, news and sport behind a segmented control
+ (FTFeedVC *)subscriptions;
+ (FTFeedVC *)history;
+ (FTFeedVC *)saved;
@end

// Text attributes for labels pressed into metal (dark) or into a red key (white).
NSDictionary *FTTextLook(CGFloat size, BOOL white);

@interface FTSearchVC : FTPageVC
@end

extern NSString *const FTShortsChanged;     // the setting; loaded feeds are out of date then

@interface FTAccountVC : FTPageVC
- (void)signIn;
@end
