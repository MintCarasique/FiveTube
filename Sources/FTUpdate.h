#import <Foundation/Foundation.h>

extern NSString *const FTUpdateChanged;

// Looks for a new version on GitHub and installs it. A FiveTube from the .deb is replaced by the program `update`
// beside it (Updater/update.m). One from the .ipa is offered to iOS itself, which asks and installs it.
@interface FTUpdate : NSObject
+ (FTUpdate *)shared;
@property (nonatomic, readonly) NSString *installed;     // version of this app
@property (nonatomic, readonly) NSString *offered;       // a newer version, nil if none is known
@property (nonatomic, readonly) NSString *status;        // a sentence about the last check by hand
@property (nonatomic, readonly) BOOL checking;
@property (nonatomic) BOOL automatic;                    // once a day, on at first
- (void)checkDaily;
- (void)check;
- (void)offer;                                           // asks whether to install it
@end
