#import "FTUI.h"

// A piano key of the deck. It stays down with its lamp lit while its state is on.
@interface FTDeckKey : UIButton
@property (nonatomic) FTIcon icon;
@property (nonatomic, copy) NSString *label;
@property (nonatomic, copy) NSString *note;     // a number beside the icon
@property (nonatomic) BOOL on;
- (void)setCorners:(UIRectCorner)corners;       // those that lie in the corners of the well
+ (FTDeckKey *)icon:(FTIcon)icon label:(NSString *)label target:(id)target action:(SEL)action;
@end

// The dark panel under the player: the channel on the left, keys in a well on the right. Hidden keys leave no gap.
@interface FTDeck : UIView
@property (nonatomic, readonly) UIControl *channel;     // touches on the picture, name and line; disabled without a page to open
@property (nonatomic, copy) NSArray *keys;              // of FTDeckKey
@property (nonatomic) BOOL left;                        // the keys are on the left, the channel on the right
@property (nonatomic) BOOL alone;                       // nothing lies below it: rounded at the bottom too
+ (CGFloat)height;
- (void)showChannel:(NSString *)name avatar:(NSString *)url line:(NSString *)line;
@end
