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

+ (UIImage *)metalBar {
    FT_ONCE((Draw(CGSizeMake(128, 44), YES, ^(CGContextRef c) {
        Gradient(c, CGRectMake(0, 0, 128, 44), [NSArray arrayWithObjects:C(0xE4E7EB), C(0xB9BEC6), C(0x9299A4), nil], (CGFloat[]){0, 0.55f, 1});
        // Long scratches of the brush, wrapped around the edge of the tile.
        for (int y = 0; y < 44; y++) for (int k = 0; k < 5; k++) {
            CGFloat x = Rnd() * 128, w = 30 + Rnd() * 90, a = Rnd() * 0.10f;
            [G(Rnd() > 0.5f ? 1 : 0, a) set];
            UIRectFillUsingBlendMode(CGRectMake(x, y, w, 1), kCGBlendModeNormal);
            UIRectFillUsingBlendMode(CGRectMake(x - 128, y, w, 1), kCGBlendModeNormal);
        }
        [G(1, 0.8f) set]; UIRectFillUsingBlendMode(CGRectMake(0, 0, 128, 1), kCGBlendModeNormal);
        [C(0x4B515B) set]; UIRectFill(CGRectMake(0, 43, 128, 1));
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

+ (UIImage *)print:(BOOL)pressed {
    static UIImage *images[2];
    if (!images[pressed]) images[pressed] = [Draw(CGSizeMake(24, 24), NO, ^(CGContextRef c) {
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeMake(0, pressed ? 1 : 2), pressed ? 2 : 4, [G(0, 0.65f) CGColor]);
        [(pressed ? C(0xF3D2CD) : C(0xFBFAF6)) set];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 3, 16, 16) cornerRadius:2] fill];
        CGContextRestoreGState(c);
        [G(1, 1) set];
        UIRectFill(CGRectMake(5, 3, 14, 1));
    }) resizableImageWithCapInsets:UIEdgeInsetsMake(10, 10, 12, 10)];
    return images[pressed];
}

+ (UIImage *)paper {
    FT_ONCE(([Draw(CGSizeMake(30, 30), NO, ^(CGContextRef c) {
        CGContextSetShadowWithColor(c, CGSizeMake(0, 2), 5, [G(0, 0.6f) CGColor]);
        [C(0xF4F1E9) set];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 4, 18, 18) cornerRadius:3] fill];
    }) resizableImageWithCapInsets:UIEdgeInsetsMake(12, 12, 14, 12)]));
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
    FT_ONCE((Draw(CGSizeMake(28, 30), NO, ^(CGContextRef c) {
        CGRect r = CGRectMake(3, 2, 22, 22);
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
