#import "FTModels.h"

extern NSString *const FTStoreChanged;

// Everything kept on the device: history, saved videos, subscriptions made without an account.
@interface FTStore : NSObject
+ (FTStore *)shared;
- (void)flush;                     // waits until everything is on disk
@property (nonatomic, readonly) NSArray *history, *saved, *channels;   // FTItem
- (void)watched:(FTItem *)item position:(double)position length:(double)length;
- (double)positionFor:(NSString *)videoId;
- (void)clearHistory;
- (void)forget:(NSString *)videoId;                  // takes one video out of the history
- (BOOL)isSaved:(NSString *)videoId;
- (void)toggleSaved:(FTItem *)item;
- (BOOL)isSubscribed:(NSString *)channelId;
- (void)toggleChannel:(FTItem *)channel;
- (void)refreshChannel:(NSString *)channelId title:(NSString *)title thumb:(NSString *)thumb;   // from its own page
- (NSArray *)recentSearches;
- (void)addSearch:(NSString *)query;
@end
