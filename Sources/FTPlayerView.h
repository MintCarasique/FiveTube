#import <UIKit/UIKit.h>

@class FTPlayerView;
@protocol FTPlayerViewDelegate <NSObject>
- (void)playerDidTapFullscreen:(FTPlayerView *)player;
- (void)playerDidTapQuality:(FTPlayerView *)player;
- (void)playerDidTapCaptions:(FTPlayerView *)player;
- (void)playerDidTapSound:(FTPlayerView *)player;
- (void)playerDidFinish:(FTPlayerView *)player;
- (void)playerDidTapRetry:(FTPlayerView *)player;
- (void)player:(FTPlayerView *)player showsControls:(BOOL)shown;
@end

// AVPlayer with its own controls.
@interface FTPlayerView : UIView
@property (nonatomic, weak) id<FTPlayerViewDelegate> delegate;
@property (nonatomic, readonly) double position, length;
@property (nonatomic) double knownLength;          // from YouTube; without it the stream is asked
@property (nonatomic) BOOL live;
@property (nonatomic) BOOL fullscreen;
@property (nonatomic) BOOL hasCaptions;
@property (nonatomic) BOOL hasSounds;              // more than one language
@property (nonatomic) BOOL hasQualities;           // the list of qualities is known
@property (nonatomic, strong) NSArray *cues;       // subtitles, nil when off
@property (nonatomic, readonly) BOOL playing;
@property (nonatomic, readonly) UIView *qualityButton, *captionsButton, *soundButton;
- (void)load:(NSURL *)url at:(double)seconds;
- (void)waiting;                                   // spinner while the address is being found
- (void)waitingFor:(NSString *)reason;             // the same with a line of text
- (void)fail:(NSString *)message;
- (void)play;
- (void)pause;
- (void)toggle;
- (void)stop;
- (void)hideSoon;                                  // the controls, unless paused
- (void)detachPicture:(BOOL)detach;                // sound goes on while the screen is off
@end
