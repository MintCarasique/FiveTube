#import <UIKit/UIKit.h>

// Materials of the interface: silver bars, stitched fabric, paper, glossy buttons.
// Everything is drawn once in code and cached, so scrolling only copies ready pictures.
@interface FTSkin : NSObject
+ (UIImage *)navBar;              // smooth silver, like the iPad's own bars
+ (UIImage *)glossBar;            // the black tab bar
+ (UIColor *)fabric;
+ (UIColor *)print;               // white photo paper
+ (UIImage *)card;                // a sheet of it with a shadow
+ (UIImage *)paper;               // sheet for texts
+ (UIImage *)bezel;               // frame around the video
+ (UIImage *)key:(int)tone pressed:(BOOL)pressed height:(CGFloat)height;   // tone: 0 steel, 1 red, 2 graphite
+ (UIImage *)segmentDivider;
+ (UIImage *)backButton:(BOOL)pressed;
+ (UIImage *)glow;                // lamp behind the selected tab
+ (UIImage *)track:(BOOL)filled;
+ (UIImage *)knob;
@end

// Text pressed into the surface it lies on.
UILabel *FTEngrave(UILabel *label, BOOL darkText);
