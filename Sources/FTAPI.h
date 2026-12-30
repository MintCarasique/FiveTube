#import "FTModels.h"

extern NSString *const FTUserAgentTV;
extern NSString *const FTUserAgentPlayer;

// Calls to YouTube's own API. The client set follows SmartTube's MediaServiceCore:
// the TV client for the catalogue and account, VISIONOS for HLS streams.
// All completion blocks run on the main queue.
@interface FTAPI : NSObject
+ (void)browse:(NSString *)browseId completion:(void (^)(FTPage *page, NSError *error))block;
+ (void)search:(NSString *)query completion:(void (^)(FTPage *page, NSError *error))block;
+ (void)more:(NSString *)continuation visitor:(NSString *)visitor search:(BOOL)search completion:(void (^)(FTPage *page, NSError *error))block;
+ (void)suggest:(NSString *)query completion:(void (^)(NSArray *words))block;
+ (void)watchInfo:(NSString *)videoId completion:(void (^)(FTWatchInfo *info, NSError *error))block;
// Comments or replies. `next` leads to those that follow.
+ (void)comments:(NSString *)token completion:(void (^)(NSArray *comments, NSString *next, NSError *error))block;
// `preparing` is called when the answer will take about half a minute (see FTSolver).
+ (void)stream:(NSString *)videoId preparing:(dispatch_block_t)preparing completion:(void (^)(FTStream *stream, NSError *error))block;
+ (void)captions:(NSString *)url completion:(void (^)(NSArray *cues))block;   // {s, e, t}
+ (void)accountName:(void (^)(NSString *name))block;
// action: like, dislike, removelike. The error is nil when YouTube has accepted the change.
+ (void)rate:(NSString *)action video:(NSString *)videoId completion:(void (^)(NSError *error))block;
+ (void)setSubscribed:(BOOL)on channel:(NSString *)channelId completion:(void (^)(NSError *error))block;
// Account watch history.
+ (void)trackingFor:(NSString *)videoId completion:(void (^)(NSString *playbackURL, NSString *watchtimeURL))block;
+ (void)ping:(NSString *)url;
@end
