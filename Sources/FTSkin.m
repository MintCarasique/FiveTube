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

+ (UIImage *)segmentDivider {
    FT_ONCE((Draw(CGSizeMake(1, 30), NO, ^(CGContextRef c) { [C(0x5C636D) set]; UIRectFill(CGRectMake(0, 0, 1, 29)); })));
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
@end

UILabel *FTEngrave(UILabel *l, BOOL darkText) {
    l.shadowColor = darkText ? G(1, 0.7f) : G(0, 0.75f);
    l.shadowOffset = CGSizeMake(0, darkText ? 1 : -1);
    return l;
}
