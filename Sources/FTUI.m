#import "FTUI.h"
#import "FTCore.h"
#import "FTNet.h"
#import "FTSkin.h"
#import <QuartzCore/QuartzCore.h>

#pragma mark Icons

void FTDrawIcon(FTIcon icon, CGRect b, UIColor *color) {
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSaveGState(c);
    CGContextTranslateCTM(c, b.origin.x, b.origin.y);
    CGContextScaleCTM(c, b.size.width / 24, b.size.height / 24);   // icons are drawn on a 24x24 grid
    [color set];
    UIBezierPath *p = [UIBezierPath bezierPath];
    p.lineWidth = 2;
    p.lineCapStyle = kCGLineCapRound;
    p.lineJoinStyle = kCGLineJoinRound;
#define M(x, y) [p moveToPoint:CGPointMake(x, y)]
#define L(x, y) [p addLineToPoint:CGPointMake(x, y)]
#define ARC(x, y, r, from, to) [p addArcWithCenter:CGPointMake(x, y) radius:r startAngle:(from) * (CGFloat)M_PI endAngle:(to) * (CGFloat)M_PI clockwise:YES]
    BOOL fill = NO;
    switch (icon) {
        case FTIconNone: break;
        case FTIconPlay: M(7, 4); L(20, 12); L(7, 20); [p closePath]; fill = YES; break;
        case FTIconPause: UIRectFill(CGRectMake(6, 4, 4, 16)); UIRectFill(CGRectMake(14, 4, 4, 16)); break;
        case FTIconRewind: M(12, 6); L(5, 12); L(12, 18); [p closePath]; M(20, 6); L(13, 12); L(20, 18); [p closePath]; fill = YES; break;
        case FTIconForward: M(4, 6); L(11, 12); L(4, 18); [p closePath]; M(12, 6); L(19, 12); L(12, 18); [p closePath]; fill = YES; break;
        case FTIconExpand: M(4, 9); L(4, 4); L(9, 4); M(15, 4); L(20, 4); L(20, 9); M(20, 15); L(20, 20); L(15, 20); M(9, 20); L(4, 20); L(4, 15); break;
        case FTIconShrink: M(4, 9); L(9, 9); L(9, 4); M(15, 4); L(15, 9); L(20, 9); M(20, 15); L(15, 15); L(15, 20); M(9, 20); L(9, 15); L(4, 15); break;
        case FTIconGear: M(4, 7); L(20, 7); M(4, 17); L(20, 17); [p stroke]; [p removeAllPoints]; ARC(9, 7, 3, 0, 2); [p closePath]; M(18, 17); ARC(15, 17, 3, 0, 2); fill = YES; break;
        case FTIconCaptions: [p appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 5, 18, 14) cornerRadius:2]]; M(7, 11); L(11, 11); M(14, 11); L(17, 11); M(7, 15); L(9, 15); M(12, 15); L(17, 15); break;
        case FTIconHome: M(4, 11); L(12, 4); L(20, 11); M(6, 10); L(6, 20); L(18, 20); L(18, 10); break;
        case FTIconSearch: ARC(10.5, 10.5, 6, 0, 2); M(15, 15); L(20, 20); break;
        case FTIconHeart: M(12, 20); [p addCurveToPoint:CGPointMake(12, 7) controlPoint1:CGPointMake(-2, 11) controlPoint2:CGPointMake(7, 0)];
            [p addCurveToPoint:CGPointMake(12, 20) controlPoint1:CGPointMake(17, 0) controlPoint2:CGPointMake(26, 11)]; break;
        case FTIconClock: ARC(12, 12, 8, 0, 2); M(12, 7); L(12, 12); L(15.5, 14); break;
        case FTIconMusic: M(9, 17); L(9, 5); L(19, 4); L(19, 15); [p stroke]; [p removeAllPoints]; ARC(6.5, 17.5, 3, 0, 2); [p closePath]; M(19.5, 15.5); ARC(16.5, 15.5, 3, 0, 2); fill = YES; break;
        case FTIconGame: [p appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2, 7, 20, 11) cornerRadius:5]]; M(8, 10); L(8, 15); M(5.5, 12.5); L(10.5, 12.5); M(15, 11); L(15.1, 11); M(17.5, 14); L(17.6, 14); break;
        case FTIconNews: [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(4, 4, 16, 16)]]; M(8, 9); L(16, 9); M(8, 13); L(16, 13); M(8, 16.5); L(12, 16.5); break;
        case FTIconBall: ARC(12, 12, 8, 0, 2); M(4, 12); L(20, 12); M(12, 4); L(12, 20); break;
        case FTIconBookmark: M(6, 4); L(18, 4); L(18, 20); L(12, 15); L(6, 20); [p closePath]; break;
        case FTIconPerson: ARC(12, 8, 4, 0, 2); M(4, 20); [p addCurveToPoint:CGPointMake(20, 20) controlPoint1:CGPointMake(5, 13) controlPoint2:CGPointMake(19, 13)]; break;
        case FTIconDislike: CGContextTranslateCTM(c, 24, 24); CGContextRotateCTM(c, (CGFloat)M_PI); // fall through
        case FTIconLike: [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(3, 10, 4, 10)]]; M(7, 11); L(12, 3); L(14, 5); L(13, 9); L(20, 9); L(18, 20); L(7, 20); break;
        case FTIconExplore: ARC(12, 12, 9, 0, 2); [p stroke]; [p removeAllPoints]; M(16.5, 7.5); L(13.5, 13.5); L(7.5, 16.5); L(10.5, 10.5); [p closePath]; fill = YES; break;
    }
#undef M
#undef L
#undef ARC
    if (![p isEmpty]) { if (fill) [p fill]; else [p stroke]; }
    CGContextRestoreGState(c);
}

UIImage *FTIconImage(FTIcon icon, CGFloat side, UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side, side), NO, 0);
    FTDrawIcon(icon, CGRectMake(0, 0, side, side), color);
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return i;
}

#pragma mark Images

@implementation FTImages

static NSCache *FTCache(void) {
    static NSCache *cache;
    static dispatch_once_t once;
    // A 256x144 picture takes 150 KB, so the cache stays under 8 MB.
    dispatch_once(&once, ^{ cache = [[NSCache alloc] init]; [cache setCountLimit:50]; });
    return cache;
}
static NSString *FTKey(NSString *url, CGSize s) { return [NSString stringWithFormat:@"%dx%d %@", (int)s.width, (int)s.height, url]; }

+ (UIImage *)cached:(NSString *)url size:(CGSize)size { return url ? [FTCache() objectForKey:FTKey(url, size)] : nil; }
+ (void)purge { [FTCache() removeAllObjects]; }

+ (void)load:(NSString *)url size:(CGSize)size completion:(void (^)(UIImage *))block {
    NSURL *u = url ? [NSURL URLWithString:url] : nil;
    if (!u || size.width < 1 || size.height < 1) return;
    static dispatch_queue_t decode;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ decode = dispatch_queue_create("FTImages", NULL); });
    CGFloat scale = [[UIScreen mainScreen] scale];
    [FTNet send:[NSURLRequest requestWithURL:u] completion:^(NSData *d, NSInteger status, NSError *e) {
        if (!d || status != 200) return;
        dispatch_async(decode, ^{ @autoreleasepool {
            UIImage *src = [UIImage imageWithData:d];
            if (!src || src.size.width < 1 || src.size.height < 1) return;
            UIGraphicsBeginImageContextWithOptions(size, YES, scale);
            CGFloat k = MAX(size.width / src.size.width, size.height / src.size.height);
            CGSize s = CGSizeMake(src.size.width * k, src.size.height * k);
            [src drawInRect:CGRectMake((size.width - s.width) / 2, (size.height - s.height) / 2, s.width, s.height)];
            UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
            UIGraphicsEndImageContext();
            if (!out) return;
            [FTCache() setObject:out forKey:FTKey(url, size)];
            dispatch_async(dispatch_get_main_queue(), ^{ block(out); });
        } });
    }];
}
@end

#pragma mark Controls

UILabel *FTLabel(CGFloat size, BOOL bold, UIColor *color) {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectZero];
    l.font = bold ? [UIFont boldSystemFontOfSize:size] : [UIFont systemFontOfSize:size];
    l.textColor = color;
    l.backgroundColor = [UIColor clearColor];
    return l;
}

UITableView *FTTable(id owner, CGRect frame) {
    UITableView *t = [[UITableView alloc] initWithFrame:frame style:UITableViewStylePlain];
    t.backgroundView = nil;
    t.backgroundColor = [FTSkin fabric];
    t.separatorStyle = UITableViewCellSeparatorStyleNone;
    t.indicatorStyle = UIScrollViewIndicatorStyleWhite;
    t.dataSource = owner;
    t.delegate = owner;
    return t;
}

@implementation FTButton
+ (FTButton *)icon:(FTIcon)icon label:(NSString *)label target:(id)target action:(SEL)action {
    FTButton *b = [FTButton buttonWithType:UIButtonTypeCustom];
    b->_icon = icon;
    b->_label = [label copy];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:14];
    b.titleLabel.lineBreakMode = FTBreakTail;
    [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    [b update];
    return b;
}
- (void)setLabel:(NSString *)label { _label = [label copy]; [self update]; }
- (void)setIcon:(FTIcon)icon { _icon = icon; [self update]; }
- (void)setOn:(BOOL)on { _on = on; [self update]; }
- (void)setFilled:(BOOL)filled { _filled = filled; [self update]; }
- (void)update {
    BOOL text = [_label length] > 0;
    UIColor *ink = _filled && !_on ? [FTTheme text] : [FTTheme light];
    [self setTitle:_label forState:UIControlStateNormal];
    [self setTitleColor:ink forState:UIControlStateNormal];
    [self setTitleShadowColor:[UIColor colorWithWhite:_on ? 0 : 1 alpha:_on ? 0.5f : 0.7f] forState:UIControlStateNormal];
    self.titleLabel.shadowOffset = CGSizeMake(0, _on ? -1 : 1);
    [self setImage:_icon ? FTIconImage(_icon, text ? 20 : 28, ink) : nil forState:UIControlStateNormal];
    if (_icon && !_filled) [self setImage:FTIconImage(_icon, text ? 20 : 28, [FTTheme accent]) forState:UIControlStateHighlighted];
    CGFloat gap = _icon && text ? 4 : 0;
    self.imageEdgeInsets = UIEdgeInsetsMake(0, -gap, 0, gap);
    self.titleEdgeInsets = UIEdgeInsetsMake(0, gap, 0, -gap);
    if (_filled) {
        [self setBackgroundImage:[FTSkin key:_on pressed:NO height:38] forState:UIControlStateNormal];
        [self setBackgroundImage:[FTSkin key:_on pressed:YES height:38] forState:UIControlStateHighlighted];
    }
    if (text) self.accessibilityLabel = _label;
}
// The key is 38 points high, the area that takes the touch 44.
- (CGRect)backgroundRectForBounds:(CGRect)b { return CGRectMake(0, floorf((b.size.height - 38) / 2), b.size.width, 38); }
- (CGFloat)fittingWidth {
    CGFloat text = [_label length] ? ceilf([_label sizeWithFont:self.titleLabel.font].width) : 0;
    return 28 + text + (_icon ? 20 + (text > 0 ? 8 : 0) : 0);
}
@end

@interface FTCard () { UIImage *_image; NSString *_url; CGSize _loaded; }
@end

@implementation FTCard

- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.opaque = NO;
        self.backgroundColor = [UIColor clearColor];
        self.contentMode = UIViewContentModeRedraw;
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;
    }
    return self;
}

+ (CGFloat)heightForWidth:(CGFloat)w { return floorf((w - 20) * 9 / 16) + 9 + 6 + 36 + 34 + 12; }

- (CGRect)imageRect {
    CGRect b = self.bounds;
    // The shadow takes 4 points around the print, its white border 6 more.
    CGFloat w = _horizontal ? floorf((b.size.height - 21) * 16 / 9) : b.size.width - 20;
    return CGRectMake(10, 9, w, floorf(w * 9 / 16));
}

- (CGRect)pictureRect {
    CGRect r = [self imageRect];
    if (_item.kind != FTItemChannel) return r;
    // Channels have square pictures.
    CGFloat s = r.size.height;
    return CGRectMake(r.origin.x + floorf((r.size.width - s) / 2), r.origin.y, s, s);
}

- (void)setItem:(FTItem *)item {
    _item = item;
    self.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", item.title ?: @"", item.byline ?: @""];
    _image = nil;
    // For videos always ask for the 320x180 picture: it is a tenth of the size YouTube offers by default.
    _url = item.kind == FTItemVideo ? [NSString stringWithFormat:@"https://i.ytimg.com/vi/%@/mqdefault.jpg", item.itemId] : item.thumb;
    _loaded = CGSizeZero;
    [self setNeedsLayout];
    [self setNeedsDisplay];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize s = [self pictureRect].size;
    if (!_url || CGSizeEqualToSize(s, _loaded)) return;
    _loaded = s;
    _image = [FTImages cached:_url size:s];
    if (_image) { [self setNeedsDisplay]; return; }
    NSString *url = _url;
    __weak FTCard *weak = self;
    [FTImages load:url size:s completion:^(UIImage *image) {
        FTCard *me = weak;
        if (me && me->_url == url && CGSizeEqualToSize(me->_loaded, s)) { me->_image = image; [me setNeedsDisplay]; }
    }];
}

- (void)setHighlighted:(BOOL)h { [super setHighlighted:h]; [self setNeedsDisplay]; }

- (void)drawRect:(CGRect)rect {
    CGRect b = self.bounds, box = [self imageRect], pic = [self pictureRect];
    [[FTSkin print:self.highlighted] drawInRect:b];
    [[UIColor colorWithRed:0.17f green:0.19f blue:0.23f alpha:1] set];
    UIRectFill(box);
    [_image drawInRect:pic];
    [[UIColor colorWithWhite:0 alpha:0.45f] set];
    [[UIBezierPath bezierPathWithRect:CGRectInset(box, 0.5f, 0.5f)] strokeWithBlendMode:kCGBlendModeNormal alpha:1];

    if ([_item.badge length]) {
        UIFont *f = [UIFont boldSystemFontOfSize:12];
        CGSize s = [_item.badge sizeWithFont:f];
        CGRect r = CGRectMake(CGRectGetMaxX(box) - ceilf(s.width) - 14, CGRectGetMaxY(box) - 25, ceilf(s.width) + 8, 19);
        [(_item.live ? [FTTheme accent] : [UIColor colorWithWhite:0 alpha:0.8f]) set];
        [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:3] fill];
        [[UIColor whiteColor] set];
        [_item.badge drawInRect:CGRectMake(r.origin.x + 4, r.origin.y + 2, s.width + 1, 16) withFont:f];
    }
    if (_item.progress > 0.01f) {
        [[UIColor colorWithWhite:0 alpha:0.6f] set];
        UIRectFillUsingBlendMode(CGRectMake(box.origin.x, CGRectGetMaxY(box) - 4, box.size.width, 4), kCGBlendModeNormal);
        [[FTTheme accent] set];
        UIRectFill(CGRectMake(box.origin.x, CGRectGetMaxY(box) - 4, box.size.width * MIN(1, _item.progress), 4));
    }

    CGRect t = _horizontal ? CGRectMake(CGRectGetMaxX(box) + 10, 8, b.size.width - CGRectGetMaxX(box) - 20, b.size.height - 18)
                           : CGRectMake(11, CGRectGetMaxY(box) + 6, b.size.width - 22, b.size.height - CGRectGetMaxY(box) - 6);
    UIFont *title = [UIFont boldSystemFontOfSize:14], *small = [UIFont systemFontOfSize:12];
    [[FTTheme text] set];
    CGSize ts = [_item.title sizeWithFont:title constrainedToSize:CGSizeMake(t.size.width, 36) lineBreakMode:FTBreakTail];
    [_item.title drawInRect:CGRectMake(t.origin.x, t.origin.y, t.size.width, ts.height) withFont:title lineBreakMode:FTBreakTail];
    [[FTTheme secondary] set];
    CGFloat y = t.origin.y + ts.height + 2;
    for (NSString *line in [NSArray arrayWithObjects:_item.byline ?: @"", _item.meta ?: @"", nil]) {
        if (![line length]) continue;
        [line drawInRect:CGRectMake(t.origin.x, y, t.size.width, 16) withFont:small lineBreakMode:FTBreakTail];
        y += 16;
    }
}
@end

@interface FTCardCell () { NSMutableArray *_cards; NSUInteger _columns; BOOL _horizontal; }
@end

@implementation FTCardCell
- (void)setItems:(NSArray *)items columns:(NSUInteger)columns horizontal:(BOOL)horizontal target:(id)target action:(SEL)action {
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    self.backgroundColor = [UIColor clearColor];
    self.contentView.backgroundColor = [UIColor clearColor];
    if (!_cards) _cards = [[NSMutableArray alloc] init];
    _columns = MAX(1u, columns);
    _horizontal = horizontal;
    while ([_cards count] < [items count]) {
        FTCard *c = [[FTCard alloc] initWithFrame:CGRectZero];
        [c addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
        [_cards addObject:c];
        [self.contentView addSubview:c];
    }
    for (NSUInteger i = 0; i < [_cards count]; i++) {
        FTCard *c = [_cards objectAtIndex:i];
        c.hidden = i >= [items count];
        c.horizontal = horizontal;
        if (!c.hidden) c.item = [items objectAtIndex:i];
    }
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.contentView.bounds;
    CGFloat gap = _horizontal ? 0 : 8, side = _horizontal ? 6 : 14;
    CGFloat w = floorf((b.size.width - side * 2 - gap * (_columns - 1)) / _columns);
    for (NSUInteger i = 0; i < [_cards count]; i++)
        [[_cards objectAtIndex:i] setFrame:CGRectMake(side + (w + gap) * i, 0, w, b.size.height)];
}
@end

@implementation FTHeaderCell {
    CAShapeLayer *_seam;
}
- (id)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if ((self = [super initWithStyle:style reuseIdentifier:rid])) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = [UIColor clearColor];
        self.contentView.backgroundColor = [UIColor clearColor];
        _label = FTEngrave(FTLabel(19, YES, [FTTheme light]), NO);
        // A seam under the title.
        _seam = [CAShapeLayer layer];
        _seam.lineDashPattern = [NSArray arrayWithObjects:[NSNumber numberWithInt:7], [NSNumber numberWithInt:4], nil];
        _seam.strokeColor = [[UIColor colorWithRed:1 green:0.45f blue:0.38f alpha:0.8f] CGColor];
        _seam.lineWidth = 1.5f;
        _seam.shadowOpacity = 0;
        [self.contentView.layer addSublayer:_seam];
        [self.contentView addSubview:_label];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.contentView.bounds;
    _label.frame = CGRectMake(20, b.size.height - 40, b.size.width - 40, 26);
    UIBezierPath *seam = [UIBezierPath bezierPath];
    [seam moveToPoint:CGPointMake(20, b.size.height - 9)];
    [seam addLineToPoint:CGPointMake(b.size.width - 20, b.size.height - 9)];
    _seam.path = [seam CGPath];
}
@end

#pragma mark Popover

@interface FTMenuList : UITableViewController {
@public
    NSArray *_options;
    NSInteger _selected;
    void (^_choose)(NSInteger);
}
@end

@interface FTMenu () <UIPopoverControllerDelegate, UIActionSheetDelegate> {
    UIPopoverController *_popover;
    void (^_closed)(void), (^_action)(void);
}
@end

static FTMenu *current;     // the system keeps neither the popover nor its delegate

@implementation FTMenuList
- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)o { return YES; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return (NSInteger)[_options count]; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"o"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"o"];
    c.textLabel.text = [_options objectAtIndex:(NSUInteger)ip.row];
    c.textLabel.font = [UIFont boldSystemFontOfSize:17];
    c.accessoryType = ip.row == _selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip { _choose(ip.row); }
@end

@implementation FTMenu
+ (void)showFrom:(UIView *)anchor title:(NSString *)title options:(NSArray *)options selected:(NSInteger)selected
          choose:(void (^)(NSInteger))block closed:(void (^)(void))closed {
    if (!anchor.window) return;
    [current close];
    FTMenu *m = [[FTMenu alloc] init];
    m->_closed = [closed copy];
    FTMenuList *list = [[FTMenuList alloc] initWithStyle:UITableViewStylePlain];
    list.title = title;
    list->_options = options;
    list->_selected = selected;
    void (^choose)(NSInteger) = [block copy];
    list->_choose = ^(NSInteger i) { [current close]; choose(i); };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:list];
    m->_popover = [[UIPopoverController alloc] initWithContentViewController:nav];
    m->_popover.delegate = m;
    m->_popover.popoverContentSize = CGSizeMake(320, nav.navigationBar.frame.size.height + 44 * MIN(8, (CGFloat)[options count]));
    current = m;
    // Its arrow would point at nothing after a turn of the device.
    [[NSNotificationCenter defaultCenter] addObserver:m selector:@selector(close) name:UIApplicationWillChangeStatusBarOrientationNotification object:nil];
    [m->_popover presentPopoverFromRect:anchor.bounds inView:anchor permittedArrowDirections:UIPopoverArrowDirectionUp | UIPopoverArrowDirectionDown animated:YES];
}
+ (void)confirmFrom:(UIView *)anchor title:(NSString *)title button:(NSString *)button action:(void (^)(void))block {
    if (!anchor.window) return;
    [current close];
    FTMenu *m = [[FTMenu alloc] init];
    m->_action = [block copy];
    current = m;
    // On the iPad the sheet appears in a popover, where a tap outside stands for "Cancel".
    UIActionSheet *s = [[UIActionSheet alloc] initWithTitle:title delegate:m cancelButtonTitle:nil destructiveButtonTitle:button otherButtonTitles:nil];
    [s showFromRect:anchor.bounds inView:anchor animated:YES];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)close {
    [_popover dismissPopoverAnimated:YES];
    [self finished];
}
- (void)finished {
    FTMenu *me = self;
    void (^closed)(void) = me->_closed;
    me->_closed = nil;
    if (current == me) current = nil;
    if (closed) closed();
}
- (void)popoverControllerDidDismissPopover:(UIPopoverController *)p { [self finished]; }
- (void)actionSheet:(UIActionSheet *)sheet didDismissWithButtonIndex:(NSInteger)i {
    void (^action)(void) = _action;
    BOOL yes = i == sheet.destructiveButtonIndex;
    [self finished];
    if (yes && action) action();
}
@end
