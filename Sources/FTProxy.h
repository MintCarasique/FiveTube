#import <Foundation/Foundation.h>

// A tiny HTTP server on 127.0.0.1 that AVPlayer reads HLS from.
// It is needed because the system player of iOS 5 chokes on YouTube's modern playlists (VP9 variants,
// unknown attributes, many audio tracks) and cannot be given extra root certificates.
// Media is passed through untouched or repacked (remux.h): nothing is transcoded.
@interface FTProxy : NSObject
+ (FTProxy *)shared;
// Loads the YouTube master playlist. `heights` lists the qualities the iPad can play. Main queue.
- (void)open:(NSString *)master completion:(void (^)(NSArray *heights, NSError *error))block;
// The same for fragmented MP4 files, H.264 of several heights and AAC. Dictionaries with the keys address,
// codecs, width, height (0 for a sound), bitrate, index (where the index of the file ends). Returns the heights.
// Sounds also have the keys of `sounds`, and may have a format for FTSolver in place of the address.
- (NSArray *)openParts:(NSArray *)parts;
// The languages of the open video: {id, language, name, original}. Dubbed videos have several, in YouTube's order.
@property (nonatomic, readonly) NSArray *sounds;
// The id of the one that urlForHeight: plays from now on; nil or an unknown one = the original.
@property (nonatomic, copy) NSString *sound;
- (void)chooseUsualSound;          // the dub in the language chosen last time (default "sound"), else the original
+ (BOOL)canPlayWidth:(int)w height:(int)h fps:(double)fps;
// The same for a single MP4 file with H.264 and AAC.
- (void)openFile:(NSString *)address height:(int)height;
// maxHeight 0 = automatic choice among all of them.
- (NSURL *)urlForHeight:(int)height;
// The true length of the open video: the system player gets a longer one, which begins again there.
// 0 = not known yet, a live stream or a single file.
@property (readonly) double lap;
- (void)ensureRunning;
// Gives out a file until the app ends. Returns its address.
- (NSString *)serve:(NSData *)data as:(NSString *)name;
@end
