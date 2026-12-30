#import "FTWatchVC.h"
#import "FTAPI.h"
#import "FTAuth.h"
#import "FTComments.h"
#import "FTCore.h"
#import "FTDeck.h"
#import "FTFeedVC.h"
#import "FTPlayerView.h"
#import "FTProxy.h"
#import "FTSkin.h"
#import "FTStore.h"
#import "FTUI.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <QuartzCore/QuartzCore.h>

@interface FTWatchVC () <FTPlayerViewDelegate, UITableViewDataSource, UITableViewDelegate> {
    FTItem *_item;
    FTStream *_stream;
    FTWatchInfo *_info;
    NSString *_infoError;
    NSArray *_heights;
    int _height;                    // chosen quality, 0 = automatic
    NSInteger _caption;             // index in _stream.captions, -1 = off
    NSUInteger _request;
    BOOL _active, _full, _backgrounded;
    double _lastSaved;
    NSString *_watchtime, *_cpn;    // account history
    double _reported;

    FTPlayerView *_player;
    UIImageView *_bezel, *_sheet;
    UIScrollView *_details;
    UILabel *_title, *_meta, *_channel, *_text;
    FTDeck *_deck;
    FTDeckKey *_subscribe, *_like, *_dislike, *_save;
    UITableView *_related;
    FTCommentsView *_comments;
    UISegmentedControl *_lists;     // related videos or comments
    FTSeam *_seam;
    BOOL _showsComments;
    NSArray *_shown;                // the related videos in the list
    NSString *_measured;            // the text whose height is known
    CGFloat _measuredWidth, _measuredHeight;
}
@end

static __weak FTWatchVC *playing;       // the page that keeps the screen on

@implementation FTWatchVC

- (id)initWithItem:(FTItem *)item {
    if ((self = [super init])) {
        _item = item;
        _caption = -1;
        self.title = item.title;
        NSNotificationCenter *n = [NSNotificationCenter defaultCenter];
        [n addObserver:self selector:@selector(enteredBackground) name:UIApplicationDidEnterBackgroundNotification object:nil];
        [n addObserver:self selector:@selector(willEnterForeground) name:UIApplicationWillEnterForegroundNotification object:nil];
        [n addObserver:self selector:@selector(willTerminate) name:UIApplicationWillTerminateNotification object:nil];
    }
    return self;
}
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    _related.delegate = nil;
    _related.dataSource = nil;
}
- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)o { return YES; }
#pragma mark View

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [FTSkin fabric];
    if (!_player) { _player = [[FTPlayerView alloc] initWithFrame:CGRectZero]; _player.delegate = self; }
    _details = [[UIScrollView alloc] initWithFrame:CGRectZero];
    _bezel = [[UIImageView alloc] initWithImage:[FTSkin bezel]];
    _sheet = [[UIImageView alloc] initWithImage:[FTSkin paper]];
    [self.view addSubview:_bezel];
    [self.view addSubview:_sheet];
    _title = FTLabel(20, YES, [FTTheme text]);
    _title.numberOfLines = 3;
    _meta = FTLabel(14, NO, [FTTheme secondary]);
    _channel = FTLabel(14, NO, [FTTheme secondary]);
    _text = FTLabel(14, NO, [FTTheme text]);
    _text.numberOfLines = 0;
    _subscribe = [FTDeckKey icon:FTIconNone label:FTStr(@"Subscribe") target:self action:@selector(tapSubscribe)];
    _like = [FTDeckKey icon:FTIconLike label:FTStr(@"Like") target:self action:@selector(tapLike)];
    _dislike = [FTDeckKey icon:FTIconDislike label:FTStr(@"Dislike") target:self action:@selector(tapDislike)];
    _save = [FTDeckKey icon:FTIconBookmark label:FTStr(@"Save") target:self action:@selector(tapSave)];
    _deck = [[FTDeck alloc] initWithFrame:CGRectZero];
    _deck.keys = [NSArray arrayWithObjects:_subscribe, _like, _dislike, _save, nil];
    [_deck.channel addTarget:self action:@selector(tapChannel) forControlEvents:UIControlEventTouchUpInside];
    for (UIView *v in [NSArray arrayWithObjects:_title, _meta, _channel, _text, nil]) [_details addSubview:v];
    _related.delegate = nil;
    _related.dataSource = nil;
    _related = FTTable(self, CGRectZero);
    _shown = nil;
    _related.rowHeight = 96;
    _related.contentInset = UIEdgeInsetsMake(2, 0, 9, 0);
    _related.contentOffset = CGPointMake(0, -2);
    _comments = [[FTCommentsView alloc] initWithFrame:CGRectZero];
    _lists = FTSegments([NSArray arrayWithObjects:FTStr(@"Related"), FTStr(@"Comments"), nil], self, @selector(listChanged));
    _lists.selectedSegmentIndex = _showsComments ? 1 : 0;
    _seam = [[FTSeam alloc] initWithFrame:CGRectZero];
    for (UIView *v in [NSArray arrayWithObjects:_details, _deck, _related, _comments, _seam, _lists, _player, nil]) [self.view addSubview:v];
    [self showInfo];
}

- (void)viewDidUnload {
    // iOS 5 calls this for covered pages when memory is short.
    [super viewDidUnload];
    _related.delegate = nil;
    _related.dataSource = nil;
    _related = nil;
    _comments = nil;
}

// A page covered by another one, or by another tab, stops; coming back resumes at the same second.
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [[UIApplication sharedApplication] beginReceivingRemoteControlEvents];
    [self becomeFirstResponder];
    if (_active) return;
    _active = YES;
    if (_info) [self loadStreamAt:[[FTStore shared] positionFor:_item.itemId]]; else [self start];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (!_active) return;
    _active = NO;
    [self save];
    [self report];
    _request++;
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [_player stop];
    if (playing == self) playing = nil;
    if (_full) [self setFull:NO];
    // Asks SpringBoard and waits, so after the transition. A page that plays by then has said YES again or will soon.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 600 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (!playing) [UIApplication sharedApplication].idleTimerDisabled = NO;
    });
    [[UIApplication sharedApplication] endReceivingRemoteControlEvents];
    [[MPNowPlayingInfoCenter defaultCenter] setNowPlayingInfo:nil];
}
- (BOOL)canBecomeFirstResponder { return YES; }

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect b = self.view.bounds;
    if (_full) [self coverScreen];
    BOOL wide = b.size.width > b.size.height;
    // Around the picture: 6 points of shadow and 10 of the frame itself.
    CGFloat w = wide ? floorf(b.size.width * 0.64f) : b.size.width;
    CGFloat pw = w - 2 * 20, ph = floorf(pw * 9 / 16);
    _bezel.frame = CGRectMake(4, 8, w - 8, ph + 36);
    if (!_full) _player.frame = CGRectMake(20, 24, pw, ph);
    CGFloat y = CGRectGetMaxY(_bezel.frame);
    // Upright there is little room, so for the comments only the deck stays; the title is in the bar.
    BOOL alone = !wide && _showsComments;
    CGFloat deck = [FTDeck height], dh = alone ? deck + 12 : wide ? b.size.height - y - 4 : 220;
    _sheet.frame = CGRectMake(4, y - 2, w - 8, dh);
    _deck.frame = CGRectMake(10, y + 2, w - 20, deck);
    _deck.alone = alone;
    _details.hidden = alone;
    if (!alone) _details.frame = CGRectMake(12, y + 2 + deck, w - 24, dh - deck - 16);
    CGRect list = wide ? CGRectMake(w, 0, b.size.width - w, b.size.height) : CGRectMake(0, y + dh, w, b.size.height - y - dh);
    CGFloat top = wide ? 12 : 4;
    _lists.frame = CGRectMake(list.origin.x + floorf((list.size.width - 340) / 2), list.origin.y + top, 340, 30);
    _seam.frame = CGRectMake(list.origin.x, list.origin.y + top + 38, list.size.width, 2);
    CGFloat head = top + 44;
    _related.hidden = _seam.hidden = _showsComments;   // the comments have a slot in place of the seam
    _comments.hidden = !_showsComments;
    // Only the list that shows: resizing the other one costs as much, and it gets its place when it is chosen.
    [_showsComments ? (UIView *)_comments : _related setFrame:CGRectMake(list.origin.x, list.origin.y + head, list.size.width, list.size.height - head)];
    // iOS 5 does not lay out the contents of a view whose size has changed while it was hidden.
    [_comments setNeedsLayout];
    [self layoutDetails];
}

- (void)layoutDetails {
    CGFloat w = _details.bounds.size.width - 32, y = 13, h;
    if (w < 50) return;
    h = ceilf([_title.text sizeWithFont:_title.font constrainedToSize:CGSizeMake(w, 75) lineBreakMode:FTBreakWords].height);
    _title.frame = CGRectMake(16, y, w, h); y += h + 4;
    _meta.frame = CGRectMake(16, y, w, 20); y += 30;
    _text.frame = CGRectZero;
    if ([_text.text length]) {
        // Layers on the A4 cannot be taller than 2048 pixels.
        if (_measuredWidth != w || ![_measured isEqualToString:_text.text]) {
            _measured = _text.text;
            _measuredWidth = w;
            _measuredHeight = ceilf([_measured sizeWithFont:_text.font constrainedToSize:CGSizeMake(w, 1900) lineBreakMode:FTBreakWords].height);
        }
        _text.frame = CGRectMake(16, y, w, _measuredHeight); y += _measuredHeight;
    }
    _details.contentSize = CGSizeMake(_details.bounds.size.width, y + 20);
}

- (void)showInfo {
    NSString *channelId = [self channelId];
    BOOL signedIn = [FTAuth shared].signedIn;
    _title.text = self.title = _info.title ?: _stream.title ?: _item.title;
    NSMutableArray *meta = [NSMutableArray array];
    if (_info.views) [meta addObject:_info.views];
    if (_info.date) [meta addObject:_info.date];
    _meta.text = [meta count] ? [meta componentsJoinedByString:@" · "] : _item.meta;
    _deck.channel.enabled = channelId != nil;
    [_deck showChannel:_info.channel ?: _stream.author ?: _item.byline ?: channelId ? FTStr(@"Channel") : nil avatar:_info.avatar line:_info.subscribers];
    BOOL sub = [[FTStore shared] isSubscribed:channelId] || (signedIn && _info.subscribed);
    _subscribe.hidden = !channelId;
    _subscribe.on = sub;
    _subscribe.label = sub ? FTStr(@"Subscribed") : FTStr(@"Subscribe");
    _like.hidden = _dislike.hidden = !signedIn;
    _like.on = [_info.likeStatus isEqualToString:@"LIKE"];
    _dislike.on = [_info.likeStatus isEqualToString:@"DISLIKE"];
    BOOL saved = [[FTStore shared] isSaved:_item.itemId];
    _save.on = saved;
    _save.label = saved ? FTStr(@"Saved (button)") : FTStr(@"Save");
    NSString *d = _info.details ?: _infoError;
    _text.text = [d length] > 1500 ? [[d substringToIndex:1500] stringByAppendingString:@"…"] : d;
    [self layoutDetails];
    if (_shown != _info.related) { _shown = _info.related; [_related reloadData]; }
    [_lists setTitle:_info.commentCount ? [NSString stringWithFormat:FTStr(@"Comments (%@)"), _info.commentCount] : FTStr(@"Comments") forSegmentAtIndex:1];
    [_lists setWidth:_info.commentCount ? 140 : 170 forSegmentAtIndex:0];
    [_lists setWidth:_info.commentCount ? 200 : 170 forSegmentAtIndex:1];
    [self showComments];
}

// They are loaded only when somebody wants to read them.
- (void)showComments {
    if (!_showsComments) return;
    [_comments open:_info.commentsToken message:_info.commentsToken ? nil : _info ? FTStr(@"This video has no comments.") : _infoError];
}
- (void)listChanged {
    _showsComments = _lists.selectedSegmentIndex == 1;
    [_details setContentOffset:CGPointZero];
    [self showComments];
    [self.view setNeedsLayout];
}

- (NSString *)channelId { return _info.channelId ?: _stream.channelId ?: _item.channelId; }

#pragma mark Loading

- (void)start {
    NSUInteger request = ++_request;
    NSString *videoId = _item.itemId;
    _stream = nil;
    _info = nil;
    _infoError = nil;
    _heights = nil;
    _watchtime = nil;
    _caption = -1;
    _reported = 0;
    _height = 0;
    [_player waiting];
    _player.hasCaptions = _player.hasSounds = _player.hasQualities = NO;
    _player.live = NO;
    [_details setContentOffset:CGPointZero];
    [self showInfo];
    [self loadStreamAt:[[FTStore shared] positionFor:videoId]];
    [FTAPI watchInfo:videoId completion:^(FTWatchInfo *info, NSError *e) {
        if (request != self->_request) return;
        self->_info = info;
        self->_infoError = info ? nil : [e localizedDescription];
        [self showInfo];
    }];
    if ([FTAuth shared].signedIn) [FTAPI trackingFor:videoId completion:^(NSString *playback, NSString *watchtime) {
        if (request != self->_request) return;
        self->_cpn = FTRandomHex(8);
        self->_watchtime = watchtime;
        [FTAPI ping:[playback stringByAppendingFormat:@"&ver=2&cpn=%@&cmt=0&len=%.1f", self->_cpn, self->_player.length]];
    }];
}

- (void)loadStreamAt:(double)position {
    NSUInteger request = _request;
    [_player waiting];
    _player.hasSounds = _player.hasQualities = NO;
    [FTAPI stream:_item.itemId preparing:^{
        if (request == self->_request) [self->_player waitingFor:FTStr(@"Preparing videos that need your account. This takes about half a minute and is repeated only when YouTube updates its player.")];
    } completion:^(FTStream *stream, NSError *e) {
        if (request != self->_request) return;
        if (!stream) { [self->_player fail:[e localizedDescription]]; return; }
        self->_stream = stream;
        self->_player.knownLength = stream.length;
        self->_player.live = stream.live;
        self->_player.hasCaptions = [stream.captions count] > 0;
        [self showCaption:[self usualCaption]];
        [self showInfo];
        void (^opened)(NSArray *, NSError *) = ^(NSArray *heights, NSError *e2) {
            if (request != self->_request) return;
            if (!heights) { [self->_player fail:[e2 localizedDescription]]; return; }
            self->_heights = heights;
            self->_player.hasQualities = YES;
            self->_player.hasSounds = !stream.file && [[FTProxy shared].sounds count] > 1;
            [FTProxy shared].sound = [[self usualSound] objectForKey:@"id"];
            // The setting is an upper limit: take the best quality that fits under it.
            int limit = (int)[[NSUserDefaults standardUserDefaults] integerForKey:@"quality"];
            if (limit && !self->_height) {
                self->_height = [[heights objectAtIndex:0] intValue];
                for (NSNumber *h in heights) if ([h intValue] <= limit) self->_height = [h intValue];
            }
            [self startAudio];
            [self->_player load:[[FTProxy shared] urlForHeight:self->_height] at:stream.live ? 0 : MAX(position, [self->_item resumeAt:stream.length])];
            playing = self;
            [UIApplication sharedApplication].idleTimerDisabled = YES;
            [self nowPlaying];
        };
        if (stream.parts) {
            opened([[FTProxy shared] openParts:stream.parts], nil);
        } else if (stream.file) {
            [[FTProxy shared] openFile:stream.file height:stream.fileHeight];
            opened([NSArray arrayWithObject:[NSNumber numberWithInt:stream.fileHeight]], nil);
        } else {
            [[FTProxy shared] open:stream.hls completion:opened];
        }
    }];
    // Progress goes to the local history every 15 seconds, so a crash loses little.
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(heartbeat) object:nil];
    [self performSelector:@selector(heartbeat) withObject:nil afterDelay:15];
}

- (void)heartbeat {
    [self save];
    [UIApplication sharedApplication].idleTimerDisabled = _player.playing;
    [self performSelector:@selector(heartbeat) withObject:nil afterDelay:15];
}

- (void)save {
    double p = _player.position, len = _player.length;
    if (!_stream || p < 1 || fabs(p - _lastSaved) < 1) return;
    _lastSaved = p;
    FTItem *i = _item;
    if (!i.title) i.title = _stream.title;
    if (!i.byline) i.byline = _stream.author;
    if (!i.channelId) i.channelId = _stream.channelId;
    if (!i.badge && len > 0) i.badge = FTTimeString(len);
    // From here on this place counts, not the one the account gave.
    i.startAt = p;
    if (len > 0) i.progress = (float)(p / len);
    [[FTStore shared] watched:i position:_stream.live ? 0 : p length:_stream.live ? 0 : len];
}

// Tells the account how far the video was watched, as SmartTube does.
- (void)report {
    double p = _player.position;
    if (!_watchtime || _stream.live || p < 1) return;
    [FTAPI ping:[_watchtime stringByAppendingFormat:@"&ver=2&final=1&cpn=%@&len=%.1f&st=%.1f&et=%.1f&cmt=%.1f", _cpn, _player.length, _reported, p, p]];
    _reported = p;
}

// Every answer of the media server can take a tenth of a second.
- (void)startAudio {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        AVAudioSession *s = [AVAudioSession sharedInstance];
        [s setCategory:AVAudioSessionCategoryPlayback error:NULL];
        [s setActive:YES error:NULL];
    });
}

- (void)nowPlaying {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    NSString *t = _stream.title ?: _item.title;
    if (t) [d setObject:t forKey:MPMediaItemPropertyTitle];
    if (_stream.author) [d setObject:_stream.author forKey:MPMediaItemPropertyArtist];
    if (_stream.length > 0) [d setObject:[NSNumber numberWithDouble:_stream.length] forKey:MPMediaItemPropertyPlaybackDuration];
    [[MPNowPlayingInfoCenter defaultCenter] setNowPlayingInfo:d];
}

- (void)remoteControlReceivedWithEvent:(UIEvent *)e {
    if (e.type != UIEventTypeRemoteControl) return;
    if (e.subtype == UIEventSubtypeRemoteControlTogglePlayPause) [_player toggle];
    else if (e.subtype == UIEventSubtypeRemoteControlPlay) [_player play];
    else if (e.subtype == UIEventSubtypeRemoteControlPause) [_player pause];
}

- (void)enteredBackground {
    _backgrounded = YES;
    [self save];
    [[FTStore shared] flush];
    [self report];
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"background"]) [_player detachPicture:YES]; else [_player pause];
}
- (void)willEnterForeground {
    [[FTProxy shared] ensureRunning];
    if (_backgrounded) [_player detachPicture:NO];
    _backgrounded = NO;
}
- (void)willTerminate { [self save]; [[FTStore shared] flush]; }

#pragma mark Navigation

- (FTItem *)channelItem {
    FTItem *c = [[FTItem alloc] init];
    c.kind = FTItemChannel;
    c.itemId = [self channelId];
    c.title = _info.channel ?: _stream.author ?: _item.byline;
    c.thumb = _info.avatar;
    return c;
}

- (void)tapChannel {
    FTItem *c = [self channelItem];
    [self.navigationController pushViewController:[FTFeedVC feed:c.itemId heading:c.title] animated:YES];
}

- (void)tapSubscribe {
    BOOL on = !_subscribe.on;
    FTItem *c = [self channelItem];
    FTWatchInfo *info = _info;
    BOOL stored = [[FTStore shared] isSubscribed:c.itemId] != on;
    if (stored) [[FTStore shared] toggleChannel:c];
    info.subscribed = on;
    [self showInfo];
    if (on && !c.thumb) [FTAPI browse:c.itemId completion:^(FTPage *page, NSError *e) {
        [[FTStore shared] refreshChannel:c.itemId title:page.title thumb:page.avatar];
    }];
    if (![FTAuth shared].signedIn) return;
    [FTAPI setSubscribed:on channel:c.itemId completion:^(NSError *e) {
        if (!e || (info && info.subscribed != on)) return;
        // YouTube refused: show the state it still has.
        if (stored && [[FTStore shared] isSubscribed:c.itemId] == on) [[FTStore shared] toggleChannel:c];
        info.subscribed = !on;
        if (info == self->_info) [self showInfo];
        FTTell(on ? FTStr(@"Could not subscribe") : FTStr(@"Could not unsubscribe"), [e localizedDescription]);
    }];
}
- (void)setRating:(NSString *)status action:(NSString *)action {
    FTWatchInfo *info = _info;
    NSString *before = info.likeStatus;
    BOOL off = [before isEqualToString:status];
    NSString *now = off ? @"INDIFFERENT" : status;
    info.likeStatus = now;
    [self showInfo];
    [FTAPI rate:off ? @"removelike" : action video:_item.itemId completion:^(NSError *e) {
        if (!e || (info && ![info.likeStatus isEqualToString:now])) return;
        info.likeStatus = before;
        if (info == self->_info) [self showInfo];
        FTTell(FTStr(@"Could not save your rating"), [e localizedDescription]);
    }];
}
- (void)tapLike { [self setRating:@"LIKE" action:@"like"]; }
- (void)tapDislike { [self setRating:@"DISLIKE" action:@"dislike"]; }
- (void)tapSave {
    if (!_item.title) _item.title = _stream.title;
    [[FTStore shared] toggleSaved:_item];
    [self showInfo];
}

#pragma mark Player

// In full screen the picture lies over the bars of the tab controller. It turns with the device there.
- (void)coverScreen {
    UIView *root = self.tabBarController.view;
    if (_player.superview != root) [root addSubview:_player];
    _player.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _player.frame = [root convertRect:root.window.bounds fromView:nil];
}
- (void)setFull:(BOOL)full {
    _full = full;
    _player.fullscreen = full;
    if (full) { [self coverScreen]; return; }
    [[UIApplication sharedApplication] setStatusBarHidden:NO withAnimation:UIStatusBarAnimationNone];
    // The bars take their place below the status bar again.
    [self.navigationController setNavigationBarHidden:YES animated:NO];
    [self.navigationController setNavigationBarHidden:NO animated:NO];
    _player.autoresizingMask = UIViewAutoresizingNone;
    [self.view addSubview:_player];
    [self.view setNeedsLayout];
}
- (void)playerDidTapFullscreen:(FTPlayerView *)p { [self setFull:!_full]; }
// One tap brings back the controls together with the status bar.
- (void)player:(FTPlayerView *)p showsControls:(BOOL)shown {
    if (_full) [[UIApplication sharedApplication] setStatusBarHidden:!shown withAnimation:UIStatusBarAnimationFade];
}
- (void)playerDidTapRetry:(FTPlayerView *)p { [self loadStreamAt:MAX(_player.position, [[FTStore shared] positionFor:_item.itemId])]; }
- (void)playerDidFinish:(FTPlayerView *)p { [self save]; [self report]; }

- (void)playerDidTapQuality:(FTPlayerView *)p {
    if (![_heights count]) return;
    NSMutableArray *options = [NSMutableArray arrayWithObject:FTStr(@"Automatic")], *values = [NSMutableArray arrayWithObject:[NSNumber numberWithInt:0]];
    for (NSNumber *h in [_heights reverseObjectEnumerator]) { [options addObject:[NSString stringWithFormat:@"%@p", h]]; [values addObject:h]; }
    NSUInteger now = [values indexOfObject:[NSNumber numberWithInt:_height]];
    __weak FTPlayerView *player = p;
    [FTMenu showFrom:p.qualityButton title:FTStr(@"Quality") options:options selected:now == NSNotFound ? 0 : (NSInteger)now choose:^(NSInteger i) {
        self->_height = [[values objectAtIndex:(NSUInteger)i] intValue];
        double at = self->_stream.live ? 0 : self->_player.position;
        [self->_player load:[[FTProxy shared] urlForHeight:self->_height] at:at];
    } closed:^{ [player hideSoon]; }];
}

// es-419 -> es
static NSString *Family(NSString *language) { return [[language componentsSeparatedByString:@"-"] objectAtIndex:0]; }

// The dub in the language chosen last time, for any video that has it. nil: the original.
- (NSDictionary *)usualSound {
    NSString *language = [[NSUserDefaults standardUserDefaults] stringForKey:@"sound"];
    NSArray *sounds = [FTProxy shared].sounds;
    if (!language) return nil;
    for (NSDictionary *s in sounds) if ([[s objectForKey:@"language"] isEqual:language]) return s;
    // es-419 will do for es, and the other way round.
    for (NSDictionary *s in sounds) if ([Family([s objectForKey:@"language"]) isEqual:Family(language)]) return s;
    return nil;
}

// The original, the dub in the language of the iPad, then the others by name.
- (NSArray *)sortedSounds {
    NSString *own = Family([[NSLocale preferredLanguages] objectAtIndex:0]);
    NSLocale *locale = [[NSLocale alloc] initWithLocaleIdentifier:own];
    NSMutableArray *list = [NSMutableArray array];
    NSCountedSet *families = [NSCountedSet set];
    for (NSDictionary *s in [FTProxy shared].sounds) [families addObject:Family([s objectForKey:@"language"])];
    for (NSDictionary *s in [FTProxy shared].sounds) {
        // The country matters only next to another sound in the same language.
        NSString *language = [s objectForKey:@"language"], *shown = [families countForObject:Family(language)] > 1 ? language : Family(language);
        NSString *name = [locale displayNameForKey:NSLocaleIdentifier value:[shown stringByReplacingOccurrencesOfString:@"-" withString:@"_"]];
        if (![name length]) name = [s objectForKey:@"name"];
        BOOL original = [[s objectForKey:@"original"] boolValue];
        if (original) name = [NSString stringWithFormat:FTStr(@"Original: %@"), name];
        else if ([name length]) name = [[[name substringToIndex:1] uppercaseString] stringByAppendingString:[name substringFromIndex:1]];
        // Two sounds in one language differ in YouTube's own names.
        if ([[list valueForKey:@"title"] containsObject:name]) name = [s objectForKey:@"name"];
        NSMutableDictionary *d = [NSMutableDictionary dictionaryWithDictionary:s];
        [d setObject:[NSNumber numberWithInt:original ? 0 : [language isEqual:own] ? 1 : 2] forKey:@"order"];
        [d setObject:name forKey:@"title"];
        [list addObject:d];
    }
    return [list sortedArrayUsingDescriptors:[NSArray arrayWithObjects:[NSSortDescriptor sortDescriptorWithKey:@"order" ascending:YES],
            [NSSortDescriptor sortDescriptorWithKey:@"title" ascending:YES selector:@selector(localizedCaseInsensitiveCompare:)], nil]];
}

- (void)playerDidTapSound:(FTPlayerView *)p {
    NSArray *sounds = [self sortedSounds];
    if (![sounds count]) return;
    NSString *chosen = [FTProxy shared].sound;
    NSUInteger now = chosen ? [[sounds valueForKey:@"id"] indexOfObject:chosen] : 0;
    if (now == NSNotFound) now = 0;
    NSUInteger request = _request;
    __weak FTPlayerView *player = p;
    [FTMenu showFrom:p.soundButton title:FTStr(@"Sound") options:[sounds valueForKey:@"title"] selected:(NSInteger)now choose:^(NSInteger i) {
        if (request != self->_request || i == (NSInteger)now) return;
        NSDictionary *s = [sounds objectAtIndex:(NSUInteger)i];
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        if ([[s objectForKey:@"original"] boolValue]) [d removeObjectForKey:@"sound"]; else [d setObject:[s objectForKey:@"language"] forKey:@"sound"];
        [FTProxy shared].sound = [s objectForKey:@"id"];
        [self->_player load:[[FTProxy shared] urlForHeight:self->_height] at:self->_stream.live ? 0 : self->_player.position];
    } closed:^{ [player hideSoon]; }];
}

// Subtitles in the language chosen last time, for any video that has them.
- (NSInteger)usualCaption {
    NSString *language = [[NSUserDefaults standardUserDefaults] stringForKey:@"captions"];
    if (language) for (NSUInteger i = 0; i < [_stream.captions count]; i++)
        if ([[[_stream.captions objectAtIndex:i] objectForKey:@"language"] isEqual:language]) return (NSInteger)i;
    return -1;
}
- (void)showCaption:(NSInteger)index {
    _caption = index;
    _player.cues = nil;
    if (index < 0) return;
    FTStream *stream = _stream;
    [FTAPI captions:[[stream.captions objectAtIndex:(NSUInteger)index] objectForKey:@"url"] completion:^(NSArray *cues) {
        if (stream == self->_stream && self->_caption == index) self->_player.cues = cues;
    }];
}

- (void)playerDidTapCaptions:(FTPlayerView *)p {
    NSMutableArray *options = [NSMutableArray arrayWithObject:FTStr(@"Off")];
    for (NSDictionary *c in _stream.captions) [options addObject:[c objectForKey:@"name"]];
    __weak FTPlayerView *player = p;
    [FTMenu showFrom:p.captionsButton title:FTStr(@"Subtitles") options:options selected:_caption + 1 choose:^(NSInteger i) {
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        if (i) [d setObject:[[self->_stream.captions objectAtIndex:(NSUInteger)i - 1] objectForKey:@"language"] forKey:@"captions"];
        else [d removeObjectForKey:@"captions"];
        [self showCaption:i - 1];
    } closed:^{ [player hideSoon]; }];
}

#pragma mark Related videos

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return (NSInteger)[_info.related count]; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    FTCardCell *c = [t dequeueReusableCellWithIdentifier:@"r"] ?: [[FTCardCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"r"];
    [c setItems:[NSArray arrayWithObject:[_info.related objectAtIndex:(NSUInteger)ip.row]] columns:1 horizontal:YES target:self action:@selector(cardTapped:)];
    return c;
}
- (void)cardTapped:(FTCard *)card {
    if (card.item.kind == FTItemVideo) [self.navigationController pushViewController:[[FTWatchVC alloc] initWithItem:card.item] animated:YES];
    else [self.navigationController pushViewController:[FTFeedVC feed:card.item.itemId heading:card.item.title] animated:YES];
}
@end
