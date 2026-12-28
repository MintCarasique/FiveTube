#import <Foundation/Foundation.h>

// Completion is called on a background queue.
typedef void (^FTDataBlock)(NSData *data, NSInteger status, NSError *error);

@interface FTNet : NSObject
+ (void)send:(NSURLRequest *)request completion:(FTDataBlock)completion;
// Validates the server against the system roots plus the bundled Google roots that iOS 5 lacks.
+ (void)answerChallenge:(NSURLAuthenticationChallenge *)challenge;
@end
