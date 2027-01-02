#import "FTModels.h"
#import <UIKit/UIKit.h>

extern NSString *const FTPlaylistChanged;       // object: the id of a playlist of the account that gained or lost a video

// A popover with the places a video can be kept in: this iPad, "Watch Later" and the playlists of the account.
// A tap puts the video in or takes it out. Several can be chosen, so it stays until the user taps outside.
@interface FTSaveTo : UITableViewController
// playlists: FTAccountList, nil when they are not known yet. The block is called after every change, and when they have arrived.
+ (void)askFrom:(UIView *)anchor item:(FTItem *)item playlists:(NSArray *)playlists changed:(void (^)(NSArray *playlists))block;
@end
