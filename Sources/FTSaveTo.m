#import "FTSaveTo.h"
#import "FTAPI.h"
#import "FTCore.h"
#import "FTStore.h"
#import "FTUI.h"

NSString *const FTPlaylistChanged = @"FTPlaylistChanged";

@implementation FTSaveTo {
    FTItem *_item;
    NSArray *_playlists;
    NSMutableSet *_busy;            // ids of playlists whose change YouTube has not answered yet
    BOOL _failed;
    void (^_changed)(NSArray *);
}

+ (void)askFrom:(UIView *)anchor item:(FTItem *)item playlists:(NSArray *)playlists changed:(void (^)(NSArray *))block {
    FTSaveTo *s = [[FTSaveTo alloc] initWithStyle:UITableViewStylePlain];
    s.title = FTStr(@"Save To");
    s->_item = item;
    s->_playlists = playlists;
    s->_busy = [[NSMutableSet alloc] init];
    s->_changed = [block copy];
    [FTMenu showFrom:anchor page:s rows:[s rows] closed:nil];
    if (!playlists) [s load];
}

- (void)load {
    _failed = NO;
    [self.tableView reloadData];
    [FTAPI playlistsFor:_item.itemId completion:^(NSArray *playlists, NSError *e) {
        self->_playlists = playlists;
        self->_failed = !playlists;
        if (playlists) [self tell];
        [self.tableView reloadData];
        [FTMenu fit:self rows:[self rows]];
    }];
}
- (void)tell { if (_changed) _changed(_playlists); }

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)o { return YES; }

// This iPad comes first. Until the playlists are here one row stands for them.
- (NSUInteger)rows { return 1 + (_playlists ? [_playlists count] : 1); }
- (FTAccountList *)playlistAt:(NSIndexPath *)ip { return ip.row > 0 && ip.row <= (NSInteger)[_playlists count] ? [_playlists objectAtIndex:(NSUInteger)ip.row - 1] : nil; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return (NSInteger)[self rows]; }

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"p"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"p"];
    FTAccountList *p = [self playlistAt:ip];
    BOOL waiting = ip.row && !p && !_failed, on = ip.row ? p.contains : [[FTStore shared] isSaved:_item.itemId];
    c.textLabel.font = [UIFont boldSystemFontOfSize:17];
    c.textLabel.text = !ip.row ? FTStr(@"On This iPad") : p ? p.title : waiting ? FTStr(@"Loading…") : FTStr(@"Could not load");
    c.textLabel.textColor = waiting ? [UIColor grayColor] : [UIColor blackColor];
    c.detailTextLabel.text = ip.row && _failed ? FTStr(@"Try Again") : nil;
    c.selectionStyle = waiting ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleBlue;
    c.accessoryType = on ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    c.accessoryView = nil;
    if (waiting) {
        UIActivityIndicatorView *wheel = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
        [wheel startAnimating];
        c.accessoryView = wheel;
    }
    c.accessibilityTraits = UIAccessibilityTraitButton | (on ? UIAccessibilityTraitSelected : 0);
    return c;
}

- (void)show:(NSIndexPath *)ip { [self.tableView reloadRowsAtIndexPaths:[NSArray arrayWithObject:ip] withRowAnimation:UITableViewRowAnimationNone]; }

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    FTAccountList *p = [self playlistAt:ip];
    if (ip.row && !p) { if (_failed) [self load]; return; }
    if (!p) {
        [[FTStore shared] toggleSaved:_item];
        [self show:ip];
        [self tell];
        return;
    }
    if ([_busy containsObject:p.playlistId]) return;
    [_busy addObject:p.playlistId];
    BOOL on = !p.contains;
    p.contains = on;
    [self show:ip];
    [self tell];
    [FTAPI setVideo:_item.itemId in:on playlist:p.playlistId completion:^(NSError *e) {
        [self->_busy removeObject:p.playlistId];
        if (!e) { [[NSNotificationCenter defaultCenter] postNotificationName:FTPlaylistChanged object:p.playlistId]; return; }
        p.contains = !on;           // YouTube refused: the state it still has
        [self show:ip];
        [self tell];
        FTTell(on ? FTStr(@"Could not add to the playlist") : FTStr(@"Could not remove from the playlist"), [e localizedDescription]);
    }];
}
@end
