#import <Foundation/Foundation.h>

// A tiny HTTP server on 127.0.0.1 that AVPlayer reads HLS from.
// It is needed because the system player of iOS 5 chokes on YouTube's modern playlists (VP9 variants,
// unknown attributes, many audio tracks) and cannot be given extra root certificates.
// Media is passed through untouched: nothing is transcoded.
@interface FTProxy : NSObject
+ (FTProxy *)shared;
// Loads the YouTube master playlist. `heights` lists the qualities the iPad can play. Main queue.
- (void)open:(NSString *)master completion:(void (^)(NSArray *heights, NSError *error))block;
// The same for a single MP4 file with H.264 and AAC.
- (void)openFile:(NSString *)address height:(int)height;
// maxHeight 0 = automatic choice among all of them.
- (NSURL *)urlForHeight:(int)height;
- (void)ensureRunning;
@end
