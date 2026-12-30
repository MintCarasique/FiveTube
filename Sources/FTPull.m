#import "FTPull.h"
#import "FTCore.h"
#import "FTSkin.h"
#import "FTUI.h"
#import <QuartzCore/QuartzCore.h>

static const CGFloat kHeight = 60, kStitch = 11;    // a stitch and the space after it, as in FTSeam

@implementation FTPull {
    __weak UITableView *_table;
    void (^_action)(void);
    CGFloat _top;                   // the inset of the table at rest
    UIView *_sewn;                  // as wide as the seam has come
    UIImageView *_thread;
    UIImageView *_arrow, *_lit;
    UILabel *_label;
    BOOL _ready;
}

- (id)initWithTable:(UITableView *)table action:(void (^)(void))block {
    _top = table.contentInset.top;
    if (!(self = [super initWithFrame:CGRectMake(0, -_top - kHeight, table.bounds.size.width, kHeight)])) return nil;
    _table = table;
    _action = [block copy];
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.userInteractionEnabled = NO;
    self.accessibilityElementsHidden = YES;         // "Refresh" in the bar does the same
    self.hidden = YES;
    _sewn = [[UIView alloc] initWithFrame:CGRectZero];
    _sewn.clipsToBounds = YES;
    // One picture for both orientations. It is only uncovered and moved, never drawn again.
    FTSeam *seam = [[FTSeam alloc] initWithFrame:CGRectMake(0, 0, 1024 + 40 + kStitch * 2, 2)];
    UIGraphicsBeginImageContextWithOptions(seam.bounds.size, NO, 0);
    [seam drawRect:seam.bounds];
    _thread = [[UIImageView alloc] initWithImage:UIGraphicsGetImageFromCurrentImageContext()];
    UIGraphicsEndImageContext();
    [_sewn addSubview:_thread];
    _arrow = [[UIImageView alloc] initWithImage:FTIconImage(FTIconRefresh, 28, [FTTheme light])];
    _lit = [[UIImageView alloc] initWithImage:FTIconImage(FTIconRefresh, 28, [FTTheme accent])];
    _lit.alpha = 0;
    [_arrow addSubview:_lit];
    _label = FTEngrave(FTLabel(14, YES, [FTTheme light]), NO);
    for (UIView *v in [NSArray arrayWithObjects:_sewn, _arrow, _label, nil]) [self addSubview:v];
    [table addSubview:self];
    return self;
}

- (void)setEnabled:(BOOL)enabled {
    _enabled = enabled;
    _table.alwaysBounceVertical = enabled;
    if (!enabled) [self close:NO];
}

- (void)say:(NSString *)text {
    if ([_label.text isEqualToString:text]) return;
    _label.text = text;
    [_label sizeToFit];
    CGFloat w = 28 + 10 + _label.bounds.size.width, x = floorf((self.bounds.size.width - w) / 2);
    _arrow.center = CGPointMake(x + 14, 26);
    _label.frame = CGRectMake(x + 38, 26 - floorf(_label.bounds.size.height / 2), _label.bounds.size.width, _label.bounds.size.height);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    NSString *text = _label.text;
    _label.text = nil;
    if (text) [self say:text];
    if (_running) [self sew:1];
}

// How much of the seam is there, from the middle to both sides. The stitches stay where they are.
- (void)sew:(CGFloat)part {
    CGFloat all = self.bounds.size.width - 40, w = 2 * floorf(all * part / 2), x = 20 + (all - w) / 2;
    _sewn.frame = CGRectMake(x, kHeight - 4, w, 2);
    _thread.frame = CGRectMake(-x, 0, _thread.image.size.width, 2);
}

- (void)light:(BOOL)on {
    if (on == _ready) return;
    _ready = on;
    [UIView animateWithDuration:0.15 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ self->_lit.alpha = on; } completion:nil];
}

- (void)scrolled {
    if (!_enabled || _running) return;
    CGFloat pulled = -_table.contentOffset.y - _top;
    if (pulled <= 0) { if (!self.hidden) { self.hidden = YES; [self light:NO]; } return; }
    self.hidden = NO;
    CGFloat part = MIN(1, pulled / kHeight);
    [self sew:part];
    _arrow.transform = CGAffineTransformMakeRotation((CGFloat)(pulled / kHeight * M_PI * 1.5));
    if (_table.dragging) [self light:part >= 1];
    [self say:_ready ? FTStr(@"Release to refresh") : FTStr(@"Pull to refresh")];
}

- (void)released {
    if (!_enabled || _running || !_ready) return;
    _running = YES;
    [self say:FTStr(@"Refreshing…")];
    [self sew:1];
    _arrow.transform = CGAffineTransformIdentity;
    CABasicAnimation *turn = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
    turn.byValue = [NSNumber numberWithDouble:M_PI * 2];
    turn.duration = 1;
    // The thread runs through the fabric.
    CABasicAnimation *run = [CABasicAnimation animationWithKeyPath:@"transform.translation.x"];
    run.byValue = [NSNumber numberWithFloat:-kStitch];
    run.duration = 0.5;
    for (CABasicAnimation *a in [NSArray arrayWithObjects:turn, run, nil]) { a.repeatCount = HUGE_VALF; a.removedOnCompletion = NO; }
    [_arrow.layer addAnimation:turn forKey:@"turn"];
    [_thread.layer addAnimation:run forKey:@"run"];
    [self inset:_top + kHeight animated:YES done:nil];
    _action();
}

- (void)close:(BOOL)animated {
    if (!_running) return;
    _running = NO;
    __weak FTPull *weak = self;
    [self inset:_top animated:animated done:^{
        FTPull *me = weak;
        if (!me || me->_running) return;
        [me->_arrow.layer removeAnimationForKey:@"turn"];
        [me->_thread.layer removeAnimationForKey:@"run"];
        me->_ready = NO;
        me->_lit.alpha = 0;
        me.hidden = YES;
        [me scrolled];              // the finger may be pulling already
    }];
}
- (void)inset:(CGFloat)top animated:(BOOL)animated done:(void (^)(void))done {
    UITableView *t = _table;
    void (^set)(void) = ^{ UIEdgeInsets i = t.contentInset; i.top = top; t.contentInset = i; };
    if (!animated) { set(); if (done) done(); return; }
    [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:set completion:^(BOOL f) { if (done) done(); }];
}
@end
