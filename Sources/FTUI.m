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
        case FTIconSound: ARC(9, 8, 3.5f, 0, 2); M(2.5f, 20); [p addCurveToPoint:CGPointMake(15.5f, 20) controlPoint1:CGPointMake(3, 13) controlPoint2:CGPointMake(15, 13)];
            M(16.2f, 4.8f); ARC(13, 8, 4.5f, -0.25f, 0.25f); M(18.7f, 2.3f); ARC(13, 8, 8, -0.25f, 0.25f); break;
        case FTIconHome: M(4, 11); L(12, 4); L(20, 11); M(6, 10); L(6, 20); L(18, 20); L(18, 10); break;
        case FTIconHeart: M(12, 20); [p addCurveToPoint:CGPointMake(12, 7) controlPoint1:CGPointMake(-2, 11) controlPoint2:CGPointMake(7, 0)];
            [p addCurveToPoint:CGPointMake(12, 20) controlPoint1:CGPointMake(17, 0) controlPoint2:CGPointMake(26, 11)]; break;
        case FTIconMusic: M(9, 17); L(9, 5); L(19, 4); L(19, 15); [p stroke]; [p removeAllPoints]; ARC(6.5, 17.5, 3, 0, 2); [p closePath]; M(19.5, 15.5); ARC(16.5, 15.5, 3, 0, 2); fill = YES; break;
        case FTIconGame: [p appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2, 7, 20, 11) cornerRadius:5]]; M(8, 10); L(8, 15); M(5.5, 12.5); L(10.5, 12.5); M(15, 11); L(15.1, 11); M(17.5, 14); L(17.6, 14); break;
        case FTIconNews: [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(4, 4, 16, 16)]]; M(8, 9); L(16, 9); M(8, 13); L(16, 13); M(8, 16.5); L(12, 16.5); break;
        case FTIconBall: ARC(12, 12, 8, 0, 2); M(4, 12); L(20, 12); M(12, 4); L(12, 20); break;
        case FTIconBookmark: M(6, 4); L(18, 4); L(18, 20); L(12, 15); L(6, 20); [p closePath]; break;
        case FTIconPerson: ARC(12, 8, 4, 0, 2); M(4, 20); [p addCurveToPoint:CGPointMake(20, 20) controlPoint1:CGPointMake(5, 13) controlPoint2:CGPointMake(19, 13)]; break;
        case FTIconRefresh: ARC(12, 12, 7.5f, 0.1f, 1.84f); M(19.5, 4); L(19.5, 9); L(14.5, 9); break;
        case FTIconDislike: CGContextTranslateCTM(c, 24, 24); CGContextRotateCTM(c, (CGFloat)M_PI); // fall through
        case FTIconLike: [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(3, 10, 4, 10)]]; M(7, 11); L(12, 3); L(14, 5); L(13, 9); L(20, 9); L(18, 20); L(7, 20); break;
        case FTIconTV: [p appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 7, 18, 13) cornerRadius:2]]; M(8, 3); L(12, 7); L(16, 3); M(16, 10.5f); L(16, 16.5f); break;
        case FTIconComment: M(4, 5); L(20, 5); L(20, 16); L(11, 16); L(7, 20); L(7, 16); L(4, 16); [p closePath]; break;
        case FTIconNext: M(5, 5); L(15, 12); L(5, 19); [p closePath]; [p fill]; UIRectFill(CGRectMake(16, 5, 3, 14)); return CGContextRestoreGState(c);
        case FTIconPrevious: M(19, 5); L(9, 12); L(19, 19); [p closePath]; [p fill]; UIRectFill(CGRectMake(5, 5, 3, 14)); return CGContextRestoreGState(c);
        case FTIconEnqueue: M(3, 5); L(21, 5); M(3, 11); L(13, 11); M(3, 17); L(9, 17); M(17, 12.5f); L(17, 21.5f); M(12.5f, 17); L(21.5f, 17); break;
        case FTIconQueued: M(3, 5); L(21, 5); M(3, 11); L(13, 11); M(3, 17); L(9, 17); M(12.5f, 17); L(15.5f, 20.5f); L(21.5f, 12.5f); break;
        case FTIconCog:
            for (int i = 0; i < 32; i++) {      // eight teeth, four corners each
                static const CGFloat at[] = {-0.31f, -0.19f, 0.19f, 0.31f};
                CGFloat a = (i / 4 + at[i % 4]) * (CGFloat)M_PI / 4, r = i % 4 == 1 || i % 4 == 2 ? 10 : 7.4f;
                if (i) L(12 + r * sinf(a), 12 - r * cosf(a)); else M(12 + r * sinf(a), 12 - r * cosf(a));
            }
            [p closePath]; M(15.1f, 12); ARC(12, 12, 3.1f, 0, 2); break;
        case FTIconExplore: ARC(12, 12, 9, 0, 2); [p stroke]; [p removeAllPoints]; M(16.5, 7.5); L(13.5, 13.5); L(7.5, 16.5); L(10.5, 10.5); [p closePath]; fill = YES; break;
    }
#undef M
#undef L
#undef ARC
    if (![p isEmpty]) { if (fill) [p fill]; else [p stroke]; }
    CGContextRestoreGState(c);
}

// Drawing an icon takes the A4 several milliseconds, and a page sets its keys more than once. Main thread only.
static UIImage *KeptIcon(BOOL shaded, FTIcon icon, CGFloat side, UIColor *color, UIImage *(^draw)(void)) {
    static NSMutableDictionary *images;
    if (!images) images = [[NSMutableDictionary alloc] init];
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) { [color getWhite:&r alpha:&a]; g = b = r; }
    NSString *k = [NSString stringWithFormat:@"%d %d %d %02x%02x%02x%02x", shaded, icon, (int)side, (int)(r * 255), (int)(g * 255), (int)(b * 255), (int)(a * 255)];
    UIImage *i = [images objectForKey:k];
    if (!i) { i = draw(); [images setObject:i forKey:k]; }
    return i;
}

static UIImage *DrawIcon(FTIcon icon, CGFloat side, UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side, side), NO, 0);
    FTDrawIcon(icon, CGRectMake(0, 0, side, side), color);
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return i;
}

UIImage *FTIconImage(FTIcon icon, CGFloat side, UIColor *color) { return KeptIcon(NO, icon, side, color, ^{ return DrawIcon(icon, side, color); }); }

// A white icon that lies on the video itself: the shadow keeps it visible on a bright picture.
static UIImage *DrawShadedIcon(FTIcon icon, CGFloat side, UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side + 8, side + 8), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetShadowWithColor(c, CGSizeMake(0, 1), 3, [[UIColor colorWithWhite:0 alpha:0.9f] CGColor]);
    CGContextBeginTransparencyLayer(c, NULL);
    FTDrawIcon(icon, CGRectMake(4, 4, side, side), color);
    CGContextEndTransparencyLayer(c);
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return i;
}

static UIImage *ShadedIcon(FTIcon icon, CGFloat side, UIColor *color) { return KeptIcon(YES, icon, side, color, ^{ return DrawShadedIcon(icon, side, color); }); }

void FTTell(NSString *title, NSString *text) {
    [[[UIAlertView alloc] initWithTitle:title message:text delegate:nil cancelButtonTitle:FTStr(@"OK") otherButtonTitles:nil] show];
}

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
    // The fabric belongs to the view underneath: iOS 5 repaints a patterned table in full on every frame of scrolling.
    t.backgroundColor = [UIColor clearColor];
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
    if (_icon && !_filled) {
        [self setImage:ShadedIcon(_icon, 28, ink) forState:UIControlStateNormal];
        [self setImage:ShadedIcon(_icon, 28, [FTTheme accent]) forState:UIControlStateHighlighted];
    } else {
        [self setImage:_icon ? FTIconImage(_icon, text ? 20 : 28, ink) : nil forState:UIControlStateNormal];
        [self setImage:nil forState:UIControlStateHighlighted];
    }
    // Keeps a long label off the edges of the key.
    self.contentEdgeInsets = text ? UIEdgeInsetsMake(0, 12, 0, 12) : UIEdgeInsetsZero;
    CGFloat gap = _icon && text ? 4 : 0;
    self.imageEdgeInsets = UIEdgeInsetsMake(0, -gap, 0, gap);
    self.titleEdgeInsets = UIEdgeInsetsMake(0, gap, 0, -gap);
    if (_filled) {
        [self setBackgroundImage:[FTSkin key:_on pressed:NO height:38] forState:UIControlStateNormal];
        [self setBackgroundImage:[FTSkin key:_on pressed:YES height:38] forState:UIControlStateHighlighted];
    }
    if (text) self.accessibilityLabel = _label;
    self.accessibilityTraits = UIAccessibilityTraitButton | (_on ? UIAccessibilityTraitSelected : 0);
}
// The key is 38 points high, the area that takes the touch 44.
- (CGRect)backgroundRectForBounds:(CGRect)b { return CGRectMake(0, floorf((b.size.height - 38) / 2), b.size.width, 38); }
- (CGFloat)fittingWidth {
    CGFloat text = [_label length] ? ceilf([_label sizeWithFont:self.titleLabel.font].width) : 0;
    return 28 + text + (_icon ? 20 + (text > 0 ? 8 : 0) : 0);
}
@end

#pragma mark Avatars

@implementation FTAvatar

+ (NSCache *)ready {
    static NSCache *c;
    if (!c) { c = [[NSCache alloc] init]; [c setCountLimit:80]; }
    return c;
}

- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.opaque = YES;
        self.backgroundColor = [UIColor colorWithRed:0.17f green:0.19f blue:0.23f alpha:1];
    }
    return self;
}

- (void)setUrl:(NSString *)url {
    if (self.image && [url isEqualToString:_url]) return;
    _url = [url copy];
    self.image = url ? [[FTAvatar ready] objectForKey:url] : nil;
    if (self.image || !url) return;
    __weak FTAvatar *weak = self;
    // Those scrolled past quickly are not asked for.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 200 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        FTAvatar *me = weak;
        if (!me || ![me->_url isEqualToString:url] || me.image) return;
        CGFloat side = MAX(me.bounds.size.width, 36);
        [FTNet send:[NSURLRequest requestWithURL:[NSURL URLWithString:url]] completion:^(NSData *d, NSInteger status, NSError *e) {
            if (!d || status != 200) return;
            // Unpacking gives way to scrolling: the A4 has one core.
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
                UIImage *src = [UIImage imageWithData:d];
                if (!src) return;
                UIGraphicsBeginImageContextWithOptions(CGSizeMake(side, side), YES, 0);
                [src drawInRect:CGRectMake(0, 0, side, side)];
                UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
                UIGraphicsEndImageContext();
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (i) [[FTAvatar ready] setObject:i forKey:url];
                    FTAvatar *now = weak;
                    if (now && [now->_url isEqualToString:url]) now.image = i;     // the row may be gone by now
                });
            });
        }];
    });
}
@end

#pragma mark Card pictures

// Where the parts of a card lie. The shadow takes 4 points around the paper, the paper's border 6 more.
typedef struct { CGRect picture, text; } FTParts;
static FTParts Parts(CGSize b, BOOL horizontal) {
    FTParts p;
    CGFloat w = horizontal ? floorf((b.height - 21) * 16 / 9) : b.width - 20;
    p.picture = CGRectMake(10, 9, w, floorf(w * 9 / 16));
    CGFloat x = horizontal ? CGRectGetMaxX(p.picture) + 4 : 5, y = horizontal ? 5 : CGRectGetMaxY(p.picture) + 1;
    p.text = CGRectMake(x, y, b.width - 5 - x, b.height - 7 - y);
    return p;
}

// Old videos come with black bars baked into the picture's sides. Looks at the finished picture, which costs next to nothing.
static BOOL HasBars(CGContextRef c) {
    const unsigned char *p = CGBitmapContextGetData(c);
    if (!p || CGBitmapContextGetBitsPerPixel(c) != 32) return NO;
    size_t w = CGBitmapContextGetWidth(c), h = CGBitmapContextGetHeight(c), row = CGBitmapContextGetBytesPerRow(c), bar = w * 11 / 100;
    int seen = 0, left = 0, right = 0;
    for (size_t y = 2; y + 2 < h; y += 4) {
        const unsigned char *line = p + y * row;
#define FT_LIGHT(x) MAX(MAX(line[(x) * 4], line[(x) * 4 + 1]), line[(x) * 4 + 2])
        for (size_t x = 0; x < bar; x += 3) if (FT_LIGHT(x) > 24 || FT_LIGHT(w - 1 - x) > 24) return NO;
        // Something must begin right behind the bars, or else it is only a dark picture.
        seen++;
        if (FT_LIGHT(w * 14 / 100) > 40) left++;
        if (FT_LIGHT(w - 1 - w * 14 / 100) > 40) right++;
#undef FT_LIGHT
    }
    return left * 6 > seen && right * 6 > seen;
}

static UIImage *DrawPicture(FTItem *item, CGSize size, UIImage *src) {
    CGRect box = CGRectMake(0, 0, size.width, size.height);
    UIGraphicsBeginImageContextWithOptions(size, YES, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [[UIColor colorWithRed:0.17f green:0.19f blue:0.23f alpha:1] set];
    UIRectFill(box);
    CGRect r = box;
    if (item.kind == FTItemChannel) {
        // Channels have square pictures: a smaller print on the fabric.
        CGFloat side = floorf((size.height - 28) / 2) * 2;
        r = CGRectMake(floorf((size.width - side) / 2), 13, side, side);
        [[FTSkin fabric] set];
        UIRectFill(box);
        [FTSkin drawPrintAround:r];
    }
    if (src.size.width >= 1 && src.size.height >= 1) {
        CGFloat k = MAX(r.size.width / src.size.width, r.size.height / src.size.height);
        CGSize s = CGSizeMake(src.size.width * k, src.size.height * k);
        CGContextSaveGState(c);
        UIRectClip(r);
        CGContextSetInterpolationQuality(c, kCGInterpolationLow);
        [src drawInRect:CGRectMake(CGRectGetMidX(r) - s.width / 2, CGRectGetMidY(r) - s.height / 2, s.width, s.height)];
        CGContextRestoreGState(c);
        if (item.kind != FTItemChannel) {
            if (HasBars(c)) {
                // A print of its own format, 4:3.
                CGFloat side = ceilf(size.width / 8) + 1;
                [[FTSkin print] set];
                UIRectFill(CGRectMake(0, 0, side, size.height));
                UIRectFill(CGRectMake(size.width - side, 0, side, size.height));
                box = CGRectInset(box, side, 0);
            }
            CGContextSetInterpolationQuality(c, kCGInterpolationNone);
            [[FTSkin gloss] drawInRect:CGRectMake(box.origin.x, 0, box.size.width, floorf(size.height / 2))];
        }
    }
    if (item.kind != FTItemChannel) {
        [[UIColor colorWithWhite:0 alpha:0.45f] set];
        UIRectFrameUsingBlendMode(box, kCGBlendModeNormal);
    }
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return out;
}

// The title hangs from the top; the channel, the numbers and the length stand on the lower edge, level in all cards of a row.
static UIImage *DrawText(FTItem *item, CGSize size, BOOL horizontal) {
    UIGraphicsBeginImageContextWithOptions(size, YES, 0);
    [[FTSkin print] set];
    UIRectFill(CGRectMake(0, 0, size.width, size.height));
    UIFont *title = [UIFont boldSystemFontOfSize:14], *small = [UIFont systemFontOfSize:12];
    CGFloat w = size.width - 12, y = horizontal ? 4 : 11;
    if (item.progress > 0.01f) {
        // Under the picture, as wide as the picture; beside it, under the title.
        CGRect r = horizontal ? CGRectMake(6, 43, w, 6) : CGRectMake(5, 3, size.width - 10, 6);
        CGContextRef c = UIGraphicsGetCurrentContext();
        [[FTSkin groove:NO] drawInRect:r];
        CGContextSaveGState(c);
        UIRectClip(CGRectMake(r.origin.x, r.origin.y, MAX(5, roundf(r.size.width * MIN(1, item.progress))), 5));
        [[FTSkin groove:YES] drawInRect:r];
        CGContextRestoreGState(c);
    }
    [[UIColor colorWithRed:0.137f green:0.153f blue:0.176f alpha:1] set];
    CGSize ts = [item.title sizeWithFont:title constrainedToSize:CGSizeMake(w, 36) lineBreakMode:FTBreakTail];
    [item.title drawInRect:CGRectMake(6, y, w, ts.height) withFont:title lineBreakMode:FTBreakTail];
    // The length shares the line of the channel: the views and the date are longer than most names.
    CGFloat last = size.height - 19, line = last - 16, room = w;
    if ([item.badge length]) {
        UIFont *bold = [UIFont boldSystemFontOfSize:12];
        CGFloat bw = MIN(ceilf([item.badge sizeWithFont:bold].width), 100), x = size.width - 6 - bw;
        // Some shelves give the channel, the views and the date in one line, and leave the other one free.
        BOOL below = ![item.meta length] && !item.live && [item.byline sizeWithFont:small].width > x - 14;
        if (item.live) {
            x -= 5;
            [[FTTheme accent] set];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x - 5, line - 1, bw + 10, 17) cornerRadius:3] fill];
            [[UIColor whiteColor] set];
        }
        [item.badge drawInRect:CGRectMake(x, below ? last : line, bw + 1, 16) withFont:bold lineBreakMode:FTBreakTail];
        if (!below) room = x - (item.live ? 5 : 0) - 8 - 6;
    }
    [[UIColor colorWithRed:0.424f green:0.435f blue:0.459f alpha:1] set];
    [item.byline drawInRect:CGRectMake(6, line, room, 16) withFont:small lineBreakMode:FTBreakTail];
    [item.meta drawInRect:CGRectMake(6, last, w, 16) withFont:small lineBreakMode:FTBreakTail];
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return out;
}

@interface FTJob : NSObject {
@public
    NSString *key;
    FTItem *item;
    CGSize size;
    BOOL horizontal;
    NSMutableArray *cards;      // who waits for it; empty when it is only expected
}
@end
@implementation FTJob
@end

// Hands out finished pictures and has missing ones made, a few at a time. Jobs whose cards have scrolled
// away are dropped before they cost anything. Used on the main thread only.
@interface FTMaker : NSObject {
@public
    NSCache *_cache;
    NSMutableDictionary *_jobs;             // all, by key
    NSMutableArray *_wanted, *_expected;    // waiting, oldest first
    NSUInteger _active, _limit;
    BOOL _texts;
}
@end

@interface FTCard () {
@public
    UIImageView *_picture, *_text;
    UIImageView *_shade;
    CGRect _shaded;                         // the frame the shade was drawn for
    NSString *_pictureKey, *_textKey;
    CGSize _made;                           // the size the keys were made for
}
@end

@implementation FTMaker

+ (FTMaker *)pictures { static FTMaker *m; if (!m) { m = [[FTMaker alloc] initWithLimit:4 keep:60]; } return m; }
+ (FTMaker *)texts { static FTMaker *m; if (!m) { m = [[FTMaker alloc] initWithLimit:1 keep:80]; m->_texts = YES; } return m; }

- (id)initWithLimit:(NSUInteger)limit keep:(NSUInteger)count {
    if ((self = [super init])) {
        _limit = limit;
        _cache = [[NSCache alloc] init];
        [_cache setCountLimit:count];       // a picture takes about 130 KB, a text 80
        _jobs = [[NSMutableDictionary alloc] init];
        _wanted = [[NSMutableArray alloc] init];
        _expected = [[NSMutableArray alloc] init];
    }
    return self;
}

- (NSString *)keyFor:(FTItem *)i size:(CGSize)s {
    if (_texts) return [NSString stringWithFormat:@"%d %d %d %d %@\n%@\n%@\n%@", (int)s.width, (int)s.height, (int)(i.progress * 100), i.live, i.badge, i.title, i.byline, i.meta];
    return [NSString stringWithFormat:@"%d %@ %@", (int)s.width, i.itemId, i.kind == FTItemVideo ? nil : i.thumb];
}

- (UIImage *)get:(NSString *)key item:(FTItem *)item size:(CGSize)size horizontal:(BOOL)horizontal card:(FTCard *)card {
    UIImage *ready = [_cache objectForKey:key];
    if (ready || size.width < 1 || size.height < 1) return ready;
    FTJob *j = [_jobs objectForKey:key];
    if (!j) {
        j = [[FTJob alloc] init];
        j->key = key;
        j->item = item;
        j->size = size;
        j->horizontal = horizontal;
        j->cards = [[NSMutableArray alloc] init];
        [_jobs setObject:j forKey:key];
        [(card ? _wanted : _expected) addObject:j];
    } else if (card && [_expected indexOfObjectIdenticalTo:j] != NSNotFound) {
        [_expected removeObjectIdenticalTo:j];
        [_wanted addObject:j];
    }
    if (card && [j->cards indexOfObjectIdenticalTo:card] == NSNotFound) [j->cards addObject:card];
    // Later, so that a whole screen of requests is known before the first is chosen.
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(next) object:nil];
    [self performSelector:@selector(next) withObject:nil afterDelay:0 inModes:[NSArray arrayWithObject:NSRunLoopCommonModes]];
    return nil;
}

- (void)forgetExpected {
    for (FTJob *j in _expected) [_jobs removeObjectForKey:j->key];
    [_expected removeAllObjects];
}

- (BOOL)isWanted:(FTJob *)j {
    for (FTCard *c in j->cards) if (c.window && [_texts ? c->_textKey : c->_pictureKey isEqualToString:j->key]) return YES;
    return NO;
}

- (void)next {
    while (_active < _limit && [_wanted count] + [_expected count]) {
        NSMutableArray *from = [_wanted count] ? _wanted : _expected;
        FTJob *j = [from objectAtIndex:0];
        [from removeObjectAtIndex:0];
        if (from == _wanted && ![self isWanted:j]) { [_jobs removeObjectForKey:j->key]; continue; }
        _active++;
        void (^done)(UIImage *, BOOL) = ^(UIImage *image, BOOL keep) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self finish:j image:image keep:keep]; });
        };
        if (_texts) [self makeText:j done:done]; else [self makePicture:j done:done];
    }
}

- (void)finish:(FTJob *)j image:(UIImage *)image keep:(BOOL)keep {
    _active--;
    [_jobs removeObjectForKey:j->key];
    if (image && keep) [_cache setObject:image forKey:j->key];
    for (FTCard *c in j->cards) {
        if (![_texts ? c->_textKey : c->_pictureKey isEqualToString:j->key]) continue;
        (_texts ? c->_text : c->_picture).image = image;
    }
    [self next];
}

- (void)makeText:(FTJob *)j done:(void (^)(UIImage *, BOOL))done {
    static dispatch_queue_t queue;
    if (!queue) queue = dispatch_queue_create("FTTexts", NULL);
    dispatch_async(queue, ^{ @autoreleasepool { done(DrawText(j->item, j->size, j->horizontal), YES); } });
}

// Previews of videos stay on disk: opening one is much cheaper for the A4 than a TLS connection.
static NSString *PicturePath(FTItem *i) {
    static NSString *dir;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        dir = [[NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"app.fivetube/Previews"];
        NSFileManager *m = [NSFileManager defaultManager];
        [m createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
        NSArray *files = [m contentsOfDirectoryAtPath:dir error:NULL];
        if ([files count] > 800) for (NSString *f in files) [m removeItemAtPath:[dir stringByAppendingPathComponent:f] error:NULL];
    });
    BOOL plain = [i.itemId rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"/."]].location == NSNotFound;
    return i.kind == FTItemVideo && !i.live && [i.itemId length] && plain ? [dir stringByAppendingPathComponent:i.itemId] : nil;
}

- (void)makePicture:(FTJob *)j done:(void (^)(UIImage *, BOOL))done {
    static dispatch_queue_t queue;
    if (!queue) {
        // The only core of the A4 belongs to the scrolling first.
        queue = dispatch_queue_create("FTPictures", NULL);
        dispatch_set_target_queue(queue, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0));
    }
    FTItem *i = j->item;
    dispatch_async(queue, ^{ @autoreleasepool {
        NSString *path = PicturePath(i);
        UIImage *saved = path ? [UIImage imageWithData:[NSData dataWithContentsOfFile:path]] : nil;
        if (saved) { done(DrawPicture(i, j->size, saved), YES); return; }
        // For videos always ask for the 320x180 picture: it is a tenth of the size YouTube offers by default.
        // The cover of a playlist is mostly that of a video too.
        static NSString *const covers = @"https://i.ytimg.com/vi/";
        NSString *cover = i.kind == FTItemVideo ? i.itemId : i.kind == FTItemPlaylist && [i.thumb hasPrefix:covers] ? [[[i.thumb substringFromIndex:[covers length]] componentsSeparatedByString:@"/"] objectAtIndex:0] : nil;
        NSString *url = cover ? [NSString stringWithFormat:@"%@%@/mqdefault.jpg", covers, cover] : i.thumb;
        NSURL *u = url ? [NSURL URLWithString:url] : nil;
        if (!u) { done(DrawPicture(i, j->size, nil), YES); return; }
        [FTNet send:[NSURLRequest requestWithURL:u] completion:^(NSData *d, NSInteger status, NSError *e) {
            dispatch_async(queue, ^{ @autoreleasepool {
                UIImage *src = d && status == 200 ? [UIImage imageWithData:d] : nil;
                if (src && path) [d writeToFile:path atomically:YES];
                done(DrawPicture(i, j->size, src), src != nil);
            } });
        }];
    } });
}
@end

@implementation FTImages
+ (void)purge {
    [[FTMaker pictures]->_cache removeAllObjects];
    [[FTMaker texts]->_cache removeAllObjects];
}
@end

#pragma mark Cards

static const CGFloat kRowGap = 8;

@implementation FTCard

- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;
        _picture = [[UIImageView alloc] initWithFrame:CGRectZero];
        _picture.backgroundColor = [UIColor colorWithRed:0.17f green:0.19f blue:0.23f alpha:1];
        _text = [[UIImageView alloc] initWithFrame:CGRectZero];
        _text.backgroundColor = [FTSkin print];
        _picture.opaque = _text.opaque = YES;
        [self addSubview:_picture];
        [self addSubview:_text];
    }
    return self;
}

// With 8 of fabric below the card, as prints are 16 apart in both directions. An even height keeps the threads in step from row to row.
+ (CGFloat)heightForWidth:(CGFloat)w { return ceilf((floorf((w - 20) * 9 / 16) + 102 + kRowGap) / 2) * 2; }

- (void)setItem:(FTItem *)item {
    if (_item == item) return;
    _item = item;
    NSMutableArray *words = [NSMutableArray array];
    for (NSString *s in [NSArray arrayWithObjects:item.title ?: @"", item.byline ?: @"", item.live ? FTStr(@"Live") : item.badge ?: @"", item.meta ?: @"", nil])
        if ([s length]) [words addObject:s];
    if (item.progress > 0.01f) [words addObject:[NSString stringWithFormat:FTStr(@"Watched %d percent"), (int)(MIN(1, item.progress) * 100)]];
    self.accessibilityLabel = [words componentsJoinedByString:@", "];
    _made = CGSizeZero;
    [self setNeedsLayout];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    // Jobs of cards outside the window are dropped, so ask again.
    if (self.window && (!_picture.image || !_text.image)) { _made = CGSizeZero; [self setNeedsLayout]; }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize b = self.bounds.size;
    if (!_item || CGSizeEqualToSize(b, _made)) return;
    _made = b;
    FTParts p = Parts(b, _horizontal);
    _picture.frame = p.picture;
    _text.frame = p.text;
    FTMaker *pictures = [FTMaker pictures], *texts = [FTMaker texts];
    _pictureKey = [pictures keyFor:_item size:p.picture.size];
    _textKey = [texts keyFor:_item size:p.text.size];
    _picture.image = [pictures get:_pictureKey item:_item size:p.picture.size horizontal:_horizontal card:self];
    _text.image = [texts get:_textKey item:_item size:p.text.size horizontal:_horizontal card:self];
}

- (void)setHighlighted:(BOOL)h {
    [super setHighlighted:h];
    if (h && !_shade) {
        _shade = [[UIImageView alloc] initWithFrame:CGRectZero];
        [self addSubview:_shade];
    }
    if (h && (!_shade.image || !CGRectEqualToRect(_shaded, self.frame))) {
        _shaded = self.frame;
        _shade.frame = self.bounds;
        _shade.image = [FTSkin pressedCard:_shaded bare:_item.kind == FTItemPlaylist];
    }
    // Kept only while it is needed: it is as large as the whole card.
    if (!h) _shade.image = nil;
    _shade.hidden = !h;
}
@end

@implementation FTThumb
- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        [_text removeFromSuperview];
        _text = nil;
        self.isAccessibilityElement = self.userInteractionEnabled = NO;
    }
    return self;
}
- (void)didMoveToWindow {
    if (self.window && !_picture.image) { _made = CGSizeZero; [self setNeedsLayout]; }
}
- (void)layoutSubviews {
    CGSize b = self.bounds.size;
    if (!self.item || CGSizeEqualToSize(b, _made)) return;
    _made = b;
    _picture.frame = self.bounds;
    FTMaker *pictures = [FTMaker pictures];
    _pictureKey = [pictures keyFor:self.item size:b];
    _picture.image = [pictures get:_pictureKey item:self.item size:b horizontal:NO card:self];
}
@end

@implementation FTPocket {
    FTButton *_key;
    UILabel *_message;
    UIActivityIndicatorView *_spinner;
}
- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.isAccessibilityElement = YES;
        _key = [FTButton icon:FTIconNone label:FTStr(@"More") target:nil action:NULL];
        _key.filled = YES;
        _key.userInteractionEnabled = NO;
        _message = FTEngrave(FTLabel(14, NO, [FTTheme light]), NO);
        _message.text = FTStr(@"Could not load");
        _message.textAlignment = FTAlignCenter;
        _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
        for (UIView *v in [NSArray arrayWithObjects:_message, _key, _spinner, nil]) [self addSubview:v];
    }
    return self;
}
- (void)setShelf:(FTShelf *)shelf { _shelf = shelf; [self update]; }
- (void)update {
    BOOL loading = _shelf.loading, failed = _shelf.failed && !loading;
    _key.hidden = loading;
    _key.label = failed ? FTStr(@"Try Again") : FTStr(@"More");
    _message.hidden = !failed;
    if (loading) [_spinner startAnimating]; else [_spinner stopAnimating];
    self.enabled = !loading;
    self.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", loading ? FTStr(@"Loading…") : failed ? [NSString stringWithFormat:@"%@, %@", _message.text, _key.label] : _key.label, _shelf.title ?: @""];
    self.accessibilityTraits = UIAccessibilityTraitButton | (loading ? UIAccessibilityTraitNotEnabled : 0);
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize b = self.bounds.size;
    CGFloat x = floorf(b.width / 2), y = floorf(b.height / 2);
    _key.frame = CGRectMake(x - 60, y - 22 + (_message.hidden ? 0 : 12), 120, 44);
    _message.frame = CGRectMake(14, y - 42, b.width - 28, 20);
    _spinner.center = CGPointMake(x + 0.5f, y + 0.5f);
}
- (void)setHighlighted:(BOOL)h { [super setHighlighted:h]; _key.highlighted = h; }
@end

@interface FTCardCell () { BOOL _pocketed, _paperPocketed; NSMutableArray *_cards; NSUInteger _columns, _count; BOOL _horizontal; UIImageView *_paper; CGSize _paperSize; NSUInteger _paperCount, _paperColumns, _stacks, _paperStacks; }
@end

@implementation FTCardCell

static CGRect CardFrame(CGSize row, NSUInteger columns, NSUInteger i, BOOL horizontal) {
    CGFloat gap = horizontal ? 0 : 8, side = horizontal ? 6 : 14;
    CGFloat w = floorf((row.width - side * 2 - gap * (columns - 1)) / columns);
    return CGRectMake(side + (w + gap) * i, 0, w, row.height - (horizontal ? 0 : kRowGap));
}

// The same place as the paper of a card, without its shadow.
static CGRect PocketFrame(CGSize row, NSUInteger columns, NSUInteger i) {
    CGRect f = CardFrame(row, columns, i, NO);
    return CGRectMake(f.origin.x + 4, 3, f.size.width - 8, f.size.height - 8);
}

// Fabric with empty prints and their shadows in one opaque picture, the same for all rows of a kind.
// Every bit of stacks is a playlist: two more prints show under it.
static UIImage *Paper(CGSize row, NSUInteger columns, NSUInteger count, NSUInteger stacks, BOOL pocket, BOOL horizontal) {
    static NSCache *cache;
    if (!cache) { cache = [[NSCache alloc] init]; [cache setCountLimit:6]; }
    NSString *key = [NSString stringWithFormat:@"%d %d %d %d %d %d %d", (int)row.width, (int)row.height, (int)columns, (int)count, (int)stacks, pocket, horizontal];
    UIImage *i = [cache objectForKey:key];
    if (i) return i;
    UIGraphicsBeginImageContextWithOptions(row, YES, 0);
    [[FTSkin fabric] set];
    UIRectFill(CGRectMake(0, 0, row.width, row.height));
    for (NSUInteger n = 0; n < count; n++) {
        CGRect f = CardFrame(row, columns, n, horizontal);
        if (stacks >> n & 1) for (int k = 2; k > 0; k--) [[FTSkin card] drawInRect:CGRectOffset(CGRectInset(f, 4 * k, 0), 0, (horizontal ? 2 : 4) * k)];
        [[FTSkin card] drawInRect:f];
    }
    if (pocket) [FTSkin drawPocketIn:PocketFrame(row, columns, count)];
    i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (i) [cache setObject:i forKey:key];
    return i;
}

+ (void)expect:(NSArray *)rows size:(CGSize)size columns:(NSUInteger)columns horizontal:(BOOL)horizontal {
    FTMaker *pictures = [FTMaker pictures], *texts = [FTMaker texts];
    [pictures forgetExpected];
    [texts forgetExpected];
    FTParts p = Parts(CardFrame(size, columns, 0, horizontal).size, horizontal);
    for (NSArray *row in rows) for (FTItem *i in row) {
        [pictures get:[pictures keyFor:i size:p.picture.size] item:i size:p.picture.size horizontal:horizontal card:nil];
        [texts get:[texts keyFor:i size:p.text.size] item:i size:p.text.size horizontal:horizontal card:nil];
    }
}

- (void)setItems:(NSArray *)items columns:(NSUInteger)columns horizontal:(BOOL)horizontal target:(id)target action:(SEL)action {
    if (!_cards) {
        _cards = [[NSMutableArray alloc] init];
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _paper = [[UIImageView alloc] initWithFrame:self.bounds];
        _paper.opaque = YES;
        self.backgroundView = _paper;
        self.contentView.backgroundColor = [UIColor clearColor];
    }
    _columns = MAX(1u, columns);
    _horizontal = horizontal;
    _count = [items count];
    _pocketed = NO;
    _pocket.hidden = YES;
    _stacks = 0;
    for (NSUInteger i = 0; i < _count; i++) if ([(FTItem *)[items objectAtIndex:i] kind] == FTItemPlaylist) _stacks |= 1u << i;
    while ([_cards count] < _count) {
        FTCard *c = [[FTCard alloc] initWithFrame:CGRectZero];
        [c addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
        [_cards addObject:c];
        [self.contentView addSubview:c];
    }
    for (NSUInteger i = 0; i < [_cards count]; i++) {
        FTCard *c = [_cards objectAtIndex:i];
        c.hidden = i >= _count;
        c.horizontal = horizontal;
        if (!c.hidden) c.item = [items objectAtIndex:i];
    }
    [self setNeedsLayout];
}
- (void)showPocket:(FTShelf *)shelf target:(id)target action:(SEL)action {
    if (!_pocket) {
        _pocket = [[FTPocket alloc] initWithFrame:CGRectZero];
        [_pocket addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
        [self.contentView addSubview:_pocket];
    }
    _pocketed = YES;
    _pocket.hidden = NO;
    _pocket.shelf = shelf;
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize b = self.contentView.bounds.size;
    if (b.width < 1 || b.height < 1) return;
    // When the device turns, the width changes first and the number of columns a moment later.
    if (!CGSizeEqualToSize(b, _paperSize) || _count != _paperCount || _columns != _paperColumns || _stacks != _paperStacks || _pocketed != _paperPocketed) {
        _paperSize = b;
        _paperCount = _count;
        _paperColumns = _columns;
        _paperStacks = _stacks;
        _paperPocketed = _pocketed;
        _paper.image = Paper(b, _columns, _count, _stacks, _pocketed, _horizontal);
    }
    for (NSUInteger i = 0; i < _count; i++) [[_cards objectAtIndex:i] setFrame:CardFrame(b, _columns, i, _horizontal)];
    if (_pocketed) _pocket.frame = PocketFrame(b, _columns, _count);
}
@end

static void DrawSeam(CGFloat width, CGFloat y) {
    UIBezierPath *seam = [UIBezierPath bezierPath];
    [seam moveToPoint:CGPointMake(20, y)];
    [seam addLineToPoint:CGPointMake(width - 20, y)];
    [seam setLineDash:(CGFloat[]){7, 4} count:2 phase:0];
    seam.lineWidth = 1.5f;
    [[UIColor colorWithRed:1 green:0.45f blue:0.38f alpha:0.8f] set];
    [seam stroke];
}

@implementation FTSeam
- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.backgroundColor = [UIColor clearColor];
        self.contentMode = UIViewContentModeRedraw;
        self.userInteractionEnabled = NO;
    }
    return self;
}
- (void)drawRect:(CGRect)rect { DrawSeam(self.bounds.size.width, 1); }
@end

// Fabric, title and the seam under it, drawn once into one opaque layer.
@interface FTHeaderView : UIView { @public NSString *_title, *_line; BOOL _plain, _channel; }
@end
static const CGRect kChannelPicture = {{23, 14}, {56, 56}};
@implementation FTHeaderView
- (void)drawRect:(CGRect)rect {
    CGRect b = self.bounds;
    [[FTSkin fabric] set];
    UIRectFill(b);
    if (_channel) {
        [FTSkin drawPrintAround:kChannelPicture];
        for (int i = 0; i < 2; i++) {       // the shadow, then the text
            if (i) [[FTTheme light] set]; else [[UIColor colorWithWhite:0 alpha:0.75f] set];
            CGFloat x = CGRectGetMaxX(kChannelPicture) + 16, w = b.size.width - x - 20;
            [_title drawInRect:CGRectMake(x, ([_line length] ? 18 : 28) + i, w, 26) withFont:[UIFont boldSystemFontOfSize:19] lineBreakMode:FTBreakTail];
            [_line drawInRect:CGRectMake(x, 44 + i, w, 20) withFont:[UIFont systemFontOfSize:14] lineBreakMode:FTBreakTail];
        }
        return;
    }
    CGRect t = _plain ? CGRectMake(20, b.size.height - 24, b.size.width - 40, 20) : CGRectMake(20, b.size.height - 40, b.size.width - 40, 26);
    UIFont *f = _plain ? [UIFont systemFontOfSize:14] : [UIFont boldSystemFontOfSize:19];
    [[UIColor colorWithWhite:0 alpha:0.75f] set];
    [_title drawInRect:CGRectOffset(t, 0, -1) withFont:f lineBreakMode:FTBreakTail];
    [[FTTheme light] set];
    [_title drawInRect:t withFont:f lineBreakMode:FTBreakTail];
    if (_plain) return;
    DrawSeam(b.size.width, b.size.height - 9);
}
@end

@implementation FTHeaderCell {
    FTHeaderView *_view;
    FTAvatar *_avatar;
}
- (id)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if ((self = [super initWithStyle:style reuseIdentifier:rid])) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _view = [[FTHeaderView alloc] initWithFrame:self.contentView.bounds];
        _view.opaque = YES;
        _view.contentMode = UIViewContentModeRedraw;
        _view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _view.isAccessibilityElement = YES;
        _view.accessibilityTraits = UIAccessibilityTraitStaticText;
        [self.contentView addSubview:_view];
    }
    return self;
}
- (void)showChannel:(NSString *)name avatar:(NSString *)url line:(NSString *)line {
    if (!_avatar) { _avatar = [[FTAvatar alloc] initWithFrame:kChannelPicture]; [self.contentView addSubview:_avatar]; }
    _avatar.url = url;
    _view->_channel = YES;
    _view->_title = [name copy];
    _view->_line = [line copy];
    _view.accessibilityLabel = [line length] ? [NSString stringWithFormat:@"%@, %@", name, line] : name;
    [_view setNeedsDisplay];
}
- (BOOL)plain { return _view->_plain; }
- (void)setPlain:(BOOL)plain {
    if (_view->_plain == plain) return;
    _view->_plain = plain;
    [_view setNeedsDisplay];
}
- (NSString *)title { return _view->_title; }
- (void)setTitle:(NSString *)title {
    if ([title isEqualToString:_view->_title]) return;
    _view->_title = [title copy];
    _view.accessibilityLabel = title;
    [_view setNeedsDisplay];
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
    void (^_closed)(void), (^_action)(NSInteger);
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
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (_selected > 0 && _selected < (NSInteger)[_options count])
        [self.tableView scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:_selected inSection:0] atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
}
@end

@implementation FTMenu
+ (void)showFrom:(UIView *)anchor title:(NSString *)title options:(NSArray *)options selected:(NSInteger)selected
          choose:(void (^)(NSInteger))block closed:(void (^)(void))closed {
    FTMenuList *list = [[FTMenuList alloc] initWithStyle:UITableViewStylePlain];
    list.title = title;
    list->_options = options;
    list->_selected = selected;
    void (^choose)(NSInteger) = [block copy];
    list->_choose = ^(NSInteger i) { [current close]; choose(i); };
    [self showFrom:anchor page:list rows:[options count] closed:closed];
}
// Seven points of the bar lie in the frame of the popover.
static CGSize PopoverSize(NSUInteger rows) { return CGSizeMake(320, 37 + 44 * MIN(8, (CGFloat)rows)); }
+ (void)fit:(UITableViewController *)page rows:(NSUInteger)rows {
    if (!current) return;           // closed before its rows arrived
    UINavigationController *nav = (UINavigationController *)current->_popover.contentViewController;
    if (nav && nav == page.navigationController) [current->_popover setPopoverContentSize:PopoverSize(rows) animated:YES];
}
+ (void)showFrom:(UIView *)anchor page:(UITableViewController *)page rows:(NSUInteger)rows closed:(void (^)(void))closed {
    if (!anchor.window) return;
    [current close];
    FTMenu *m = [[FTMenu alloc] init];
    m->_closed = [closed copy];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:page];
    m->_popover = [[UIPopoverController alloc] initWithContentViewController:nav];
    m->_popover.delegate = m;
    m->_popover.popoverContentSize = PopoverSize(rows);
    current = m;
    // Its arrow would point at nothing after a turn of the device.
    [[NSNotificationCenter defaultCenter] addObserver:m selector:@selector(close) name:UIApplicationWillChangeStatusBarOrientationNotification object:nil];
    [m->_popover presentPopoverFromRect:anchor.bounds inView:anchor permittedArrowDirections:UIPopoverArrowDirectionUp | UIPopoverArrowDirectionDown animated:YES];
}
+ (void)confirmFrom:(UIView *)anchor title:(NSString *)title button:(NSString *)button action:(void (^)(void))block {
    void (^action)(void) = [block copy];
    [self askFrom:anchor title:title buttons:nil destructive:button choose:^(NSInteger i) { action(); }];
}
+ (void)askFrom:(UIView *)anchor title:(NSString *)title buttons:(NSArray *)buttons destructive:(NSString *)destructive choose:(void (^)(NSInteger))block {
    if (!anchor.window) return;
    [current close];
    FTMenu *m = [[FTMenu alloc] init];
    m->_action = [block copy];
    current = m;
    // On the iPad the sheet appears in a popover, where a tap outside stands for "Cancel".
    UIActionSheet *s = [[UIActionSheet alloc] initWithTitle:title delegate:m cancelButtonTitle:nil destructiveButtonTitle:nil otherButtonTitles:nil];
    for (NSString *b in buttons) [s addButtonWithTitle:b];
    if (destructive) s.destructiveButtonIndex = [s addButtonWithTitle:destructive];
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
    void (^action)(NSInteger) = _action;
    BOOL red = i == sheet.destructiveButtonIndex;
    [self finished];
    if (i >= 0 && action) action(red ? -1 : i);
}
@end
