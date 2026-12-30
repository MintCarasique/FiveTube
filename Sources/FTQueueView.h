#import "FTModels.h"
#import <UIKit/UIKit.h>

// The queue on a sheet of paper: what plays, what waits and when it begins. The keys for its order lie below.
@interface FTQueueView : UIView
@property (nonatomic, copy) void (^choose)(FTItem *item);
// The page tells what it plays. While it stands still nobody knows when the next one begins.
- (void)playing:(NSString *)videoId position:(double)position length:(double)length paused:(BOOL)paused;
- (void)showPlaying;                // scrolls to it
// Touch and hold: into the queue or out of it, and what the page itself can do with the video.
+ (void)askFrom:(UIView *)card item:(FTItem *)item playing:(FTItem *)playing removal:(NSString *)removal action:(void (^)(void))block;
@end
