#import <Foundation/Foundation.h>

// A tiny HTTP server on 127.0.0.1 that AVPlayer reads HLS from.
// It is needed because the system player of iOS 5 chokes on YouTube's modern playlists (VP9 variants,
// unknown attributes, many audio tracks) and cannot be given extra root certificates.
// Media is passed through untouched or repacked (remux.h): nothing is transcoded.
@interface FTProxy : NSObject
+ (FTProxy *)shared;
// Loads the YouTube master playlist. `heights` lists the qualities the iPad can play. Main queue.
- (void)open:(NSString *)master completion:(void (^)(NSArray *heights, NSError *error))block;
// The same for fragmented MP4 files, H.264 of several heights and one AAC. Dictionaries with the keys address,
// codecs, width, height (0 for the sound), bitrate, index (where the index of the file ends). Returns the heights.
- (NSArray *)openParts:(NSArray *)parts;
+ (BOOL)canPlayWidth:(int)w height:(int)h fps:(double)fps;
// The same for a single MP4 file with H.264 and AAC.
- (void)openFile:(NSString *)address height:(int)height;
// maxHeight 0 = automatic choice among all of them.
- (NSURL *)urlForHeight:(int)height;
- (void)ensureRunning;
@end
