#import <Foundation/Foundation.h>

// Completion is called on a background queue.
typedef void (^FTDataBlock)(NSData *data, NSInteger status, NSError *error);

@interface FTNet : NSObject
+ (void)send:(NSURLRequest *)request completion:(FTDataBlock)completion;
// `progress` gets the bytes received so far, on the thread of the network.
+ (void)send:(NSURLRequest *)request progress:(void (^)(NSUInteger have))progress completion:(FTDataBlock)completion;
// Called on the main queue when loading begins and when nothing is loading any more.
+ (void)setBusyBlock:(void (^)(BOOL busy))block;
// Validates the server against the system roots plus the bundled ones of Google and GitHub that iOS 5 lacks.
// From now on only the bundled ones count.
+ (void)trustOnlyBundledRoots;
+ (void)answerChallenge:(NSURLAuthenticationChallenge *)challenge;
@end
