#import "FTModels.h"
#import "FTCore.h"

@implementation FTItem
- (NSDictionary *)plist {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    [d setObject:[NSNumber numberWithInt:_kind] forKey:@"kind"];
    for (NSString *k in [FTItem keys]) if ([self valueForKey:k]) [d setObject:[self valueForKey:k] forKey:k];
    return d;
}
+ (NSArray *)keys {
    return [NSArray arrayWithObjects:@"itemId", @"title", @"byline", @"meta", @"badge", @"channelId", @"thumb", nil];
}
+ (FTItem *)itemWithPlist:(NSDictionary *)plist {
    FTItem *i = [[FTItem alloc] init];
    i.kind = [[plist objectForKey:@"kind"] intValue];
    for (NSString *k in [self keys]) [i setValue:[plist objectForKey:k] forKey:k];
    return i.itemId ? i : nil;
}

// The first seconds are not worth it, and a video watched to its end starts over.
+ (double)resume:(double)position length:(double)length { return position > 10 && length - position > 15 ? position : 0; }
- (double)resumeAt:(double)length { return [FTItem resume:_startAt > 0 ? _startAt : _progress * length length:length]; }

NSString *FTFixURL(NSString *u) { return [u hasPrefix:@"//"] ? [@"https:" stringByAppendingString:u] : u; }

// Joins the pieces of a metadata line, dropping spacers and bullets that YouTube puts between them.
static NSString *FTJoin(NSArray *parts) {
    NSMutableArray *out = [NSMutableArray array];
    NSCharacterSet *junk = [NSCharacterSet characterSetWithCharactersInString:@" \n\u00a0•·"];
    for (NSString *p in parts) {
        NSString *t = [p stringByTrimmingCharactersInSet:junk];
        if ([t length]) [out addObject:t];
    }
    return [out count] ? [out componentsJoinedByString:@" · "] : nil;
}

- (BOOL)setType:(NSString *)type {
    if ([type rangeOfString:@"CHANNEL"].length) _kind = FTItemChannel;
    else if ([type rangeOfString:@"PLAYLIST"].length || [type rangeOfString:@"PODCAST"].length || [type rangeOfString:@"ALBUM"].length ||
             [type rangeOfString:@"COURSE"].length) _kind = FTItemPlaylist;
    else if ([type rangeOfString:@"VIDEO"].length || [type rangeOfString:@"SHORT"].length || [type hasSuffix:@"_MUSIC"]) _kind = FTItemVideo;
    else return NO;
    if ([type rangeOfString:@"SHORT"].length) _isShort = YES;
    return YES;
}

- (void)setLines:(NSArray *)lines {
    if ([lines count]) self.byline = [lines objectAtIndex:0];
    if ([lines count] > 1) self.meta = FTJoin([lines subarrayWithRange:NSMakeRange(1, [lines count] - 1)]);
}

+ (FTItem *)itemWithTile:(NSDictionary *)t {
    FTItem *i = [[FTItem alloc] init];
    if (![i setType:FTGetString(t, @"contentType")]) return nil;
    i.itemId = FTGetString(t, @"onSelectCommand.watchEndpoint.videoId") ?: FTGetString(t, @"contentId");
    if (FTGet(t, @"onSelectCommand.reelWatchEndpoint")) i.isShort = YES;
    i.startAt = [FTGetString(t, @"onSelectCommand.watchEndpoint.startTimeSeconds") doubleValue];
    if (i.kind != FTItemVideo) {
        // A channel page comes without the commands, and the id of a playlist alone is not one to browse.
        NSString *page = FTGetString(t, @"onSelectCommand.browseEndpoint.browseId"), *bare = FTGetString(t, @"contentId");
        i.itemId = page ?: i.kind == FTItemPlaylist && bare && ![bare hasPrefix:@"VL"] ? [@"VL" stringByAppendingString:bare] : i.itemId;
    }

    id md = FTGet(t, @"metadata.tileMetadataRenderer");
    if (!md) {
        // Carousel tiles keep their text in the command that updates the big header.
        md = FTFind(FTGet(t, @"onFocusCommand"), @"entityMetadataRenderer");
        md = md ? [NSDictionary dictionaryWithObjectsAndKeys:FTGet(md, @"title"), @"title", FTGet(md, @"bylines"), @"lines", nil] : nil;
    }
    i.title = FTText(FTGet(md, @"title"));
    NSMutableArray *lines = [NSMutableArray array];
    id raw = FTGet(md, @"lines");
    if ([raw isKindOfClass:[NSArray class]]) for (id line in raw) {
        NSMutableArray *parts = [NSMutableArray array];
        id items = FTGet(line, @"lineRenderer.items");
        if ([items isKindOfClass:[NSArray class]]) for (id li in items) {
            id text = FTGet(li, @"lineItemRenderer.text");
            NSString *s = FTText(text);
            if (s) [parts addObject:s];
            NSString *cid = FTGetString(text, @"runs.0.navigationEndpoint.browseEndpoint.browseId");
            if ([cid hasPrefix:@"UC"] && !i.channelId) i.channelId = cid;
        }
        NSString *joined = FTJoin(parts);
        if (joined) [lines addObject:joined];
    }
    [i setLines:lines];

    i.thumb = FTFixURL(FTGetString(t, @"header.tileHeaderRenderer.thumbnail.thumbnails.0.url"));
    id overlays = FTGet(t, @"header.tileHeaderRenderer.thumbnailOverlays");
    if ([overlays isKindOfClass:[NSArray class]]) for (id o in overlays) {
        id time = FTGet(o, @"thumbnailOverlayTimeStatusRenderer");
        if (time) {
            i.badge = FTText(FTGet(time, @"text"));
            NSString *style = FTGetString(time, @"style");
            if ([style isEqualToString:@"LIVE"]) i.live = YES;
            if ([style isEqualToString:@"SHORTS"]) i.isShort = YES;
        }
        NSString *pc = FTGetString(o, @"thumbnailOverlayResumePlaybackRenderer.percentDurationWatched");
        if (pc) i.progress = [pc floatValue] / 100;
    }
    return i.itemId && i.title ? i : nil;
}

+ (FTItem *)itemWithLockup:(NSDictionary *)t {
    FTItem *i = [[FTItem alloc] init];
    if (![i setType:FTGetString(t, @"contentType")]) return nil;
    i.itemId = FTGetString(t, @"contentId");
    if (i.kind == FTItemPlaylist && ![i.itemId hasPrefix:@"VL"]) i.itemId = [@"VL" stringByAppendingString:i.itemId ?: @""];
    i.title = FTText(FTGet(t, @"metadata.lockupMetadataViewModel.title"));
    NSMutableArray *lines = [NSMutableArray array];
    id rows = FTGet(t, @"metadata.lockupMetadataViewModel.metadata.contentMetadataViewModel.metadataRows");
    if ([rows isKindOfClass:[NSArray class]]) for (id row in rows) {
        NSMutableArray *parts = [NSMutableArray array];
        id mp = FTGet(row, @"metadataParts");
        if ([mp isKindOfClass:[NSArray class]]) for (id p in mp) {
            NSString *s = FTText(FTGet(p, @"text"));
            if (s) [parts addObject:s];
        }
        // Search puts the channel, the views and the date into one row.
        if (![lines count] && [parts count] > 1 && i.kind == FTItemVideo) { [lines addObject:[parts objectAtIndex:0]]; [parts removeObjectAtIndex:0]; }
        NSString *joined = FTJoin(parts);
        if (joined) [lines addObject:joined];
    }
    [i setLines:lines];
    // Not just any "sources": the badge of a playlist has an icon with its own.
    i.thumb = FTFixURL(FTGetString(FTFind(FTGet(t, @"contentImage"), @"thumbnailViewModel"), @"image.sources.0.url"));
    id badge = FTFind(FTGet(t, @"contentImage"), @"thumbnailBadgeViewModel");
    i.badge = FTGetString(badge, @"text");
    if ([FTGetString(badge, @"badgeStyle") rangeOfString:@"LIVE"].length) i.live = YES;
    i.progress = [FTGetString(FTFind(FTGet(t, @"contentImage"), @"thumbnailOverlayProgressBarViewModel"), @"startPercent") floatValue] / 100;
    i.startAt = [FTGetString(t, @"rendererContext.commandContext.onTap.innertubeCommand.watchEndpoint.startTimeSeconds") doubleValue];
    return i.itemId && i.title ? i : nil;
}
@end

@implementation FTShelf
- (id)init { if ((self = [super init])) _items = [[NSMutableArray alloc] init]; return self; }
- (NSUInteger)add:(FTPage *)next {
    NSMutableSet *known = [NSMutableSet set];
    for (FTItem *i in _items) [known addObject:i.itemId];
    NSUInteger before = [_items count];
    for (FTShelf *s in next.shelves) for (FTItem *i in s.items) {
        if ([known containsObject:i.itemId]) continue;
        [known addObject:i.itemId];
        [_items addObject:i];
    }
    self.continuation = next.continuation;
    return [_items count] - before;
}
@end

@interface FTPage () { FTShelf *_loose; NSMutableSet *_seen; }
@end

@implementation FTPage
- (id)init {
    if ((self = [super init])) { _shelves = [[NSMutableArray alloc] init]; _seen = [[NSMutableSet alloc] init]; }
    return self;
}

static NSString *FTContinuation(id node) { return FTGetString(node, @"continuations.0.nextContinuationData.continuation"); }

- (void)addItem:(FTItem *)item to:(FTShelf *)shelf {
    if (!item) return;
    if (item.isShort && ![[NSUserDefaults standardUserDefaults] boolForKey:@"showShorts"]) return;
    if (!shelf) {
        if (!_loose) { _loose = [[FTShelf alloc] init]; [_shelves addObject:_loose]; }
        shelf = _loose;
    }
    [shelf.items addObject:item];
}

- (void)walk:(id)node shelf:(FTShelf *)shelf depth:(int)depth {
    if (depth > 40) return;
    if ([node isKindOfClass:[NSArray class]]) {
        for (id v in node) [self walk:v shelf:shelf depth:depth + 1];
        return;
    }
    if (![node isKindOfClass:[NSDictionary class]]) return;
    for (NSString *key in node) {
        id v = [node objectForKey:key];
        if ([key isEqualToString:@"tileRenderer"]) {
            [self addItem:[FTItem itemWithTile:v] to:shelf];
        } else if ([key isEqualToString:@"lockupViewModel"]) {
            [self addItem:[FTItem itemWithLockup:v] to:shelf];
        } else if ([key isEqualToString:@"shelfRenderer"]) {
            FTShelf *s = [[FTShelf alloc] init];
            s.title = FTText(FTFind(FTGet(v, @"headerRenderer"), @"title")) ?: FTText(FTGet(v, @"title"));
            NSUInteger at = [_shelves count];
            [self walk:FTGet(v, @"content") shelf:s depth:depth + 1];
            id content = FTGet(v, @"content");
            if ([content isKindOfClass:[NSDictionary class]]) for (NSString *k in content) {
                if (!s.continuation) s.continuation = FTContinuation([content objectForKey:k]);
            }
            // The carousel has no title of its own: the one found belongs to its first video.
            if ([s.items count] && [s.title isEqualToString:[[s.items objectAtIndex:0] title]]) s.title = FTStr(@"Watching Now");
            if ([s.items count]) [_shelves insertObject:s atIndex:MIN(at, [_shelves count])];
        } else if ([key isEqualToString:@"onFocusCommand"] || [key isEqualToString:@"menu"] || [key isEqualToString:@"engagementPanels"] ||
                   [key isEqualToString:@"responseContext"] || [key isEqualToString:@"autoplay"]) {
            continue;
        } else {
            if (!shelf && [v isKindOfClass:[NSDictionary class]] &&
                ([key hasSuffix:@"ListRenderer"] || [key isEqualToString:@"gridRenderer"] || [key hasSuffix:@"Continuation"])) {
                NSString *c = FTContinuation(v);
                if (c && (!_continuation || [key hasPrefix:@"sectionList"])) _continuation = [c copy];
            }
            [self walk:v shelf:shelf depth:depth + 1];
        }
    }
}

+ (FTPage *)pageWithJSON:(id)json {
    FTPage *p = [[FTPage alloc] init];
    [p walk:json shelf:nil depth:0];
    p.visitor = FTGetString(json, @"responseContext.visitorData");
    for (FTShelf *s in p.shelves) s.visitor = p.visitor;
    // Search answers with a single shelf that carries the continuation itself.
    if (!p.continuation && [p.shelves count] == 1) p.continuation = [[p.shelves objectAtIndex:0] continuation];
    id header = FTFind(json, @"channelHeaderRenderer");
    if (header) {
        p.title = FTText(FTGet(header, @"title"));
        p.avatar = FTFixURL(FTGetString(header, @"avatar.thumbnails.0.url"));
        NSMutableArray *parts = [NSMutableArray array];
        id items = FTGet(header, @"subtitle.lineRenderer.items");
        if ([items isKindOfClass:[NSArray class]]) for (id i in items) {
            NSString *t = FTText(FTGet(i, @"lineItemRenderer.text"));
            if (t) [parts addObject:t];
        }
        p.subtitle = FTJoin(parts);
    } else {
        p.title = FTText(FTGet(FTFind(FTFind(json, @"leftColumn"), @"entityMetadataRenderer"), @"title"));
    }
    return p;
}

- (void)merge {
    FTShelf *all = [[FTShelf alloc] init];
    NSMutableSet *known = [NSMutableSet set];
    for (FTShelf *s in _shelves) {
        if (!_continuation) self.continuation = s.continuation;
        for (FTItem *i in s.items) if (![known containsObject:i.itemId]) { [known addObject:i.itemId]; [all.items addObject:i]; }
    }
    [_shelves removeAllObjects];
    if ([all.items count]) [_shelves addObject:all];
}

- (void)append:(FTPage *)next {
    NSMutableSet *known = [NSMutableSet set];
    for (FTShelf *s in _shelves) for (FTItem *i in s.items) [known addObject:i.itemId];
    BOOL added = NO;
    for (FTShelf *s in next.shelves) {
        if ([s.title length] || ![_shelves count]) { [_shelves addObject:s]; added = YES; continue; }
        FTShelf *last = [_shelves lastObject];
        for (FTItem *i in s.items) if (![known containsObject:i.itemId]) { [last.items addObject:i]; added = YES; }
    }
    // The list of playlists never says that it is over: it gives the same ones out again.
    self.continuation = added || ![next.shelves count] ? next.continuation : nil;
}
@end

@implementation FTAccountList
+ (NSArray *)playlistsWithJSON:(id)json {
    id all = FTGet(FTFind(json, @"addToPlaylistRenderer"), @"playlists");
    if (![all isKindOfClass:[NSArray class]]) return nil;
    NSMutableArray *out = [NSMutableArray array];
    for (id v in all) {
        id r = FTGet(v, @"playlistAddToOptionRenderer");
        FTAccountList *p = [[FTAccountList alloc] init];
        p.playlistId = FTGetString(r, @"playlistId");
        p.title = FTText(FTGet(r, @"title"));
        p.contains = [FTGetString(r, @"containsSelectedVideos") isEqualToString:@"ALL"];
        if (p.playlistId && p.title) [out addObject:p];
    }
    return out;
}
@end

@implementation FTChapter
// The same place also holds the curve of the moments watched most.
+ (NSArray *)chaptersWithJSON:(id)json {
    id updates = FTGet(json, @"frameworkUpdates.entityBatchUpdate.mutations");
    if (![updates isKindOfClass:[NSArray class]]) return nil;
    for (id u in updates) {
        id list = FTGet(u, @"payload.macroMarkersListEntity.markersList"), marks = FTGet(list, @"markers");
        if (![FTGetString(list, @"markerType") isEqualToString:@"MARKER_TYPE_CHAPTERS"] || ![marks isKindOfClass:[NSArray class]]) continue;
        NSMutableArray *out = [NSMutableArray array];
        for (id m in marks) {
            FTChapter *c = [[FTChapter alloc] init];
            c.start = [FTGetString(m, @"startMillis") doubleValue] / 1000;
            c.title = FTText(FTGet(m, @"title"));
            if (c.title && (![out count] || c.start > [(FTChapter *)[out lastObject] start])) [out addObject:c];
        }
        return [out count] > 1 ? out : nil;
    }
    return nil;
}
@end

@implementation FTWatchInfo
+ (FTWatchInfo *)infoWithJSON:(id)json {
    FTWatchInfo *w = [[FTWatchInfo alloc] init];
    id results = FTGet(json, @"contents.singleColumnWatchNextResults");
    id m = FTFind(FTGet(results, @"results"), @"videoMetadataRenderer");
    id owner = FTFind(m, @"videoOwnerRenderer");
    w.title = FTText(FTGet(m, @"title"));
    w.date = FTText(FTGet(m, @"dateText")) ?: FTText(FTGet(m, @"publishedTimeText"));
    w.views = FTText(FTGet(m, @"viewCount.videoViewCountRenderer.viewCount"));
    id body = FTFind(json, @"expandableVideoDescriptionBodyRenderer");
    w.details = FTText(FTGet(body, @"descriptionBodyText")) ?: FTText(FTGet(m, @"description"));
    w.channel = FTText(FTGet(owner, @"title"));
    w.channelId = FTGetString(owner, @"navigationEndpoint.browseEndpoint.browseId");
    w.subscribers = FTText(FTGet(owner, @"subscriberCountText"));
    w.avatar = FTFixURL(FTGetString(owner, @"thumbnail.thumbnails.1.url") ?: FTGetString(owner, @"thumbnail.thumbnails.0.url"));
    w.subscribed = [FTGet(FTFind(owner, @"subscribeButtonRenderer"), @"subscribed") boolValue];
    id like = FTFind(FTGet(results, @"results"), @"likeStatus") ?: FTFind(json, @"likeStatus");
    w.likeStatus = [like isKindOfClass:[NSString class]] ? like : nil;
    w.likes = FTText(FTFind(FTGet(results, @"results"), @"likeCountText"));

    FTPage *page = [FTPage pageWithJSON:FTGet(results, @"pivot")];
    NSMutableArray *related = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (FTShelf *s in page.shelves) for (FTItem *i in s.items) {
        if (i.kind != FTItemVideo || [seen containsObject:i.itemId]) continue;
        [seen addObject:i.itemId];
        [related addObject:i];
    }
    w.related = related;
    w.chapters = [FTChapter chaptersWithJSON:json];

    id panels = FTGet(json, @"engagementPanels");
    if ([panels isKindOfClass:[NSArray class]]) for (id p in panels) {
        id panel = FTGet(p, @"engagementPanelSectionListRenderer");
        if (![FTGetString(panel, @"panelIdentifier") isEqualToString:@"comment-item-section"]) continue;
        w.commentCount = FTText(FTGet(panel, @"header.engagementPanelTitleHeaderRenderer.contextualInfo"));
        w.commentsToken = FTGetString(FTFind(FTGet(panel, @"content"), @"reloadContinuationData"), @"continuation");
    }
    return w;
}
@end

@implementation FTComment
+ (FTComment *)commentWithJSON:(id)c {
    FTComment *r = [[FTComment alloc] init];
    r.commentId = FTGetString(c, @"commentId");
    r.author = FTText(FTGet(c, @"authorText")) ?: @"";
    r.text = [FTText(FTGet(c, @"contentText")) stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    r.date = FTText(FTGet(c, @"publishedTimeText")) ?: @"";
    r.avatar = FTFixURL(FTGetString(c, @"authorThumbnail.thumbnails.0.url"));
    r.likes = FTText(FTGet(c, @"voteCount"));
    if ([r.likes isEqualToString:@"0"]) r.likes = nil;
    r.replyCount = FTText(FTGet(c, @"repliesCount")) ?: FTGetString(c, @"replyCount");
    if ([r.replyCount length] && ![r.replyCount isEqualToString:@"0"])
        r.repliesToken = FTGetString(FTFind(FTGet(c, @"detailViewEndpoint"), @"reloadContinuationData"), @"continuation");
    return r.commentId ? r : nil;
}
+ (NSArray *)commentsWithJSON:(id)json next:(NSString **)next {
    id section = FTGet(json, @"continuationContents.itemSectionContinuation");
    if (!section) return nil;
    NSMutableArray *out = [NSMutableArray array];
    id list = FTGet(section, @"contents");
    if ([list isKindOfClass:[NSArray class]]) for (id v in list) {
        FTComment *c = [self commentWithJSON:FTGet(v, @"commentThreadRenderer.comment.commentRenderer") ?: FTGet(v, @"commentRenderer")];
        if (c) [out addObject:c];
    }
    *next = FTContinuation(section);
    return out;
}
@end

@implementation FTStream
@end
