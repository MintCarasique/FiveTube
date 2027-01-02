#import "FTModels.h"
#import <UIKit/UIKit.h>

// The slider of the player. Marks behind it show where chapters begin, and the knob sticks to them for a moment.
// A finger that rests brings up a glass ruler above the knob; while it is there the same movement leads much less far.
@interface FTTimeSlider : UISlider
@property (nonatomic) double length;                    // in seconds; without it nothing can be marked
@property (nonatomic, strong) NSArray *chapters;        // FTChapter
@property (nonatomic, weak) UIView *stage;              // where the ruler appears
@property (nonatomic, readonly) double time;            // where the knob leads while it is dragged
@property (nonatomic, readonly) FTChapter *chapter;     // the one at that time
@property (nonatomic, readonly) CGFloat place;          // the middle of the knob
@property (nonatomic, readonly) BOOL magnified;
+ (CGFloat)rulerHeight;                                 // with its arrow
@end
