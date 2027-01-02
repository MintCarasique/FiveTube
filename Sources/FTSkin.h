#import <UIKit/UIKit.h>

// Materials of the interface: silver bars, stitched fabric, paper, glossy buttons.
// Everything is drawn once in code and cached, so scrolling only copies ready pictures.
@interface FTSkin : NSObject
+ (UIImage *)navBar;              // smooth silver, like the iPad's own bars
+ (UIImage *)barShade;            // falls from it on the page, 4 high
+ (UIImage *)glossBar;            // the black tab bar
+ (UIColor *)fabric;
+ (UIColor *)print;               // white photo paper
+ (UIImage *)card;                // a sheet of it with a shadow
+ (UIImage *)pressedCard:(CGRect)frame bare:(BOOL)bare;     // lies over a card pushed into the fabric; bare keeps what is around it
+ (void)drawPocketIn:(CGRect)r;   // a place for a card sewn into the fabric
+ (UIImage *)gloss;               // on the upper half of a photo
+ (UIImage *)groove:(BOOL)filled; // how much has been watched, printed on the card: 5 high and a lit edge below
+ (UIImage *)paper;               // sheet for texts
+ (void)drawPrintAround:(CGRect)picture;    // a small square photo: 3 of white border and its shadow
+ (UIImage *)tape;                // a paper tape as high as you like, with 10 points of shadow on either side
+ (UIImage *)hole;                // 10 across, with the fabric seen through it
+ (UIImage *)slot:(BOOL)tape;     // the slot it comes out of, 30 high; the tape begins 14 from its ends and 12 from its top
+ (UIImage *)bezel;               // frame around the video
+ (UIImage *)key:(int)tone pressed:(BOOL)pressed height:(CGFloat)height;   // tone: 0 steel, 1 red, 2 graphite
// The deck under the player. Its panel is 66 high and 4 of shade follow, or nothing when it stands alone.
+ (UIImage *)deck:(BOOL)alone;
+ (UIImage *)well;                // the hole its keys sit in, 50 high and a lit edge below
+ (UIImage *)deckKey:(int)state corners:(UIRectCorner)outer;    // 0 up, 1 down, 2 held down by a finger; 44 high
+ (UIImage *)lamp:(BOOL)lit;
+ (UIImage *)window;              // around the picture of the channel, 2 wide
// The television of Shorts. Everything but its picture and its keys is drawn into one view.
+ (void)drawCabinetIn:(CGRect)r;
+ (void)drawTubeAround:(CGRect)picture;                     // the black frame, 11 wide
+ (void)drawRecessIn:(CGRect)r;                             // dark glass or a well for keys
+ (void)drawGrilleIn:(CGRect)r;
+ (void)drawDialAt:(CGPoint)center radius:(CGFloat)r;       // the knob without its pointer, and 12 marks around it
+ (UIImage *)pointer:(CGFloat)r;                            // it turns on the dial; as big as the dial
+ (UIImage *)tubeCorner:(int)corner;                        // 22 across, laid over a square picture: 0 top left, 1 top right, 2 bottom left, 3 bottom right
+ (void)drawDigits:(NSString *)digits in:(CGRect)r;         // red, each 28 by 42, from the right
+ (NSArray *)noise;                                         // five pictures of a channel without a signal
// A segment is a key 30 high with 7 clear points above and below: the control takes touches over 44.
+ (UIImage *)segment:(BOOL)on pressed:(BOOL)pressed;
+ (UIImage *)segmentDivider;
+ (UIImage *)backButton:(BOOL)pressed;
+ (UIImage *)glow;                // lamp behind the selected tab
+ (UIImage *)track:(BOOL)filled;
+ (UIImage *)knob;
+ (void)drawMarkAt:(CGPoint)center size:(CGSize)size;     // the beginning of a chapter
+ (UIImage *)rulerGlass;        // a rim 4 wide around a hole, with a shadow of 12 on all sides
+ (UIImage *)rulerArrow;
+ (UIImage *)rulerFloor;
+ (UIImage *)rulerGroove:(BOOL)filled;
+ (void)drawFlagAt:(CGPoint)top height:(CGFloat)height lit:(BOOL)lit;       // the beginning of a chapter on the ruler
@end

// Text pressed into the surface it lies on.
UILabel *FTEngrave(UILabel *label, BOOL darkText);
