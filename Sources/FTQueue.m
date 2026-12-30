#import "FTQueue.h"
#import "FTAPI.h"
#import "FTCore.h"

NSString *const FTQueueChanged = @"FTQueueChanged";

@implementation FTQueue {
    NSMutableArray *_items;
    NSMutableSet *_byHand;          // ids
    NSMutableArray *_natural;       // ids in the order before shuffling, else nil
    NSString *_continuation, *_visitor;
    BOOL _done, _loading;           // the one that is on was watched to its end
    dispatch_queue_t _disk;
}

+ (FTQueue *)shared {
    static FTQueue *q;
    if (!q) q = [[FTQueue alloc] init];
    return q;
}

- (id)init {
    if ((self = [super init])) {
        _disk = dispatch_queue_create("FTQueue", NULL);
        _items = [[NSMutableArray alloc] init];
        _byHand = [[NSMutableSet alloc] init];
        _now = -1;
        NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:FTSupportPath(@"queue.plist")];
        for (NSDictionary *p in [d objectForKey:@"items"]) { FTItem *i = [FTItem itemWithPlist:p]; if (i) [_items addObject:i]; }
        if ([_items count]) {
            [_byHand addObjectsFromArray:[d objectForKey:@"byHand"] ?: [NSArray array]];
            if ([d objectForKey:@"natural"]) _natural = [[NSMutableArray alloc] initWithArray:[d objectForKey:@"natural"]];
            _now = MIN([[d objectForKey:@"now"] integerValue], (NSInteger)[_items count] - 1);
            _done = [[d objectForKey:@"done"] boolValue];
            _repeats = [[d objectForKey:@"repeats"] boolValue];
            _shuffled = _natural != nil;
            _unseen = [[d objectForKey:@"unseen"] unsignedIntegerValue];
            _title = [d objectForKey:@"title"];
            _continuation = [d objectForKey:@"continuation"];
            _visitor = [d objectForKey:@"visitor"];
        }
    }
    return self;
}

- (void)changed {
    NSMutableDictionary *d = [NSMutableDictionary dictionaryWithObjectsAndKeys:[_items valueForKey:@"plist"], @"items", [_byHand allObjects], @"byHand",
        [NSNumber numberWithInteger:_now], @"now", [NSNumber numberWithBool:_done], @"done", [NSNumber numberWithBool:_repeats], @"repeats",
        [NSNumber numberWithUnsignedInteger:_unseen], @"unseen", nil];
    if (_natural) [d setObject:[NSArray arrayWithArray:_natural] forKey:@"natural"];
    if (_title) [d setObject:_title forKey:@"title"];
    if (_continuation) [d setObject:_continuation forKey:@"continuation"];
    if (_visitor) [d setObject:_visitor forKey:@"visitor"];
    dispatch_async(_disk, ^{
        NSData *data = [NSPropertyListSerialization dataWithPropertyList:d format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
        [data writeToFile:FTSupportPath(@"queue.plist") atomically:YES];
    });
    [[NSNotificationCenter defaultCenter] postNotificationName:FTQueueChanged object:self];
}

- (NSUInteger)indexOf:(NSString *)videoId {
    for (NSUInteger i = 0; i < [_items count]; i++) if ([[[_items objectAtIndex:i] itemId] isEqual:videoId]) return i;
    return NSNotFound;
}
- (FTItem *)current { return _now >= 0 ? [_items objectAtIndex:(NSUInteger)_now] : nil; }
- (NSArray *)waiting {
    NSUInteger from = (NSUInteger)(_now + (_now < 0 || _done ? 1 : 0));
    return [_items subarrayWithRange:NSMakeRange(from, [_items count] - from)];
}
- (BOOL)unfinished { return _continuation != nil; }
- (BOOL)waits:(NSString *)videoId { return [[[self waiting] valueForKey:@"itemId"] containsObject:videoId]; }
- (void)seen { if (_unseen) { _unseen = 0; [self changed]; } }

// The items of a feed belong to its page.
static FTItem *Copy(FTItem *i) {
    FTItem *c = [FTItem itemWithPlist:[i plist]];
    c.progress = i.progress;
    c.startAt = i.startAt;
    c.live = i.live;
    return c;
}

- (void)empty {
    [_items removeAllObjects];
    [_byHand removeAllObjects];
    _natural = nil;
    _title = _continuation = _visitor = nil;
    _now = -1;
    _done = _shuffled = _repeats = NO;
    _unseen = 0;
}
- (void)clear { [self empty]; [self changed]; }

- (void)takeOut:(NSUInteger)i {
    NSString *videoId = [[_items objectAtIndex:i] itemId];
    [_natural removeObject:videoId];
    [_byHand removeObject:videoId];
    [_items removeObjectAtIndex:i];
    // Without the one that is on, the one before it counts, and that was played.
    if ((NSInteger)i == _now) _done = YES;
    if ((NSInteger)i <= _now) _now--;
}

- (void)add:(FTItem *)item playing:(FTItem *)playing {
    if (item.kind != FTItemVideo || !item.itemId || !item.title || [self waits:item.itemId]) return;
    if (![[self waiting] count]) {
        [self empty];
        if (playing.title && ![playing.itemId isEqual:item.itemId]) { [_items addObject:Copy(playing)]; [_byHand addObject:playing.itemId]; _now = 0; }
    }
    NSUInteger old = [self indexOf:item.itemId];
    if (old != NSNotFound) [self takeOut:old];
    // Behind the others added by hand, before the rest of a playlist.
    NSUInteger i = (NSUInteger)(_now + 1);
    while (i < [_items count] && [_byHand containsObject:[[_items objectAtIndex:i] itemId]]) i++;
    if (_natural) {
        NSUInteger before = i ? [_natural indexOfObject:[[_items objectAtIndex:i - 1] itemId]] : NSNotFound;
        [_natural insertObject:item.itemId atIndex:before == NSNotFound ? 0 : before + 1];
    }
    [_items insertObject:Copy(item) atIndex:i];
    [_byHand addObject:item.itemId];
    _unseen++;
    [self changed];
}

- (void)remove:(NSString *)videoId {
    NSUInteger i = [self indexOf:videoId];
    if (i == NSNotFound) return;
    [self takeOut:i];
    if (_unseen) _unseen--;
    [self changed];
}

- (void)moveFrom:(NSUInteger)from to:(NSUInteger)to {
    FTItem *moved = [_items objectAtIndex:from], *now = [self current];
    [_items removeObjectAtIndex:from];
    [_items insertObject:moved atIndex:to];
    if (now) _now = (NSInteger)[_items indexOfObjectIdenticalTo:now];
    [self changed];
}

- (void)playList:(FTPage *)page title:(NSString *)title from:(NSString *)videoId {
    NSMutableArray *hand = [NSMutableArray array];
    FTItem *now = [self current];
    for (FTItem *i in [self waiting]) if (i != now && [_byHand containsObject:i.itemId] && ![i.itemId isEqual:videoId]) [hand addObject:i];
    [self empty];
    NSMutableSet *known = [NSMutableSet setWithArray:[hand valueForKey:@"itemId"]];
    [_byHand unionSet:known];
    for (FTShelf *s in page.shelves) for (FTItem *i in s.items) {
        if (i.kind != FTItemVideo || [known containsObject:i.itemId]) continue;
        [known addObject:i.itemId];
        [_items addObject:Copy(i)];
        if (![i.itemId isEqual:videoId]) continue;
        _now = (NSInteger)[_items count] - 1;
        [_items addObjectsFromArray:hand];
    }
    _title = [title copy];
    _continuation = [page.continuation copy];
    _visitor = [page.visitor copy];
    [self changed];
    [self loadIfShort];
}

- (void)loadIfShort { if ((NSInteger)[_items count] - _now < 6) [self loadMore]; }
- (void)loadMore {
    if (_loading || !_continuation) return;
    _loading = YES;
    NSString *asked = _continuation;
    [FTAPI more:asked visitor:_visitor search:NO completion:^(FTPage *next, NSError *e) {
        self->_loading = NO;
        if (!next || self->_continuation != asked) return;
        self->_continuation = [next.continuation isEqualToString:asked] ? nil : [next.continuation copy];
        NSMutableSet *known = [NSMutableSet setWithArray:[self->_items valueForKey:@"itemId"]];
        for (FTShelf *s in next.shelves) for (FTItem *i in s.items) {
            if (i.kind != FTItemVideo || [known containsObject:i.itemId]) continue;
            [known addObject:i.itemId];
            [self->_natural addObject:i.itemId];
            [self->_items addObject:Copy(i)];
        }
        [self changed];
    }];
}

#pragma mark Order

- (void)setRepeats:(BOOL)repeats { _repeats = repeats; [self changed]; }

- (void)setShuffled:(BOOL)shuffled {
    if (shuffled == _shuffled) return;
    _shuffled = shuffled;
    FTItem *now = [self current];
    if (shuffled) {
        _natural = [[NSMutableArray alloc] initWithArray:[_items valueForKey:@"itemId"]];
        // All of a playlist, also what lies before the video it was begun from; of a queue what still waits.
        BOOL again = _repeats && _now == (NSInteger)[_items count] - 1;
        if ((_title || again) && now) { [_items removeObjectIdenticalTo:now]; [_items insertObject:now atIndex:0]; _now = 0; }
        NSUInteger first = (NSUInteger)(_now + 1);
        for (NSUInteger i = [_items count]; i > first + 1; i--)
            [_items exchangeObjectAtIndex:i - 1 withObjectAtIndex:first + arc4random_uniform((unsigned)(i - first))];
    } else {
        NSArray *order = _natural;
        _natural = nil;
        [_items sortUsingComparator:^NSComparisonResult(FTItem *a, FTItem *b) {
            NSUInteger x = [order indexOfObject:a.itemId], y = [order indexOfObject:b.itemId];
            return x < y ? NSOrderedAscending : x > y ? NSOrderedDescending : NSOrderedSame;
        }];
        if (now) _now = (NSInteger)[_items indexOfObjectIdenticalTo:now];
    }
    [self changed];
}

- (void)play:(NSString *)videoId {
    NSUInteger i = [self indexOf:videoId];
    if (i == NSNotFound) return;
    _now = (NSInteger)i;
    _done = NO;
    [self changed];
    [self loadIfShort];
}

- (void)finished:(NSString *)videoId {
    NSUInteger i = [self indexOf:videoId];
    if (i == NSNotFound) return;
    if ((NSInteger)i == _now) _done = YES;
    // It was added to be watched later, and now it has been.
    else if ((NSInteger)i > _now && [_byHand containsObject:videoId]) [self takeOut:i];
    else return;
    [self changed];
}

- (FTItem *)nextAfter:(NSString *)videoId {
    NSInteger n = (NSInteger)[_items count];
    for (NSInteger k = 1; k <= n; k++) {
        NSInteger i = _now + k;
        if (i >= n && !_repeats) break;
        FTItem *x = [_items objectAtIndex:(NSUInteger)(i % n)];
        if (![x.itemId isEqual:videoId]) return x;
    }
    return nil;
}

- (FTItem *)previousBefore:(NSString *)videoId {
    NSInteger n = (NSInteger)[_items count];
    for (NSInteger k = 0; k < n; k++) {
        NSInteger i = _now - k;
        if (i < 0 && !_repeats) break;
        FTItem *x = [_items objectAtIndex:(NSUInteger)((i + n) % n)];
        if (![x.itemId isEqual:videoId]) return x;
    }
    return nil;
}
@end
