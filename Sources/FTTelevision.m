#import "FTTelevision.h"
#import "FTCore.h"
#import "FTSkin.h"
#import <QuartzCore/QuartzCore.h>

// The knob lies at the bottom, where the thumb of the hand that holds the iPad can reach it.
FTSetPlan FTPlanSet(CGFloat height, int rows, BOOL left) {
    FTSetPlan p;
    BOOL large = height >= 800;
    CGFloat tube = height - (large ? 120 : 44), y;
    p.tube = CGRectMake(24, large ? 24 : 22, roundf(tube * 9 / 16), tube);
    CGFloat x = CGRectGetMaxX(p.tube) + (large ? 28 : 31);
    p.size = CGSizeMake(x + 186 + (large ? 24 : 28), height);
    p.number = CGRectMake(x, 16, 186, large ? 66 : 60);
    p.radius = large ? 62 : 54;
    p.knob = CGPointMake(x + 93, height - (large ? 176 : 88));
    // The keys lie next to the knob for the same reason; the speaker takes what is left below the number.
    y = p.knob.y - p.radius - 26 - (rows == 2 ? 96 : 50);
    p.keys = CGRectMake(x, y, 186, rows == 2 ? 96 : 50);
    y -= 62;
    p.full = CGRectMake(x, y, 186, 50);
    p.plate = large ? CGRectMake(14, height - 76, p.size.width - 28, 62) : CGRectMake(x, y -= 118, 186, 106);
    CGFloat top = CGRectGetMaxY(p.number) + 12;
    p.grille = CGRectMake(x + 4, top, 178, y - 10 - top);
    if (left) {
        CGRect *parts[] = {&p.tube, &p.number, &p.full, &p.keys, &p.plate, &p.grille};
        for (int i = 0; i < 6; i++) parts[i]->origin.x = p.size.width - CGRectGetMaxX(*parts[i]);
        p.knob.x = p.size.width - p.knob.x;
    }
    return p;
}

@implementation FTSetView { FTSetPlan _plan; CGPoint _origin; }
- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.opaque = YES;
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}
- (void)place:(FTSetPlan)plan at:(CGPoint)origin {
    if (!memcmp(&plan, &_plan, sizeof plan) && CGPointEqualToPoint(origin, _origin)) return;
    _plan = plan;
    _origin = origin;
    [self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect {
    [[FTSkin fabric] set];
    UIRectFill(self.bounds);
    CGContextTranslateCTM(UIGraphicsGetCurrentContext(), _origin.x, _origin.y);
    [FTSkin drawCabinetIn:(CGRect){CGPointZero, _plan.size}];
    [FTSkin drawTubeAround:_plan.tube];
    CGRect wells[] = {_plan.number, _plan.full, _plan.keys, _plan.plate};
    for (int i = 0; i < 4; i++) [FTSkin drawRecessIn:wells[i]];
    [FTSkin drawGrilleIn:_plan.grille];
    [FTSkin drawDialAt:_plan.knob radius:_plan.radius];
    [[UIColor colorWithRed:0.71f green:0.73f blue:0.76f alpha:1] set];
    [FTStr(@"Channel") drawAtPoint:CGPointMake(_plan.number.origin.x + 14, CGRectGetMidY(_plan.number) - 9) withFont:[UIFont boldSystemFontOfSize:14]];
}
@end

@implementation FTNumberView
- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.opaque = YES;
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}
- (void)setDigits:(NSString *)d {
    if ([d isEqualToString:_digits]) return;
    _digits = [d copy];
    [self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect {
    CGRect b = self.bounds;
    [[UIColor colorWithRed:5 / 255.0f green:6 / 255.0f blue:7 / 255.0f alpha:1] set];
    UIRectFill(b);
    [FTSkin drawDigits:_digits in:CGRectMake(0, floorf((b.size.height - 40) / 2), b.size.width - 4, 40)];
}
@end

@implementation FTKnob {
    UIImageView *_pointer;
    CGFloat _rest, _turned, _last;      // radians: where it stands, how far the finger turned it, the angle of the finger
    CGPoint _start;
    NSInteger _clicks;
    BOOL _moved;
}
static const CGFloat kClick = (CGFloat)M_PI / 6;

- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        _pointer = [[UIImageView alloc] initWithFrame:CGRectZero];
        [self addSubview:_pointer];
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = FTStr(@"Channel");
        self.accessibilityTraits = UIAccessibilityTraitAdjustable;
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat r = floorf(self.bounds.size.width / 2);
    _pointer.image = [FTSkin pointer:r];
    _pointer.bounds = CGRectMake(0, 0, 2 * r, 2 * r);
    _pointer.center = CGPointMake(r, r);
}
- (void)showAngle:(CGFloat)a { _pointer.transform = CGAffineTransformMakeRotation(a); }
- (void)settle {
    _rest = fmodf(_rest, 2 * (CGFloat)M_PI);
    [UIView animateWithDuration:0.12 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseOut
                     animations:^{ [self showAngle:self->_rest]; } completion:nil];
}
- (void)click:(NSInteger)clicks { _rest += clicks * kClick; [self settle]; }

- (NSInteger)within:(NSInteger)n { return MAX(_least, MIN(_most, n)); }
- (void)change:(NSInteger)n {
    n = [self within:n];
    if (n) [self click:n];
    if (n && _released) _released(n);
}

- (CGFloat)angleOf:(CGPoint)p { return atan2f(p.x - CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds) - p.y); }

- (BOOL)beginTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    _start = [touch locationInView:self];
    _last = [self angleOf:_start];
    _turned = 0;
    _clicks = 0;
    _moved = NO;
    return YES;
}
- (BOOL)continueTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    CGPoint p = [touch locationInView:self];
    CGFloat a = [self angleOf:p], d = a - _last;
    if (!_moved) {
        // A thumb never lies quite still.
        if (hypotf(p.x - _start.x, p.y - _start.y) < 10) return YES;
        _moved = YES;
        if (_turning) _turning(0);
    }
    // Over the middle the angle jumps and means nothing.
    if (hypotf(p.x - CGRectGetMidX(self.bounds), p.y - CGRectGetMidY(self.bounds)) < 14) { _last = a; return YES; }
    _last = a;
    if (d > (CGFloat)M_PI) d -= 2 * (CGFloat)M_PI;
    if (d < -(CGFloat)M_PI) d += 2 * (CGFloat)M_PI;
    // It stops a third of a click behind the last channel, and turning back works at once.
    _turned = MAX((_least - 0.33f) * kClick, MIN((_most + 0.33f) * kClick, _turned + d));
    NSInteger n = [self within:lroundf(_turned / kClick)];
    // Between two clicks it follows the finger only a little: that is how a click feels.
    [self showAngle:_rest + n * kClick + (_turned - n * kClick) * 0.4f];
    if (n != _clicks) { _clicks = n; if (_turning) _turning(n); }
    return YES;
}
- (void)endTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    if (!_moved) { [self change:1]; return; }
    [self finish:_clicks];
}
- (void)cancelTrackingWithEvent:(UIEvent *)event { if (_moved) [self finish:0]; }
- (void)finish:(NSInteger)clicks {
    [self click:clicks];
    if (_released) _released(clicks);
}

- (NSString *)accessibilityValue { return _value; }
- (void)accessibilityIncrement { [self change:1]; }
- (void)accessibilityDecrement { [self change:-1]; }
@end

@implementation FTTube {
    UIImageView *_noise, *_corners[4];
    UILabel *_green;
    NSUInteger _token;
}
- (id)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    self.backgroundColor = [UIColor blackColor];
    self.clipsToBounds = YES;
    _noise = [[UIImageView alloc] initWithFrame:CGRectZero];
    _noise.opaque = YES;
    _noise.animationImages = [FTSkin noise];
    _noise.animationDuration = 0.25;
    _noise.layer.magnificationFilter = kCAFilterNearest;
    _noise.hidden = YES;
    _green = FTLabel(46, YES, [UIColor colorWithRed:0.42f green:1 blue:0.455f alpha:1]);
    _green.font = [UIFont fontWithName:@"Courier-Bold" size:46];
    _green.backgroundColor = [UIColor clearColor];
    _green.shadowColor = [UIColor colorWithRed:0.02f green:0.23f blue:0.04f alpha:1];
    _green.shadowOffset = CGSizeMake(2, 2);
    _green.isAccessibilityElement = NO;
    [self addSubview:_noise];
    [self addSubview:_green];
    for (int i = 0; i < 4; i++) [self addSubview:_corners[i] = [[UIImageView alloc] initWithImage:[FTSkin tubeCorner:i]]];
    return self;
}
- (void)setVideo:(UIView *)v { _video = v; [self insertSubview:v atIndex:0]; [self setNeedsLayout]; }
- (void)setSquare:(BOOL)s { _square = s; for (int i = 0; i < 4; i++) _corners[i].hidden = s; }
- (NSString *)digits { return _green.text; }
- (void)setDigits:(NSString *)d {
    _green.text = d;
    _green.hidden = NO;
    _token++;
    [self setNeedsLayout];
}
// iOS 5 forgets to lay out a view that gets another parent and another size at once, so this one does not wait for it.
- (void)setFrame:(CGRect)f { [super setFrame:f]; [self layoutSubviews]; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    if (!CGRectEqualToRect(_video.frame, b)) {
        _video.frame = b;
        [_video layoutSubviews];
    }
    _noise.frame = b;
    [_green sizeToFit];
    CGSize s = _green.bounds.size;
    _green.frame = CGRectMake(b.size.width - 24 - s.width, 20, s.width + 2, s.height + 2);
    for (int i = 0; i < 4; i++) _corners[i].frame = CGRectMake(i % 2 ? b.size.width - 22 : 0, i < 2 ? 0 : b.size.height - 22, 22, 22);
}
- (void)showNoise {
    _token++;
    if (!_noise.hidden && _noise.alpha == 1) return;
    [_noise.layer removeAllAnimations];
    _noise.alpha = 1;
    _noise.hidden = NO;
    [_noise stopAnimating];
    [_noise startAnimating];
}
- (void)clearAtOnce {
    _token++;
    [_noise stopAnimating];
    _noise.hidden = YES;
}
- (void)clear {
    NSUInteger token = ++_token;
    UIImageView *noise = _noise;
    UILabel *green = _green;
    __weak FTTube *weak = self;
    [UIView animateWithDuration:0.3 delay:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{ noise.alpha = 0; } completion:^(BOOL finished) {
        if (noise.alpha > 0) return;    // it is back already
        [noise stopAnimating];
        noise.hidden = YES;
    }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        FTTube *me = weak;
        if (me && token == me->_token) green.hidden = YES;
    });
}
@end
