#import "FTFeedVC.h"
#import "FTSaveTo.h"
#import "FTPull.h"
#import "FTAPI.h"
#import "FTAuth.h"
#import "FTCore.h"
#import "FTQueue.h"
#import "FTQueueView.h"
#import "FTSearch.h"
#import "FTSkin.h"
#import "FTStore.h"
#import "FTUI.h"
#import "FTUpdate.h"
#import "FTWatchVC.h"
#import <QuartzCore/QuartzCore.h>

NSString *const FTShortsChanged = @"FTShortsChanged";

NSDictionary *FTTextLook(CGFloat size, BOOL white) {
    return [NSDictionary dictionaryWithObjectsAndKeys:[UIFont boldSystemFontOfSize:size], UITextAttributeFont,
            white ? [UIColor whiteColor] : [FTTheme text], UITextAttributeTextColor,
            [UIColor colorWithWhite:white ? 0 : 1 alpha:white ? 0.5f : 0.7f], UITextAttributeTextShadowColor,
            [NSValue valueWithUIOffset:UIOffsetMake(0, white ? -1 : 1)], UITextAttributeTextShadowOffset, nil];
}

UISegmentedControl *FTSegments(NSArray *titles, id target, SEL action) {
    UISegmentedControl *s = [[UISegmentedControl alloc] initWithItems:titles];
    [s setBackgroundImage:[FTSkin segment:NO pressed:NO] forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
    [s setBackgroundImage:[FTSkin segment:NO pressed:YES] forState:UIControlStateHighlighted barMetrics:UIBarMetricsDefault];
    [s setBackgroundImage:[FTSkin segment:YES pressed:NO] forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
    [s setDividerImage:[FTSkin segmentDivider] forLeftSegmentState:UIControlStateNormal rightSegmentState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
    [s setTitleTextAttributes:FTTextLook(13, NO) forState:UIControlStateNormal];
    [s setTitleTextAttributes:FTTextLook(13, YES) forState:UIControlStateSelected];
    [s addTarget:target action:action forControlEvents:UIControlEventValueChanged];
    return s;
}

#pragma mark Base page

@implementation FTPageVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [FTSkin fabric];
}
- (NSString *)heading { return self.navigationItem.title; }
- (void)setHeading:(NSString *)heading { self.navigationItem.title = heading; }
- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)o { return YES; }

- (void)openItem:(FTItem *)item {
    UIViewController *v = item.kind == FTItemVideo ? [[FTWatchVC alloc] initWithItem:item] : [FTFeedVC feed:item.itemId heading:item.title];
    [self.navigationController pushViewController:v animated:YES];
}
@end

// A key of the navigation bar with a picture: iOS 5 makes the pictures of its own keys white.
@interface FTBarKey : UIButton
@end
@implementation FTBarKey
+ (FTBarKey *)icon:(FTIcon)icon label:(NSString *)label target:(id)target action:(SEL)action {
    FTBarKey *b = [self buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(0, 0, 44, 44);
    [b setImage:FTIconImage(icon, 20, [FTTheme text]) forState:UIControlStateNormal];
    [b setBackgroundImage:[FTSkin key:0 pressed:NO height:30] forState:UIControlStateNormal];
    [b setBackgroundImage:[FTSkin key:0 pressed:YES height:30] forState:UIControlStateHighlighted];
    b.adjustsImageWhenHighlighted = NO;
    b.accessibilityLabel = label;
    [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}
// The key is 30 points high, the area that takes the touch 44.
- (CGRect)backgroundRectForBounds:(CGRect)b { return CGRectMake(0, floorf((b.size.height - 30) / 2), b.size.width, 30); }
@end

#pragma mark Grid

typedef enum { FTFeedRemote, FTFeedHome, FTFeedSubscriptions, FTFeedHistory, FTFeedSaved, FTFeedQueue, FTFeedPlaylists } FTFeedKind;

@interface FTFeedVC () <UITableViewDataSource, UITableViewDelegate> {
@public
    FTFeedKind _kind;
    NSString *_browseId;
@protected
    FTPage *_page;
    UITableView *_table;
    NSArray *_rows;                 // NSString for a heading, NSArray for a row of items
    NSDictionary *_pockets;         // number of a row -> FTShelf whose next part can be loaded there
    NSUInteger _columns;
    NSInteger _lastRow;
    NSUInteger _request;            // answers to older requests are dropped
    BOOL _loading;
    BOOL _search;
    BOOL _stale;
    UIActivityIndicatorView *_spinner;
    UILabel *_message;
    FTButton *_retry, *_signIn;
    UIBarButtonItem *_account, *_subscribe, *_refresh, *_busy, *_key;
    FTPull *_pull;
    FTSearchBox *_box;
    UIBarButtonItem *_boxItem;
    BOOL _asked;                    // the user pressed "Refresh" and expects an answer
    BOOL _hasLine;                  // the first row is the line about the channel
    UIView *_more;                  // below the last row while more can be loaded
    UIActivityIndicatorView *_moreSpinner;
    FTButton *_moreRetry;
    UILabel *_hint;
}
@end

// A tab with a few pages behind a segmented control.
@interface FTSectionsVC : FTFeedVC
+ (FTSectionsVC *)sections:(NSArray *)pages heading:(NSString *)heading;
- (void)forget;                 // all that was loaded
@end

// The same query among videos, channels and playlists.
@interface FTResultsVC : FTSectionsVC
@property (nonatomic, copy) NSString *query;
@end

@implementation FTFeedVC

+ (FTFeedVC *)make:(FTFeedKind)kind browse:(NSString *)browseId heading:(NSString *)heading {
    FTFeedVC *v = [[self alloc] init];
    v->_kind = kind;
    v->_browseId = [browseId copy];
    v.heading = heading;
    return v;
}
+ (FTFeedVC *)feed:(NSString *)b heading:(NSString *)h { return [self make:FTFeedRemote browse:b heading:h]; }
+ (FTFeedVC *)home { return [self make:FTFeedHome browse:nil heading:FTStr(@"Home")]; }
+ (FTFeedVC *)explore {
    return [FTSectionsVC sections:[NSArray arrayWithObjects:[self feed:@"FEtopics_music" heading:FTStr(@"Music")], [self feed:@"FEtopics_gaming" heading:FTStr(@"Gaming")],
                                   [self feed:@"FEtopics_news" heading:FTStr(@"News")], [self feed:@"FEtopics_sports" heading:FTStr(@"Sports")], nil] heading:FTStr(@"Explore")];
}
+ (FTFeedVC *)results:(NSString *)query {
    // The filters of YouTube's search. Without one the TV search is mostly Shorts.
    FTResultsVC *v = (FTResultsVC *)[FTResultsVC sections:[NSArray arrayWithObjects:[self feed:@"EgIQAQ==" heading:FTStr(@"Videos")], [self feed:@"EgIQAg==" heading:FTStr(@"Channels")],
                                                           [self feed:@"EgIQAw==" heading:FTStr(@"Playlists")], nil] heading:FTStr(@"Search")];
    v.query = query;
    return v;
}
+ (FTFeedVC *)subscriptions { return [self make:FTFeedSubscriptions browse:nil heading:FTStr(@"Subscriptions")]; }
+ (FTFeedVC *)library {
    return [FTSectionsVC sections:[NSArray arrayWithObjects:[self make:FTFeedHistory browse:nil heading:FTStr(@"History")],
                                   [self make:FTFeedSaved browse:nil heading:FTStr(@"Saved")], [self make:FTFeedQueue browse:nil heading:FTStr(@"Queue")],
                                   [self make:FTFeedPlaylists browse:nil heading:FTStr(@"Playlists")], nil] heading:FTStr(@"Library")];
}

- (id)init {
    if ((self = [super init])) {
        NSNotificationCenter *n = [NSNotificationCenter defaultCenter];
        [n addObserver:self selector:@selector(authChanged:) name:FTAuthChanged object:nil];
        [n addObserver:self selector:@selector(storeChanged) name:FTStoreChanged object:nil];
        [n addObserver:self selector:@selector(queueChanged) name:FTQueueChanged object:nil];
        [n addObserver:self selector:@selector(shortsChanged) name:FTShortsChanged object:nil];
        [n addObserver:self selector:@selector(playlistChanged:) name:FTPlaylistChanged object:nil];
    }
    return self;
}
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    _table.delegate = nil;
    _table.dataSource = nil;
}

- (void)viewDidUnload {
    // iOS 5 calls this when memory is short: let go of the cells and their pictures, the loaded page stays.
    [super viewDidUnload];
    _table.delegate = nil;
    _table.dataSource = nil;
    _table = nil;
    _rows = nil;
}

// Kept on the iPad: always up to date, nothing to refresh.
- (BOOL)isLocal { return _kind == FTFeedSaved || _kind == FTFeedQueue || (![FTAuth shared].signedIn && (_kind == FTFeedHistory || _kind == FTFeedSubscriptions || _kind == FTFeedPlaylists)); }
- (BOOL)canRefresh { return ![self isChannel] && ![self isLocal]; }
- (BOOL)isChannel { return _kind == FTFeedRemote && [_browseId hasPrefix:@"UC"]; }

- (void)viewDidLoad {
    [super viewDidLoad];
    // iOS 5 may unload and rebuild this view; the loaded page itself survives.
    _table.delegate = nil;
    _table.dataSource = nil;
    _table = FTTable(self, CGRectZero);
    _table.contentInset = UIEdgeInsetsMake(8, 0, 8, 0);
    __weak FTFeedVC *weak = self;
    _pull = [[FTPull alloc] initWithTable:_table action:^{ [weak tapRefresh]; }];
    [self.view addSubview:_table];
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    [self.view addSubview:_spinner];
    _message = FTEngrave(FTLabel(17, YES, [FTTheme light]), NO);
    _message.numberOfLines = 0;
    _message.textAlignment = FTAlignCenter;
    [self.view addSubview:_message];
    _retry = [FTButton icon:FTIconNone label:FTStr(@"Try Again") target:self action:@selector(reload)];
    _retry.filled = YES;
    _retry.hidden = YES;
    [self.view addSubview:_retry];
    _signIn = [FTButton icon:FTIconPerson label:FTStr(@"Sign In with a Code") target:self action:@selector(tapSignIn)];
    _signIn.filled = YES;
    _signIn.hidden = YES;
    [self.view addSubview:_signIn];
    [self makeFooters];
    if (!_box) {
        __weak FTFeedVC *me = self;
        _box = [[FTSearchBox alloc] initWithAction:^(NSString *q) { [me search:q]; }];
        _boxItem = [[UIBarButtonItem alloc] initWithCustomView:_box];
    }
    if ([self.navigationController.viewControllers objectAtIndex:0] == self)
        _account = [[UIBarButtonItem alloc] initWithCustomView:[FTBarKey icon:FTIconCog label:FTStr(@"Settings") target:self action:@selector(tapAccount)]];
    self.navigationItem.leftItemsSupplementBackButton = YES;
    if ([self isChannel]) {
        _subscribe = [[UIBarButtonItem alloc] initWithTitle:@"" style:UIBarButtonItemStyleBordered target:self action:@selector(toggleSubscription)];
        _subscribe.possibleTitles = [NSSet setWithObjects:FTStr(@"Subscribe"), FTStr(@"Subscribed"), nil];     // one width for both
        [self updateSubscribe];
        [self showKey:nil];
    } else {
        _refresh = [[UIBarButtonItem alloc] initWithCustomView:[FTBarKey icon:FTIconRefresh label:FTStr(@"Refresh") target:self action:@selector(tapRefresh)]];
        UIView *place = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 44, 44)];
        UIActivityIndicatorView *wheel = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
        wheel.center = CGPointMake(22, 22);
        [wheel startAnimating];
        [place addSubview:wheel];
        _busy = [[UIBarButtonItem alloc] initWithCustomView:place];
        [self updateRefresh];
    }
    _columns = 0;
    if (_page) [self show]; else if (!_loading) [self reload]; else [_spinner startAnimating];
}

- (void)makeFooters {
    _more = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 60)];
    UIViewAutoresizing middle = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    _moreSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];
    _moreSpinner.center = CGPointMake(160, 30);
    _moreSpinner.autoresizingMask = middle;
    _moreRetry = [FTButton icon:FTIconNone label:FTStr(@"Try Again") target:self action:@selector(tapMore)];
    _moreRetry.filled = YES;
    _moreRetry.hidden = YES;
    _moreRetry.frame = CGRectMake(90, 8, 140, 44);
    _moreRetry.autoresizingMask = middle;
    [_more addSubview:_moreSpinner];
    [_more addSubview:_moreRetry];
    _hint = FTEngrave(FTLabel(14, NO, [FTTheme light]), NO);
    _hint.text = FTStr(@"Touch and hold a video to remove it.");
    _hint.textAlignment = FTAlignCenter;
    _hint.frame = CGRectMake(0, 0, 320, 44);
    [_table addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)]];
}

// The search field is always in the right corner, on a channel with "Subscribe" beside it. The other keys are on the left,
// so that the middle stays free for a title or segments.
- (void)showKey:(UIBarButtonItem *)key {
    if (key == _key && self.navigationItem.rightBarButtonItems) return;
    _key = key;
    [self placeBox];
    NSMutableArray *left = [NSMutableArray array];
    if (_account) [left addObject:_account];
    if (key) [left addObject:key];
    self.navigationItem.leftBarButtonItems = left;
}
- (void)placeBox { self.navigationItem.rightBarButtonItems = [NSArray arrayWithObjects:_boxItem, _subscribe, nil]; }
- (void)search:(NSString *)query { [self.navigationController pushViewController:[FTFeedVC results:query] animated:YES]; }

// The wheel takes the place of "Refresh" while the page on the screen is being replaced.
- (void)updateRefresh {
    if (!_refresh) return;
    if (_pull.enabled != [self canRefresh]) _pull.enabled = [self canRefresh];
    if (!_loading) [_pull close:YES];
    [self showKey:![self canRefresh] ? nil : _loading && _page ? _busy : _refresh];
}
- (void)tapRefresh { _asked = YES; [self reload]; }

- (void)tapAccount { [FTAccountVC showFrom:self]; }
- (void)tapSignIn { [[FTAccountVC showFrom:self] signIn]; }

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (_stale) { _stale = NO; [self reload]; }
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect r = self.view.bounds;
    _table.frame = r;
    _spinner.center = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
    _message.frame = CGRectMake(60, CGRectGetMidY(r) - 80, r.size.width - 120, 80);
    _retry.frame = CGRectMake(CGRectGetMidX(r) - 70, CGRectGetMidY(r) + 16, 140, 44);
    CGFloat w = [_signIn fittingWidth];
    _signIn.frame = CGRectMake(floorf(CGRectGetMidX(r) - w / 2), CGRectGetMidY(r) + 16, w, 44);
    NSUInteger columns = r.size.width > 900 ? 4 : r.size.width > 600 ? 3 : 2;
    if (columns != _columns) { _columns = columns; [self buildRows]; }
}

#pragma mark Loading

- (void)authChanged:(NSNotification *)n {
    if (n.object) return;   // only the account name arrived
    if (_kind == FTFeedHome || _kind == FTFeedSubscriptions || _kind == FTFeedHistory || _kind == FTFeedPlaylists) { _page = nil; [self refreshWhenVisible]; }
}
- (void)storeChanged {
    if ([self isLocal]) [self refreshWhenVisible];
    [self updateSubscribe];
}
- (void)playlistChanged:(NSNotification *)n {
    if (_kind == FTFeedPlaylists || [_browseId isEqualToString:[@"VL" stringByAppendingString:n.object]]) [self refreshWhenVisible];
}
- (void)queueChanged { if (_kind == FTFeedQueue) [self refreshWhenVisible]; }
- (void)shortsChanged { if (![self isLocal]) [self refreshWhenVisible]; }
- (void)refreshWhenVisible {
    if ([self isViewLoaded] && self.view.window) [self reload]; else _stale = YES;
}

- (void)showLocal:(NSArray *)items empty:(NSString *)empty {
    _page = [[FTPage alloc] init];
    if ([items count]) {
        FTShelf *s = [[FTShelf alloc] init];
        [s.items addObjectsFromArray:items];
        [_page.shelves addObject:s];
    }
    [self show];
    _message.text = [items count] ? nil : empty;
    _signIn.hidden = [items count] || (_kind != FTFeedSubscriptions && _kind != FTFeedPlaylists);
}

- (void)reload {
    NSUInteger request = ++_request;
    _loading = NO;
    _message.text = nil;
    _retry.hidden = _signIn.hidden = YES;
    [_moreSpinner stopAnimating];
    _moreRetry.hidden = YES;
    if (!_page) [self buildRows];       // nothing old under the wheel or a message
    BOOL signedIn = [FTAuth shared].signedIn;
    NSString *browse = _browseId;
    switch (_kind) {
        case FTFeedRemote: break;
        case FTFeedSaved: [self showLocal:[FTStore shared].saved empty:FTStr(@"Videos you save while watching will appear here.")]; return;
        case FTFeedQueue:
            [self showLocal:[FTQueue shared].waiting empty:FTStr(@"Touch and hold a video to add it to the queue.")];
            [[FTQueue shared] performSelector:@selector(seen) withObject:nil afterDelay:0];
            return;
        case FTFeedHistory:
            if (!signedIn) { [self showLocal:[FTStore shared].history empty:FTStr(@"You have not watched anything yet.")]; return; }
            browse = @"FEhistory"; break;
        case FTFeedSubscriptions:
            if (!signedIn) { [self showLocal:[FTStore shared].channels empty:FTStr(@"Subscribe to channels on their pages, or sign in to see your subscriptions.")]; return; }
            browse = @"FEsubscriptions"; break;
        case FTFeedPlaylists:       // begins with the liked videos and "Watch Later"
            if (!signedIn) { [self showLocal:nil empty:FTStr(@"Sign in to see your playlists and Watch Later.")]; return; }
            browse = @"FEplaylist_aggregation"; break;
        case FTFeedHome:
            if (!signedIn) { [self loadHome:[NSArray arrayWithObjects:@"FEtopics_music", @"FEtopics_gaming", @"FEtopics_sports", nil] into:nil request:request]; return; }
            browse = @"FEtopics"; break;
    }
    _loading = YES;
    if (!_page) [_spinner startAnimating];
    [self updateRefresh];
    [FTAPI browse:browse completion:^(FTPage *page, NSError *e) {
        if (request != self->_request) return;
        [self finish:page error:e];
    }];
}

// Without an account YouTube's own home feed is empty, so build one from its public sections.
- (void)loadHome:(NSArray *)feeds into:(FTPage *)begun request:(NSUInteger)request {
    _loading = YES;
    if (!_page) [_spinner startAnimating];
    [self updateRefresh];
    [FTAPI browse:[feeds objectAtIndex:0] completion:^(FTPage *page, NSError *e) {
        if (request != self->_request) return;
        FTPage *all = begun;
        if (page) {
            if (!all) {
                all = [[FTPage alloc] init];
                NSMutableArray *unfinished = [NSMutableArray array];
                for (FTItem *i in [FTStore shared].history) if (i.progress > 0.02f && i.progress < 0.95f && [unfinished count] < 3) [unfinished addObject:i];
                if ([unfinished count]) {
                    FTShelf *s = [[FTShelf alloc] init];
                    s.title = FTStr(@"Continue Watching");
                    [s.items addObjectsFromArray:unfinished];
                    [all.shelves addObject:s];
                }
            }
            NSUInteger taken = 0;
            for (FTShelf *s in page.shelves) {
                NSMutableArray *videos = [NSMutableArray array];
                BOOL cut = [s.items count] > 12;
                for (FTItem *i in s.items) if (i.kind == FTItemVideo && [videos count] < 12) [videos addObject:i];
                if ([videos count] < 3 || taken >= 2) continue;
                s.items = videos;
                if (cut) s.continuation = nil;
                [all.shelves addObject:s];
                taken++;
            }
        }
        BOOL last = [feeds count] == 1;
        if ([all.shelves count] || last) [self finish:all error:e];
        if (!last) [self loadHome:[feeds subarrayWithRange:NSMakeRange(1, [feeds count] - 1)] into:all request:request];
    }];
}

- (void)finish:(FTPage *)page error:(NSError *)error {
    _loading = NO;
    [_spinner stopAnimating];
    if (page) {
        _page = page;
        [self show];
        _message.text = [page.shelves count] ? nil : FTStr(@"Nothing here yet.");
    } else if (!_page) {
        _message.text = [error localizedDescription];
        _retry.hidden = NO;
    } else if (_asked) {
        FTTell(FTStr(@"Could not refresh"), [error localizedDescription]);
    }
    _asked = NO;
    [self updateRefresh];
}

- (void)loadMore {
    if (_loading || !_page.continuation || !_moreRetry.hidden) return;
    _loading = YES;
    [_moreSpinner startAnimating];
    NSUInteger request = _request;
    FTPage *page = _page;
    [FTAPI more:page.continuation visitor:page.visitor search:_search completion:^(FTPage *next, NSError *e) {
        if (request != self->_request) return;
        self->_loading = NO;
        [self->_moreSpinner stopAnimating];
        if (!next) { self->_moreRetry.hidden = NO; return; }
        NSUInteger before = [self->_rows count];
        [page append:next];
        [self buildRows];
        if ([self->_rows count] > before) [self fillScreen];
    }];
}

// A short first page cannot be scrolled, so nothing else would ask for the next one.
- (void)fillScreen {
    dispatch_async(dispatch_get_main_queue(), ^{
        if ([self->_rows count] && CGRectGetMaxY([self->_table rectForSection:0]) < self->_table.bounds.size.height) [self loadMore];
    });
}

- (void)pocketTapped:(FTPocket *)p {
    if (p.shelf.loading || !p.shelf.continuation) return;
    p.shelf.loading = YES;
    [p update];
    [self loadShelf:p.shelf tries:3];
}

// A part may hold nothing but Shorts, which are left out: then the next one is asked for at once.
- (void)loadShelf:(FTShelf *)s tries:(int)tries {
    FTPage *page = _page;
    [FTAPI more:s.continuation visitor:s.visitor search:NO completion:^(FTPage *next, NSError *e) {
        if (page != self->_page) return;
        if (next && ![s add:next] && s.continuation && tries > 1) { [self loadShelf:s tries:tries - 1]; return; }
        s.loading = NO;
        s.failed = !next;
        if (next) { s.expanded = YES; [self buildRows]; return; }
        for (UITableViewCell *c in [self->_table visibleCells]) if ([c isKindOfClass:[FTCardCell class]]) [[(FTCardCell *)c pocket] update];
    }];
}

- (void)tapMore { _moreRetry.hidden = YES; [self loadMore]; }

#pragma mark Display

- (void)show {
    [_spinner stopAnimating];
    if ([self isChannel]) [[FTStore shared] refreshChannel:_browseId title:_page.title thumb:_page.avatar];
    if ([self.heading length] == 0 || [self isChannel]) if (_page.title) self.heading = _page.title;
    [self updateSubscribe];
    [self updateRefresh];
    [_moreSpinner stopAnimating];
    _moreRetry.hidden = YES;
    [self.view setNeedsLayout];
    [self buildRows];
    [self fillScreen];
}

- (void)buildRows {
    if (!_columns) return;
    NSMutableArray *rows = [NSMutableArray array];
    NSMutableDictionary *pockets = [NSMutableDictionary dictionary];
    _hasLine = [self isChannel] && ([_page.subtitle length] || _page.avatar);
    if (_hasLine) [rows addObject:_page.subtitle ?: @""];
    for (FTShelf *s in _page.shelves) {
        if ([s.title length]) [rows addObject:s.title];
        NSUInteger n = [s.items count];
        // A lone shelf goes on by scrolling: its continuation is the one of the page.
        BOOL pocket = s.continuation && ![s.continuation isEqualToString:_page.continuation];
        // The pocket is the last place of a full row; what it leaves no room for waits until it is touched.
        if (pocket) { if (n + 1 > _columns) n -= (n + 1) % _columns; }
        // The home page only samples its sections, so it ends them with a full row.
        else if (_kind == FTFeedHome && !s.expanded && n > _columns) n -= n % _columns;
        for (NSUInteger i = 0; i < n; i += _columns)
            [rows addObject:[s.items subarrayWithRange:NSMakeRange(i, MIN(_columns, n - i))]];
        if (pocket && n) [pockets setObject:s forKey:[NSNumber numberWithUnsignedInteger:[rows count] - 1]];
    }
    _rows = rows;
    _pockets = pockets;
    BOOL removable = [rows count] && [self isLocal] && _kind != FTFeedSubscriptions;
    UIView *footer = _page.continuation ? _more : removable ? _hint : nil;
    if (_table.tableFooterView != footer) _table.tableFooterView = footer;
    [_table reloadData];
}

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return (NSInteger)[_rows count]; }

- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)ip {
    if ([[_rows objectAtIndex:(NSUInteger)ip.row] isKindOfClass:[NSString class]]) return !_hasLine || ip.row ? 54 : _page.avatar ? 80 : 32;
    CGFloat w = floorf((t.bounds.size.width - 28 - 8 * (_columns - 1)) / _columns);
    return [FTCard heightForWidth:w];
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    id row = [_rows objectAtIndex:(NSUInteger)ip.row];
    if (_hasLine && ip.row == 0 && _page.avatar) {
        FTHeaderCell *c = [t dequeueReusableCellWithIdentifier:@"a"] ?: [[FTHeaderCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"a"];
        [c showChannel:self.heading avatar:_page.avatar line:row];
        return c;
    }
    if ([row isKindOfClass:[NSString class]]) {
        FTHeaderCell *c = [t dequeueReusableCellWithIdentifier:@"h"] ?: [[FTHeaderCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"h"];
        c.plain = _hasLine && ip.row == 0;
        c.title = row;
        return c;
    }
    FTCardCell *c = [t dequeueReusableCellWithIdentifier:@"c"] ?: [[FTCardCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"c"];
    [c setItems:row columns:_columns horizontal:NO target:self action:@selector(cardTapped:)];
    FTShelf *pocket = [_pockets objectForKey:[NSNumber numberWithInteger:ip.row]];
    if (pocket) [c showPocket:pocket target:self action:@selector(pocketTapped:)];
    // Have the next two rows in the direction of the movement drawn before they are needed.
    NSInteger step = ip.row < _lastRow ? -1 : 1;
    _lastRow = ip.row;
    NSMutableArray *ahead = [NSMutableArray array];
    for (NSInteger i = ip.row + step; i >= 0 && i < (NSInteger)[_rows count] && [ahead count] < 2; i += step)
        if ([[_rows objectAtIndex:(NSUInteger)i] isKindOfClass:[NSArray class]]) [ahead addObject:[_rows objectAtIndex:(NSUInteger)i]];
    [FTCardCell expect:ahead size:CGSizeMake(t.bounds.size.width, [self tableView:t heightForRowAtIndexPath:ip]) columns:_columns horizontal:NO];
    return c;
}

- (void)cardTapped:(FTCard *)card {
    FTItem *item = card.item;
    if (item.kind == FTItemVideo) {
        // A playlist goes on by itself.
        if (_kind == FTFeedRemote && [_browseId hasPrefix:@"VL"]) [[FTQueue shared] playList:_page title:self.heading from:item.itemId];
        else if (_kind == FTFeedQueue) [[FTQueue shared] play:item.itemId];
    }
    [self openItem:item];
}

- (void)held:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    UIView *v = [_table hitTest:[g locationInView:_table] withEvent:nil];
    while (v && ![v isKindOfClass:[FTCard class]]) v = v.superview;
    FTItem *item = [(FTCard *)v item];
    if (item.kind != FTItemVideo) return;
    if (_kind == FTFeedQueue) {
        [FTMenu confirmFrom:v title:item.title button:FTStr(@"Remove from Queue") action:^{ [[FTQueue shared] remove:item.itemId]; }];
        return;
    }
    BOOL saved = _kind == FTFeedSaved;
    [FTQueueView askFrom:v item:item playing:nil removal:![self isLocal] ? nil : saved ? FTStr(@"Remove from Saved") : FTStr(@"Remove from History") action:^{
        if (!saved) [[FTStore shared] forget:item.itemId];
        else if ([[FTStore shared] isSaved:item.itemId]) [[FTStore shared] toggleSaved:item];
    }];
}

- (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d { [_pull released]; }
- (void)scrollViewDidScroll:(UIScrollView *)s {
    [_pull scrolled];
    if ([_rows count] && s.contentOffset.y > s.contentSize.height - s.bounds.size.height * 2) [self loadMore];
}

#pragma mark Subscription

- (void)updateSubscribe {
    if (!_subscribe) return;
    BOOL on = [[FTStore shared] isSubscribed:_browseId];
    _subscribe.title = on ? FTStr(@"Subscribed") : FTStr(@"Subscribe");
    [_subscribe setBackgroundImage:[FTSkin key:on pressed:NO height:30] forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
    [_subscribe setBackgroundImage:[FTSkin key:on pressed:YES height:30] forState:UIControlStateHighlighted barMetrics:UIBarMetricsDefault];
    [_subscribe setTitleTextAttributes:FTTextLook(12, on) forState:UIControlStateNormal];
}

- (void)toggleSubscription {
    FTItem *c = [[FTItem alloc] init];
    c.kind = FTItemChannel;
    c.itemId = _browseId;
    c.title = self.heading;
    c.thumb = _page.avatar;
    [[FTStore shared] toggleChannel:c];
    if (![FTAuth shared].signedIn) return;
    BOOL on = [[FTStore shared] isSubscribed:c.itemId];
    [FTAPI setSubscribed:on channel:c.itemId completion:^(NSError *e) {
        if (!e || [[FTStore shared] isSubscribed:c.itemId] != on) return;
        [[FTStore shared] toggleChannel:c];     // YouTube refused: back to the state it still has
        FTTell(on ? FTStr(@"Could not subscribe") : FTStr(@"Could not unsubscribe"), [e localizedDescription]);
    }];
}
@end

#pragma mark Sections

@implementation FTSectionsVC {
    NSArray *_sections;             // FTFeedVC that only say what to load
    NSMutableDictionary *_pages;    // loaded sections by number
    NSUInteger _now;
    UISegmentedControl *_segments;
    CGFloat _wide;                  // of the segments
}
+ (FTSectionsVC *)sections:(NSArray *)pages heading:(NSString *)heading {
    FTSectionsVC *v = [[self alloc] init];
    v->_sections = pages;
    v.heading = heading;            // for back buttons: the bar itself shows the control
    [v take:0];
    return v;
}
- (void)take:(NSUInteger)i {
    FTFeedVC *s = [_sections objectAtIndex:i];
    _now = i;
    _kind = s->_kind;
    _browseId = s->_browseId;
}
- (void)forget { _page = nil; _pages = nil; }
- (void)shortsChanged { _pages = nil; [super shortsChanged]; }
- (void)playlistChanged:(NSNotification *)n {
    for (NSUInteger i = 0; i < [_sections count]; i++)
        if (((FTFeedVC *)[_sections objectAtIndex:i])->_kind == FTFeedPlaylists) [_pages removeObjectForKey:[NSNumber numberWithUnsignedInteger:i]];
    [super playlistChanged:n];
}
- (void)authChanged:(NSNotification *)n { if (!n.object) _pages = nil; [super authChanged:n]; }

- (void)viewDidLoad {
    [super viewDidLoad];
    _segments = FTSegments([_sections valueForKey:@"heading"], self, @selector(sectionChanged));
    _segments.selectedSegmentIndex = (NSInteger)_now;
    _segments.frame = CGRectMake(0, 0, 288, 44);     // held upright, 300 would no longer stand in the middle
    self.navigationItem.titleView = _segments;
    // Equal segments, unless a word would touch the edges of its own.
    CGFloat all = 0, widest = 0, n = [_sections count];
    CGFloat w[4] = {0};
    for (NSUInteger i = 0; i < [_sections count] && i < 4; i++) {
        w[i] = ceilf([[[_sections objectAtIndex:i] heading] sizeWithFont:[UIFont boldSystemFontOfSize:13]].width);
        all += w[i];
        widest = MAX(widest, w[i]);
    }
    _wide = MAX(288, 2 * ceilf((all + 20 * n) / 2));
    if (widest + 16 > _wide / n) for (NSUInteger i = 0; i < [_sections count] && i < 4; i++) [_segments setWidth:floorf(w[i] + (_wide - all) / n) forSegmentAtIndex:i];
    CGRect f = _segments.frame;
    f.size.width = _wide;
    _segments.frame = f;
}
// Long words need more than the field leaves them when the iPad is held upright. Then the field gives way, so that the
// segments still stand in the middle.
- (void)fitBox:(UIInterfaceOrientation)o {
    CGFloat w = UIInterfaceOrientationIsLandscape(o) ? kSearchWidth : MIN(kSearchWidth, 364 - _wide / 2);
    if (_box.bounds.size.width == w) return;
    _box.width = w;
    self.navigationItem.rightBarButtonItems = nil;
    [self placeBox];
}
- (void)willRotateToInterfaceOrientation:(UIInterfaceOrientation)o duration:(NSTimeInterval)d {
    [super willRotateToInterfaceOrientation:o duration:d];
    [self fitBox:o];
}
// The history of the account grows with every video. A list being read is left alone.
- (void)viewWillAppear:(BOOL)animated {
    if (_kind == FTFeedHistory && ![self isLocal] && _page && _table.contentOffset.y <= 0) _stale = YES;
    [super viewWillAppear:animated];
    [self fitBox:self.interfaceOrientation];
}
- (void)sectionChanged {
    if (!_pages) _pages = [[NSMutableDictionary alloc] init];
    if (_page) [_pages setObject:_page forKey:[NSNumber numberWithUnsignedInteger:_now]];
    [self take:(NSUInteger)_segments.selectedSegmentIndex];
    _page = [self isLocal] ? nil : [_pages objectForKey:[NSNumber numberWithUnsignedInteger:_now]];
    [_pull close:NO];
    [_table setContentOffset:CGPointMake(0, -_table.contentInset.top)];
    _request++;                     // an answer for the section just left is dropped
    _loading = NO;
    _message.text = nil;
    _retry.hidden = _signIn.hidden = YES;
    [_moreSpinner stopAnimating];
    _moreRetry.hidden = YES;
    [self buildRows];
    [_spinner stopAnimating];
    [self updateRefresh];
    if (!_page) [self reload];
}
@end

#pragma mark Search results

@implementation FTResultsVC
- (BOOL)canRefresh { return NO; }
- (void)viewDidLoad {
    [super viewDidLoad];
    _search = YES;
    _box.query = _query;
}
// Another search takes the place of this one instead of piling up pages. It goes on among the same kind of things.
- (void)search:(NSString *)query {
    self.query = query;
    _box.query = query;
    [self forget];
    [_table setContentOffset:CGPointMake(0, -_table.contentInset.top)];
    [self reload];
}
- (void)reload {
    NSUInteger request = ++_request;
    _loading = YES;
    _message.text = nil;
    _retry.hidden = YES;
    [_moreSpinner stopAnimating];
    _moreRetry.hidden = YES;
    if (!_page) [self buildRows];
    [_spinner startAnimating];
    [self ask:request again:YES];
}
// Now and then YouTube answers with an empty page, and with a full one a moment later.
- (void)ask:(NSUInteger)request again:(BOOL)again {
    [FTAPI search:_query filter:_browseId completion:^(FTPage *page, NSError *e) {
        if (request != self->_request) return;
        if (page && ![page.shelves count] && again) { [self ask:request again:NO]; return; }
        [self finish:page error:e];
        if (page && ![page.shelves count]) self->_message.text = FTStr(@"Nothing found.");
    }];
}
@end

#pragma mark Account and settings

// A grouped table, like the system's own Settings.
@interface FTAccountVC () <UITableViewDataSource, UITableViewDelegate> {
    UITableView *_table;
    UISwitch *_shorts, *_left, *_background, *_updates;
    NSString *_status, *_code, *_help;
    BOOL _waiting;
}
@end

@implementation FTAccountVC
// One for the whole app: signing in goes on while its window is closed.
+ (FTAccountVC *)showFrom:(UIViewController *)page {
    static FTAccountVC *account;
    static UINavigationController *window;
    if (!account) {
        account = [[FTAccountVC alloc] init];
        window = [[UINavigationController alloc] initWithRootViewController:account];
        window.modalPresentationStyle = UIModalPresentationFormSheet;
        account.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:account action:@selector(tapDone)];
    }
    [[FTAuth shared] loadAccount];      // the name or the picture may have changed
    if (!window.presentingViewController) [page presentViewController:window animated:YES completion:nil];
    return account;
}
- (void)tapDone { [self dismissViewControllerAnimated:YES completion:nil]; }
- (id)init {
    if ((self = [super init])) {
        self.heading = FTStr(@"Settings");
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refresh) name:FTAuthChanged object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refresh) name:FTUpdateChanged object:nil];
    }
    return self;
}
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[FTAuth shared] cancel];
    _table.delegate = nil;
    _table.dataSource = nil;
}

- (UISwitch *)toggle:(SEL)action {
    UISwitch *s = [[UISwitch alloc] initWithFrame:CGRectZero];
    s.onTintColor = [UIColor colorWithRed:0.84f green:0.16f blue:0.12f alpha:1];
    [s addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    return s;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    _table.delegate = nil;
    _table.dataSource = nil;
    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.dataSource = self;
    _table.delegate = self;
    [self.view addSubview:_table];
    _shorts = [self toggle:@selector(tapShorts)];
    _left = [self toggle:@selector(tapLeft)];
    _background = [self toggle:@selector(tapBackground)];
    _updates = [self toggle:@selector(tapUpdates)];
    [self refresh];
}
- (void)refresh {
    BOOL in = [FTAuth shared].signedIn;
    if (in) _waiting = NO;
    if (!_waiting) {
        _code = nil;
        _status = in ? ([FTAuth shared].accountName ?: FTStr(@"Signed in")) : FTStr(@"You are not signed in");
        _help = in ? FTStr(@"Home, subscriptions and history come from your account.")
                   : FTStr(@"Search, channels and playback work without signing in; history and subscriptions are then kept on this iPad. You never type your password here: you confirm a code on your phone or computer. Your Google account will list the access as “YouTube on TV”, and you can revoke it there.");
    }
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    _shorts.on = [d boolForKey:@"showShorts"];
    _left.on = [d boolForKey:@"shortsLeft"];
    _background.on = [d boolForKey:@"background"];
    _updates.on = [FTUpdate shared].automatic;
    [_table reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 4; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 0 ? (_code ? 3 : 2) : s == 1 ? (_shorts.on ? 4 : 3) : s == 2 ? 1 : 3; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return s == 0 ? FTStr(@"Account") : s == 1 ? FTStr(@"Playback") : s == 2 ? FTStr(@"History") : FTStr(@"App"); }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    return s == 0 ? _help : s == 1 ? FTStr(@"The first iPad plays video up to 720p.") : s == 3 ? [FTUpdate shared].status : nil;
}
- (BOOL)isCode:(NSIndexPath *)ip { return ip.section == 0 && ip.row == 1 && _code; }
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)ip { return [self isCode:ip] ? 84 : [self isPerson:ip] ? 60 : 44; }

// Whoever is signed in, with the picture of the account as a print. A person stands in for a picture that is missing.
- (BOOL)isPerson:(NSIndexPath *)ip { return ip.section == 0 && ip.row == 0 && [FTAuth shared].signedIn; }
- (void)addPhoto:(UITableViewCell *)c {
    static const CGRect place = {{6, 6}, {36, 36}};
    static UIImage *print;
    if (!print) {
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(48, 48), NO, 0);
        [FTSkin drawPrintAround:place];
        [FTIconImage(FTIconPerson, 28, [UIColor colorWithRed:0.71f green:0.73f blue:0.76f alpha:1]) drawAtPoint:CGPointMake(10, 10)];
        print = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    }
    c.imageView.image = print;
    FTAvatar *photo = [[FTAvatar alloc] initWithFrame:place];
    photo.opaque = NO;
    photo.backgroundColor = [UIColor clearColor];
    photo.url = [FTAuth shared].accountPhoto;
    [c.imageView addSubview:photo];
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    if (ip.section == 0) {
        if (ip.row == 0) {
            c.textLabel.text = _status;
            if ([self isPerson:ip]) [self addPhoto:c];
            if (_waiting) {
                UIActivityIndicatorView *w = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
                [w startAnimating];
                c.accessoryView = w;
            }
        } else if ([self isCode:ip]) {
            c.textLabel.text = _code;
            c.textLabel.font = [UIFont boldSystemFontOfSize:48];
            c.textLabel.textColor = [FTTheme accentInk];
        } else {
            c.textLabel.text = _waiting ? FTStr(@"Cancel") : [FTAuth shared].signedIn ? FTStr(@"Sign Out") : FTStr(@"Sign In with a Code");
            c.selectionStyle = UITableViewCellSelectionStyleGray;
            if (!_waiting && ![FTAuth shared].signedIn) c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    } else if (ip.section == 1) {
        if (ip.row == 0) {
            NSInteger q = [[NSUserDefaults standardUserDefaults] integerForKey:@"quality"];
            c.textLabel.text = FTStr(@"Quality");
            c.detailTextLabel.text = q ? [NSString stringWithFormat:FTStr(@"Up to %dp"), (int)q] : FTStr(@"Automatic");
            c.selectionStyle = UITableViewCellSelectionStyleGray;
        } else {
            BOOL left = ip.row == 2 && _shorts.on;      // a setting of Shorts, there only together with them
            c.textLabel.text = ip.row == 1 ? FTStr(@"Show Shorts") : left ? FTStr(@"Shorts: Controls on the Left") : FTStr(@"Audio with the Screen Off");
            c.accessoryView = ip.row == 1 ? _shorts : left ? _left : _background;
            c.accessoryView.accessibilityLabel = c.textLabel.text;
        }
    } else if (ip.section == 3) {
        FTUpdate *u = [FTUpdate shared];
        if (ip.row == 0) {
            c.textLabel.text = FTStr(@"Version");
            c.detailTextLabel.text = u.installed;
        } else if (ip.row == 1) {
            c.textLabel.text = u.offered ? [NSString stringWithFormat:FTStr(@"Update to %@"), u.offered] : FTStr(@"Check for Updates");
            c.selectionStyle = UITableViewCellSelectionStyleGray;
            if (u.checking) {
                UIActivityIndicatorView *w = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
                [w startAnimating];
                c.accessoryView = w;
            }
        } else {
            c.textLabel.text = FTStr(@"Check Every Day");
            c.accessoryView = _updates;
            _updates.accessibilityLabel = c.textLabel.text;
        }
    } else {
        c.textLabel.text = FTStr(@"Clear History on This iPad");
        c.selectionStyle = UITableViewCellSelectionStyleGray;
    }
    return c;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    UITableViewCell *c = [t cellForRowAtIndexPath:ip];
    if (ip.section == 0 && ip.row == (_code ? 2 : 1)) [self tapAccount:c];
    else if (ip.section == 1 && ip.row == 0) [self tapQuality:c.detailTextLabel];
    else if (ip.section == 2) [FTMenu confirmFrom:c.textLabel title:FTStr(@"The watch and search history on this iPad will be deleted.") button:FTStr(@"Delete History") action:^{ [[FTStore shared] clearHistory]; }];
    else if (ip.section == 3 && ip.row == 1) { if ([FTUpdate shared].offered) [[FTUpdate shared] offer]; else [[FTUpdate shared] check]; }
}

- (void)tapAccount:(UITableViewCell *)cell {
    if (_waiting) { [[FTAuth shared] cancel]; _waiting = NO; [self refresh]; return; }
    if ([FTAuth shared].signedIn) {
        [FTMenu confirmFrom:cell.textLabel title:FTStr(@"The history and subscriptions of your account will disappear from this iPad but stay on YouTube.") button:FTStr(@"Sign Out") action:^{ [[FTAuth shared] signOut]; }];
        return;
    }
    [self signIn];
}

// Goes on after the window is closed: the code is being entered on another device.
- (void)signIn {
    if (_waiting || [FTAuth shared].signedIn) return;
    _waiting = YES;
    _status = FTStr(@"Getting a code…");
    _help = nil;
    [self refresh];
    __weak FTAccountVC *weak = self;
    [[FTAuth shared] beginWithCode:^(NSString *code, NSString *url) {
        FTAccountVC *me = weak;
        if (!me) return;
        me->_status = FTStr(@"Enter this code on your phone or computer");
        me->_code = code;
        me->_help = [NSString stringWithFormat:FTStr(@"Open %@, enter the code and confirm the sign-in. This page will update by itself."), [url stringByReplacingOccurrencesOfString:@"https://www." withString:@""]];
        [me refresh];
    } done:^(NSError *error) {
        FTAccountVC *me = weak;
        if (!me) return;
        me->_waiting = NO;
        [me refresh];
        if (error) { me->_help = [error localizedDescription]; [me->_table reloadData]; }
    }];
}

- (void)flip:(NSString *)key to:(BOOL)on { [[NSUserDefaults standardUserDefaults] setBool:on forKey:key]; }
- (void)tapShorts {
    if (_shorts.on == [[NSUserDefaults standardUserDefaults] boolForKey:@"showShorts"]) return;
    [self flip:@"showShorts" to:_shorts.on];
    NSArray *row = [NSArray arrayWithObject:[NSIndexPath indexPathForRow:2 inSection:1]];
    if (_shorts.on) [_table insertRowsAtIndexPaths:row withRowAnimation:UITableViewRowAnimationFade];
    else [_table deleteRowsAtIndexPaths:row withRowAnimation:UITableViewRowAnimationFade];
    [[NSNotificationCenter defaultCenter] postNotificationName:FTShortsChanged object:nil];
}
- (void)tapLeft { [self flip:@"shortsLeft" to:_left.on]; }
- (void)tapUpdates { [FTUpdate shared].automatic = _updates.on; }
- (void)tapBackground { [self flip:@"background" to:_background.on]; }
- (void)tapQuality:(UIView *)anchor {
    int values[] = {0, 360, 480, 720};
    NSInteger now = [[NSUserDefaults standardUserDefaults] integerForKey:@"quality"], selected = 0;
    for (int i = 0; i < 4; i++) if (values[i] == now) selected = i;
    [FTMenu showFrom:anchor title:FTStr(@"Video Quality") options:[NSArray arrayWithObjects:FTStr(@"Automatic"), FTStr(@"Up to 360p"), FTStr(@"Up to 480p"), FTStr(@"Up to 720p"), nil] selected:selected choose:^(NSInteger i) {
        int v[] = {0, 360, 480, 720};
        [[NSUserDefaults standardUserDefaults] setInteger:v[i] forKey:@"quality"];
        [self refresh];
    } closed:nil];
}
@end
