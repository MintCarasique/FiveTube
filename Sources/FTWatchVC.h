#import "FTModels.h"
#import <UIKit/UIKit.h>

// A video with its description and related videos. Pushed onto the navigation controller of its tab.
@interface FTWatchVC : UIViewController
- (id)initWithItem:(FTItem *)item;
@end
