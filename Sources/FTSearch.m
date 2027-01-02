#import "FTSearch.h"
#import "FTAPI.h"
#import "FTCore.h"
#import "FTStore.h"

@interface FTSearchBox () <UISearchBarDelegate, UITableViewDataSource, UITableViewDelegate, UIPopoverControllerDelegate> {
    void (^_action)(NSString *);
    UISearchBar *_field;
    UITableViewController *_words;
    UIPopoverController *_popover;
    NSArray *_list;
    BOOL _recent;                   // the list shows earlier searches, not suggestions
    NSUInteger _typed;
}
@end

const CGFloat kSearchWidth = 220;

@implementation FTSearchBox

- (id)initWithAction:(void (^)(NSString *))block {
    if (!(self = [super initWithFrame:CGRectMake(0, 0, kSearchWidth, 44)])) return nil;
    _action = [block copy];
    // The bar keeps 5 clear points around its field: without them it ends as far from the edge as the keys on the left.
    _field = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, kSearchWidth + 5, 44)];
    _field.placeholder = FTStr(@"Search videos");
    _field.autocorrectionType = UITextAutocorrectionTypeNo;
    _field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _field.backgroundImage = [[UIImage alloc] init];    // the bar shows through
    _field.delegate = self;
    [self addSubview:_field];
    // The popover's arrow would point at nothing after a turn of the device.
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(leave) name:UIApplicationWillChangeStatusBarOrientationNotification object:nil];
    return self;
}
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    _field.delegate = nil;
    _popover.delegate = nil;
    [_popover dismissPopoverAnimated:NO];
    _words.tableView.delegate = nil;
    _words.tableView.dataSource = nil;
}
- (CGSize)sizeThatFits:(CGSize)size { return self.bounds.size; }
- (CGFloat)width { return self.bounds.size.width; }
- (void)setWidth:(CGFloat)width {
    self.bounds = CGRectMake(0, 0, width, 44);
    _field.frame = CGRectMake(0, 0, width + 5, 44);
}

- (void)setQuery:(NSString *)query {
    _query = [query copy];
    if (![_field isFirstResponder]) _field.text = _query;
}

- (void)leave { [_field resignFirstResponder]; }

#pragma mark Typing

- (void)searchBarTextDidBeginEditing:(UISearchBar *)b { [self typing]; }
- (void)searchBar:(UISearchBar *)b textDidChange:(NSString *)text { [self typing]; }
- (void)searchBarTextDidEndEditing:(UISearchBar *)b {
    _typed++;
    _field.text = _query;
    [_popover dismissPopoverAnimated:YES];
    // Not from here: a page that becomes the first responder now would end the typing once more, without an end.
    if (_left) dispatch_async(dispatch_get_main_queue(), _left);
}
- (void)typing {
    NSString *q = _field.text;
    NSUInteger typed = ++_typed;
    if (![q length]) { [self list:[[FTStore shared] recentSearches] recent:YES]; return; }
    // One request per pause in typing, not per letter.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (typed != self->_typed) return;
        [FTAPI suggest:q completion:^(NSArray *words) {
            if (typed == self->_typed) [self list:words recent:NO];
        }];
    });
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)b { [self run:b.text]; }

- (void)run:(NSString *)q {
    q = [q stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (![q length]) return;
    [self leave];
    [[FTStore shared] addSearch:q];
    _action(q);
}

#pragma mark Suggestions

- (void)list:(NSArray *)list recent:(BOOL)recent {
    _list = list;
    _recent = recent;
    if (!_popover) {
        _words = [[UITableViewController alloc] initWithStyle:UITableViewStylePlain];
        _words.tableView.dataSource = self;
        _words.tableView.delegate = self;
        _popover = [[UIPopoverController alloc] initWithContentViewController:_words];
        _popover.delegate = self;
        _popover.passthroughViews = [NSArray arrayWithObject:_field];      // typing goes on while it is open
    }
    [_words.tableView reloadData];
    if (![list count] || !self.window) { [_popover dismissPopoverAnimated:NO]; return; }
    _popover.popoverContentSize = CGSizeMake(320, MIN(8, (CGFloat)[list count]) * 44 + (recent ? 22 : 0));
    if (!_popover.popoverVisible) [_popover presentPopoverFromRect:CGRectInset(self.bounds, 0, 6) inView:self permittedArrowDirections:UIPopoverArrowDirectionUp animated:YES];
}
- (void)popoverControllerDidDismissPopover:(UIPopoverController *)p { [self leave]; }

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return (NSInteger)[_list count]; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return _recent && [_list count] ? FTStr(@"Recent Searches") : nil; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"w"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"w"];
    id w = [_list objectAtIndex:(NSUInteger)ip.row];
    c.textLabel.text = [w isKindOfClass:[NSString class]] ? w : @"";
    c.textLabel.font = [UIFont systemFontOfSize:17];
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip { [self run:[[[t cellForRowAtIndexPath:ip] textLabel] text]]; }
@end
