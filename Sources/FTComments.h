#import <UIKit/UIKit.h>

// The comments of a video, read only. A touch opens a long one in full, together with its replies.
@interface FTCommentsView : UIView
// nil when the video has no comments or their address is not known yet; `message` says why.
- (void)open:(NSString *)token message:(NSString *)message;
@end
