#import "FTTimeSlider.h"
#import "FTCore.h"
#import "FTSkin.h"
#import "FTUI.h"

static const CGFloat kRulerWidth = 322, kRulerGlass = 84, kRulerArrow = 12, kShadow = 12, kRim = 4;

#pragma mark Marks

// The groove and the knob cover the middle of the marks.
@interface FTScale : UIView
@property (nonatomic, strong) NSArray *places;          // NSNumber, from the left edge
@end
@implementation FTScale
- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) { self.opaque = self.userInteractionEnabled = NO; self.contentMode = UIViewContentModeRedraw; }
    return self;
}
- (void)setPlaces:(NSArray *)places { if (_places == places || [_places isEqualToArray:places]) return; _places = places; [self setNeedsDisplay]; }
- (void)drawRect:(CGRect)r {
    for (NSNumber *n in _places) [FTSkin drawMarkAt:CGPointMake(roundf([n floatValue]), floorf(self.bounds.size.height / 2)) size:CGSizeMake(2, 20)];
}
@end

#pragma mark Ruler

// What lies under the glass: a piece of the groove, chapters, seconds and their labels. The needle stands still, the rest moves.
@interface FTRuler : UIView {
@public
    double _time, _rate, _length;       // _rate: seconds in a point
    CGFloat _needle;
    NSArray *_chapters;
}
@end
@implementation FTRuler
static double Step(const double *steps, int count, double rate, CGFloat room) {
    for (int i = 0; i < count; i++) if (steps[i] / rate >= room) return steps[i];
    return steps[count - 1];
}
- (void)drawRect:(CGRect)dirty {
    static const double labels[] = {1, 2, 5, 10, 30, 60, 120, 300, 600, 1800}, ticks[] = {0.1, 0.2, 0.5, 1, 2, 5, 10, 30, 60, 300};
    CGRect b = self.bounds;
    const CGFloat y = 30, thick = 18, edge = 20;
    [[FTSkin rulerFloor] drawInRect:b];
#define FT_X(t) (_needle + (CGFloat)(((t) - _time) / _rate))
    double from = MAX(0, _time - _needle * _rate), to = MIN(_length, _time + (b.size.width - _needle) * _rate);
    double label = Step(labels, 10, _rate, 40), tick = Step(ticks, 10, _rate, 4);
    CGContextRef c = UIGraphicsGetCurrentContext();
    for (long i = (long)ceil(from / tick); i * tick <= to + 0.001; i++) {
        BOOL big = fabs(remainder(i * tick, label)) < 0.01;
        CGContextSetGrayFillColor(c, 1, big ? 0.85f : 0.45f);
        CGContextFillRect(c, CGRectMake(roundf(FT_X(i * tick)), y + 14, 1, big ? 10 : 6));
    }
    CGFloat left = MAX(-edge, FT_X(0)), right = MIN(b.size.width + edge, FT_X(_length));
    [[FTSkin rulerGroove:NO] drawInRect:CGRectMake(left, y - thick / 2, MAX(20, right - left), thick)];
    if (_needle - left >= 20) [[FTSkin rulerGroove:YES] drawInRect:CGRectMake(left, y - thick / 2, _needle - left, thick)];
    UIFont *font = [UIFont systemFontOfSize:11];
    CGContextSetGrayFillColor(c, 0.84f, 1);
    for (long i = (long)ceil((from - 20 * _rate) / label); i * label <= MIN(_length, to + 20 * _rate); i++) if (i >= 0)
        [FTTimeString(i * label) drawInRect:CGRectMake(roundf(FT_X(i * label)) - 30, y + 26, 60, 14) withFont:font lineBreakMode:FTBreakTail alignment:FTAlignCenter];
    CGContextSetGrayFillColor(c, 0, 0.6f);
    CGContextFillRect(c, CGRectMake(_needle - 2, 14, 4, 41));
    CGContextSetGrayFillColor(c, 1, 1);
    CGContextFillRect(c, CGRectMake(_needle - 1, 14, 2, 41));
    // Chapters are flags, above the needle: it must not hide the one it stands on.
    for (FTChapter *k in _chapters) if (k.start > 0 && fabs(FT_X(k.start) - b.size.width / 2) < b.size.width / 2 + 8)
        [FTSkin drawFlagAt:CGPointMake(roundf(FT_X(k.start)), 3) height:42 lit:fabs(k.start - _time) < 0.01];
#undef FT_X
}
@end

#pragma mark Slider

@implementation FTTimeSlider {
    FTScale *_scale;
    UIView *_glass;                 // the whole ruler, nil while there is none
    FTRuler *_ruler;
    CGFloat _grab, _last, _rest;    // from the knob to the finger; where the finger is; where it came to rest
    CGFloat _anchor;                // the finger when the ruler came up
    double _time;                   // where the finger leads
    double _from;                   // the time then
}
+ (CGFloat)rulerHeight { return kRulerGlass + kRulerArrow; }

- (id)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        _scale = [[FTScale alloc] initWithFrame:self.bounds];
        [self addSubview:_scale];
        [self setMinimumTrackImage:[FTSkin track:YES] forState:UIControlStateNormal];
        [self setMaximumTrackImage:[FTSkin track:NO] forState:UIControlStateNormal];
        [self setThumbImage:[FTSkin knob] forState:UIControlStateNormal];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    [self sendSubviewToBack:_scale];
    if (CGRectEqualToRect(_scale.frame, self.bounds)) return;
    _scale.frame = self.bounds;
    [self closeRuler];
    [self mark];
}

- (CGFloat)placeOf:(double)t {
    CGRect b = self.bounds;
    return CGRectGetMidX([self thumbRectForBounds:b trackRect:[self trackRectForBounds:b] value:(float)(t / _length)]);
}
- (CGFloat)place { return [self placeOf:self.value * _length]; }
// The value is too coarse for the ruler. But VoiceOver moves the knob without a finger, and then only the value is right.
- (double)time { double t = self.value * _length; return fabs(_time - t) < 0.1 ? _time : t; }
- (BOOL)magnified { return _glass != nil; }
- (FTChapter *)chapter {
    FTChapter *at = nil;
    for (FTChapter *c in _chapters) if (c.start <= self.time + 0.01) at = c;
    return at;
}
- (void)setLength:(double)length { if (_length == length) return; _length = length; [self closeRuler]; [self mark]; }
- (void)setChapters:(NSArray *)chapters { _chapters = chapters; [self closeRuler]; [self mark]; }

// The beginning needs no mark, and those that would touch each other become one.
- (void)mark {
    NSMutableArray *places = [NSMutableArray array];
    if (_length > 0) for (FTChapter *c in _chapters) if (c.start > 0 && c.start < _length) {
        CGFloat x = [self placeOf:c.start];
        if (![places count] || x - [[places lastObject] floatValue] >= 5) [places addObject:[NSNumber numberWithFloat:x]];
    }
    _scale.places = places;
}

// The beginning of a chapter holds the knob. Where they are close together it does so less, or nothing else could be reached.
- (double)stick:(double)t rate:(double)rate {
    for (NSUInteger i = 0; i < [_chapters count]; i++) {
        double at = [(FTChapter *)[_chapters objectAtIndex:i] start];
        if (at <= 0 || at >= _length) continue;
        double before = i ? [(FTChapter *)[_chapters objectAtIndex:i - 1] start] : 0, after = i + 1 < [_chapters count] ? [(FTChapter *)[_chapters objectAtIndex:i + 1] start] : _length;
        if (fabs(at - t) < MIN(9 * rate, MIN(at - before, after - at) / 4)) return at;
    }
    return t;
}

#pragma mark Dragging

- (double)coarse { return _length / MAX(1, [self placeOf:_length] - [self placeOf:0]); }

- (void)grabAt:(CGFloat)x {
    _time = self.value * _length;
    _grab = x - self.place;
    _last = _rest = x;
    [self awaitRest];
}
- (void)moveTo:(CGFloat)x {
    _last = x;
    double rate = _glass ? _ruler->_rate : [self coarse];
    double t = _glass ? _from + (x - _anchor) * rate : (x - _grab - [self placeOf:0]) * rate;
    _time = [self stick:MAX(0, MIN(t, _length)) rate:rate];
    self.value = _length > 0 ? (float)(_time / _length) : 0;
    if (_glass) { _ruler->_time = _time; [_ruler setNeedsDisplay]; }
    else if (fabsf(x - _rest) > 4) { _rest = x; [self awaitRest]; }
    [self sendActionsForControlEvents:UIControlEventValueChanged];
}
- (void)letGo { [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(openRuler) object:nil]; [self closeRuler]; }
- (void)awaitRest {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(openRuler) object:nil];
    [self performSelector:@selector(openRuler) withObject:nil afterDelay:0.5];
}

- (BOOL)beginTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e {
    BOOL on = [super beginTrackingWithTouch:t withEvent:e];
    if (on) [self grabAt:[t locationInView:self].x];
    return on;
}
- (BOOL)continueTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e { [self moveTo:[t locationInView:self].x]; return YES; }
- (void)endTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e { float v = self.value; [super endTrackingWithTouch:t withEvent:e]; self.value = v; [self letGo]; }
- (void)cancelTrackingWithEvent:(UIEvent *)e { [super cancelTrackingWithEvent:e]; [self letGo]; }

- (void)openRuler {
    if (_glass || !_stage || _length <= 0) return;
    CGPoint knob = [self convertPoint:CGPointMake(self.place, 0) toView:_stage];
    CGFloat x = roundf(MAX(8, MIN(knob.x - kRulerWidth / 2, _stage.bounds.size.width - 8 - kRulerWidth))), needle = roundf(knob.x - x);
    _glass = [[UIView alloc] initWithFrame:CGRectMake(x, [self.superview convertPoint:CGPointZero toView:_stage].y - [FTTimeSlider rulerHeight], kRulerWidth, [FTTimeSlider rulerHeight])];
    _glass.userInteractionEnabled = NO;
    _ruler = [[FTRuler alloc] initWithFrame:CGRectMake(kRim, kRim, kRulerWidth - 2 * kRim, kRulerGlass - 2 * kRim)];
    _ruler.opaque = YES;
    // A quarter of a second in a point. Long videos need more, or the finger could not cross what one point of the slider skips; short ones less.
    double coarse = [self coarse];
    _ruler->_rate = MIN(MAX(0.25, coarse / 40), coarse / 6);
    _ruler->_time = _from = _time;
    _ruler->_length = _length;
    _ruler->_chapters = _chapters;
    _ruler->_needle = needle - kRim;
    UIImageView *rim = [[UIImageView alloc] initWithImage:[FTSkin rulerGlass]], *arrow = [[UIImageView alloc] initWithImage:[FTSkin rulerArrow]];
    rim.frame = CGRectMake(-kShadow, -kShadow, kRulerWidth + 2 * kShadow, kRulerGlass + 2 * kShadow);
    arrow.frame = CGRectMake(needle - 14, kRulerGlass - 2, 28, kRulerArrow + 2);
    for (UIView *v in [NSArray arrayWithObjects:_ruler, rim, arrow, nil]) [_glass addSubview:v];
    _anchor = _last;
    [_stage addSubview:_glass];
    [self grow:_glass from:YES done:nil];
    [self sendActionsForControlEvents:UIControlEventValueChanged];
}
// Out of the knob and back into it, as the system's own magnifier does.
- (void)grow:(UIView *)glass from:(BOOL)small done:(void (^)(BOOL))done {
    CGFloat side = _ruler->_needle + kRim - kRulerWidth / 2, k = 0.2f;
    CGAffineTransform t = CGAffineTransformConcat(CGAffineTransformMakeScale(k, k), CGAffineTransformMakeTranslation(side * (1 - k), glass.bounds.size.height / 2 * (1 - k)));
    if (small) { glass.transform = t; glass.alpha = 0; }
    [UIView animateWithDuration:0.15 animations:^{ glass.transform = small ? CGAffineTransformIdentity : t; glass.alpha = small; } completion:done];
}
- (void)closeRuler {
    UIView *glass = _glass;
    if (!glass) return;
    [self grow:glass from:NO done:^(BOOL f) { [glass removeFromSuperview]; }];
    _glass = nil;
    _ruler = nil;
}
@end
