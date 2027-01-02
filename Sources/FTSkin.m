#import "FTSkin.h"
#import "FTCore.h"
#import <QuartzCore/QuartzCore.h>

static UIColor *G(CGFloat white, CGFloat alpha) { return [UIColor colorWithWhite:white alpha:alpha]; }
static UIColor *C(unsigned v) { return [UIColor colorWithRed:((v >> 16) & 255) / 255.0f green:((v >> 8) & 255) / 255.0f blue:(v & 255) / 255.0f alpha:1]; }

static UIImage *Draw(CGSize size, BOOL opaque, void (^block)(CGContextRef c)) {
    UIGraphicsBeginImageContextWithOptions(size, opaque, 0);
    block(UIGraphicsGetCurrentContext());
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return i;
}

static void Gradient(CGContextRef c, CGRect r, NSArray *colors, const CGFloat *stops) {
    NSMutableArray *cg = [NSMutableArray array];
    for (UIColor *x in colors) [cg addObject:(__bridge id)[x CGColor]];
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    // Greyscale and RGB colors may be mixed: the gradient converts them.
    CGGradientRef g = CGGradientCreateWithColors(space, (__bridge CFArrayRef)cg, stops);
    CGContextDrawLinearGradient(c, g, CGPointMake(0, CGRectGetMinY(r)), CGPointMake(0, CGRectGetMaxY(r)), 0);
    CGGradientRelease(g);
    CGColorSpaceRelease(space);
}

static unsigned seed = 7;
static CGFloat Rnd(void) { seed = seed * 1103515245 + 12345; return ((seed >> 16) & 1023) / 1023.0f; }

static void Clip(CGRect r, CGFloat radius) { [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:radius] addClip]; }

#define FT_ONCE(expr) static UIImage *image; if (!image) image = (expr); return image

@implementation FTSkin

+ (UIImage *)navBar {
    FT_ONCE((Draw(CGSizeMake(8, 44), YES, ^(CGContextRef c) {
        Gradient(c, CGRectMake(0, 0, 8, 44), [NSArray arrayWithObjects:C(0xF1F2F5), C(0xD0D3DA), C(0xA9AEB9), nil], (CGFloat[]){0, 0.5f, 1});
        [G(1, 0.9f) set]; UIRectFillUsingBlendMode(CGRectMake(0, 0, 8, 1), kCGBlendModeNormal);
        [C(0x5B616C) set]; UIRectFill(CGRectMake(0, 43, 8, 1));
    })));
}

+ (UIImage *)barShade {
    FT_ONCE((Draw(CGSizeMake(8, 4), NO, ^(CGContextRef c) {
        Gradient(c, CGRectMake(0, 0, 8, 4), [NSArray arrayWithObjects:G(0, 0.4f), G(0, 0), nil], NULL);
    })));
}

+ (UIImage *)glossBar {
    FT_ONCE((Draw(CGSizeMake(8, 49), YES, ^(CGContextRef c) {
        [C(0x0C0E11) set]; UIRectFill(CGRectMake(0, 0, 8, 49));
        CGContextSaveGState(c);
        UIRectClip(CGRectMake(0, 0, 8, 24));
        Gradient(c, CGRectMake(0, 0, 8, 24), [NSArray arrayWithObjects:C(0x565C66), C(0x272B31), nil], NULL);
        CGContextRestoreGState(c);
        [G(0, 1) set]; UIRectFill(CGRectMake(0, 0, 8, 1));
        [G(1, 0.35f) set]; UIRectFillUsingBlendMode(CGRectMake(0, 1, 8, 1), kCGBlendModeNormal);
    })));
}

+ (UIColor *)fabric {
    static UIColor *color;
    if (!color) color = [UIColor colorWithPatternImage:Draw(CGSizeMake(64, 64), YES, ^(CGContextRef c) {
        [C(0x4A5361) set]; UIRectFill(CGRectMake(0, 0, 64, 64));
        // Threads: every column and row is slightly lighter or darker than the next.
        for (int i = 0; i < 64; i++) {
            [G(i % 2 ? 1 : 0, 0.03f + Rnd() * 0.06f) set];
            UIRectFillUsingBlendMode(CGRectMake(i, 0, 1, 64), kCGBlendModeNormal);
            [G(i % 2 ? 0 : 1, 0.03f + Rnd() * 0.06f) set];
            UIRectFillUsingBlendMode(CGRectMake(0, i, 64, 1), kCGBlendModeNormal);
        }
    })];
    return color;
}

+ (UIColor *)print { static UIColor *c; if (!c) c = C(0xFBFAF6); return c; }

+ (UIImage *)card {
    FT_ONCE(([Draw(CGSizeMake(24, 24), NO, ^(CGContextRef c) {
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeMake(0, 2), 4, [G(0, 0.65f) CGColor]);
        [[self print] set];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 3, 16, 16) cornerRadius:2] fill];
        CGContextRestoreGState(c);
        [G(1, 1) set];
        UIRectFill(CGRectMake(5, 3, 14, 1));
    }) resizableImageWithCapInsets:UIEdgeInsetsMake(10, 10, 12, 10)]));
}

+ (UIImage *)pressedCard:(CGRect)frame bare:(BOOL)bare {
    CGRect box = CGRectMake(0, 0, frame.size.width, frame.size.height);
    UIBezierPath *print = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 3, box.size.width - 8, box.size.height - 8) cornerRadius:2];
    return Draw(box.size, NO, ^(CGContextRef c) {
        if (!bare) {
            // The card no longer stands out, so fabric covers its shadow. The threads go on from the row's picture.
            CGContextSaveGState(c);
            CGContextSetPatternPhase(c, CGSizeMake(-frame.origin.x, -frame.origin.y));
            [[self fabric] set];
            UIRectFill(box);
            CGContextRestoreGState(c);
            [print fillWithBlendMode:kCGBlendModeClear alpha:1];
        }
        [print addClip];
        [G(0, 0.14f) set];
        UIRectFillUsingBlendMode(box, kCGBlendModeNormal);
        UIBezierPath *around = [UIBezierPath bezierPathWithRect:CGRectInset(box, -20, -20)];
        [around appendPath:print];
        around.usesEvenOddFillRule = YES;
        CGContextSetShadowWithColor(c, CGSizeMake(0, 2), 5, [G(0, 0.6f) CGColor]);
        [G(0, 1) set];
        [around fill];
    });
}

+ (void)drawPocketIn:(CGRect)r {
    CGContextRef c = UIGraphicsGetCurrentContext();
    UIBezierPath *edge = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:4];
    [G(1, 0.14f) set];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectOffset(r, 0, 1) cornerRadius:4] fill];
    CGContextSaveGState(c);
    [edge addClip];
    [[self fabric] set];
    UIRectFill(r);
    [G(0, 0.17f) set];
    UIRectFillUsingBlendMode(r, kCGBlendModeNormal);
    UIBezierPath *around = [UIBezierPath bezierPathWithRect:CGRectInset(r, -20, -20)];
    [around appendPath:edge];
    around.usesEvenOddFillRule = YES;
    CGContextSetShadowWithColor(c, CGSizeMake(0, 2), 5, [G(0, 0.6f) CGColor]);
    [G(0, 1) set];
    [around fill];
    CGContextRestoreGState(c);
    UIBezierPath *seam = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(r, 7.75f, 7.75f) cornerRadius:3];
    [seam setLineDash:(CGFloat[]){7, 4} count:2 phase:0];
    seam.lineWidth = 1.5f;
    [[UIColor colorWithRed:1 green:0.45f blue:0.38f alpha:0.8f] set];
    [seam stroke];
}

+ (UIImage *)gloss {
    FT_ONCE((Draw(CGSizeMake(8, 64), NO, ^(CGContextRef c) {
        Gradient(c, CGRectMake(0, 0, 8, 64), [NSArray arrayWithObjects:G(1, 0.2f), G(1, 0.03f), nil], NULL);
    })));
}

+ (UIImage *)groove:(BOOL)filled {
    static UIImage *images[2];
    if (!images[filled]) images[filled] = [Draw(CGSizeMake(9, 6), NO, ^(CGContextRef c) {
        CGRect r = CGRectMake(0, 0, 9, 5);
        [G(1, 1) set];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectOffset(r, 0, 1) cornerRadius:2.5f] fill];
        Clip(r, 2.5f);
        Gradient(c, r, filled ? [NSArray arrayWithObjects:C(0xF7776C), C(0xD6291C), nil] : [NSArray arrayWithObjects:C(0xA3A097), C(0xCFCCC3), C(0xD6D3CA), nil], NULL);
    }) resizableImageWithCapInsets:UIEdgeInsetsMake(0, 4, 0, 4)];
    return images[filled];
}

+ (UIImage *)paper {
    FT_ONCE(([Draw(CGSizeMake(30, 30), NO, ^(CGContextRef c) {
        CGContextSetShadowWithColor(c, CGSizeMake(0, 2), 5, [G(0, 0.6f) CGColor]);
        [C(0xF4F1E9) set];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 4, 18, 18) cornerRadius:3] fill];
    }) resizableImageWithCapInsets:UIEdgeInsetsMake(12, 12, 14, 12)]));
}

// Kept at every size in use: a ready picture is copied several times faster than a stretched one. Also called off the main thread.
+ (void)drawPrintAround:(CGRect)picture {
    static NSMutableDictionary *images;
    UIImage *i;
    @synchronized (self) {
        if (!images) images = [[NSMutableDictionary alloc] init];
        CGFloat side = picture.size.width;
        NSNumber *k = [NSNumber numberWithInt:(int)side];
        i = [images objectForKey:k];
        if (!i) {
            i = Draw(CGSizeMake(side + 14, side + 14), NO, ^(CGContextRef c) {
                CGRect paper = CGRectMake(4, 4, side + 6, side + 6);
                CGContextSaveGState(c);
                CGContextSetShadowWithColor(c, CGSizeMake(0, 1), 3, [G(0, 0.7f) CGColor]);
                [G(1, 1) set];
                UIRectFill(paper);
                CGContextRestoreGState(c);
                [G(0, 0.16f) set];
                UIRectFrameUsingBlendMode(paper, kCGBlendModeNormal);
                [C(0x2B303B) set];
                UIRectFill(CGRectInset(paper, 3, 3));
            });
            [images setObject:i forKey:k];
        }
    }
    [i drawAtPoint:CGPointMake(picture.origin.x - 7, picture.origin.y - 7)];
}

+ (UIImage *)tape {
    FT_ONCE(([Draw(CGSizeMake(64, 9), NO, ^(CGContextRef c) {
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeZero, 7, [G(0, 0.7f) CGColor]);
        [C(0xFBF9F3) set];
        UIRectFill(CGRectMake(10, -20, 44, 49));
        CGContextRestoreGState(c);
        // The edges curl away from the light.
        for (int i = 0; i < 14; i++) {
            [[C(0x8A7F62) colorWithAlphaComponent:0.24f * (1 - i / 14.0f) * (1 - i / 14.0f)] set];
            UIRectFillUsingBlendMode(CGRectMake(10 + i, 0, 1, 9), kCGBlendModeNormal);
            UIRectFillUsingBlendMode(CGRectMake(53 - i, 0, 1, 9), kCGBlendModeNormal);
        }
    }) stretchableImageWithLeftCapWidth:31 topCapHeight:4]));
}

+ (UIImage *)hole {
    FT_ONCE((Draw(CGSizeMake(10, 10), NO, ^(CGContextRef c) {
        [[self fabric] set];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, 10, 10)] fill];
    })));
}

+ (UIImage *)slot:(BOOL)tape {
    static UIImage *images[2];
    if (images[tape]) return images[tape];
    return images[tape] = [Draw(CGSizeMake(60, 30), NO, ^(CGContextRef c) {
        CGRect r = CGRectMake(0, 1, 60, 22);
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeMake(0, 1), 0, [G(1, 0.35f) CGColor]);
        [G(0, 1) set];
        [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:11] fill];
        CGContextRestoreGState(c);
        CGContextSaveGState(c);
        Clip(CGRectInset(r, 1, 1), 10);
        Gradient(c, r, [NSArray arrayWithObjects:C(0x050607), C(0x15171A), C(0x2B2F35), nil], (CGFloat[]){0, 0.5f, 1});
        CGContextRestoreGState(c);
        if (!tape) return;
        // The tape lies under this picture; near the slot it is still in the dark.
        CGRect paper = CGRectMake(14, 12, 32, 18);
        CGContextClearRect(c, paper);
        UIRectClip(paper);
        Gradient(c, paper, [NSArray arrayWithObjects:G(0, 0.6f), G(0, 0.18f), G(0, 0), nil], (CGFloat[]){0, 0.45f, 1});
    }) stretchableImageWithLeftCapWidth:29 topCapHeight:0];
}

+ (UIImage *)bezel {
    FT_ONCE(([Draw(CGSizeMake(48, 48), NO, ^(CGContextRef c) {
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeMake(0, 3), 5, [G(0, 0.7f) CGColor]);
        [C(0x15171A) set];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 4, 36, 36) cornerRadius:9] fill];
        CGContextRestoreGState(c);
        CGContextSaveGState(c);
        Clip(CGRectMake(6, 4, 36, 36), 9);
        Gradient(c, CGRectMake(6, 4, 36, 36), [NSArray arrayWithObjects:C(0x5B6068), C(0x1C1F23), C(0x0E1012), nil], (CGFloat[]){0, 0.28f, 1});
        CGContextRestoreGState(c);
        [G(1, 0.45f) set];
        UIBezierPath *edge = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6.5f, 4.5f, 35, 35) cornerRadius:8.5f];
        [edge strokeWithBlendMode:kCGBlendModeNormal alpha:0.5f];
        [G(0, 1) set];
        UIRectFill(CGRectMake(15, 13, 18, 18));
    }) resizableImageWithCapInsets:UIEdgeInsetsMake(18, 20, 20, 20)]));
}

static void Glossy(CGContextRef c, UIBezierPath *shape, CGRect r, BOOL pressed, int tone) {   // 0 steel, 1 red, 2 graphite
    CGContextSaveGState(c);
    CGContextSetShadowWithColor(c, CGSizeMake(0, 1), 0, [G(1, 0.6f) CGColor]);
    [C(0x3A3F47) set];
    [shape fill];
    CGContextRestoreGState(c);
    CGContextSaveGState(c);
    [shape addClip];
    NSArray *colors = tone == 2 ? [NSArray arrayWithObjects:C(0x8A9099), C(0x4A5059), C(0x2B2F36), C(0x434951), nil]
                    : tone == 1 ? [NSArray arrayWithObjects:C(0xF7A59E), C(0xE04A3F), C(0xC61E13), C(0xE0453A), nil]
                         : [NSArray arrayWithObjects:C(0xFFFFFF), C(0xE3E6EA), C(0xC8CDD4), C(0xDFE3E8), nil];
    Gradient(c, r, colors, (CGFloat[]){0, 0.5f, 0.5f, 1});
    if (pressed) { [G(0, 0.28f) set]; UIRectFillUsingBlendMode(r, kCGBlendModeNormal); }
    CGContextRestoreGState(c);
    [C(tone == 2 ? 0x14161A : tone == 1 ? 0x6E0F08 : 0x5C636D) set];
    shape.lineWidth = 1;
    [shape stroke];
}

+ (UIImage *)key:(int)tone pressed:(BOOL)pressed height:(CGFloat)h {
    static NSMutableDictionary *images;
    if (!images) images = [[NSMutableDictionary alloc] init];
    NSNumber *k = [NSNumber numberWithInt:(int)h * 10 + tone * 2 + (pressed ? 1 : 0)];
    UIImage *i = [images objectForKey:k];
    if (i) return i;
    i = [Draw(CGSizeMake(20, h), NO, ^(CGContextRef c) {
        CGRect r = CGRectMake(0.5f, 0.5f, 19, h - 2);
        Glossy(c, [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:h > 34 ? 6 : 5], r, pressed, tone);
    }) stretchableImageWithLeftCapWidth:9 topCapHeight:0];
    [images setObject:i forKey:k];
    return i;
}

+ (UIImage *)deck:(BOOL)alone {
    static UIImage *images[2];
    if (images[alone]) return images[alone];
    return images[alone] = [Draw(CGSizeMake(16, 70), NO, ^(CGContextRef c) {
        CGRect r = CGRectMake(0, 0, 16, 66);
        if (!alone) Gradient(c, CGRectMake(0, 66, 16, 4), [NSArray arrayWithObjects:G(0, 0.4f), G(0, 0), nil], NULL);
        CGContextClipToRect(c, r);
        UIRectCorner corners = UIRectCornerTopLeft | UIRectCornerTopRight | (alone ? UIRectCornerBottomLeft | UIRectCornerBottomRight : 0);
        [[UIBezierPath bezierPathWithRoundedRect:r byRoundingCorners:corners cornerRadii:CGSizeMake(3, 3)] addClip];
        Gradient(c, r, [NSArray arrayWithObjects:C(0x565C66), C(0x272B31), C(0x15171A), C(0x0F1114), nil], (CGFloat[]){0, 0.5f, 0.5f, 1});
        [G(1, 0.35f) set];
        UIRectFillUsingBlendMode(CGRectMake(0, 0, 16, 1), kCGBlendModeNormal);
    }) stretchableImageWithLeftCapWidth:7 topCapHeight:0];
}

+ (UIImage *)well {
    FT_ONCE(([Draw(CGSizeMake(20, 51), NO, ^(CGContextRef c) {
        CGContextSetShadowWithColor(c, CGSizeMake(0, 1), 0, [G(1, 0.22f) CGColor]);
        [C(0x050607) set];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 20, 50) cornerRadius:7] fill];
    }) stretchableImageWithLeftCapWidth:9 topCapHeight:0]));
}

+ (UIImage *)deckKey:(int)state corners:(UIRectCorner)outer {
    static NSMutableDictionary *images;
    if (!images) images = [[NSMutableDictionary alloc] init];
    NSNumber *k = [NSNumber numberWithInt:(int)outer * 4 + state];
    UIImage *i = [images objectForKey:k];
    if (i) return i;
    i = [Draw(CGSizeMake(16, 44), NO, ^(CGContextRef c) {
        CGRect r = CGRectMake(0, 0, 16, 44);
        Clip(r, 2);
        if (outer) [[UIBezierPath bezierPathWithRoundedRect:r byRoundingCorners:outer cornerRadii:CGSizeMake(5, 5)] addClip];
        NSArray *colors = state ? [NSArray arrayWithObjects:C(0xA9AFB8), C(0xC3C8CF), C(0xB2B8C0), C(0xC5CAD1), nil]
                                : [NSArray arrayWithObjects:C(0xFFFFFF), C(0xE3E6EA), C(0xC8CDD4), C(0xDFE3E8), nil];
        Gradient(c, r, colors, (CGFloat[]){0, 0.5f, 0.5f, 1});
        if (!state) {
            // The front edge of a key that stands up.
            [C(0x9AA1AB) set];
            UIRectFill(CGRectMake(0, 41, 16, 3));
            return;
        }
        Gradient(c, CGRectMake(0, 0, 16, 9), [NSArray arrayWithObjects:G(0, 0.5f), G(0, 0.16f), G(0, 0), nil], (CGFloat[]){0, 0.45f, 1});
        [G(0, 0.18f) set];
        UIRectFillUsingBlendMode(CGRectMake(0, 0, 1, 44), kCGBlendModeNormal);
        UIRectFillUsingBlendMode(CGRectMake(15, 0, 1, 44), kCGBlendModeNormal);
        if (state == 2) { [G(0, 0.16f) set]; UIRectFillUsingBlendMode(r, kCGBlendModeNormal); }
    }) stretchableImageWithLeftCapWidth:7 topCapHeight:0];
    [images setObject:i forKey:k];
    return i;
}

+ (UIImage *)lamp:(BOOL)lit {
    static UIImage *images[2];
    if (images[lit]) return images[lit];
    return images[lit] = Draw(CGSizeMake(34, 18), NO, ^(CGContextRef c) {
        CGRect r = CGRectMake(8, 7, 18, 4);
        UIBezierPath *shape = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:2];
        CGContextSaveGState(c);
        if (lit) CGContextSetShadowWithColor(c, CGSizeZero, 7, [C(0xFF4A3D) CGColor]);
        else CGContextSetShadowWithColor(c, CGSizeMake(0, 1), 0, [G(1, 0.8f) CGColor]);
        [C(lit ? 0xFF4A3D : 0x5B2A27) set];
        [shape fill];
        CGContextRestoreGState(c);
        [shape addClip];
        [(lit ? C(0xFFB3AB) : G(0, 0.45f)) set];
        UIRectFillUsingBlendMode(CGRectMake(8, 7, 18, 1), kCGBlendModeNormal);
    });
}

+ (UIImage *)window {
    FT_ONCE(([Draw(CGSizeMake(9, 9), NO, ^(CGContextRef c) {
        [G(1, 0.28f) set];
        UIRectFill(CGRectMake(0, 0, 9, 9));
        [G(0, 1) set];
        UIRectFill(CGRectMake(1, 1, 7, 7));
    }) stretchableImageWithLeftCapWidth:4 topCapHeight:4]));
}

+ (void)drawCabinetIn:(CGRect)r {
    CGContextRef c = UIGraphicsGetCurrentContext();
    UIBezierPath *shape = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:20];
    CGContextSaveGState(c);
    CGContextSetShadowWithColor(c, CGSizeMake(0, 4), 9, [G(0, 0.75f) CGColor]);
    [C(0x15171A) set];
    [shape fill];
    CGContextRestoreGState(c);
    CGContextSaveGState(c);
    [shape addClip];
    Gradient(c, r, [NSArray arrayWithObjects:C(0x5B616C), C(0x2E3239), C(0x23262C), C(0x15171A), nil], (CGFloat[]){0, 0.022f, 0.45f, 1});
    CGContextRestoreGState(c);
    // A chrome line runs round the front.
    unsigned rings[] = {0x07080A, 0x4A505A, 0x3B4049, 0x0B0C0E};
    for (int i = 0; i < 4; i++) {
        [C(rings[i]) set];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectInset(r, i + 0.5f, i + 0.5f) cornerRadius:19.5f - i] stroke];
    }
    [G(1, 0.4f) set];
    UIRectFillUsingBlendMode(CGRectMake(r.origin.x + 18, r.origin.y + 1, r.size.width - 36, 1), kCGBlendModeNormal);
}

+ (void)drawTubeAround:(CGRect)picture {
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGRect r = CGRectInset(picture, -11, -11);
    UIBezierPath *shape = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:31];
    CGContextSaveGState(c);
    CGContextSetShadowWithColor(c, CGSizeMake(0, 1), 0, [G(1, 0.28f) CGColor]);
    [C(0x050607) set];
    [shape fill];
    CGContextRestoreGState(c);
    CGContextSaveGState(c);
    [shape addClip];
    Gradient(c, r, [NSArray arrayWithObjects:C(0x050607), C(0x16181B), nil], NULL);
    CGContextRestoreGState(c);
}

+ (void)drawRecessIn:(CGRect)r {
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSaveGState(c);
    CGContextSetShadowWithColor(c, CGSizeMake(0, 1), 0, [G(1, 0.22f) CGColor]);
    [C(0x050607) set];
    [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:7] fill];
    CGContextRestoreGState(c);
}

+ (void)drawGrilleIn:(CGRect)r {
    CGContextRef c = UIGraphicsGetCurrentContext();
    for (int edge = 1; edge >= 0; edge--) {     // the lit lower edges first, the holes over them
        [C(edge ? 0x3A3F47 : 0x040505) set];
        for (int row = 0; row * 9.5f + 9 <= r.size.height; row++)
            for (CGFloat x = 2.5f + (row % 2) * 5.5f; x + 6 <= r.size.width; x += 11)
                CGContextFillEllipseInRect(c, CGRectMake(r.origin.x + x, r.origin.y + row * 9.5f + 3 + edge, 6, 6));
    }
}

static void Line(CGContextRef c, CGPoint p, CGFloat angle, CGFloat from, CGFloat to, CGFloat width) {
    CGContextSetLineWidth(c, width);
    CGContextMoveToPoint(c, p.x + sinf(angle) * from, p.y - cosf(angle) * from);
    CGContextAddLineToPoint(c, p.x + sinf(angle) * to, p.y - cosf(angle) * to);
    CGContextStrokePath(c);
}
static CGRect Round(CGPoint p, CGFloat r) { return CGRectMake(p.x - r, p.y - r, 2 * r, 2 * r); }
static void Disc(CGContextRef c, CGPoint p, CGFloat r, NSArray *colors, UIColor *edge) {
    CGContextSaveGState(c);
    CGContextAddEllipseInRect(c, Round(p, r));
    CGContextClip(c);
    Gradient(c, Round(p, r), colors, NULL);
    CGContextRestoreGState(c);
    [edge set];
    CGContextSetLineWidth(c, 1);
    CGContextStrokeEllipseInRect(c, Round(p, r - 0.5f));
}

+ (void)drawDialAt:(CGPoint)p radius:(CGFloat)r {
    CGContextRef c = UIGraphicsGetCurrentContext();
    const CGFloat step = (CGFloat)M_PI / 6;
    [C(0xC9CED6) set];
    for (int i = 0; i < 12; i++) Line(c, p, i * step, r + 8, r + (i % 2 ? 12 : 15), 1.6f);
    CGContextSaveGState(c);
    CGContextSetShadowWithColor(c, CGSizeMake(0, 6), 8, [G(0, 0.8f) CGColor]);
    [C(0x121417) set];
    CGContextFillEllipseInRect(c, Round(p, r));
    CGContextRestoreGState(c);
    Disc(c, p, r, [NSArray arrayWithObjects:C(0x6A707B), C(0x2B2F36), C(0x121417), nil], C(0x050607));
    // Twelve times three ribs: after a click they look the same again.
    [G(0, 0.55f) set];
    for (int i = 0; i < 36; i++) Line(c, p, i * step / 3, r - 9, r - 1, 2);
    Disc(c, p, r - 13, [NSArray arrayWithObjects:C(0xF7F8FA), C(0xA9AFB9), nil], C(0x3A3F47));
}

+ (UIImage *)pointer:(CGFloat)r {
    static NSMutableDictionary *images;
    if (!images) images = [[NSMutableDictionary alloc] init];
    NSNumber *k = [NSNumber numberWithInt:(int)r];
    UIImage *i = [images objectForKey:k];
    if (!i) [images setObject:i = Draw(CGSizeMake(2 * r, 2 * r), NO, ^(CGContextRef c) {
        CGRect bar = CGRectMake(r - 9, 3, 18, 2 * r - 6);
        UIBezierPath *shape = [UIBezierPath bezierPathWithRoundedRect:bar cornerRadius:7];
        CGContextSaveGState(c);
        [shape addClip];
        Gradient(c, bar, [NSArray arrayWithObjects:C(0x4A505A), C(0x24282E), C(0x4A505A), nil], NULL);
        CGContextRestoreGState(c);
        [C(0x08090A) set];
        [shape stroke];
        [C(0xFF4A3D) set];
        CGContextSetLineCap(c, kCGLineCapRound);
        Line(c, CGPointMake(r, r), 0, r - 26, r - 9, 4);
    }) forKey:k];
    return i;
}

+ (UIImage *)tubeCorner:(int)corner {
    static UIImage *images[4];
    if (!images[corner]) images[corner] = Draw(CGSizeMake(22, 22), NO, ^(CGContextRef c) {
        [C(corner < 2 ? 0x050607 : 0x16181B) set];
        UIBezierPath *p = [UIBezierPath bezierPathWithRect:CGRectMake(0, 0, 22, 22)];
        [p appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(corner % 2 ? -22 : 0, corner < 2 ? 0 : -22, 44, 44)]];
        p.usesEvenOddFillRule = YES;
        UIRectClip(CGRectMake(0, 0, 22, 22));
        [p fill];
    });
    return images[corner];
}

+ (void)drawDigits:(NSString *)digits in:(CGRect)r {
    static const CGFloat shapes[7][12] = {      // the segments a to g, each up to six points
        {4,2, 18,2, 15,6, 7,6, 7,6, 7,6}, {20,3, 20,19, 16,16, 16,7, 16,7, 16,7}, {20,21, 20,37, 16,33, 16,24, 16,24, 16,24}, {4,38, 18,38, 15,34, 7,34, 7,34, 7,34},
        {2,21, 2,37, 6,33, 6,24, 6,24, 6,24}, {2,3, 2,19, 6,16, 6,7, 6,7, 6,7}, {4,20, 7,18, 15,18, 18,20, 15,22, 7,22}};
    static const unsigned char lit[10] = {0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F};
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGFloat x = CGRectGetMaxX(r) - 28 * [digits length];
    for (NSUInteger i = 0; i < [digits length]; i++) {
        unichar d = [digits characterAtIndex:i];
        unsigned char on = d >= '0' && d <= '9' ? lit[d - '0'] : 0;
        for (int s = 0; s < 7; s++) {
            CGContextSaveGState(c);
            // They lean a little, as on real ones.
            CGContextConcatCTM(c, CGAffineTransformMake(1, 0, -0.087f, 1, x + 28 * i + 3, r.origin.y));
            if (on >> s & 1) CGContextSetShadowWithColor(c, CGSizeZero, 5, [C(0xFF4A3D) CGColor]);
            [C(on >> s & 1 ? 0xFF4A3D : 0x2C1210) set];
            CGPoint points[6];
            for (int k = 0; k < 6; k++) points[k] = CGPointMake(shapes[s][2 * k], shapes[s][2 * k + 1]);
            CGContextAddLines(c, points, 6);
            CGContextFillPath(c);
            CGContextRestoreGState(c);
        }
    }
}

+ (NSArray *)noise {
    static NSArray *frames;
    if (frames) return frames;
    const int w = 240, h = 427;
    static const uint8_t tones[8] = {34, 48, 64, 80, 96, 112, 128, 148};       // greys near each other: nothing here shall flash
    NSMutableArray *a = [NSMutableArray array];
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    unsigned n = 2463534242u;
    for (int f = 0; f < 5; f++) {
        // Ready in the format of the screen: showing them unpacks nothing.
        CGContextRef c = CGBitmapContextCreate(NULL, w, h, 8, w * 4, rgb, kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
        uint32_t *p = CGBitmapContextGetData(c);
        for (int i = 0; p && i < w * h; i++) {
            n ^= n << 13; n ^= n >> 17; n ^= n << 5;
            p[i] = tones[n >> 29] * 0x010101u | 0xFF000000u;
        }
        CGImageRef image = CGBitmapContextCreateImage(c);
        [a addObject:[UIImage imageWithCGImage:image]];
        CGImageRelease(image);
        CGContextRelease(c);
    }
    CGColorSpaceRelease(rgb);
    return frames = a;
}

+ (UIImage *)segment:(BOOL)on pressed:(BOOL)pressed {
    static UIImage *images[2][2];
    if (!images[on][pressed]) images[on][pressed] = [Draw(CGSizeMake(20, 44), NO, ^(CGContextRef c) {
        [[self key:on pressed:pressed height:30] drawInRect:CGRectMake(0, 7, 20, 30)];
    }) stretchableImageWithLeftCapWidth:9 topCapHeight:0];
    return images[on][pressed];
}
+ (UIImage *)segmentDivider {
    FT_ONCE((Draw(CGSizeMake(1, 44), NO, ^(CGContextRef c) { [C(0x5C636D) set]; UIRectFill(CGRectMake(0, 7, 1, 29)); })));
}

+ (UIImage *)backButton:(BOOL)pressed {
    static UIImage *images[2];
    if (!images[pressed]) images[pressed] = [Draw(CGSizeMake(27, 30), NO, ^(CGContextRef c) {
        CGContextScaleCTM(c, 27 / 34.0f, 30 / 38.0f);
        CGRect r = CGRectMake(0.5f, 0.5f, 33, 36);
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(1, 18.5f)];
        [p addLineToPoint:CGPointMake(13, 2)];
        [p addQuadCurveToPoint:CGPointMake(16, 0.5f) controlPoint:CGPointMake(14, 0.5f)];
        [p addLineToPoint:CGPointMake(28, 0.5f)];
        [p addQuadCurveToPoint:CGPointMake(33.5f, 6) controlPoint:CGPointMake(33.5f, 0.5f)];
        [p addLineToPoint:CGPointMake(33.5f, 31)];
        [p addQuadCurveToPoint:CGPointMake(28, 36.5f) controlPoint:CGPointMake(33.5f, 36.5f)];
        [p addLineToPoint:CGPointMake(16, 36.5f)];
        [p addQuadCurveToPoint:CGPointMake(13, 35) controlPoint:CGPointMake(14, 36.5f)];
        [p closePath];
        Glossy(c, p, r, pressed, NO);
    }) stretchableImageWithLeftCapWidth:17 topCapHeight:0];
    return images[pressed];
}

+ (UIImage *)glow {
    FT_ONCE((Draw(CGSizeMake(76, 49), NO, ^(CGContextRef c) {
        CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
        CGFloat v[] = {1, 0.25f, 0.18f, 0.6f, 0.9f, 0.1f, 0.05f, 0};
        CGGradientRef g = CGGradientCreateWithColorComponents(space, v, NULL, 2);
        CGContextDrawRadialGradient(c, g, CGPointMake(38, 22), 0, CGPointMake(38, 22), 30, 0);
        CGGradientRelease(g);
        CGColorSpaceRelease(space);
    })));
}

+ (UIImage *)track:(BOOL)filled {
    static UIImage *images[2];
    if (!images[filled]) images[filled] = [Draw(CGSizeMake(12, 10), NO, ^(CGContextRef c) {
        CGRect r = CGRectMake(0.5f, 0.5f, 11, 9);
        CGContextSaveGState(c);
        Clip(r, 4.5f);
        Gradient(c, r, filled ? [NSArray arrayWithObjects:C(0x8E1008), C(0xE23B30), C(0xF9948B), nil] : [NSArray arrayWithObjects:C(0x14161A), C(0x4A4F57), C(0x7B818B), nil], NULL);
        CGContextRestoreGState(c);
        [G(0, 0.7f) set];
        [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:4.5f] stroke];
    }) resizableImageWithCapInsets:UIEdgeInsetsMake(0, 5, 0, 5)];
    return images[filled];
}

+ (UIImage *)knob {
    // The slider puts the middle of the picture on its track, so the shadow below needs the same room above.
    FT_ONCE((Draw(CGSizeMake(28, 32), NO, ^(CGContextRef c) {
        CGRect r = CGRectMake(3, 5, 22, 22);
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeMake(0, 2), 3, [G(0, 0.8f) CGColor]);
        [C(0xC8CDD4) set];
        [[UIBezierPath bezierPathWithOvalInRect:r] fill];
        CGContextRestoreGState(c);
        CGContextSaveGState(c);
        [[UIBezierPath bezierPathWithOvalInRect:r] addClip];
        Gradient(c, r, [NSArray arrayWithObjects:C(0xFFFFFF), C(0xA9B0BA), nil], NULL);
        CGContextRestoreGState(c);
        CGContextSaveGState(c);
        [[UIBezierPath bezierPathWithOvalInRect:CGRectInset(r, 5, 5)] addClip];
        Gradient(c, CGRectInset(r, 5, 5), [NSArray arrayWithObjects:C(0x9AA1AB), C(0xF3F5F7), nil], NULL);
        CGContextRestoreGState(c);
    })));
}

+ (void)drawMarkAt:(CGPoint)p size:(CGSize)size {
    CGRect r = CGRectMake(p.x - size.width / 2, p.y - size.height / 2, size.width, size.height);
    [G(0, 0.8f) set];
    UIRectFillUsingBlendMode(CGRectInset(r, -1, -1), kCGBlendModeNormal);
    [G(0.86f, 1) set];
    UIRectFill(r);
}

// Twice as thick as the track of the slider.
+ (UIImage *)rulerGroove:(BOOL)filled {
    static UIImage *images[2];
    if (!images[filled]) images[filled] = [Draw(CGSizeMake(20, 18), NO, ^(CGContextRef c) {
        CGRect r = CGRectMake(0, 0, 20, 18);
        CGContextSaveGState(c);
        Clip(r, 9);
        Gradient(c, r, filled ? [NSArray arrayWithObjects:C(0x8E1008), C(0xE23B30), C(0xF9948B), nil] : [NSArray arrayWithObjects:C(0x14161A), C(0x4A4F57), C(0x7B818B), nil], NULL);
        CGContextRestoreGState(c);
        [G(0, 0.7f) set];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectInset(r, 0.5f, 0.5f) cornerRadius:8.5f] stroke];
    }) resizableImageWithCapInsets:UIEdgeInsetsMake(0, 9, 0, 9)];
    return images[filled];
}

+ (void)drawFlagAt:(CGPoint)p height:(CGFloat)height lit:(BOOL)lit {
    UIColor *color = lit ? C(0xFF4A3D) : G(0.9f, 1);
    [G(0, 0.7f) set];
    UIRectFillUsingBlendMode(CGRectMake(p.x - 2, p.y + 12, 4, height - 12), kCGBlendModeNormal);
    [color set];
    UIRectFill(CGRectMake(p.x - 1, p.y + 10, 2, height - 11));
    UIBezierPath *head = [UIBezierPath bezierPath];
    [head moveToPoint:CGPointMake(p.x - 6, p.y)];
    [head addLineToPoint:CGPointMake(p.x + 6, p.y)];
    [head addLineToPoint:CGPointMake(p.x + 6, p.y + 8)];
    [head addLineToPoint:CGPointMake(p.x, p.y + 14)];
    [head addLineToPoint:CGPointMake(p.x - 6, p.y + 8)];
    [head closePath];
    [head fill];
    [G(0, 0.7f) set];
    [head stroke];
}

+ (UIImage *)rulerFloor {
    FT_ONCE((Draw(CGSizeMake(8, 76), YES, ^(CGContextRef c) {
        Gradient(c, CGRectMake(0, 0, 8, 76), [NSArray arrayWithObjects:C(0x3B4149), C(0x1D2025), C(0x0E1013), nil], NULL);
    })));
}

+ (UIImage *)rulerGlass {
    FT_ONCE([Draw(CGSizeMake(64, 108), NO, ^(CGContextRef c) {
        CGRect r = CGRectMake(12, 12, 40, 84), hole = CGRectInset(r, 4, 4);
        UIBezierPath *outer = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:12], *inner = [UIBezierPath bezierPathWithRoundedRect:hole cornerRadius:8];
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeMake(0, 3), 8, [G(0, 0.8f) CGColor]);
        [C(0xC8CDD4) set];
        [outer fill];
        CGContextRestoreGState(c);
        CGContextSaveGState(c);
        [outer addClip];
        Gradient(c, r, [NSArray arrayWithObjects:C(0xFDFDFE), C(0xB4BAC3), nil], NULL);
        CGContextRestoreGState(c);
        CGContextSaveGState(c);
        [inner addClip];
        CGContextClearRect(c, hole);
        [G(1, 0.1f) set];
        UIRectFillUsingBlendMode(CGRectMake(hole.origin.x, hole.origin.y, hole.size.width, 31), kCGBlendModeNormal);
        CGContextRestoreGState(c);
        [G(0, 0.65f) set];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectInset(r, 0.5f, 0.5f) cornerRadius:11.5f] stroke];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectInset(hole, -0.5f, -0.5f) cornerRadius:8.5f] stroke];
    }) resizableImageWithCapInsets:UIEdgeInsetsMake(0, 31, 0, 31)]);
}

// Its upper edge lies on the rim.
+ (UIImage *)rulerArrow {
    FT_ONCE((Draw(CGSizeMake(28, 14), NO, ^(CGContextRef c) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(1, 0)];
        [p addLineToPoint:CGPointMake(14, 13)];
        [p addLineToPoint:CGPointMake(27, 0)];
        [C(0xB4BAC3) set];
        [p fill];
        [G(0, 0.65f) set];
        [p stroke];
    })));
}
@end

UILabel *FTEngrave(UILabel *l, BOOL darkText) {
    l.shadowColor = darkText ? G(1, 0.7f) : G(0, 0.75f);
    l.shadowOffset = CGSizeMake(0, darkText ? 1 : -1);
    return l;
}
