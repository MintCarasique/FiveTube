#import "FTActions.h"
#import "FTAPI.h"
#import "FTAuth.h"
#import "FTCore.h"
#import "FTStore.h"
#import "FTUI.h"

@implementation FTActions {
    NSString *_watchtime, *_cpn;
    double _reported;
}

- (NSString *)channelId { return _info.channelId ?: _stream.channelId ?: _item.channelId; }
- (FTItem *)channelItem {
    FTItem *c = [[FTItem alloc] init];
    c.kind = FTItemChannel;
    c.itemId = self.channelId;
    c.title = _info.channel ?: _stream.author ?: _item.byline;
    c.thumb = _info.avatar;
    return c;
}
- (BOOL)subscribed { return [[FTStore shared] isSubscribed:self.channelId] || ([FTAuth shared].signedIn && _info.subscribed); }
- (BOOL)liked { return [_info.likeStatus isEqualToString:@"LIKE"]; }
- (BOOL)disliked { return [_info.likeStatus isEqualToString:@"DISLIKE"]; }
- (BOOL)saved { return [[FTStore shared] isSaved:_item.itemId]; }
- (void)tell { if (_changed) _changed(); }

- (void)subscribe {
    BOOL on = !self.subscribed;
    FTItem *c = self.channelItem;
    if (!c.itemId) return;
    FTWatchInfo *info = _info;
    BOOL stored = [[FTStore shared] isSubscribed:c.itemId] != on;
    if (stored) [[FTStore shared] toggleChannel:c];
    info.subscribed = on;
    [self tell];
    if (on && !c.thumb) [FTAPI browse:c.itemId completion:^(FTPage *page, NSError *e) {
        [[FTStore shared] refreshChannel:c.itemId title:page.title thumb:page.avatar];
    }];
    if (![FTAuth shared].signedIn) return;
    [FTAPI setSubscribed:on channel:c.itemId completion:^(NSError *e) {
        if (!e || (info && info.subscribed != on)) return;
        // YouTube refused: show the state it still has.
        if (stored && [[FTStore shared] isSubscribed:c.itemId] == on) [[FTStore shared] toggleChannel:c];
        info.subscribed = !on;
        if (info == self->_info) [self tell];
        FTTell(on ? FTStr(@"Could not subscribe") : FTStr(@"Could not unsubscribe"), [e localizedDescription]);
    }];
}

- (void)setRating:(NSString *)status action:(NSString *)action {
    FTWatchInfo *info = _info;
    NSString *before = info.likeStatus;
    BOOL off = [before isEqualToString:status];
    NSString *now = off ? @"INDIFFERENT" : status;
    info.likeStatus = now;
    [self tell];
    [FTAPI rate:off ? @"removelike" : action video:_item.itemId completion:^(NSError *e) {
        if (!e || (info && ![info.likeStatus isEqualToString:now])) return;
        info.likeStatus = before;
        if (info == self->_info) [self tell];
        FTTell(FTStr(@"Could not save your rating"), [e localizedDescription]);
    }];
}
- (void)like { [self setRating:@"LIKE" action:@"like"]; }
- (void)dislike { [self setRating:@"DISLIKE" action:@"dislike"]; }

- (void)save {
    if (!_item.title) _item.title = _stream.title;
    [[FTStore shared] toggleSaved:_item];
    [self tell];
}

// As SmartTube does it.
- (void)began {
    _watchtime = nil;
    _reported = 0;
    if (![FTAuth shared].signedIn) return;
    __weak FTActions *weak = self;
    [FTAPI trackingFor:_item.itemId completion:^(NSString *playback, NSString *watchtime) {
        FTActions *me = weak;
        if (!me) return;
        me->_cpn = FTRandomHex(8);
        me->_watchtime = watchtime;
        [FTAPI ping:[playback stringByAppendingFormat:@"&ver=2&cpn=%@&cmt=0&len=%.1f", me->_cpn, me->_stream.length]];
    }];
}
- (void)watched:(double)p of:(double)length {
    if (!_watchtime || _stream.live || p < 1) return;
    [FTAPI ping:[_watchtime stringByAppendingFormat:@"&ver=2&final=1&cpn=%@&len=%.1f&st=%.1f&et=%.1f&cmt=%.1f", _cpn, length, _reported, p, p]];
    _reported = p;
}
@end
