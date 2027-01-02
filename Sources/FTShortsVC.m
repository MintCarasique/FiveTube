#import "FTShortsVC.h"
#import "FTAPI.h"
#import "FTActions.h"
#import "FTAuth.h"
#import "FTComments.h"
#import "FTCore.h"
#import "FTDeck.h"
#import "FTPlayerView.h"
#import "FTProxy.h"
#import "FTSkin.h"
#import "FTTelevision.h"
#import <QuartzCore/QuartzCore.h>

static const int kLimit = 480;      // more keeps the A4 busy without a pause, and the tube is 432 points wide

// The four keys of a video. The television and the full screen have a set each.
@interface FTShortKeys : NSObject {
@public
    FTDeckKey *_like, *_dislike, *_comments, *_save;
}
@end
@implementation FTShortKeys
@end

@interface FTShortsVC () <FTPlayerViewDelegate, UIGestureRecognizerDelegate> {
    NSMutableArray *_channels;      // FTActions, in the order of the feed
    NSMutableSet *_known, *_fetching;
    NSString *_next, *_visitor;     // where the feed goes on
    BOOL _asking;
    int _vain;                      // answers in a row without anything new

    NSUInteger _index, _request;
    FTActions *_awaited;            // its address is being looked for, to be played at once
    BOOL _active, _started, _failed, _full, _turning;
    BOOL _again;                    // this channel has been tried a second time
    double _position, _lastTune;
    NSString *_infoError;
    int _showsComments;             // -1: not touched yet, they lie beside the television but not under it

    FTSetView *_set;
    FTTube *_tube;
    FTPlayerView *_player;
    FTNumberView *_number;
    FTKnob *_knob;
    FTShortKeys *_keys, *_fullKeys;
    FTDeckKey *_expand, *_subscribe;
    UIControl *_plate;
    FTAvatar *_avatar;
    UIImageView *_frame;
    UILabel *_title, *_author;
    FTCommentsView *_comments;
    UIView *_stage;                 // full screen
    FTDeck *_deck;
}
@end

@implementation FTShortsVC

- (id)init {
    if ((self = [super init])) {
        self.heading = FTStr(@"Shorts");
        _channels = [[NSMutableArray alloc] init];
        _known = [[NSMutableSet alloc] init];
        _fetching = [[NSMutableSet alloc] init];
        _showsComments = -1;
        NSNotificationCenter *n = [NSNotificationCenter defaultCenter];
        [n addObserver:self selector:@selector(enteredBackground) name:UIApplicationDidEnterBackgroundNotification object:nil];
        [n addObserver:self selector:@selector(willEnterForeground) name:UIApplicationWillEnterForegroundNotification object:nil];
        [n addObserver:self selector:@selector(authChanged) name:FTAuthChanged object:nil];
    }
    return self;
}
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    _player.delegate = nil;
    [_player stop];
}

- (FTActions *)current { return _index < [_channels count] ? [_channels objectAtIndex:_index] : nil; }

#pragma mark View

- (FTShortKeys *)makeKeys {
    FTShortKeys *k = [[FTShortKeys alloc] init];
    k->_like = [FTDeckKey icon:FTIconLike label:FTStr(@"Like") target:self action:@selector(tapLike)];
    k->_dislike = [FTDeckKey icon:FTIconDislike label:FTStr(@"Dislike") target:self action:@selector(tapDislike)];
    k->_comments = [FTDeckKey icon:FTIconComment label:FTStr(@"Comments") target:self action:@selector(tapComments)];
    k->_save = [FTDeckKey icon:FTIconBookmark label:FTStr(@"Save") target:self action:@selector(tapSave:)];
    return k;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    _set = [[FTSetView alloc] initWithFrame:self.view.bounds];
    [self.view addSubview:_set];

    if (!_player) {
        _player = [[FTPlayerView alloc] initWithFrame:CGRectZero];
        _player.delegate = self;
        _player.bare = YES;
        _tube = [[FTTube alloc] initWithFrame:CGRectZero];
        _tube.video = _player;
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapTube)];
        tap.delegate = self;
        [_tube addGestureRecognizer:tap];
        for (int i = 0; i < 2; i++) {
            UISwipeGestureRecognizer *s = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:i ? @selector(swipeDown) : @selector(swipeUp)];
            s.direction = i ? UISwipeGestureRecognizerDirectionDown : UISwipeGestureRecognizerDirectionUp;
            [_tube addGestureRecognizer:s];
        }
    }
    _number = [[FTNumberView alloc] initWithFrame:CGRectZero];
    _number.isAccessibilityElement = NO;
    _knob = [[FTKnob alloc] initWithFrame:CGRectZero];
    __weak FTShortsVC *weak = self;
    _knob.turning = ^(NSInteger n) { [weak turning:n]; };
    _knob.released = ^(NSInteger n) { [weak released:n]; };
    _expand = [FTDeckKey icon:FTIconNone label:FTStr(@"Full screen") target:self action:@selector(tapFull)];
    [_expand setCorners:UIRectCornerAllCorners];
    _keys = [self makeKeys];
    _subscribe = [FTDeckKey icon:FTIconNone label:FTStr(@"Subscribe") target:self action:@selector(tapSubscribe)];
    [_subscribe setCorners:UIRectCornerAllCorners];

    _plate = [[UIControl alloc] initWithFrame:CGRectZero];
    _plate.isAccessibilityElement = YES;
    [_plate addTarget:self action:@selector(tapChannel) forControlEvents:UIControlEventTouchUpInside];
    _frame = [[UIImageView alloc] initWithImage:[FTSkin window]];
    _avatar = [[FTAvatar alloc] initWithFrame:CGRectZero];
    _title = FTLabel(15, YES, [FTTheme light]);
    _author = FTLabel(13, NO, [UIColor colorWithRed:0.71f green:0.73f blue:0.76f alpha:1]);
    for (UILabel *l in [NSArray arrayWithObjects:_title, _author, nil]) l.backgroundColor = [UIColor colorWithRed:5 / 255.0f green:6 / 255.0f blue:7 / 255.0f alpha:1];
    for (UIView *v in [NSArray arrayWithObjects:_frame, _avatar, _title, _author, nil]) { v.userInteractionEnabled = NO; [_plate addSubview:v]; }

    _comments = [[FTCommentsView alloc] initWithFrame:CGRectZero];
    for (UIView *v in [NSArray arrayWithObjects:_number, _knob, _expand, _keys->_like, _keys->_dislike, _keys->_comments, _keys->_save, _plate, _subscribe, _comments, nil]) [self.view addSubview:v];
    if (!_full) [self.view addSubview:_tube];
    [self showShort];
}
- (void)viewDidUnload {
    // iOS 5 calls this for covered pages when memory is short.
    [super viewDidUnload];
    _set = nil;
    _comments = nil;
}

- (BOOL)commentsShown {
    CGSize s = self.view.bounds.size;
    return _showsComments < 0 ? s.width > s.height : _showsComments;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect b = self.view.bounds;
    if (!_set || b.size.width < 700) return;
    CGFloat top = 0;
#if TARGET_OS_SIMULATOR
    top = self.topLayoutGuide.length;       // there the page goes on under the status bar
#endif
    BOOL wide = b.size.width > b.size.height, comments = [self commentsShown], left = [[NSUserDefaults standardUserDefaults] boolForKey:@"shortsLeft"];
    int rows = _keys->_like.hidden ? 1 : 2;
    FTSetPlan p = FTPlanSet(wide ? 676 : comments ? 632 : 932, rows, left);
    CGPoint o = CGPointMake(floorf((b.size.width - p.size.width) / 2), top + MAX(2, floorf((b.size.height - top - p.size.height) / 2)));
    // The knob lies near the edge, under the thumb; the comments take the other side.
    if (wide && comments) o.x = left ? 16 : b.size.width - p.size.width - 16;
    if (!wide && comments) o.y = top + 12;
    _set.frame = b;
    [_set place:p at:o];
    CGRect (^at)(CGRect) = ^(CGRect r) { return CGRectOffset(r, o.x, o.y); };
    if (!_full) _tube.frame = at(p.tube);
    _number.frame = at(CGRectMake(CGRectGetMaxX(p.number) - 100, p.number.origin.y + 6, 92, p.number.size.height - 12));
    _knob.frame = at(CGRectMake(p.knob.x - p.radius, p.knob.y - p.radius, 2 * p.radius, 2 * p.radius));
    _expand.frame = at(CGRectInset(p.full, 3, 3));
    // Two columns; without an account there is nothing to rate with and one row is left.
    FTDeckKey *keys[] = {_keys->_comments, _keys->_save, _keys->_like, _keys->_dislike};
    UIRectCorner upper[] = {UIRectCornerTopLeft, UIRectCornerTopRight}, lower[] = {UIRectCornerBottomLeft, UIRectCornerBottomRight};
    for (int i = 0; i < 2 * rows; i++) {
        int row = rows == 2 ? 1 - i / 2 : 0;
        keys[i].frame = at(CGRectMake(p.keys.origin.x + 3 + (i % 2) * 91, p.keys.origin.y + 3 + row * 46, 89, 44));
        [keys[i] setCorners:(row == 0 ? upper[i % 2] : 0) | (row == rows - 1 ? lower[i % 2] : 0)];
    }
    BOOL large = p.plate.size.width > 300;
    CGRect plate = at(p.plate);
    _plate.frame = plate;
    _avatar.hidden = _frame.hidden = !large;
    _avatar.frame = CGRectMake(11, 11, 40, 40);
    _frame.frame = CGRectInset(_avatar.frame, -2, -2);
    CGFloat x = large ? 64 : 10, w = plate.size.width - x - (large ? 150 : 10);
    if (large && left) { x += 142; _avatar.frame = CGRectOffset(_avatar.frame, 142, 0); _frame.frame = CGRectOffset(_frame.frame, 142, 0); }
    _title.frame = CGRectMake(x, large ? 11 : 9, w, 20);
    _author.frame = CGRectMake(x, large ? 32 : 29, w, 18);
    _subscribe.frame = large ? CGRectMake(left ? plate.origin.x + 9 : CGRectGetMaxX(plate) - 142, plate.origin.y + 9, 133, 44) : CGRectMake(plate.origin.x + 4, CGRectGetMaxY(plate) - 48, plate.size.width - 8, 44);
    _comments.hidden = !comments;
    if (wide) _comments.frame = CGRectMake(left ? o.x + p.size.width : 0, top + 10, b.size.width - p.size.width - 16, b.size.height - top - 10);
    else _comments.frame = CGRectMake(0, o.y + p.size.height + 12, b.size.width, b.size.height - o.y - p.size.height - 12);
    _keys->_comments.on = comments;
    [self showComments];
}

// The keys, the plate and the numbers as they are now.
- (void)showShort {
    FTActions *a = [self current];
    BOOL signedIn = [FTAuth shared].signedIn, known = a.stream || a.info;
    NSString *title = a.info.title ?: a.stream.title ?: _failed ? FTStr(@"No signal") : _started ? nil : FTStr(@"Tuning…"), *author = a.info.channel ?: a.stream.author;
    for (int i = 0; i < 2; i++) {
        FTShortKeys *k = i ? _fullKeys : _keys;
        if (!k) continue;
        if (k->_like.hidden == signedIn) { k->_like.hidden = k->_dislike.hidden = !signedIn; [self.view setNeedsLayout]; }
        k->_like.on = a.liked;
        k->_dislike.on = a.disliked;
        k->_like.note = a.info.likes;
        k->_comments.note = a.info.commentCount;
        k->_save.on = known && a.saved;
        k->_save.label = known && a.saved ? FTStr(@"Saved (button)") : FTStr(@"Save");
        k->_like.enabled = k->_dislike.enabled = a.info != nil;
        k->_save.enabled = known;
    }
    [_deck setNeedsLayout];
    _title.text = title;
    _author.text = author;
    _avatar.url = a.info.avatar;
    _plate.enabled = a.channelId != nil;
    _plate.accessibilityLabel = author ? [NSString stringWithFormat:@"%@, %@", title ?: @"", author] : title;
    _plate.accessibilityTraits = _plate.enabled ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText;
    _subscribe.on = known && a.subscribed;
    _subscribe.label = _subscribe.on ? FTStr(@"Subscribed") : FTStr(@"Subscribe");
    _subscribe.enabled = a.channelId != nil;
    _deck.channel.enabled = _plate.enabled;
    _deck.left = [[NSUserDefaults standardUserDefaults] boolForKey:@"shortsLeft"];
    [_deck showChannel:title avatar:a.info.avatar line:author];
    if (!_turning) [self showNumber:_index];
    [self showRange];
    [self showComments];
}
- (void)showNumber:(NSUInteger)i {
    NSString *d = [NSString stringWithFormat:@"%02d", (int)i + 1];
    _number.digits = d;
    _knob.value = d;
}
// Behind the last known channel there is one more: it comes as soon as YouTube sends it.
- (void)showRange {
    _knob.least = -(NSInteger)_index;
    _knob.most = MAX(1, (NSInteger)[_channels count] - 1 - (NSInteger)_index);
}

// They are loaded only when they can be seen.
- (void)showComments {
    if (!_comments || _full || ![self commentsShown]) return;
    FTWatchInfo *info = [self current].info;
    [_comments open:info.commentsToken message:info.commentsToken ? nil : info ? FTStr(@"This video has no comments.") : _infoError];
}

#pragma mark Feed

- (void)more {
    if (_asking) return;
    _asking = YES;
    [FTAPI shorts:_next visitor:_visitor completion:^(NSArray *ids, NSString *next, NSString *visitor, NSError *e) {
        self->_asking = NO;
        BOOL waiting = ![self current];
        NSUInteger before = [self->_channels count];
        __weak FTShortsVC *weak = self;
        for (NSString *i in ids) {
            if ([self->_known containsObject:i]) continue;
            [self->_known addObject:i];
            FTActions *a = [[FTActions alloc] init];
            a.item = [[FTItem alloc] init];
            a.item.kind = FTItemVideo;
            a.item.itemId = i;
            a.item.isShort = YES;
            a.item.thumb = [NSString stringWithFormat:@"https://i.ytimg.com/vi/%@/mqdefault.jpg", i];
            a.changed = ^{ [weak showShort]; };
            [self->_channels addObject:a];
        }
        if (!e) { self->_next = next; self->_visitor = visitor; }    // without `next` a new row of Shorts begins
        self->_vain = [self->_channels count] > before ? 0 : self->_vain + 1;
        [self showRange];
        if (!waiting || !self->_active || self->_turning) return;
        if ([self current]) [self load];
        else if (e || self->_vain > 2) { self->_vain = 0; [self->_player fail:e ? [e localizedDescription] : FTStr(@"YouTube did not send any more Shorts.")]; }
        else [self more];
    }];
}

#pragma mark Channels

- (void)tune:(NSUInteger)i {
    [self leave];
    _index = i;
    _position = 0;
    [self tuneIn];
}
- (void)tuneIn {
    _request++;
    _awaited = nil;
    _started = _failed = _again = NO;
    _infoError = nil;
    [_player waiting];
    [_tube showNoise];
    [self showShort];
    _tube.digits = _number.digits;
    // Somebody who clicks on and on wants only the last of these channels.
    double now = CACurrentMediaTime(), wait = now - _lastTune < 1 ? 0.35 : 0;
    _lastTune = now;
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [self performSelector:@selector(load) withObject:nil afterDelay:wait];
}
- (void)leave {
    if (!_started) return;
    _position = _player.position;
    [[self current] watched:_position of:_player.length];
    _started = NO;
}

- (void)load {
    if (!_active) return;
    if ((NSInteger)[_channels count] - (NSInteger)_index <= 4) [self more];
    FTActions *a = [self current];
    if (!a) return;
    [FTPlayerView pagePlays:self];
    // A short goes round without an end, so the screen may go dark when nobody has touched it for long.
    [self performSelector:@selector(rest) withObject:nil afterDelay:600];
    if (a.stream) [self open:a]; else { _awaited = a; [self fetch:a]; }
}
- (void)rest { [UIApplication sharedApplication].idleTimerDisabled = NO; }

// Also asks for the next channel in advance.
- (void)fetch:(FTActions *)a {
    NSString *videoId = a.item.itemId;
    if ([_fetching containsObject:videoId]) return;
    [_fetching addObject:videoId];
    [FTAPI stream:videoId preparing:^{
        if (self->_awaited != a) return;
        [self->_tube clearAtOnce];
        [self->_player waitingFor:FTStr(@"Preparing videos that need your account. This takes about half a minute and is repeated only when YouTube updates its player.")];
    } completion:^(FTStream *stream, NSError *e) {
        [self->_fetching removeObject:videoId];
        a.stream = stream;
        if (self->_awaited != a) return;
        self->_awaited = nil;
        if (stream) [self open:a]; else [self->_player fail:[e localizedDescription]];
    }];
}

- (void)open:(FTActions *)a {
    NSUInteger request = ++_request;
    FTStream *stream = a.stream;
    [self showShort];
    _player.knownLength = stream.length;
    void (^opened)(NSArray *, NSError *) = ^(NSArray *heights, NSError *e) {
        if (request != self->_request) return;
        if (![heights count]) { [self->_player fail:[e localizedDescription]]; return; }
        [[FTProxy shared] chooseUsualSound];
        int limit = (int)[[NSUserDefaults standardUserDefaults] integerForKey:@"quality"], height = [[heights objectAtIndex:0] intValue];
        limit = limit ? MIN(limit, kLimit) : kLimit;
        for (NSNumber *h in heights) if ([h intValue] <= limit) height = [h intValue];
        [self->_player load:[[FTProxy shared] urlForHeight:height] at:self->_position];
        if (self->_turning) [self->_player pause];
        [self watch];
    };
    if (stream.parts) {
        opened([[FTProxy shared] openParts:stream.parts], nil);
    } else if (stream.file) {
        [[FTProxy shared] openFile:stream.file height:stream.fileHeight];
        opened([NSArray arrayWithObject:[NSNumber numberWithInt:stream.fileHeight]], nil);
    } else {
        [[FTProxy shared] open:stream.hls completion:opened];
    }
}

// With the network gone the player waits without a word, and the media server of iOS 5 can take all the memory
// meanwhile. So a channel without a picture is tuned once more, and then says that there is none.
- (void)watch {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(late) object:nil];
    [self performSelector:@selector(late) withObject:nil afterDelay:12];
}
- (void)late {
    if (!_active || _started || _failed) return;
    if (_turning || !_player.playing) { [self watch]; return; }
    if (_again) { [_player fail:FTStr(@"The connection was lost.")]; return; }
    _again = YES;
    [_player waiting];
    [self current].stream = nil;        // its addresses may be the reason
    [self load];
}

- (void)playerDidStart:(FTPlayerView *)p {
    _started = YES;
    [self showShort];
    if (_turning) [_player pause]; else [_tube clear];
    FTActions *a = [self current];
    if (_position <= 0) [a began];
    if (!a.info) [FTAPI watchInfo:a.item.itemId related:NO completion:^(FTWatchInfo *info, NSError *e) {
        a.info = info;
        if (a != [self current]) return;
        self->_infoError = info ? nil : [e localizedDescription];
        [self showShort];
    }];
    FTActions *next = _index + 1 < [_channels count] ? [_channels objectAtIndex:_index + 1] : nil;
    if (next && !next.stream) [self fetch:next];
}
- (void)playerDidFail:(FTPlayerView *)p {
    [self leave];
    _failed = YES;
    [_tube clearAtOnce];
    [self showShort];
}
- (void)playerDidTapRetry:(FTPlayerView *)p {
    _position = _player.position;
    [self current].stream = nil;        // its addresses may be too old
    [self tuneIn];
}
- (void)playerDidTapFullscreen:(FTPlayerView *)p {}
- (void)playerDidTapQuality:(FTPlayerView *)p {}
- (void)playerDidTapCaptions:(FTPlayerView *)p {}
- (void)playerDidTapSound:(FTPlayerView *)p {}
- (void)playerDidFinish:(FTPlayerView *)p {}
- (void)player:(FTPlayerView *)p showsControls:(BOOL)shown {}

#pragma mark Page

// A page covered by another one, or by another tab, stops; coming back resumes at the same second.
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    // The television says what it is; its tab has the name. The pages of channels have the bar.
    [self.navigationController setNavigationBarHidden:YES animated:animated];
    [[UIApplication sharedApplication] beginReceivingRemoteControlEvents];
    [self becomeFirstResponder];
    if (_active) return;
    _active = YES;
    [self.view setNeedsLayout];     // the setting for the left hand
    [self tuneIn];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
    if (!_active) return;
    _active = NO;
    [self leave];
    _request++;
    _awaited = nil;
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [_player stop];
    [_tube clearAtOnce];
    if (_full) [self setFull:NO];
    [FTPlayerView pageStopped:self];
    [[UIApplication sharedApplication] endReceivingRemoteControlEvents];
}
- (BOOL)canBecomeFirstResponder { return YES; }
- (void)remoteControlReceivedWithEvent:(UIEvent *)e {
    if (e.type != UIEventTypeRemoteControl) return;
    if (e.subtype == UIEventSubtypeRemoteControlTogglePlayPause) [_player toggle];
    else if (e.subtype == UIEventSubtypeRemoteControlPlay) [_player play];
    else if (e.subtype == UIEventSubtypeRemoteControlPause) [_player pause];
    else if (e.subtype == UIEventSubtypeRemoteControlNextTrack) [self step:1];
    else if (e.subtype == UIEventSubtypeRemoteControlPreviousTrack) [self step:-1];
}
// Nobody listens to a round of thirty seconds with the screen off, so this page always pauses.
- (void)enteredBackground {
    if (!_active) return;
    [[self current] watched:_player.position of:_player.length];
    [_player pause];
}
- (void)willEnterForeground { [[FTProxy shared] ensureRunning]; }
- (void)authChanged { if ([self isViewLoaded]) [self showShort]; }

#pragma mark Controls

- (void)step:(NSInteger)n {
    if (n < _knob.least || n > _knob.most) return;
    [_knob click:n];
    [self tune:_index + n];
}
- (void)swipeUp { [self step:1]; }
- (void)swipeDown { [self step:-1]; }

// The number runs with the knob; the channel is loaded only when the finger lets go.
- (void)turning:(NSInteger)n {
    if (!_turning) {
        _turning = YES;
        [_player pause];
        [_tube showNoise];
    }
    [self showNumber:_index + n];
    _tube.digits = _number.digits;
}
- (void)released:(NSInteger)n {
    _turning = NO;
    if (n || ![self current]) { [self tune:_index + n]; return; }
    [_player play];
    if (_started) [_tube clear];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch { return ![touch.view isKindOfClass:[UIControl class]]; }
// On the television a touch makes the picture large; there it stops it.
- (void)tapTube {
    if (_started) [_player toggle];     // there is nothing to stop while a channel is being tuned
}
- (void)tapFull { [self setFull:!_full]; }
- (void)tapLike { [[self current] like]; }
- (void)tapDislike { [[self current] dislike]; }
- (void)tapSave:(FTDeckKey *)key { [[self current] saveFrom:key]; }
- (void)tapSubscribe { [[self current] subscribe]; }
- (void)tapComments {
    _showsComments = _full ? YES : ![self commentsShown];
    if (_full) [self setFull:NO];
    [self.view setNeedsLayout];
}
- (void)tapChannel {
    FTItem *c = [self current].channelItem;
    if (!c.itemId) return;
    if (_full) [self setFull:NO];
    [self openItem:c];
}

#pragma mark Full screen

- (void)layoutStage {
    UIView *root = self.tabBarController.view;
    if (_stage.superview != root) [root addSubview:_stage];
    CGRect f = [root convertRect:root.window.bounds fromView:nil];
    _stage.frame = f;
    CGFloat h = [FTDeck height];
    _tube.frame = CGRectMake(0, 0, f.size.width, f.size.height - h);
    _deck.frame = CGRectMake(0, f.size.height - h, f.size.width, h);
}
// The picture lies over the bars of the tab controller, with a deck of keys below it. It turns with the device there.
- (void)setFull:(BOOL)full {
    _full = full;
    _tube.square = full;
    [[UIApplication sharedApplication] setStatusBarHidden:full withAnimation:UIStatusBarAnimationNone];
    if (full) {
        if (!_stage) {
            _stage = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 768, 1024)];
            _stage.backgroundColor = [UIColor blackColor];
            _stage.clipsToBounds = YES;
            _stage.accessibilityViewIsModal = YES;
            _stage.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            _deck = [[FTDeck alloc] initWithFrame:CGRectZero];
            _deck.alone = YES;
            _deck.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
            [_deck.channel addTarget:self action:@selector(tapChannel) forControlEvents:UIControlEventTouchUpInside];
            _fullKeys = [self makeKeys];
            FTDeckKey *shrink = [FTDeckKey icon:FTIconShrink label:FTStr(@"Exit full screen") target:self action:@selector(tapFull)];
            _deck.keys = [NSArray arrayWithObjects:_fullKeys->_like, _fullKeys->_dislike, _fullKeys->_comments, _fullKeys->_save, shrink, nil];
            [_stage addSubview:_deck];
        }
        [_stage insertSubview:_tube atIndex:0];
        [self layoutStage];
        _tube.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self showShort];
        return;
    }
    [_stage removeFromSuperview];
    _tube.autoresizingMask = UIViewAutoresizingNone;
    [self.view addSubview:_tube];
    // The page takes its place below the status bar again.
    [self.navigationController setNavigationBarHidden:NO animated:NO];
    [self.navigationController setNavigationBarHidden:_active animated:NO];
    [self.view setNeedsLayout];
}
- (void)didRotateFromInterfaceOrientation:(UIInterfaceOrientation)o {
    [super didRotateFromInterfaceOrientation:o];
    if (_full) [self layoutStage];
}
@end
