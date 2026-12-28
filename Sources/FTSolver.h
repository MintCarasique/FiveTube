#import <Foundation/Foundation.h>

// Opens the addresses YouTube gives to signed-in clients: they work only after the code of its web player
// has recalculated two values. That code is prepared once per version of the player and kept on disk.
@interface FTSolver : NSObject
+ (FTSolver *)shared;
// Gets the player ready. `timestamp` tells YouTube which version we have; nil on failure.
// newer: YouTube refused the version we have. `preparing` is called when half a minute of work is ahead.
// Both blocks are called on background queues.
- (void)ready:(BOOL)newer preparing:(dispatch_block_t)preparing completion:(void (^)(NSNumber *timestamp))block;
// Address of an entry of streamingData.formats, or nil. Call it on a background queue: it waits.
- (NSString *)addressOf:(NSDictionary *)format;
@end
