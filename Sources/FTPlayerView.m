#import "FTPlayerView.h"
#import "FTCore.h"
#import "FTProxy.h"
#import "FTSkin.h"
#import "FTTimeSlider.h"
#import "FTUI.h"
#import <AVFoundation/AVFoundation.h>

// The next video of the queue, over the lower edge of the picture.
@interface FTOffer : UIView {
@public
    FTThumb *_picture;
    UILabel *_title, *_when;
    UIView *_left;
    FTButton *_cancel, *_watch;
    int _seconds;
}
@end
static const int kOfferTime = 10;
@implementation FTOffer
- (id)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    UIImageView *panel = [[UIImageView alloc] initWithImage:[FTSkin deck:NO]];
    panel.frame = CGRectMake(0, 0, f.size.width, panel.image.size.height);
    panel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _left = [[UIView alloc] initWithFrame:CGRectZero];
    _left.backgroundColor = [FTTheme accent];
    _picture = [[FTThumb alloc] initWithFrame:CGRectMake(10, 10, 85, 48)];
    _title = FTLabel(15, YES, [FTTheme light]);
    _when = FTLabel(12, NO, [UIColor colorWithRed:0.71f green:0.73f blue:0.76f alpha:1]);
    for (UILabel *l in [NSArray arrayWithObjects:_title, _when, nil]) { l.shadowColor = [UIColor blackColor]; l.shadowOffset = CGSizeMake(0, -1); }
    _cancel = [FTButton icon:FTIconNone label:FTStr(@"Cancel") target:nil action:NULL];
    _watch = [FTButton icon:FTIconNone label:FTStr(@"Watch") target:nil action:NULL];
    _cancel.filled = _watch.filled = YES;
    for (UIView *v in [NSArray arrayWithObjects:panel, _left, _picture, _title, _when, _cancel, _watch, nil]) [self addSubview:v];
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, a = MAX(96, [_cancel fittingWidth]), b = MAX(96, [_watch fittingWidth]);
    _watch.frame = CGRectMake(w - 10 - b, 12, b, 44);
    _cancel.frame = CGRectMake(w - 18 - b - a, 12, a, 44);
    CGFloat t = _cancel.frame.origin.x - 12 - 107;
    _title.frame = CGRectMake(107, 14, t, 20);
    _when.frame = CGRectMake(107, 36, t, 16);
    [self showTime];
}
- (void)showTime {
    _when.text = _seconds > 0 ? [NSString stringWithFormat:FTStr(@"Next in %d s"), _seconds] : FTStr(@"Next");
    _left.frame = CGRectMake(0, 0, floorf(self.bounds.size.width * _seconds / kOfferTime), 3);
}
@end

static void *kStatus = &kStatus, *kBuffer = &kBuffer;

@interface FTPlayerView () {
    AVPlayer *_player;
    AVPlayerItem *_item;
    AVPlayerLayer *_layer;
    id _timer;
    double _startAt, _lastTick;
    NSUInteger _seekToken;
    FTOffer *_offer;
    BOOL _detached;
    BOOL _wantsPlay, _dragging, _seeking, _started, _ended;
    UIView *_controls, *_bottom;
    FTTimeSlider *_slider;
    UILabel *_chapter;              // the name of the one under the knob, and the time above the ruler
    UILabel *_now, *_total, *_caption, *_error;
    FTButton *_playButton, *_back10, *_forward10, *_next, *_previous, *_full, *_quality, *_cc, *_sound, *_retry;
    UIActivityIndicatorView *_spinner;
    NSUInteger _hideToken, _loadToken;
    NSUInteger _cueIndex;
}
@end

@implementation FTPlayerView

- (id)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    self.backgroundColor = [UIColor blackColor];
    self.clipsToBounds = YES;
    _layer = [AVPlayerLayer playerLayerWithPlayer:nil];
    [self.layer addSublayer:_layer];

    _caption = FTLabel(20, YES, [UIColor whiteColor]);
    _caption.numberOfLines = 0;
    _caption.textAlignment = FTAlignCenter;
    _caption.backgroundColor = [UIColor colorWithWhite:0 alpha:0.7f];
    _caption.hidden = YES;
    [self addSubview:_caption];

    _controls = [[UIView alloc] initWithFrame:self.bounds];
    _controls.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35f];
    [self addSubview:_controls];
    _playButton = [FTButton icon:FTIconPlay label:nil target:self action:@selector(toggle)];
    _playButton.accessibilityLabel = FTStr(@"Play");
    _back10 = [FTButton icon:FTIconRewind label:nil target:self action:@selector(skipBack)];
    _back10.accessibilityLabel = FTStr(@"Back 10 seconds");
    _forward10 = [FTButton icon:FTIconForward label:nil target:self action:@selector(skipForward)];
    _forward10.accessibilityLabel = FTStr(@"Forward 10 seconds");
    _next = [FTButton icon:FTIconNext label:nil target:self action:@selector(tapNext)];
    _next.accessibilityLabel = FTStr(@"Next video");
    _previous = [FTButton icon:FTIconPrevious label:nil target:self action:@selector(tapPrevious)];
    _previous.accessibilityLabel = FTStr(@"Previous video");
    _next.hidden = _previous.hidden = YES;
    _bottom = [[UIView alloc] initWithFrame:CGRectZero];
    _bottom.backgroundColor = [UIColor colorWithPatternImage:[FTSkin glossBar]];
    _bottom.alpha = 0.9f;
    _slider = [[FTTimeSlider alloc] initWithFrame:CGRectZero];
    _slider.stage = _controls;
    _slider.accessibilityLabel = FTStr(@"Playback position");
    [_slider addTarget:self action:@selector(dragBegan) forControlEvents:UIControlEventTouchDown];
    [_slider addTarget:self action:@selector(dragMoved) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(dragEnded) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    _now = FTLabel(13, YES, [UIColor whiteColor]);
    _now.textAlignment = FTAlignCenter;
    _total = FTLabel(13, NO, [UIColor whiteColor]);
    _total.textAlignment = FTAlignCenter;
    _full = [FTButton icon:FTIconExpand label:nil target:self action:@selector(tapFull)];
    _full.accessibilityLabel = FTStr(@"Full screen");
    _quality = [FTButton icon:FTIconGear label:nil target:self action:@selector(tapQuality)];
    _quality.accessibilityLabel = FTStr(@"Quality");
    _cc = [FTButton icon:FTIconCaptions label:nil target:self action:@selector(tapCaptions)];
    _cc.accessibilityLabel = FTStr(@"Subtitles");
    _sound = [FTButton icon:FTIconSound label:nil target:self action:@selector(tapSound)];
    _sound.accessibilityLabel = FTStr(@"Sound");
    for (UIView *v in [NSArray arrayWithObjects:_playButton, _back10, _forward10, _next, _previous, _bottom, nil]) [_controls addSubview:v];
    _chapter = FTLabel(15, YES, [UIColor whiteColor]);
    _chapter.textAlignment = FTAlignCenter;
    _chapter.backgroundColor = [UIColor colorWithWhite:0 alpha:0.8f];
    _chapter.layer.cornerRadius = 5;
    _chapter.hidden = YES;
    [_controls addSubview:_chapter];
    for (UIView *v in [NSArray arrayWithObjects:_slider, _now, _total, _full, _quality, _cc, _sound, nil]) [_bottom addSubview:v];

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    [self addSubview:_spinner];
    _error = FTLabel(16, NO, [FTTheme light]);
    _error.numberOfLines = 0;
    _error.textAlignment = FTAlignCenter;
    [self addSubview:_error];
    _retry = [FTButton icon:FTIconNone label:FTStr(@"Try Again") target:self action:@selector(tapRetry)];
    _retry.filled = YES;
    _retry.hidden = YES;
    [self addSubview:_retry];
    self.hasCaptions = self.hasSounds = self.hasQualities = NO;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(voiceOverChanged) name:UIAccessibilityVoiceOverStatusChanged object:nil];
    return self;
}

- (void)dealloc { [self stop]; [[NSNotificationCenter defaultCenter] removeObserver:self]; }

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _layer.frame = b;
    [CATransaction commit];
    _controls.frame = b;
    CGPoint c = CGPointMake(floorf(b.size.width / 2), floorf(b.size.height / 2));
    _spinner.center = c;
    _playButton.frame = CGRectMake(c.x - 36, c.y - 36, 72, 72);
    _back10.frame = CGRectMake(c.x - 150, c.y - 30, 60, 60);
    _forward10.frame = CGRectMake(c.x + 90, c.y - 30, 60, 60);
    _previous.frame = CGRectMake(c.x - 236, c.y - 30, 60, 60);
    _next.frame = CGRectMake(c.x + 176, c.y - 30, 60, 60);
    _offer.frame = CGRectMake(0, b.size.height - 66, b.size.width, 66);
    CGFloat lines = _bare ? 160 : 80, side = _bare ? 24 : 40;
    _error.frame = CGRectMake(side, c.y - lines, b.size.width - 2 * side, lines);
    _retry.frame = CGRectMake(c.x - 70, c.y + 12, 140, 44);
    _bottom.frame = CGRectMake(0, b.size.height - 49, b.size.width, 49);
    CGFloat right = b.size.width - 4;
    for (FTButton *x in [NSArray arrayWithObjects:_full, _quality, _cc, _sound, nil]) {
        if (x.hidden) continue;
        x.frame = CGRectMake(right - 44, 2, 44, 44);
        right -= 46;
    }
    _total.frame = CGRectMake(right - 64, 0, 64, 48);
    _now.frame = CGRectMake(4, 0, 64, 48);
    _slider.frame = CGRectMake(72, 2, MAX(10, right - 64 - 76), 44);
    [self layoutCaption];
}

- (void)setChapters:(NSArray *)chapters { _slider.chapters = chapters; _chapter.hidden = YES; }
- (NSArray *)chapters { return _slider.chapters; }

- (void)layoutCaption {
    CGFloat max = self.bounds.size.width * 0.8f;
    _caption.font = [UIFont boldSystemFontOfSize:_fullscreen ? 26 : 19];
    CGSize s = [_caption.text sizeWithFont:_caption.font constrainedToSize:CGSizeMake(max, 160) lineBreakMode:FTBreakWords];
    CGFloat w = ceilf(s.width) + 16, h = ceilf(s.height) + 6;
    _caption.frame = CGRectMake(floorf((self.bounds.size.width - w) / 2), self.bounds.size.height - h - (_controls.hidden ? 20 : 56), w, h);
}

#pragma mark Playback

- (double)position {
    if (!_item) return _startAt;
    if (_startAt > 0) return _startAt;
    double t = CMTimeGetSeconds([_player currentTime]), lap = [FTProxy shared].lap;
    if (!(t > 0)) return 0;
    return lap <= 0 ? t : _bare ? fmod(t, lap) : MIN(t, lap);
}
- (double)length {
    // The item asks the media server, and that can be busy for a tenth of a second.
    if (_live || _knownLength > 0) return _knownLength;
    double lap = [FTProxy shared].lap, d = lap > 0 ? lap : _item ? CMTimeGetSeconds([_item duration]) : 0;
    return d > 0 && d < 1e7 ? d : 0;
}
- (BOOL)playing { return _wantsPlay; }
- (UIView *)qualityButton { return _quality; }
- (UIView *)captionsButton { return _cc; }
- (UIView *)soundButton { return _sound; }

static __weak id playingPage;

+ (void)pagePlays:(id)page {
    playingPage = page;
    [UIApplication sharedApplication].idleTimerDisabled = YES;
    // Every answer of the media server can take a tenth of a second.
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        AVAudioSession *s = [AVAudioSession sharedInstance];
        [s setCategory:AVAudioSessionCategoryPlayback error:NULL];
        [s setActive:YES error:NULL];
    });
}
+ (void)pageStopped:(id)page {
    if (playingPage == page) playingPage = nil;
    // Asks SpringBoard and waits, so after the transition. A page that plays by then has said YES again or will soon.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 600 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (!playingPage) [UIApplication sharedApplication].idleTimerDisabled = NO;
    });
}

- (void)load:(NSURL *)url at:(double)seconds {
    [self dropItem];
    _started = NO;
    _error.text = nil;
    _retry.hidden = YES;
    _playButton.hidden = NO;
    _startAt = seconds;
    _lastTick = 0;
    [_spinner startAnimating];
    [self play];
    // Opening an address asks the keychain and the media server, half a second on the iPad 1.
    NSUInteger token = _loadToken;
    __weak FTPlayerView *weak = self;
    dispatch_async([FTPlayerView queue], ^{ @autoreleasepool {
        AVPlayerItem *item = [AVPlayerItem playerItemWithURL:url];
        dispatch_async(dispatch_get_main_queue(), ^{
            FTPlayerView *me = weak;
            if (me && token == me->_loadToken) [me take:item];
        });
    } });
}

// Everything that waits for the media server and need not be done at once.
+ (dispatch_queue_t)queue {
    static dispatch_queue_t q;
    if (!q) q = dispatch_queue_create("FTPlayer", NULL);
    return q;
}

- (void)take:(AVPlayerItem *)item {
    _item = item;
    [_item addObserver:self forKeyPath:@"status" options:0 context:kStatus];
    [_item addObserver:self forKeyPath:@"playbackLikelyToKeepUp" options:0 context:kBuffer];
    [_item addObserver:self forKeyPath:@"playbackBufferEmpty" options:0 context:kBuffer];
    NSNotificationCenter *n = [NSNotificationCenter defaultCenter];
    [n addObserver:self selector:@selector(ended) name:AVPlayerItemDidPlayToEndTimeNotification object:_item];
    [n addObserver:self selector:@selector(broke:) name:AVPlayerItemFailedToPlayToEndTimeNotification object:_item];
    _player = [AVPlayer playerWithPlayerItem:_item];
    _player.actionAtItemEnd = AVPlayerActionAtItemEndPause;
#if TARGET_OS_SIMULATOR
    _player.muted = YES;   // test runs on the Mac stay silent
#endif
    if (!_detached) [_layer setPlayer:_player];
    __weak FTPlayerView *weak = self;
    _timer = [_player addPeriodicTimeObserverForInterval:CMTimeMake(1, _bare ? 8 : 4) queue:dispatch_get_main_queue() usingBlock:^(CMTime t) { [weak tick]; }];
    if (_wantsPlay) [_player play];
}

- (void)dropItem {
    _loadToken++;
    if (!_item) return;
    [_player pause];
    [_player removeTimeObserver:_timer];
    _timer = nil;
    [_item removeObserver:self forKeyPath:@"status"];
    [_item removeObserver:self forKeyPath:@"playbackLikelyToKeepUp"];
    [_item removeObserver:self forKeyPath:@"playbackBufferEmpty"];
    [[NSNotificationCenter defaultCenter] removeObserver:self name:AVPlayerItemDidPlayToEndTimeNotification object:_item];
    [[NSNotificationCenter defaultCenter] removeObserver:self name:AVPlayerItemFailedToPlayToEndTimeNotification object:_item];
    // Taking the player apart makes the page wait, so it happens behind a new empty layer.
    AVPlayerLayer *layer = _layer;
    AVPlayer *player = _player;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _layer = [AVPlayerLayer playerLayerWithPlayer:nil];
    _layer.frame = self.bounds;
    [self.layer insertSublayer:_layer below:layer];
    [layer removeFromSuperlayer];
    [CATransaction commit];
    dispatch_async([FTPlayerView queue], ^{ @autoreleasepool {
        [CATransaction begin];
        [layer setPlayer:nil];
        [CATransaction commit];
        [player replaceCurrentItemWithPlayerItem:nil];
    } });
    _item = nil;
    _player = nil;
    _seeking = NO;
}

- (void)stop {
    [self dropOffer];
    _wantsPlay = NO;
    _hideToken++;
    [self dropItem];
}

- (void)waiting {
    [self stop];
    _cues = nil;
    _caption.hidden = YES;
    _error.text = nil;
    _retry.hidden = YES;
    _playButton.hidden = YES;
    _slider.value = 0;
    _now.text = _total.text = @"";
    _ended = NO;
    [_spinner startAnimating];
}

- (void)waitingFor:(NSString *)reason {
    [self waiting];
    _error.text = reason;
}

- (void)fail:(NSString *)message {
    [self stop];
    [_spinner stopAnimating];
    _playButton.hidden = YES;
    _error.text = message;
    _retry.hidden = NO;
    if (_bare) _controls.hidden = YES;
    if ([_delegate respondsToSelector:@selector(playerDidFail:)]) [_delegate playerDidFail:self];
}

- (void)showPlaying:(BOOL)playing {
    _playButton.icon = playing ? FTIconPause : FTIconPlay;
    _playButton.accessibilityLabel = playing ? FTStr(@"Pause") : FTStr(@"Play");
}
- (void)play {
    [self dropOffer];
    _wantsPlay = YES;
    [_player play];
    [self showPlaying:YES];
    if (_bare) [self showControls:NO]; else [self hideSoon];
}
- (void)pause {
    _wantsPlay = NO;
    [_player pause];
    [_spinner stopAnimating];
    [self showPlaying:NO];
    [self showControls:YES];
}
- (void)toggle {
    if (!_item) return;
    if (_wantsPlay) { [self pause]; return; }
    if (!_live && self.length > 0 && (_ended || self.position >= self.length - 1)) [self seek:0];
    [self play];
}

- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if (context != kStatus && context != kBuffer) { [super observeValueForKeyPath:path ofObject:object change:change context:context]; return; }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (object != self->_item) return;
        if (context == kStatus) [self statusChanged]; else [self bufferChanged];
    });
}

- (void)statusChanged {
    if (_item.status == AVPlayerItemStatusFailed) {
        NSLog(@"FiveTube: player error %@", _item.error);
        [self fail:[NSString stringWithFormat:FTStr(@"Could not play the video. %@"), [_item.error localizedDescription] ?: @""]];
    } else if (_item.status == AVPlayerItemStatusReadyToPlay) {
        if (_startAt > 0) [self resume:_item attempt:0];
        if (_wantsPlay) [_player play];
    }
}

// iOS 5 can call a stream ready before it knows its length, and drops a seek sent then. So ask until the time is right;
// until then `position` gives the place asked for, so that it is not lost.
- (void)resume:(AVPlayerItem *)item attempt:(int)attempt {
    if (item != _item || _startAt <= 0) return;
    double t = _startAt;
    NSUInteger token = ++_seekToken;
    __weak FTPlayerView *weak = self;
    void (^check)(void) = ^{
        FTPlayerView *me = weak;
        if (!me || me->_item != item || token != me->_seekToken || me->_startAt != t) return;
        BOOL there = fabs(CMTimeGetSeconds([item currentTime]) - t) < 20;
        if (there || attempt >= 8) { me->_startAt = 0; [me tick]; }
        else dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ [weak resume:item attempt:attempt + 1]; });
    };
    if ([item.seekableTimeRanges count]) [item seekToTime:CMTimeMakeWithSeconds(t, 600) completionHandler:^(BOOL finished) { dispatch_async(dispatch_get_main_queue(), check); }];
    else check();
}

- (void)bufferChanged {
    // AVPlayer on iOS 5 pauses itself when the buffer runs dry and does not resume on its own.
    if (_item.playbackLikelyToKeepUp) {
        if (!_wantsPlay) [_spinner stopAnimating];
        else if (_player.rate == 0) [_player play];
    } else if (_item.playbackBufferEmpty) {
        [_spinner startAnimating];
    }
}

- (void)broke:(NSNotification *)n {
    double at = self.position;
    [self fail:FTStr(@"The connection was lost.")];
    _startAt = at;
}

- (void)endLap {
    if (_item && _wantsPlay && !_seeking && !_ended && [FTProxy shared].lap - self.position < 0.1) [self ended];
}

- (void)ended {
    if (_bare) { [self seek:0]; return; }
    _ended = YES;
    _wantsPlay = NO;
    [_player pause];
    [self showPlaying:NO];
    [self showControls:YES];
    [_delegate playerDidFinish:self];
}

- (void)seek:(double)t { [self seek:t exactly:NO]; }
// Otherwise the player begins at the nearest place that is easy for it, and that can be seconds away.
- (void)seek:(double)t exactly:(BOOL)exactly {
    [self dropOffer];
    if (!_item) return;
    double len = self.length;
    t = MAX(0, len > 0 ? MIN(t, len - 1) : t);
    _startAt = 0;
    _seeking = YES;
    _ended = NO;
    _cueIndex = 0;
    NSUInteger token = ++_seekToken;
    AVPlayerItem *item = _item;
    __weak FTPlayerView *weak = self;
    CMTime slack = exactly ? kCMTimeZero : kCMTimePositiveInfinity;
    [_item seekToTime:CMTimeMakeWithSeconds(t, 600) toleranceBefore:slack toleranceAfter:slack completionHandler:^(BOOL finished) {
        dispatch_async(dispatch_get_main_queue(), ^{
            FTPlayerView *me = weak;
            if (!me || me->_item != item || token != me->_seekToken) return;   // a newer seek is on its way
            me->_seeking = NO;
            if (me->_bare && me->_wantsPlay) [me->_player play];     // round again
            [me tick];
        });
    }];
}

static void FTSetText(UILabel *l, NSString *text) { if (![l.text isEqualToString:text]) l.text = text; }

- (void)tick {
    double now = self.position, len = self.length, lap = [FTProxy shared].lap;
    // Behind the end the video begins again, and nobody may see that. A tick is too coarse to stop there.
    if (!_bare && lap > 0 && lap - now < 0.4 && _wantsPlay && !_seeking) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(endLap) object:nil];
        [self performSelector:@selector(endLap) withObject:nil afterDelay:MAX(0, lap - now - 0.04)];
    }
    // A circle is ten minutes of laps. It must not come near its end, so a new one begins together with a lap.
    if (_bare && lap > 0 && !_seeking && now < 1 && CMTimeGetSeconds([_player currentTime]) > 450) { [self seek:0]; return; }
    // A live stream reports a rate long before its first picture, so wait until the time really moves.
    if (_startAt <= 0 && _player.rate > 0 && now > _lastTick && _lastTick > 0) [_spinner stopAnimating];
    if (!_started && _player.rate > 0 && now > 0 && _startAt <= 0) {
        _started = YES;
        if (_bare) [_spinner stopAnimating];
        if ([_delegate respondsToSelector:@selector(playerDidStart:)]) [_delegate playerDidStart:self];
    }
    _lastTick = now;
    if (_cues) [self showCueAt:now];
    if (_controls.hidden) return;
    _slider.length = _live ? 0 : len;
    if (!_dragging && !_seeking) {
        if (_ended && len > 0) now = len;       // YouTube rounds the length, so the clock would stop a second short of it
        _slider.value = len > 0 ? (float)(now / len) : 0;
        FTSetText(_now, _live ? FTStr(@"Live") : FTTimeString(now));
    }
    FTSetText(_total, _live ? @"" : FTTimeString(len));
}

- (void)skipBack { [self seek:self.position - 10]; [self hideSoon]; }
- (void)skipForward { [self seek:self.position + 10]; [self hideSoon]; }
- (void)dragBegan { _dragging = YES; _hideToken++; }
- (void)dragMoved {
    NSString *time = FTTimeString(_slider.time), *name = _slider.chapter.title;
    FTSetText(_now, time);
    BOOL ruler = _slider.magnified;
    _chapter.hidden = !name && !ruler;
    if (_chapter.hidden) return;
    FTSetText(_chapter, !ruler ? name : name ? [NSString stringWithFormat:@"%@  ·  %@", time, name] : time);
    CGSize b = self.bounds.size;
    CGFloat w = MIN(ceilf([_chapter.text sizeWithFont:_chapter.font].width) + 20, MIN(460, b.width - 16));
    CGFloat x = _slider.frame.origin.x + _slider.place - w / 2;
    _chapter.frame = CGRectMake(roundf(MAX(8, MIN(x, b.width - 8 - w))), b.height - 49 - 36 - (ruler ? [FTTimeSlider rulerHeight] - 2 : 0), w, 28);
}
- (void)dragEnded { _dragging = NO; _chapter.hidden = YES; [self seek:_slider.time exactly:YES]; [self hideSoon]; }

- (void)detachPicture:(BOOL)detach { _detached = detach; [_layer setPlayer:detach ? nil : _player]; }

#pragma mark The queue

- (void)showQueueKeys {
    _next.hidden = _previous.hidden = _bare || !(_hasNext || _hasPrevious);
    _next.enabled = _hasNext;
    _previous.enabled = _hasPrevious;
}
- (void)setHasNext:(BOOL)h { _hasNext = h; [self showQueueKeys]; }
- (void)setHasPrevious:(BOOL)h { _hasPrevious = h; [self showQueueKeys]; }
- (void)tapNext { [self dropOffer]; [_delegate playerDidTapNext:self]; }
- (void)tapPrevious { [self dropOffer]; [_delegate playerDidTapPrevious:self]; }

- (FTItem *)offered { return _offer ? _offer->_picture.item : nil; }
- (void)offer:(FTItem *)next {
    [self dropOffer];
    if (!next) return;
    _offer = [[FTOffer alloc] initWithFrame:CGRectMake(0, self.bounds.size.height - 66, self.bounds.size.width, 66)];
    _offer->_picture.item = next;
    _offer->_title.text = next.title;
    [_offer->_cancel addTarget:self action:@selector(dropOffer) forControlEvents:UIControlEventTouchUpInside];
    [_offer->_watch addTarget:self action:@selector(tapNext) forControlEvents:UIControlEventTouchUpInside];
    // Who listens to the screen needs more than ten seconds to find the keys.
    BOOL patient = UIAccessibilityIsVoiceOverRunning();
    _offer->_seconds = patient ? 0 : kOfferTime;
    _bottom.hidden = YES;
    [self addSubview:_offer];
    if (patient) UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, nil);
    else [self performSelector:@selector(countDown) withObject:nil afterDelay:1];
}
- (void)countDown {
    if (--_offer->_seconds <= 0) { [self tapNext]; return; }
    [_offer showTime];
    [self performSelector:@selector(countDown) withObject:nil afterDelay:1];
}
- (void)dropOffer {
    if (!_offer) return;
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(countDown) object:nil];
    [_offer removeFromSuperview];
    _offer = nil;
    _bottom.hidden = _bare;
}

#pragma mark Subtitles

- (void)setCues:(NSArray *)cues { _cues = cues; _cueIndex = 0; [self showCueAt:self.position]; }

- (void)showCueAt:(double)t {
    NSString *text = nil;
    NSUInteger n = [_cues count];
    if (_cueIndex >= n || [[[_cues objectAtIndex:_cueIndex] objectForKey:@"s"] doubleValue] > t) _cueIndex = 0;
    for (NSUInteger i = _cueIndex; i < n; i++) {
        NSDictionary *c = [_cues objectAtIndex:i];
        if ([[c objectForKey:@"s"] doubleValue] > t) break;
        _cueIndex = i;
        // Automatic subtitles overlap: the latest line wins.
        text = [[c objectForKey:@"e"] doubleValue] >= t ? [c objectForKey:@"t"] : nil;
    }
    _caption.hidden = !text;
    if (text && ![text isEqualToString:_caption.text]) { _caption.text = text; [self layoutCaption]; }
}

#pragma mark Controls

- (void)setHasCaptions:(BOOL)h { _hasCaptions = h; _cc.hidden = !h; [self setNeedsLayout]; }
- (void)setHasSounds:(BOOL)h { _hasSounds = h; _sound.hidden = !h; [self setNeedsLayout]; }
- (void)setHasQualities:(BOOL)h { _hasQualities = h; _quality.hidden = !h; [self setNeedsLayout]; }
- (void)setFullscreen:(BOOL)f {
    _fullscreen = f;
    _full.icon = f ? FTIconShrink : FTIconExpand;
    _full.accessibilityLabel = f ? FTStr(@"Exit full screen") : FTStr(@"Full screen");
    [self setNeedsLayout];
}
- (void)setLive:(BOOL)live { _live = live; _slider.hidden = _back10.hidden = _forward10.hidden = live; }

// VoiceOver reaches the video only through its controls, so for it they always stay.
- (void)voiceOverChanged { if (UIAccessibilityIsVoiceOverRunning()) [self showControls:YES]; else [self hideSoon]; }
- (void)setBare:(BOOL)bare {
    _bare = bare;
    _bottom.hidden = _back10.hidden = _forward10.hidden = bare;
    [self showQueueKeys];
    [self showControls:NO];
}
- (void)showControls:(BOOL)show {
    if (_bare) show = !_wantsPlay && _item;
    else if (UIAccessibilityIsVoiceOverRunning()) show = YES;
    _hideToken++;
    BOOL was = !_controls.hidden;
    _controls.hidden = !show;
    if (show && !was && _item) [self tick];
    [_delegate player:self showsControls:show];
    [self layoutCaption];
}
- (void)hideSoon {
    NSUInteger token = ++_hideToken;
    __weak FTPlayerView *weak = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        FTPlayerView *me = weak;
        if (me && token == me->_hideToken && me->_wantsPlay) [me showControls:NO];
    });
}
- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event {
    if (_bare) return;
    if (_controls.hidden) { [self showControls:YES]; [self hideSoon]; } else if (_wantsPlay) [self showControls:NO];
}
- (void)tapFull { [_delegate playerDidTapFullscreen:self]; [self hideSoon]; }
- (void)tapQuality { _hideToken++; [_delegate playerDidTapQuality:self]; }
- (void)tapSound { _hideToken++; [_delegate playerDidTapSound:self]; }
- (void)tapCaptions { _hideToken++; [_delegate playerDidTapCaptions:self]; }
- (void)tapRetry { [_delegate playerDidTapRetry:self]; }
@end
