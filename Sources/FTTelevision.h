#import "FTUI.h"

// Where the parts of the television lie, counted from the corner of its cabinet.
typedef struct {
    CGSize size;
    CGRect tube, number, full, keys, plate, grille;
    CGPoint knob;
    CGFloat radius;
} FTSetPlan;
// From 800 on, the name lies under the tube, below that beside it. The tube is 9 to 16. rows: of keys, 1 or 2.
// left: the knob and the keys for the left hand.
FTSetPlan FTPlanSet(CGFloat height, int rows, BOOL left);

// The page with the cabinet on it: one opaque picture.
@interface FTSetView : UIView
- (void)place:(FTSetPlan)plan at:(CGPoint)origin;
@end

// The red number.
@interface FTNumberView : UIView
@property (nonatomic, copy) NSString *digits;
@end

// Turns without an end, with twelve clicks in a turn. A touch without turning is one click forward.
@interface FTKnob : UIControl
@property (nonatomic) NSInteger least, most;                    // how many clicks it goes back and forth from here
@property (nonatomic, copy) void (^turning)(NSInteger clicks);  // while the finger turns it
@property (nonatomic, copy) void (^released)(NSInteger clicks); // 0: turned back to where it was
@property (nonatomic, copy) NSString *value;                    // for VoiceOver
- (void)click:(NSInteger)clicks;                                // by itself, when the channel is changed in another way
@end

// The picture on the tube: the video goes under the noise and the green number.
@interface FTTube : UIView
@property (nonatomic, strong) UIView *video;
@property (nonatomic) BOOL square;                              // without the round corners of the tube
@property (nonatomic, copy) NSString *digits;
- (void)showNoise;
- (void)clear;                                                  // the picture shows through, the number goes a little later
- (void)clearAtOnce;                                            // a message is to be read
@end
