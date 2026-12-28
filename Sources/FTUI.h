#import "FTModels.h"
#import <UIKit/UIKit.h>

typedef enum {
    FTIconNone, FTIconPlay, FTIconPause, FTIconForward, FTIconRewind, FTIconExpand, FTIconShrink, FTIconGear, FTIconCaptions,
    FTIconHome, FTIconSearch, FTIconHeart, FTIconClock, FTIconMusic, FTIconGame, FTIconNews, FTIconBall, FTIconBookmark, FTIconPerson, FTIconLike, FTIconDislike, FTIconExplore
} FTIcon;

void FTDrawIcon(FTIcon icon, CGRect box, UIColor *color);

// Thumbnails: decoded off the main thread at display size, few kept in memory.
@interface FTImages : NSObject
+ (UIImage *)cached:(NSString *)url size:(CGSize)size;
+ (void)load:(NSString *)url size:(CGSize)size completion:(void (^)(UIImage *image))block;
+ (void)purge;
@end

// A system button with one of the app's glossy keys as its background.
@interface FTButton : UIButton
@property (nonatomic) FTIcon icon;
@property (nonatomic, copy) NSString *label;
@property (nonatomic) BOOL on;         // red: a state such as "subscribed"
@property (nonatomic) BOOL filled;     // glossy key; otherwise a bare white icon
+ (FTButton *)icon:(FTIcon)icon label:(NSString *)label target:(id)target action:(SEL)action;
- (CGFloat)fittingWidth;
@end

// A video, channel or playlist. Draws itself into one opaque layer: the A4 scrolls that smoothly.
@interface FTCard : UIControl
@property (nonatomic, strong) FTItem *item;
@property (nonatomic) BOOL horizontal;  // picture on the left, text on the right
+ (CGFloat)heightForWidth:(CGFloat)width;
@end

@interface FTCardCell : UITableViewCell
- (void)setItems:(NSArray *)items columns:(NSUInteger)columns horizontal:(BOOL)horizontal target:(id)target action:(SEL)action;
@end

@interface FTHeaderCell : UITableViewCell
@property (nonatomic, strong) UILabel *label;
@end

// Choices in a system popover, confirmations in a system action sheet. Both point at the control that opened them.
@interface FTMenu : NSObject
+ (void)showFrom:(UIView *)anchor title:(NSString *)title options:(NSArray *)options selected:(NSInteger)selected
          choose:(void (^)(NSInteger index))block closed:(void (^)(void))closed;
+ (void)confirmFrom:(UIView *)anchor title:(NSString *)title button:(NSString *)button action:(void (^)(void))block;
@end

UIImage *FTIconImage(FTIcon icon, CGFloat side, UIColor *color);
UILabel *FTLabel(CGFloat size, BOOL bold, UIColor *color);
UITableView *FTTable(id owner, CGRect frame);
