#import "FTDeck.h"
#import "FTCore.h"
#import "FTSkin.h"

static const CGFloat kHeight = 66, kShade = 4, kKey = 44, kBorder = 3, kGap = 2;

@implementation FTDeckKey { UIImageView *_lamp; UIRectCorner _corners; }

+ (FTDeckKey *)icon:(FTIcon)icon label:(NSString *)label target:(id)target action:(SEL)action {
    FTDeckKey *b = [FTDeckKey buttonWithType:UIButtonTypeCustom];
    b->_icon = icon;
    b->_label = [label copy];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:14];
    b.titleLabel.shadowOffset = CGSizeMake(0, 1);
    b.adjustsImageWhenHighlighted = b.adjustsImageWhenDisabled = NO;
    UIColor *pale = [UIColor colorWithRed:0.53f green:0.56f blue:0.6f alpha:1];
    [b setTitleColor:pale forState:UIControlStateDisabled];
    if (icon) [b setImage:FTIconImage(icon, 24, pale) forState:UIControlStateDisabled];
    [b setTitleColor:[FTTheme text] forState:UIControlStateNormal];
    [b setTitleShadowColor:[UIColor colorWithWhite:1 alpha:0.7f] forState:UIControlStateNormal];
    if (icon) [b setImage:FTIconImage(icon, 24, [FTTheme text]) forState:UIControlStateNormal];
    [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    b->_lamp = [[UIImageView alloc] initWithImage:[FTSkin lamp:NO]];
    [b addSubview:b->_lamp];
    [b update];
    return b;
}
- (void)setIcon:(FTIcon)icon {
    _icon = icon;
    [self setImage:FTIconImage(icon, 24, [FTTheme text]) forState:UIControlStateNormal];
}
- (void)setLabel:(NSString *)label { _label = [label copy]; [self update]; }
- (void)setNote:(NSString *)note { _note = [note copy]; [self update]; }
- (void)setOn:(BOOL)on { _on = on; [self update]; }
- (void)setHighlighted:(BOOL)h { [super setHighlighted:h]; [self update]; }

// An icon says nothing to VoiceOver, so its label is read instead of shown.
- (void)update {
    if (!_icon) [self setTitle:_label forState:UIControlStateNormal];
    else [self setTitle:_note forState:UIControlStateNormal];
    self.titleEdgeInsets = UIEdgeInsetsMake(0, _icon && _note ? 6 : 0, 0, 0);
    self.accessibilityLabel = _note ? [NSString stringWithFormat:@"%@, %@", _label, _note] : _label;
    self.accessibilityTraits = UIAccessibilityTraitButton | (_on ? UIAccessibilityTraitSelected : 0);
    _lamp.image = [FTSkin lamp:_on];
    // What is written on the key goes down with it.
    self.contentEdgeInsets = UIEdgeInsetsMake(_on || self.highlighted ? 11 : 7, 0, 0, 0);
    [self setBackgroundImage:[FTSkin deckKey:_on ? 1 : 0 corners:_corners] forState:UIControlStateNormal];
    [self setBackgroundImage:[FTSkin deckKey:2 corners:_corners] forState:UIControlStateHighlighted];
    [self setNeedsLayout];
}
- (void)setCorners:(UIRectCorner)corners { _corners = corners; [self update]; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize s = _lamp.image.size;
    _lamp.frame = CGRectMake(floorf((self.bounds.size.width - s.width) / 2), (_on || self.highlighted ? 9 : 7) - s.height / 2, s.width, s.height);
    [self bringSubviewToFront:_lamp];
}
// Wide enough for the label of either state, so the key does not change its size when it is pressed.
- (CGFloat)fittingWidth {
    if (_icon) return _note ? 58 + ceilf([_note sizeWithFont:self.titleLabel.font].width) : 54;
    UIFont *f = self.titleLabel.font;
    CGFloat w = MAX([FTStr(@"Subscribe") sizeWithFont:f].width, [FTStr(@"Subscribed") sizeWithFont:f].width);
    return MAX(120, ceilf(MAX(w, [_label sizeWithFont:f].width)) + 36);
}
@end

// The channel: everything in it reacts as one.
@interface FTDeckChannel : UIControl {
@public
    FTAvatar *_picture;
    UIImageView *_person;       // in place of a picture that is not known
    UILabel *_name, *_line;
}
@end
@implementation FTDeckChannel
- (void)setHighlighted:(BOOL)h {
    [super setHighlighted:h];
    _name.textColor = h ? [FTTheme accent] : [FTTheme light];
    _picture.alpha = h ? 0.6f : 1;
}
@end

@implementation FTDeck {
    FTDeckChannel *_channel;
    UIImageView *_panel, *_frame, *_well;
}
+ (CGFloat)height { return kHeight; }

- (id)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    _panel = [[UIImageView alloc] initWithImage:[FTSkin deck:NO]];
    _well = [[UIImageView alloc] initWithImage:[FTSkin well]];
    _channel = [[FTDeckChannel alloc] initWithFrame:CGRectZero];
    _channel.isAccessibilityElement = YES;
    _frame = [[UIImageView alloc] initWithImage:[FTSkin window]];
    _channel->_picture = [[FTAvatar alloc] initWithFrame:CGRectZero];
    _channel->_person = [[UIImageView alloc] initWithImage:FTIconImage(FTIconPerson, 28, [UIColor colorWithRed:0.71f green:0.73f blue:0.76f alpha:1])];
    _channel->_person.contentMode = UIViewContentModeCenter;
    _channel->_name = FTLabel(15, YES, [FTTheme light]);
    _channel->_line = FTLabel(12, NO, [UIColor colorWithRed:0.71f green:0.73f blue:0.76f alpha:1]);
    for (UILabel *l in [NSArray arrayWithObjects:_channel->_name, _channel->_line, nil]) {
        l.backgroundColor = [UIColor clearColor];
        l.shadowColor = [UIColor blackColor];
        l.shadowOffset = CGSizeMake(0, -1);
    }
    for (UIView *v in [NSArray arrayWithObjects:_frame, _channel->_picture, _channel->_person, _channel->_name, _channel->_line, nil]) {
        v.userInteractionEnabled = NO;
        [_channel addSubview:v];
    }
    for (UIView *v in [NSArray arrayWithObjects:_panel, _channel, _well, nil]) [self addSubview:v];
    return self;
}
- (UIControl *)channel { return _channel; }
- (void)setKeys:(NSArray *)keys {
    for (UIView *v in _keys) [v removeFromSuperview];
    _keys = [keys copy];
    for (UIView *v in _keys) [self addSubview:v];
    [self setNeedsLayout];
}
- (void)setLeft:(BOOL)left { _left = left; [self setNeedsLayout]; }
- (void)setAlone:(BOOL)alone {
    if (_alone == alone) return;
    _alone = alone;
    _panel.image = [FTSkin deck:alone];
}
- (void)showChannel:(NSString *)name avatar:(NSString *)url line:(NSString *)line {
    _channel->_name.text = name;
    _channel->_line.text = line;
    _channel->_picture.url = url;
    _channel->_person.hidden = url != nil;
    _channel.accessibilityLabel = [line length] ? [NSString stringWithFormat:@"%@, %@", name ?: @"", line] : name;
    _channel.accessibilityTraits = _channel.enabled ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    _panel.frame = CGRectMake(0, 0, w, kHeight + kShade);
    NSMutableArray *shown = [NSMutableArray array];
    CGFloat keys = 2 * kBorder - kGap;
    for (FTDeckKey *k in _keys) if (!k.hidden) { [shown addObject:k]; keys += [k fittingWidth] + kGap; }
    CGFloat x = _left ? 12 : w - 12 - keys, y = (kHeight - kKey) / 2 - kBorder;
    _well.hidden = ![shown count];
    _well.frame = CGRectMake(x, y, keys, _well.image.size.height);
    CGFloat edge = _left ? x + keys : x;
    x += kBorder;
    for (FTDeckKey *k in shown) {
        k.frame = CGRectMake(x, y + kBorder, [k fittingWidth], kKey);
        [k setCorners:(k == [shown objectAtIndex:0] ? UIRectCornerTopLeft | UIRectCornerBottomLeft : 0) | (k == [shown lastObject] ? UIRectCornerTopRight | UIRectCornerBottomRight : 0)];
        x += k.frame.size.width + kGap;
    }
    _channel.frame = _left ? CGRectMake(edge, 0, w - edge, kHeight) : CGRectMake(0, 0, edge - 8, kHeight);
    _channel->_picture.frame = _channel->_person.frame = CGRectMake(18, 12, 42, 42);
    _frame.frame = CGRectInset(_channel->_picture.frame, -2, -2);
    CGFloat tw = _channel.bounds.size.width - 71;
    BOOL line = [_channel->_line.text length] > 0;
    _channel->_name.frame = CGRectMake(71, line ? 14 : 23, tw, 20);
    _channel->_line.frame = CGRectMake(71, 35, tw, 16);
}
@end
