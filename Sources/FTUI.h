#import "FTModels.h"
#import <UIKit/UIKit.h>

typedef enum {
    FTIconNone, FTIconPlay, FTIconPause, FTIconForward, FTIconRewind, FTIconExpand, FTIconShrink, FTIconGear, FTIconCaptions, FTIconSound,
    FTIconHome, FTIconHeart, FTIconMusic, FTIconGame, FTIconNews, FTIconBall, FTIconBookmark, FTIconPerson, FTIconLike, FTIconDislike, FTIconExplore, FTIconRefresh, FTIconTV, FTIconComment,
    FTIconNext, FTIconPrevious, FTIconEnqueue, FTIconQueued, FTIconCog
} FTIcon;

void FTDrawIcon(FTIcon icon, CGRect box, UIColor *color);

// Ready pictures and texts of cards. Everything slow happens off the main thread.
@interface FTImages : NSObject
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

// A video, channel or playlist: two opaque pictures, drawn in the background, on the paper that the cell provides.
@interface FTCard : UIControl
@property (nonatomic, strong) FTItem *item;
@property (nonatomic) BOOL horizontal;  // picture on the left, text on the right
+ (CGFloat)heightForWidth:(CGFloat)width;
@end

// Only the picture of a video, for rows and bars that write their own texts. Touches go through it.
@interface FTThumb : FTCard
@end

// An empty place in the grid with the key "More". The whole place takes the touch.
@interface FTPocket : UIControl
@property (nonatomic, strong) FTShelf *shelf;
- (void)update;                         // after the shelf began or finished loading
@end

@interface FTCardCell : UITableViewCell
@property (nonatomic, readonly) FTPocket *pocket;       // the one shown now
- (void)setItems:(NSArray *)items columns:(NSUInteger)columns horizontal:(BOOL)horizontal target:(id)target action:(SEL)action;
// Call after setItems: the pocket takes the place behind the last card.
- (void)showPocket:(FTShelf *)shelf target:(id)target action:(SEL)action;
// Prepares rows (arrays of items) that are about to scroll in.
+ (void)expect:(NSArray *)rows size:(CGSize)size columns:(NSUInteger)columns horizontal:(BOOL)horizontal;
@end

@interface FTHeaderCell : UITableViewCell
@property (nonatomic, copy) NSString *title;
@property (nonatomic) BOOL plain;       // a line about the page: small, without the seam
// The channel of the page: its avatar, name and the line about it.
- (void)showChannel:(NSString *)name avatar:(NSString *)url line:(NSString *)line;
@end

// Choices in a system popover, confirmations in a system action sheet. Both point at the control that opened them.
@interface FTMenu : NSObject
+ (void)showFrom:(UIView *)anchor title:(NSString *)title options:(NSArray *)options selected:(NSInteger)selected
          choose:(void (^)(NSInteger index))block closed:(void (^)(void))closed;
// The same popover around a list of its own, which says when its number of rows changes.
+ (void)showFrom:(UIView *)anchor page:(UITableViewController *)page rows:(NSUInteger)rows closed:(void (^)(void))closed;
+ (void)fit:(UITableViewController *)page rows:(NSUInteger)rows;
// Plain buttons by number; -1 is the red one below them.
+ (void)askFrom:(UIView *)anchor title:(NSString *)title buttons:(NSArray *)buttons destructive:(NSString *)destructive choose:(void (^)(NSInteger index))block;
+ (void)confirmFrom:(UIView *)anchor title:(NSString *)title button:(NSString *)button action:(void (^)(void))block;
@end

// A plain message with one button, for an action that failed.
void FTTell(NSString *title, NSString *text);

UIImage *FTIconImage(FTIcon icon, CGFloat side, UIColor *color);
UILabel *FTLabel(CGFloat size, BOOL bold, UIColor *color);
UITableView *FTTable(id owner, CGRect frame);

// The square picture of a person or a channel, loaded by itself. Its print is drawn by the view underneath.
@interface FTAvatar : UIImageView
@property (nonatomic, copy) NSString *url;
@end

// The stitched line under a heading.
@interface FTSeam : UIView
@end
