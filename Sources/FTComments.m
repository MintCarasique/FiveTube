#import "FTComments.h"
#import "FTAPI.h"
#import "FTCore.h"
#import "FTSkin.h"
#import "FTUI.h"

#pragma mark One comment

static const CGFloat kFolded = 144;     // eight lines

static const CGFloat kEdge = 22;        // fabric on either side of the tape

// Where the parts of a comment lie on the tape. Replies begin where the text of the comment does.
typedef struct { CGRect paper, avatar; CGFloat x, width; } FTPlaces;
static FTPlaces Places(CGFloat width, CGFloat height, BOOL reply) {
    FTPlaces p;
    CGFloat side = reply ? 28 : 36;
    p.paper = CGRectMake(kEdge, 0, width - 2 * kEdge, height);
    p.avatar = CGRectMake(kEdge + (reply ? 66 : 18), 15, side, side);
    p.x = CGRectGetMaxX(p.avatar) + 12;
    p.width = width - kEdge - 16 - p.x;
    return p;
}

static NSString *Footer(FTComment *c) {
    if (c.loading) return FTStr(@"Loading…");
    if (c.open) return FTStr(@"Hide");
    if (c.repliesToken) return [NSString stringWithFormat:FTStr(@"Replies: %@"), c.replyCount];
    return c.isLong ? FTStr(@"Read more") : nil;
}

static CGFloat Measure(FTComment *c, CGFloat width) {
    if (c.measuredWidth != width) {
        // Both positions of the iPad are remembered: turning back measures nothing.
        CGFloat before = c.measuredWidth, height = c.textHeight;
        BOOL known = c.otherWidth == width;
        if (known) c.textHeight = c.otherHeight;
        c.otherWidth = before;
        c.otherHeight = height;
        // Layers on the A4 cannot be taller than 2048 pixels.
        if (!known) c.textHeight = ceilf([c.text sizeWithFont:[UIFont systemFontOfSize:14] constrainedToSize:CGSizeMake(Places(width, 0, c.isReply).width, 1900) lineBreakMode:FTBreakWords].height);
        c.measuredWidth = width;
        c.isLong = c.textHeight > kFolded + 40;
    }
    CGFloat text = c.isLong && !c.open ? kFolded : c.textHeight;
    CGFloat h = 31 + text + (c.likes || Footer(c) ? 24 : 4) + 9;
    // An even height keeps the threads of the fabric in step from row to row.
    return ceilf(MAX(h, c.isReply ? 56 : 64) / 2) * 2;
}

typedef enum { FTEdgeNone, FTEdgeLine, FTEdgeCut } FTEdge;      // how a piece of the tape borders on the next one

// Only the edges are pictures to be blended: the middle is one plain color.
static void DrawTape(CGRect b, UIColor *middle) {
    CGFloat side = kEdge + 14;
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSaveGState(c);
    CGRect sides[2] = { CGRectMake(0, 0, side, b.size.height), CGRectMake(b.size.width - side, 0, side, b.size.height) };
    CGContextClipToRects(c, sides, 2);
    [[FTSkin tape] drawInRect:CGRectMake(kEdge - 10, 0, b.size.width - 2 * kEdge + 20, b.size.height)];
    CGContextRestoreGState(c);
    [middle set];
    UIRectFill(CGRectMake(side, 0, b.size.width - 2 * side, b.size.height));
}
static UIColor *TapeColor(void) { return [UIColor colorWithRed:0.984f green:0.976f blue:0.953f alpha:1]; }

// Fabric, tape and text in one opaque layer, drawn once.
@interface FTCommentBody : UIView {
@public
    FTComment *_comment;        // nil for "more replies"
    FTEdge _top, _bottom;
}
@end
@implementation FTCommentBody
- (void)drawRect:(CGRect)rect {
    CGRect b = self.bounds;
    FTPlaces p = Places(b.size.width, b.size.height, !_comment || _comment.isReply);
    [[FTSkin fabric] set];
    UIRectFill(CGRectMake(0, 0, kEdge, b.size.height));
    UIRectFill(CGRectMake(b.size.width - kEdge, 0, kEdge, b.size.height));
    if (!_comment || _comment.isReply) {        // a tenth of brown over the paper
        DrawTape(b, [UIColor colorWithRed:0.933f green:0.919f blue:0.885f alpha:1]);
        [[UIColor colorWithRed:0.47f green:0.41f blue:0.27f alpha:0.1f] set];
        UIRectFillUsingBlendMode(CGRectMake(kEdge, 0, 14, b.size.height), kCGBlendModeNormal);
        UIRectFillUsingBlendMode(CGRectMake(b.size.width - kEdge - 14, 0, 14, b.size.height), kCGBlendModeNormal);
    } else DrawTape(b, TapeColor());
    CGFloat end = b.size.height, right = CGRectGetMaxX(p.paper);
    if (_bottom == FTEdgeLine) {
        [[UIColor colorWithRed:0.82f green:0.79f blue:0.72f alpha:1] set];
        UIRectFill(CGRectMake(kEdge, end - 1, p.paper.size.width, 1));
    } else if (_bottom == FTEdgeCut) {
        [[UIColor colorWithRed:0.66f green:0.62f blue:0.53f alpha:1] set];
        CGRect dots[160];
        size_t n = 0;
        for (CGFloat x = kEdge + 9; x < right - 8 && n < 160; x += 5) dots[n++] = CGRectMake(x, end - 2, 2, 2);
        CGContextFillRects(UIGraphicsGetCurrentContext(), dots, n);
    }
    // The fabric shows through half of a punched hole; the other half is in the next piece.
    for (int i = 0; i < 2; i++) {
        CGFloat x = i ? right : kEdge;
        if (_top == FTEdgeCut) [[FTSkin hole] drawAtPoint:CGPointMake(x - 5, -5)];
        if (_bottom == FTEdgeCut) [[FTSkin hole] drawAtPoint:CGPointMake(x - 5, end - 5)];
    }
    if (!_comment) {
        [[FTTheme secondary] set];
        [FTStr(@"More replies") drawInRect:CGRectMake(p.avatar.origin.x, 13, right - p.avatar.origin.x - 16, 18) withFont:[UIFont boldSystemFontOfSize:13] lineBreakMode:FTBreakTail];
        return;
    }
    [FTSkin drawPrintAround:p.avatar];
    UIFont *bold = [UIFont boldSystemFontOfSize:13], *small = [UIFont systemFontOfSize:12];
    CGFloat dateWidth = ceilf([_comment.date sizeWithFont:small].width);
    CGFloat nameWidth = MIN(ceilf([_comment.author sizeWithFont:bold].width), p.width - dateWidth - 8);
    [[FTTheme text] set];
    [_comment.author drawInRect:CGRectMake(p.x, 13, nameWidth, 17) withFont:bold lineBreakMode:FTBreakTail];
    CGFloat text = _comment.isLong && !_comment.open ? kFolded : _comment.textHeight;
    [_comment.text drawInRect:CGRectMake(p.x, 31, p.width, text) withFont:[UIFont systemFontOfSize:14] lineBreakMode:_comment.isLong ? FTBreakTail : FTBreakWords];
    [[FTTheme secondary] set];
    [_comment.date drawInRect:CGRectMake(p.x + (nameWidth > 0 ? nameWidth + 8 : 0), 14, dateWidth + 1, 16) withFont:small];
    CGFloat x = p.x, y = 31 + text + 5;
    if (_comment.likes) {
        [FTIconImage(FTIconLike, 14, [FTTheme secondary]) drawAtPoint:CGPointMake(x - 1, y)];
        CGFloat w = ceilf([_comment.likes sizeWithFont:small].width);
        [_comment.likes drawInRect:CGRectMake(x + 17, y, w + 1, 16) withFont:small];
        x += 17 + w + 16;
    }
    [Footer(_comment) drawInRect:CGRectMake(x, y, p.x + p.width - x, 16) withFont:[UIFont boldSystemFontOfSize:12] lineBreakMode:FTBreakTail];
}
@end

// The torn end of the tape.
@interface FTTapeEnd : UIView
@end
@implementation FTTapeEnd
- (void)drawRect:(CGRect)rect {
    CGRect b = self.bounds;
    CGFloat right = b.size.width - kEdge, y = b.size.height - 8;
    UIBezierPath *torn = [UIBezierPath bezierPath];
    [torn moveToPoint:CGPointMake(0, 0)];
    [torn addLineToPoint:CGPointMake(0, y)];
    [torn addLineToPoint:CGPointMake(kEdge, y)];
    for (CGFloat x = kEdge; x < right; x += 8) {
        [torn addLineToPoint:CGPointMake(MIN(x + 4, right), y + 4)];
        [torn addLineToPoint:CGPointMake(MIN(x + 8, right), y)];
    }
    [torn addLineToPoint:CGPointMake(b.size.width, y)];
    [torn addLineToPoint:CGPointMake(b.size.width, 0)];
    [torn addClip];
    DrawTape(b, TapeColor());
}
@end

@interface FTCommentCell : UITableViewCell
- (void)show:(FTComment *)comment top:(FTEdge)top bottom:(FTEdge)bottom;     // nil for "more replies"
@end

@implementation FTCommentCell {
    FTComment *_comment;
    FTCommentBody *_body;
    FTAvatar *_avatar;
    UIView *_shade;
}

- (id)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if ((self = [super initWithStyle:style reuseIdentifier:rid])) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _body = [[FTCommentBody alloc] initWithFrame:self.contentView.bounds];
        _body.opaque = YES;
        _body.contentMode = UIViewContentModeRedraw;
        _avatar = [[FTAvatar alloc] initWithFrame:CGRectZero];
        [self.contentView addSubview:_body];
        [self.contentView addSubview:_avatar];
        self.isAccessibilityElement = YES;
    }
    return self;
}

- (void)show:(FTComment *)c top:(FTEdge)top bottom:(FTEdge)bottom {
    _comment = c;
    _body->_comment = c;
    _body->_top = top;
    _body->_bottom = bottom;
    [_body setNeedsDisplay];
    _avatar.hidden = !c;
    [self setNeedsLayout];
    if (!c) {
        self.accessibilityLabel = FTStr(@"More replies");
        self.accessibilityTraits = UIAccessibilityTraitButton;
        return;
    }
    NSMutableArray *words = [NSMutableArray arrayWithObjects:c.author, c.date, c.text, nil];
    if (c.likes) [words addObject:[NSString stringWithFormat:FTStr(@"Likes: %@"), c.likes]];
    if (Footer(c)) [words addObject:Footer(c)];
    self.accessibilityLabel = [words componentsJoinedByString:@", "];
    self.accessibilityTraits = Footer(c) ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText;
    _avatar.url = c.avatar;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.contentView.bounds;
    FTPlaces p = Places(b.size.width, b.size.height, _comment.isReply);
    _body.frame = b;
    _avatar.frame = p.avatar;
    _shade.frame = p.paper;
}

- (void)setHighlighted:(BOOL)h animated:(BOOL)animated {
    [super setHighlighted:h animated:animated];
    BOOL on = h && (!_comment || Footer(_comment));
    if (on && !_shade) {
        _shade = [[UIView alloc] initWithFrame:CGRectZero];
        _shade.backgroundColor = [[FTTheme accent] colorWithAlphaComponent:0.25f];
        [self.contentView addSubview:_shade];
        [self setNeedsLayout];
    }
    _shade.hidden = !on;
}
@end

#pragma mark List

@interface FTCommentsView () <UITableViewDataSource, UITableViewDelegate>
@end

@implementation FTCommentsView {
    UITableView *_table;
    UIImageView *_slot, *_above;    // the slot, and the tape that shows when the list is pulled down
    FTTapeEnd *_end;
    UIActivityIndicatorView *_spinner, *_moreSpinner;
    UILabel *_message;
    FTButton *_retry, *_moreRetry;
    NSString *_token, *_next;
    NSMutableArray *_comments;
    NSArray *_rows;                 // FTComment; a comment stands for "more replies" when its text is missing
    NSUInteger _request;
    BOOL _loading;
}

- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        _table = FTTable(self, self.bounds);
        _table.contentInset = UIEdgeInsetsMake(0, 0, 9, 0);
        _above = [[UIImageView alloc] initWithImage:[FTSkin tape]];
        [_table addSubview:_above];
        _slot = [[UIImageView alloc] initWithImage:[FTSkin slot:NO]];
        _end = [[FTTapeEnd alloc] initWithFrame:CGRectMake(0, 0, 100, 60)];
        _end.backgroundColor = [UIColor clearColor];
        _end.contentMode = UIViewContentModeRedraw;
        _moreSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
        _moreRetry = [FTButton icon:FTIconNone label:FTStr(@"Try Again") target:self action:@selector(loadMore)];
        _moreRetry.filled = YES;
        _moreRetry.hidden = YES;
        [_end addSubview:_moreSpinner];
        [_end addSubview:_moreRetry];
        _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
        _message = FTEngrave(FTLabel(15, YES, [FTTheme light]), NO);
        _message.numberOfLines = 0;
        _message.textAlignment = FTAlignCenter;
        _retry = [FTButton icon:FTIconNone label:FTStr(@"Try Again") target:self action:@selector(load)];
        _retry.filled = YES;
        _retry.hidden = YES;
        for (UIView *v in [NSArray arrayWithObjects:_table, _slot, _spinner, _message, _retry, nil]) [self addSubview:v];
    }
    return self;
}
- (void)dealloc { _table.delegate = nil; _table.dataSource = nil; }

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    BOOL turned = _table.frame.size.width != b.size.width;
    // The rows are painted with fabric too: an even offset keeps its threads in step.
    // All rows are made anew after a turn, so the old ones need not follow it.
    if (turned) _table.autoresizesSubviews = NO;
    _table.frame = CGRectMake(0, 12, b.size.width, MAX(b.size.height - 12, 0));
    _table.autoresizesSubviews = YES;
    _slot.frame = CGRectMake(kEdge - 14, 0, b.size.width - 2 * kEdge + 28, 30);
    _above.frame = CGRectMake(kEdge - 10, -600, b.size.width - 2 * kEdge + 20, 600);
    if (turned) [_table reloadData];
    CGPoint c = CGPointMake(floorf(b.size.width / 2), floorf(b.size.height / 2));
    _spinner.center = c;
    _message.frame = CGRectMake(20, c.y - 60, b.size.width - 40, 60);
    _retry.frame = CGRectMake(c.x - 70, c.y + 6, 140, 44);
    _moreSpinner.center = CGPointMake(c.x, 25);
    _moreRetry.frame = CGRectMake(c.x - 70, 4, 140, 44);
}

- (void)open:(NSString *)token message:(NSString *)message {
    if (token && [token isEqualToString:_token]) return;
    _request++;
    _token = [token copy];
    _next = nil;
    _comments = nil;
    _loading = NO;
    [self build];
    _retry.hidden = YES;
    _message.text = message;
    if (message) [_spinner stopAnimating]; else [_spinner startAnimating];
    if (token) [self load];
}

- (void)load {
    NSUInteger request = ++_request;
    _retry.hidden = YES;
    _message.text = nil;
    [_spinner startAnimating];
    [FTAPI comments:_token completion:^(NSArray *list, NSString *next, NSError *e) {
        if (request != self->_request) return;
        [self->_spinner stopAnimating];
        if (!list) {
            self->_message.text = [e localizedDescription];
            self->_retry.hidden = NO;
            return;
        }
        self->_comments = [NSMutableArray arrayWithArray:list];
        self->_next = next;
        if (![list count]) self->_message.text = FTStr(@"There are no comments yet.");
        [self build];
        [self->_table setContentOffset:CGPointMake(0, -self->_table.contentInset.top)];
    }];
}

- (void)loadMore {
    if (!_next || _loading) return;
    NSUInteger request = _request;
    _loading = YES;
    _moreRetry.hidden = YES;
    [_moreSpinner startAnimating];
    [FTAPI comments:_next completion:^(NSArray *list, NSString *next, NSError *e) {
        if (request != self->_request) return;
        self->_loading = NO;
        [self->_moreSpinner stopAnimating];
        if (!list) { self->_moreRetry.hidden = NO; return; }
        NSSet *known = [NSSet setWithArray:[self->_comments valueForKey:@"commentId"]];
        for (FTComment *c in list) if (![known containsObject:c.commentId]) [self->_comments addObject:c];
        self->_next = [list count] ? next : nil;
        [self build];
    }];
}

- (void)loadReplies:(FTComment *)c token:(NSString *)token {
    NSUInteger request = _request;
    c.loading = YES;
    [self build];
    [FTAPI comments:token completion:^(NSArray *list, NSString *next, NSError *e) {
        if (request != self->_request) return;
        c.loading = NO;
        if (list) {
            NSMutableArray *all = [NSMutableArray arrayWithArray:c.replies];
            // The answer begins with the comment itself.
            for (FTComment *r in list) if (![r.commentId isEqualToString:c.commentId]) { r.isReply = YES; r.repliesToken = nil; [all addObject:r]; }
            c.replies = all;
            c.nextReplies = [list count] ? next : nil;
        } else {
            if (!c.replies) c.open = NO;
            FTTell(FTStr(@"Could not load the replies"), [e localizedDescription]);
        }
        [self build];
    }];
}

- (void)build {
    NSMutableArray *rows = [NSMutableArray array];
    for (FTComment *c in _comments) {
        [rows addObject:c];
        if (!c.open) continue;
        [rows addObjectsFromArray:c.replies ?: [NSArray array]];
        if (c.nextReplies && !c.loading) [rows addObject:[NSDictionary dictionaryWithObject:c forKey:@"more"]];
    }
    _rows = rows;
    BOOL tape = [rows count] > 0;
    _slot.image = [FTSkin slot:tape];
    _above.hidden = !tape;
    _end.frame = CGRectMake(0, 0, _table.bounds.size.width, _next ? 60 : 24);
    _table.tableFooterView = tape ? _end : nil;
    [_table reloadData];
}

// A comment and its replies are one piece of the tape.
- (FTEdge)edgeAfter:(NSInteger)i {
    if (i < 0 || i + 1 >= (NSInteger)[_rows count]) return FTEdgeNone;
    id next = [_rows objectAtIndex:(NSUInteger)i + 1];
    return ![next isKindOfClass:[FTComment class]] || [next isReply] ? FTEdgeLine : FTEdgeCut;
}

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return (NSInteger)[_rows count]; }
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)ip {
    id row = [_rows objectAtIndex:(NSUInteger)ip.row];
    return [row isKindOfClass:[FTComment class]] ? Measure(row, t.bounds.size.width) : 44;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    id row = [_rows objectAtIndex:(NSUInteger)ip.row];
    FTCommentCell *c = [t dequeueReusableCellWithIdentifier:@"c"] ?: [[FTCommentCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"c"];
    [c show:[row isKindOfClass:[FTComment class]] ? row : nil top:[self edgeAfter:ip.row - 1] bottom:[self edgeAfter:ip.row]];
    return c;
}
- (void)tableView:(UITableView *)t willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.row >= (NSInteger)[_rows count] - 4 && _moreRetry.hidden) [self loadMore];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:NO];
    id row = [_rows objectAtIndex:(NSUInteger)ip.row];
    if (![row isKindOfClass:[FTComment class]]) {
        FTComment *c = [row objectForKey:@"more"];
        [self loadReplies:c token:c.nextReplies];
        return;
    }
    FTComment *c = row;
    if (!Footer(c) || c.loading) return;
    c.open = !c.open;
    if (c.open && c.repliesToken && !c.replies) [self loadReplies:c token:c.repliesToken]; else [self build];
}
@end
