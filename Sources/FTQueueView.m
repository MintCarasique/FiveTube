#import "FTQueueView.h"
#import "FTAuth.h"
#import "FTSaveTo.h"
#import "FTCore.h"
#import "FTDeck.h"
#import "FTQueue.h"
#import "FTSkin.h"
#import "FTUI.h"

static const CGFloat kHead = 46, kRow = 62, kNowRow = 74, kKeys = 50;

// All texts of a row in one opaque layer: four labels would cost the A4 four times as much. They are drawn
// off the main thread and kept, because drawing them while the list moves takes longer than a frame.
@interface FTQueueText : UIView {
@public
    FTItem *_item;
    NSString *_when;
    BOOL _on, _past, _bare;     // plays now; is over; the list is being edited
    NSString *_shown;           // the video whose texts are in the layer
}
@property (copy) NSString *key;     // what the layer is to show; read by the drawing thread
- (void)show;
@end
@implementation FTQueueText
@synthesize key = _key;

static UIImage *DrawRow(FTItem *item, NSString *when, BOOL on, BOOL past, BOOL bare, CGSize size, CGFloat scale, UIColor *ground) {
    UIGraphicsBeginImageContextWithOptions(size, YES, scale);
    [ground set];
    UIRectFill(CGRectMake(0, 0, size.width, size.height));
    CGFloat w = size.width;
    UIFont *bold = [UIFont boldSystemFontOfSize:14], *small = [UIFont systemFontOfSize:12], *length = [UIFont boldSystemFontOfSize:12];
    UIColor *ink = past ? [FTTheme secondary] : [FTTheme text];
    CGFloat side = bare ? 0 : MAX([item.badge sizeWithFont:length].width, [when sizeWithFont:small].width);
    if (on) side = MAX(side, 48);
    CGFloat room = w - 10 - (side > 0 ? ceilf(side) + 10 : 0);
    [ink set];
    CGSize s = [item.title sizeWithFont:bold constrainedToSize:CGSizeMake(room, on ? 18 : 36) lineBreakMode:FTBreakTail];
    [item.title drawInRect:CGRectMake(0, 6, room, s.height) withFont:bold lineBreakMode:FTBreakTail];
    if (!on && !bare) [item.badge drawInRect:CGRectMake(w - 10 - side, 7, side + 1, 16) withFont:length lineBreakMode:FTBreakTail alignment:2];
    [(on ? [FTTheme accentInk] : [FTTheme secondary]) set];
    [(on ? FTStr(@"Now playing") : item.byline) drawInRect:CGRectMake(0, 7 + s.height, room, 16) withFont:small lineBreakMode:FTBreakTail];
    if (!on && !bare) [when drawInRect:CGRectMake(w - 10 - side, 25, side + 1, 16) withFont:small lineBreakMode:FTBreakTail alignment:2];
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

+ (NSCache *)cache {
    static NSCache *c;
    if (!c) { c = [[NSCache alloc] init]; [c setCountLimit:40]; }
    return c;
}
- (void)layoutSubviews { [super layoutSubviews]; [self show]; }
- (void)show {
    static dispatch_queue_t queue;
    if (!queue) queue = dispatch_queue_create("FTQueueTexts", NULL);
    CGSize size = self.bounds.size;
    if (!_item || size.width < 60) return;
    self.layer.contentsGravity = kCAGravityTopLeft;     // no stretching while the row moves aside for the keys
    NSString *key = [NSString stringWithFormat:@"%d %d %d%d%d %@ %@ %@\n%@", (int)size.width, (int)size.height, _on, _past, _bare, _item.itemId, _item.badge, _when, _item.title];
    if ([key isEqualToString:self.key]) return;
    self.key = key;
    UIImage *ready = [[FTQueueText cache] objectForKey:key];
    if (ready || ![_shown isEqualToString:_item.itemId]) [self put:ready];
    if (ready) return;
    FTItem *item = _item;
    NSString *when = _when;
    BOOL on = _on, past = _past, bare = _bare;
    UIColor *ground = self.backgroundColor;
    CGFloat scale = [UIScreen mainScreen].scale;
    __weak FTQueueText *weak = self;
    dispatch_async(queue, ^{ @autoreleasepool {
        if (![weak.key isEqualToString:key]) return;        // it has left the screen already
        UIImage *image = DrawRow(item, when, on, past, bare, size, scale, ground);
        dispatch_async(dispatch_get_main_queue(), ^{
            [[FTQueueText cache] setObject:image forKey:key];
            if ([weak.key isEqualToString:key]) [weak put:image];
        });
    } });
}
- (void)put:(UIImage *)image {
    self.layer.contentsScale = image ? image.scale : 1;
    self.layer.contents = (__bridge id)image.CGImage;
    _shown = image ? _item.itemId : nil;
}
@end

@interface FTQueueCell : UITableViewCell {
@public
    FTThumb *_picture;
    FTQueueText *_text;
    UIView *_mark, *_filled;
    UIImageView *_groove, *_bar;
    UILabel *_rest;
    float _part;
}
@end
@implementation FTQueueCell
- (id)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if (!(self = [super initWithStyle:style reuseIdentifier:rid])) return nil;
    BOOL on = [rid isEqualToString:@"now"];
    UIColor *ground = on ? [UIColor colorWithRed:0.902f green:0.886f blue:0.843f alpha:1] : [FTTheme paper];
    self.backgroundView = [[UIView alloc] initWithFrame:CGRectZero];
    self.backgroundView.backgroundColor = ground;
    self.selectionStyle = on ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleGray;
    _picture = [[FTThumb alloc] initWithFrame:CGRectMake(10, 7, 85, 48)];
    _text = [[FTQueueText alloc] initWithFrame:CGRectZero];
    _text.backgroundColor = ground;
    _text.userInteractionEnabled = NO;
    [self.contentView addSubview:_picture];
    [self.contentView addSubview:_text];
    self.isAccessibilityElement = YES;
    if (on) {
        _mark = [[UIView alloc] initWithFrame:CGRectZero];
        _mark.backgroundColor = [UIColor colorWithRed:0.84f green:0.16f blue:0.11f alpha:1];
        _groove = [[UIImageView alloc] initWithImage:[FTSkin groove:NO]];
        _filled = [[UIView alloc] initWithFrame:CGRectZero];
        _filled.clipsToBounds = YES;
        _bar = [[UIImageView alloc] initWithImage:[FTSkin groove:YES]];
        _rest = FTLabel(12, YES, [FTTheme text]);
        _rest.backgroundColor = ground;
        _rest.textAlignment = 2;
        [_filled addSubview:_bar];
        for (UIView *v in [NSArray arrayWithObjects:_mark, _groove, _filled, _rest, nil]) [self.contentView addSubview:v];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize b = self.contentView.bounds.size;
    _text.frame = CGRectMake(105, 1, b.width - 105, _mark ? 54 : 60);
    if (!_mark) return;
    _mark.frame = CGRectMake(0, 0, 4, b.height);
    _rest.frame = CGRectMake(b.width - 70, 8, 60, 16);
    _groove.frame = CGRectMake(10, 61, b.width - 20, _groove.image.size.height);
    _bar.frame = _groove.bounds;
    [self showPart];
}
- (NSString *)accessibilityLabel {
    NSMutableArray *words = [NSMutableArray array];
    if (_text->_on) [words addObject:FTStr(@"Now playing")];
    FTItem *i = _text->_item;
    for (NSString *s in [NSArray arrayWithObjects:i.title ?: @"", i.byline ?: @"", i.badge ?: @"", _text->_when, nil]) if ([s length]) [words addObject:s];
    return [words componentsJoinedByString:@", "];
}
- (void)showPart { _filled.frame = CGRectMake(10, 61, roundf(_groove.bounds.size.width * _part), 5); }
@end

// A key of the bar's height on paper, with 44 points for the finger.
@interface FTPaperKey : UIButton
@end
@implementation FTPaperKey
+ (FTPaperKey *)label:(NSString *)label target:(id)target action:(SEL)action {
    FTPaperKey *b = [self buttonWithType:UIButtonTypeCustom];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:12];
    b.titleLabel.shadowOffset = CGSizeMake(0, 1);
    [b setTitle:label forState:UIControlStateNormal];
    [b setTitleColor:[FTTheme text] forState:UIControlStateNormal];
    [b setTitleShadowColor:[UIColor colorWithWhite:1 alpha:0.7f] forState:UIControlStateNormal];
    [b setBackgroundImage:[FTSkin key:0 pressed:NO height:30] forState:UIControlStateNormal];
    [b setBackgroundImage:[FTSkin key:0 pressed:YES height:30] forState:UIControlStateHighlighted];
    [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}
- (CGRect)backgroundRectForBounds:(CGRect)b { return CGRectMake(0, floorf((b.size.height - 30) / 2), b.size.width, 30); }
- (CGFloat)fittingWidth { return MAX(64, ceilf([[self titleForState:UIControlStateNormal] sizeWithFont:self.titleLabel.font].width) + 24); }
@end

@interface FTQueueView () <UITableViewDataSource, UITableViewDelegate>
@end

@implementation FTQueueView {
    UIImageView *_sheet, *_well;
    UILabel *_title, *_line, *_empty;
    UIView *_edge;
    FTPaperKey *_edit, *_clear;
    FTDeckKey *_shuffle, *_repeat;
    UITableView *_table;
    NSArray *_items, *_times;       // when each begins, "" when nobody knows
    NSString *_playing, *_end;      // the video on the page; when all is over
    double _position, _length, _begins;     // when the one after this begins, 0 while it stands still
    NSInteger _now;
    NSUInteger _index;              // the row of the video on the page
    BOOL _other;                    // the page plays another video, so another row is the tall one
    BOOL _mine;                     // the table already shows the change
}

- (id)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    _sheet = [[UIImageView alloc] initWithImage:[FTSkin paper]];
    _well = [[UIImageView alloc] initWithImage:[FTSkin well]];
    _title = FTLabel(15, YES, [FTTheme text]);
    _line = FTLabel(12, NO, [FTTheme secondary]);
    _edge = [[UIView alloc] initWithFrame:CGRectZero];
    _edge.backgroundColor = [FTTheme line];
    _edit = [FTPaperKey label:FTStr(@"Edit") target:self action:@selector(tapEdit)];
    _clear = [FTPaperKey label:FTStr(@"Clear") target:self action:@selector(tapClear)];
    _shuffle = [FTDeckKey icon:FTIconNone label:FTStr(@"Shuffle") target:self action:@selector(tapShuffle)];
    _repeat = [FTDeckKey icon:FTIconNone label:FTStr(@"Repeat") target:self action:@selector(tapRepeat)];
    [_shuffle setCorners:UIRectCornerTopLeft | UIRectCornerBottomLeft];
    [_repeat setCorners:UIRectCornerTopRight | UIRectCornerBottomRight];
    _table = FTTable(self, CGRectZero);
    _table.backgroundColor = [FTTheme paper];
    _table.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    _table.separatorColor = [FTTheme line];
    _table.indicatorStyle = UIScrollViewIndicatorStyleDefault;
    _table.allowsSelectionDuringEditing = NO;
    _table.tableFooterView = [[UIView alloc] initWithFrame:CGRectZero];     // no lines below the last row
    _empty = FTEngrave(FTLabel(17, YES, [FTTheme light]), NO);
    _empty.text = FTStr(@"Touch and hold a video to add it to the queue.");
    _empty.numberOfLines = 0;
    _empty.textAlignment = FTAlignCenter;
    for (UIView *v in [NSArray arrayWithObjects:_sheet, _title, _line, _edit, _clear, _table, _edge, _well, _shuffle, _repeat, _empty, nil]) [self addSubview:v];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(queueChanged) name:FTQueueChanged object:nil];
    [self queueChanged];
    return self;
}
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    _table.delegate = nil;
    _table.dataSource = nil;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize b = self.bounds.size;
    if (b.width < 100 || b.height < 150) return;
    CGRect paper = CGRectMake(12, 4, b.width - 24, b.height - 4 - kKeys - 20);
    // The shadow of the sheet lies around it.
    _sheet.frame = CGRectMake(paper.origin.x - 6, paper.origin.y - 4, paper.size.width + 12, paper.size.height + 12);
    CGFloat w = [_edit fittingWidth], x = CGRectGetMaxX(paper) - 8 - w;
    _edit.frame = CGRectMake(x, paper.origin.y + 1, w, 44);
    if (!_clear.hidden) { w = [_clear fittingWidth]; x -= w + 8; _clear.frame = CGRectMake(x, paper.origin.y + 1, w, 44); }
    _title.frame = CGRectMake(24, paper.origin.y + 5, x - 32, 19);
    _line.frame = CGRectMake(24, paper.origin.y + 24, x - 32, 16);
    _edge.frame = CGRectMake(paper.origin.x, paper.origin.y + kHead - 1, paper.size.width, 1);
    _table.frame = CGRectMake(paper.origin.x, paper.origin.y + kHead, paper.size.width, paper.size.height - kHead - 3);
    CGFloat y = CGRectGetMaxY(paper) + 10, keys = MIN(paper.size.width, 345), k = floorf((keys - 8) / 2);
    x = floorf((b.width - keys) / 2);
    _well.frame = CGRectMake(x, y, 2 * k + 8, _well.image.size.height);
    _shuffle.frame = CGRectMake(x + 3, y + 3, k, 44);
    _repeat.frame = CGRectMake(x + 5 + k, y + 3, k, 44);
    _empty.frame = CGRectMake(40, floorf(b.height / 2) - 60, b.width - 80, 80);
}

#pragma mark State

// The table asks for the height of every row, so the search is done only once.
- (NSUInteger)playingIndex { return _index; }
- (void)findPlaying { _index = _playing ? [[_items valueForKey:@"itemId"] indexOfObject:_playing] : NSNotFound; }

- (void)queueChanged {
    FTQueue *q = [FTQueue shared];
    // A video that has ended changes no row, and a new table would close the key "Delete".
    BOOL same = _items && [_items isEqualToArray:q.items] && _now == q.now;
    _items = [NSArray arrayWithArray:q.items];
    [self findPlaying];
    _now = q.now;
    [self countTimes];
    BOOL none = ![q.waiting count] && [self playingIndex] == NSNotFound;
    if (none && _table.editing) [self stopEditing];
    for (UIView *v in [NSArray arrayWithObjects:_sheet, _title, _line, _edge, _edit, _table, _well, _shuffle, _repeat, nil]) v.hidden = none;
    _clear.hidden = none || !_table.editing;
    _empty.hidden = !none;
    _shuffle.on = q.shuffled;
    _repeat.on = q.repeats;
    [self showLine];
    if (same && !_other) [self refill]; else if (!_mine) [_table reloadData];
    if (self.window && !self.hidden) [q performSelector:@selector(seen) withObject:nil afterDelay:0];
}
- (void)didMoveToWindow { [super didMoveToWindow]; if (self.window && !self.hidden) [[FTQueue shared] seen]; }
- (void)setHidden:(BOOL)hidden {
    [super setHidden:hidden];
    if (hidden && _table.editing) [self stopEditing];
    if (!hidden && self.window) [[FTQueue shared] seen];
}

- (void)playing:(NSString *)videoId position:(double)position length:(double)length paused:(BOOL)paused {
    BOOL other = ![videoId isEqualToString:_playing];
    _playing = [videoId copy];
    if (other) [self findPlaying];
    _position = position;
    _length = length;
    NSUInteger n = [self playingIndex];
    if (_length <= 0 && n != NSNotFound) _length = FTSeconds([(FTItem *)[_items objectAtIndex:n] badge]);
    double begins = paused || _length <= 0 ? 0 : [NSDate timeIntervalSinceReferenceDate] + MAX(0, _length - _position);
    // The clock and the player never agree to the second: small steps are left out.
    BOOL moved = fabs(begins - _begins) > 20;
    if (moved) _begins = begins;
    if (other) { _other = YES; [self queueChanged]; _other = NO; [self showPlaying]; return; }
    if (moved) { [self countTimes]; [self showLine]; for (FTQueueCell *c in [_table visibleCells]) [self fill:c at:[_table indexPathForCell:c]]; }
    else for (FTQueueCell *c in [_table visibleCells]) if (c->_mark) [self showPosition:c];
}

- (void)showPlaying {
    [self layoutIfNeeded];
    NSUInteger n = [self playingIndex];
    if (n != NSNotFound && !_table.editing) [_table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:(NSInteger)n inSection:0] atScrollPosition:UITableViewScrollPositionTop animated:NO];
}

static NSString *Clock(double time) {
    static NSDateFormatter *f;
    if (!f) { f = [[NSDateFormatter alloc] init]; f.dateStyle = NSDateFormatterNoStyle; f.timeStyle = NSDateFormatterShortStyle; }
    return [f stringFromDate:[NSDate dateWithTimeIntervalSinceReferenceDate:time]];
}

- (void)countTimes {
    FTQueue *q = [FTQueue shared];
    NSMutableArray *times = [NSMutableArray array];
    double at = _begins;
    for (NSUInteger i = 0; i < [_items count]; i++) {
        FTItem *item = [_items objectAtIndex:i];
        BOOL counts = (NSInteger)i > q.now && ![item.itemId isEqual:_playing];
        [times addObject:counts && at > 0 && at - _begins < 86400 ? [NSString stringWithFormat:FTStr(@"at %@"), Clock(at)] : @""];
        double length = FTSeconds(item.badge);
        if (counts) at = at > 0 && length > 0 ? at + length : 0;
    }
    _times = times;
    _end = q.unfinished || q.repeats || at <= 0 || at - _begins >= 86400 ? nil : Clock(at);
}

- (void)showLine {
    FTQueue *q = [FTQueue shared];
    NSUInteger ahead = 0, count = [_items count], n = [self playingIndex];
    for (NSUInteger i = (NSUInteger)(q.now + 1); i < count; i++) if (i != n) ahead++;
    if (n != NSNotFound && (NSInteger)n == q.now && [q waits:_playing]) ahead++;    // with the one that is on
    if (q.repeats) ahead = count;
    NSString *s;
    if (!q.title && !ahead) s = FTStr(@"All watched");
    else if (!q.title) s = ahead == 1 ? FTStr(@"1 video") : [NSString stringWithFormat:FTStr(@"%d videos"), (int)ahead];
    else if (q.unfinished) s = [NSString stringWithFormat:FTStr(@"Playlist, video %d"), (int)MAX(1, q.now + 1)];
    else s = [NSString stringWithFormat:FTStr(@"Playlist, %d of %d"), (int)MAX(1, q.now + 1), (int)count];
    if (_end && ahead && !_table.editing) s = [NSString stringWithFormat:FTStr(@"%@, ends at %@"), s, _end];
    _title.text = q.title ?: FTStr(@"Queue");
    _line.text = s;
}

#pragma mark Rows

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return (NSInteger)[_items count]; }
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)ip { return (NSUInteger)ip.row == [self playingIndex] ? kNowRow : kRow; }

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    NSString *rid = (NSUInteger)ip.row == [self playingIndex] ? @"now" : @"row";
    FTQueueCell *c = [t dequeueReusableCellWithIdentifier:rid] ?: [[FTQueueCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid];
    [self fill:c at:ip];
    return c;
}

- (void)fill:(FTQueueCell *)c at:(NSIndexPath *)ip {
    if (!ip || (NSUInteger)ip.row >= [_items count]) return;
    FTItem *i = [_items objectAtIndex:(NSUInteger)ip.row];
    FTQueueText *t = c->_text;
    c->_picture.item = i;
    t->_item = i;
    t->_when = [_times objectAtIndex:(NSUInteger)ip.row];
    t->_on = c->_mark != nil;
    t->_past = ip.row < [FTQueue shared].now;
    t->_bare = _table.editing;
    c->_picture.alpha = t->_past ? 0.5f : 1;
    [t show];
    if (t->_on) [self showPosition:c];
}
- (void)showPosition:(FTQueueCell *)c {
    c->_rest.hidden = _table.editing;
    NSString *rest = _length > 0 ? [@"\u2212" stringByAppendingString:FTTimeString(MAX(0, _length - _position))] : nil;
    if (![rest isEqualToString:c->_rest.text]) c->_rest.text = rest;
    c->_part = _length > 0 ? (float)MIN(1, _position / _length) : 0;
    [c showPart];
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if ((NSUInteger)ip.row != [self playingIndex] && _choose) _choose([_items objectAtIndex:(NSUInteger)ip.row]);
}
- (void)scrollViewDidScroll:(UIScrollView *)s {
    if ([_items count] && s.contentOffset.y > s.contentSize.height - s.bounds.size.height * 2 && !_table.editing) [[FTQueue shared] loadMore];
}

#pragma mark Editing

- (void)tapEdit { if (_table.editing) [self stopEditing]; else [self setEditing:YES]; }
- (void)stopEditing { [self setEditing:NO]; }
- (void)setEditing:(BOOL)editing {
    [_table setEditing:editing animated:YES];
    [_edit setTitle:editing ? FTStr(@"Done") : FTStr(@"Edit") forState:UIControlStateNormal];
    _clear.hidden = !editing;
    [self showLine];
    for (FTQueueCell *c in [_table visibleCells]) [self fill:c at:[_table indexPathForCell:c]];
    [self setNeedsLayout];
}
- (void)tapClear {
    [FTMenu confirmFrom:_clear title:nil button:FTStr(@"Clear Queue") action:^{ [[FTQueue shared] clear]; }];
}
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)ip { return (NSUInteger)ip.row != [self playingIndex]; }
- (BOOL)tableView:(UITableView *)t canMoveRowAtIndexPath:(NSIndexPath *)ip { return (NSUInteger)ip.row != [self playingIndex]; }
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)ip {
    if (style != UITableViewCellEditingStyleDelete) return;
    _mine = YES;
    [[FTQueue shared] remove:[(FTItem *)[_items objectAtIndex:(NSUInteger)ip.row] itemId]];
    [t deleteRowsAtIndexPaths:[NSArray arrayWithObject:ip] withRowAnimation:UITableViewRowAnimationFade];
    _mine = NO;
    [self refill];
}
- (void)tableView:(UITableView *)t moveRowAtIndexPath:(NSIndexPath *)from toIndexPath:(NSIndexPath *)to {
    _mine = YES;
    [[FTQueue shared] moveFrom:(NSUInteger)from.row to:(NSUInteger)to.row];
    _mine = NO;
    [self refill];
}
// The times of the other rows have changed with it. Not inside of the table's own update.
- (void)refill {
    dispatch_async(dispatch_get_main_queue(), ^{
        for (FTQueueCell *c in [self->_table visibleCells]) [self fill:c at:[self->_table indexPathForCell:c]];
    });
}

- (void)tapShuffle { [FTQueue shared].shuffled = ![FTQueue shared].shuffled; [self showPlaying]; }
- (void)tapRepeat { [FTQueue shared].repeats = ![FTQueue shared].repeats; }

+ (void)askFrom:(UIView *)card item:(FTItem *)item playing:(FTItem *)playing removal:(NSString *)removal action:(void (^)(void))block {
    BOOL waits = [[FTQueue shared] waits:item.itemId];
    void (^action)(void) = [block copy];
    [FTMenu askFrom:card title:item.title buttons:[NSArray arrayWithObjects:waits ? FTStr(@"Remove from Queue") : FTStr(@"Add to Queue"), [FTAuth shared].signedIn ? FTStr(@"Save To…") : nil, nil] destructive:removal choose:^(NSInteger i) {
        if (i < 0) action();
        else if (i == 1) [FTSaveTo askFrom:card item:item playlists:nil changed:nil];
        else if (waits) [[FTQueue shared] remove:item.itemId];
        else [[FTQueue shared] add:item playing:playing];
    }];
}
@end
