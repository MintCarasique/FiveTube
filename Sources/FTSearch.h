#import <UIKit/UIKit.h>

// The search field in the right corner of a navigation bar. Recent searches and suggestions open in a popover below it.
extern const CGFloat kSearchWidth;
@interface FTSearchBox : UIView
@property (nonatomic) CGFloat width;             // kSearchWidth unless there is no room
- (id)initWithAction:(void (^)(NSString *query))block;
// What the field shows when nobody is typing: the query on the page of its results, nothing elsewhere.
@property (nonatomic, copy) NSString *query;
@property (nonatomic, copy) void (^left)(void);     // called when typing is over, with a search or without
- (void)leave;
@end
