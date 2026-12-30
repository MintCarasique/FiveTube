#import "FTModels.h"

extern NSString *const FTQueueChanged;

// What plays by itself after the video on the screen: videos added by hand, or a playlist with them in between.
// Kept on the device. A video opened outside of the queue is a detour: it moves nothing.
@interface FTQueue : NSObject
+ (FTQueue *)shared;
@property (nonatomic, readonly) NSArray *items;         // FTItem: those played, the one that is on, those that wait
@property (nonatomic, readonly) NSInteger now;          // the number of the one that is on, -1 before the first
@property (nonatomic, readonly) NSArray *waiting;       // from the one that is on, unless it was watched to its end
@property (nonatomic, readonly) NSString *title;        // of the playlist
@property (nonatomic, readonly) BOOL unfinished;        // YouTube has more of the playlist
@property (nonatomic) BOOL shuffled, repeats;
@property (nonatomic, readonly) NSUInteger unseen;      // added since somebody looked at the queue
- (void)seen;

- (BOOL)waits:(NSString *)videoId;
- (void)add:(FTItem *)item playing:(FTItem *)playing;   // the video on the screen begins a new queue
- (void)remove:(NSString *)videoId;
- (void)moveFrom:(NSUInteger)from to:(NSUInteger)to;
- (void)clear;
// A playlist from one of its videos. Those added by hand stay, right after it.
- (void)playList:(FTPage *)page title:(NSString *)title from:(NSString *)videoId;
- (void)loadMore;

- (void)play:(NSString *)videoId;                       // this one is on now
- (void)finished:(NSString *)videoId;
- (FTItem *)nextAfter:(NSString *)videoId;              // for the page that shows this video; nil at the end
- (FTItem *)previousBefore:(NSString *)videoId;
@end
