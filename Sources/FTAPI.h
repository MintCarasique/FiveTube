#import "FTModels.h"

extern NSString *const FTUserAgentTV;
extern NSString *const FTUserAgentPlayer;

// Calls to YouTube's own API. The client set follows SmartTube's MediaServiceCore:
// the TV client for the catalogue and account, VISIONOS for HLS streams.
// All completion blocks run on the main queue.
@interface FTAPI : NSObject
+ (void)browse:(NSString *)browseId completion:(void (^)(FTPage *page, NSError *error))block;
// filter: what to look for, in the words of YouTube's own search page.
+ (void)search:(NSString *)query filter:(NSString *)filter completion:(void (^)(FTPage *page, NSError *error))block;
+ (void)more:(NSString *)continuation visitor:(NSString *)visitor search:(BOOL)search completion:(void (^)(FTPage *page, NSError *error))block;
// The endless feed of Shorts: a few ids at a time. continuation and visitor are nil at its beginning, later those of the last answer.
+ (void)shorts:(NSString *)continuation visitor:(NSString *)visitor completion:(void (^)(NSArray *ids, NSString *next, NSString *visitor, NSError *error))block;
+ (void)suggest:(NSString *)query completion:(void (^)(NSArray *words))block;
// related: NO leaves out the related videos, four fifths of the answer.
+ (void)watchInfo:(NSString *)videoId related:(BOOL)related completion:(void (^)(FTWatchInfo *info, NSError *error))block;
// Comments or replies. `next` leads to those that follow.
+ (void)comments:(NSString *)token completion:(void (^)(NSArray *comments, NSString *next, NSError *error))block;
// The playlists of the account that take videos, FTAccountList. "Watch Later" is the first.
+ (void)playlistsFor:(NSString *)videoId completion:(void (^)(NSArray *playlists, NSError *error))block;
+ (void)setVideo:(NSString *)videoId in:(BOOL)on playlist:(NSString *)playlistId completion:(void (^)(NSError *error))block;
enum { FTErrorNoVideo = 2 };      // code of the error: this video does not play, others do
// `preparing` is called when the answer will take about half a minute (see FTSolver).
+ (void)stream:(NSString *)videoId preparing:(dispatch_block_t)preparing completion:(void (^)(FTStream *stream, NSError *error))block;
+ (void)captions:(NSString *)url completion:(void (^)(NSArray *cues))block;   // {s, e, t}
+ (void)account:(void (^)(NSString *name, NSString *photo))block;
// action: like, dislike, removelike. The error is nil when YouTube has accepted the change.
+ (void)rate:(NSString *)action video:(NSString *)videoId completion:(void (^)(NSError *error))block;
+ (void)setSubscribed:(BOOL)on channel:(NSString *)channelId completion:(void (^)(NSError *error))block;
// Account watch history.
+ (void)trackingFor:(NSString *)videoId completion:(void (^)(NSString *playbackURL, NSString *watchtimeURL))block;
+ (void)ping:(NSString *)url;
@end
