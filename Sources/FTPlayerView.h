#import <UIKit/UIKit.h>

@class FTPlayerView, FTItem;
@protocol FTPlayerViewDelegate <NSObject>
- (void)playerDidTapFullscreen:(FTPlayerView *)player;
- (void)playerDidTapQuality:(FTPlayerView *)player;
- (void)playerDidTapCaptions:(FTPlayerView *)player;
- (void)playerDidTapSound:(FTPlayerView *)player;
- (void)playerDidFinish:(FTPlayerView *)player;
- (void)playerDidTapRetry:(FTPlayerView *)player;
- (void)player:(FTPlayerView *)player showsControls:(BOOL)shown;
@optional
- (void)playerDidTapNext:(FTPlayerView *)player;           // or the seconds of the offer are over
- (void)playerDidTapPrevious:(FTPlayerView *)player;
- (void)playerDidStart:(FTPlayerView *)player;     // its first picture moves
- (void)playerDidFail:(FTPlayerView *)player;      // it shows why
@end

// AVPlayer with its own controls.
@interface FTPlayerView : UIView
@property (nonatomic, weak) id<FTPlayerViewDelegate> delegate;
@property (nonatomic, readonly) double position, length;
@property (nonatomic) double knownLength;          // from YouTube; without it the stream is asked
@property (nonatomic) BOOL live;
@property (nonatomic) BOOL fullscreen;
@property (nonatomic) BOOL bare;                   // plays in a circle; only a paused one shows a control. Touches are left to its owner
@property (nonatomic) BOOL hasCaptions;
@property (nonatomic) BOOL hasSounds;              // more than one language
@property (nonatomic) BOOL hasQualities;           // the list of qualities is known
@property (nonatomic) BOOL hasNext, hasPrevious;    // keys for the queue; both are shown when there is either
@property (nonatomic, readonly) FTItem *offered;    // see offer:
@property (nonatomic, strong) NSArray *chapters;   // FTChapter: marks beside the slider, and their names while it is dragged
@property (nonatomic, strong) NSArray *cues;       // subtitles, nil when off
@property (nonatomic, readonly) BOOL playing;
@property (nonatomic, readonly) UIView *qualityButton, *captionsButton, *soundButton;
- (void)load:(NSURL *)url at:(double)seconds;
- (void)offer:(FTItem *)next;                      // in place of the bar: it plays in ten seconds, unless something else is touched. nil takes it back
- (void)waiting;                                   // spinner while the address is being found
- (void)waitingFor:(NSString *)reason;             // the same with a line of text
- (void)fail:(NSString *)message;
- (void)play;
- (void)pause;
- (void)toggle;
- (void)stop;
- (void)hideSoon;                                  // the controls, unless paused
// A page plays with sound and keeps the screen on, until it stops or another page plays.
+ (void)pagePlays:(id)page;
+ (void)pageStopped:(id)page;
- (void)detachPicture:(BOOL)detach;                // sound goes on while the screen is off
@end
