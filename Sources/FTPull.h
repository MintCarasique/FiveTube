#import <UIKit/UIKit.h>

// Pull the page down to refresh it. It lies above the first row of a table. While the page is pulled, a seam is stitched
// from the middle to the edges and the arrow turns with the finger; when the seam is complete, the arrow lights up.
@interface FTPull : UIView
- (id)initWithTable:(UITableView *)table action:(void (^)(void))block;
@property (nonatomic) BOOL enabled;                 // off: the table moves as if this were not here
@property (nonatomic, readonly) BOOL running;       // held open since the finger let go
- (void)scrolled;                                   // from scrollViewDidScroll:
- (void)released;                                   // from scrollViewDidEndDragging:willDecelerate:
- (void)close:(BOOL)animated;                       // the page has been refreshed, or left
@end
