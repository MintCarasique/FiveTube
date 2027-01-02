#import "FTModels.h"
#import <UIKit/UIKit.h>

// What can be done with a video: rate it, save it, subscribe to its channel. The state changes at once; YouTube's refusal takes it back.
@interface FTActions : NSObject
@property (nonatomic, strong) FTItem *item;
@property (nonatomic, strong) FTStream *stream;         // nil until they are loaded
@property (nonatomic, strong) FTWatchInfo *info;
@property (nonatomic, copy) dispatch_block_t changed;   // the keys have to be shown anew
@property (nonatomic, readonly) NSString *channelId;
@property (nonatomic, readonly) FTItem *channelItem;
@property (nonatomic, readonly) BOOL subscribed, liked, disliked, saved;
- (void)subscribe;
- (void)like;
- (void)dislike;
// Without an account it is kept on this iPad; with one a popover from the key asks where.
- (void)saveFrom:(UIView *)key;
- (void)loadPlaylists;          // those it is in, so that "saved" is right before anybody asks
// The history of the account: that playing began, and up to where it went.
- (void)began;
- (void)watched:(double)position of:(double)length;
@end
