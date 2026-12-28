#import "FTModels.h"

extern NSString *const FTStoreChanged;

// Everything kept on the device: history, saved videos, subscriptions made without an account.
@interface FTStore : NSObject
+ (FTStore *)shared;
@property (nonatomic, readonly) NSArray *history, *saved, *channels;   // FTItem
- (void)watched:(FTItem *)item position:(double)position length:(double)length;
- (double)positionFor:(NSString *)videoId;
- (void)clearHistory;
- (BOOL)isSaved:(NSString *)videoId;
- (void)toggleSaved:(FTItem *)item;
- (BOOL)isSubscribed:(NSString *)channelId;
- (void)toggleChannel:(FTItem *)channel;
- (NSArray *)recentSearches;
- (void)addSearch:(NSString *)query;
@end
