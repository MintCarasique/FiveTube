#import "FTAPI.h"
#import "FTAuth.h"
#import "FTCore.h"
#import "FTNet.h"
#import "FTProxy.h"
#import "FTSolver.h"

NSString *const FTUserAgentTV = @"Mozilla/5.0 (Linux armeabi-v7a; Android 7.1.2; Fire OS 6.0) Cobalt/22.lts.3.306369-gold (unlike Gecko) v8/8.8.278.8-jit gles Starboard/13, Amazon_ATV_mediatek8695_2019/NS6294 (Amazon, AFTMM, Wireless) com.amazon.firetv.youtube/22.3.r2.v66.0";
NSString *const FTUserAgentPlayer = @"Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15";
static NSString *const kUserAgentTVOld = @"Mozilla/5.0 (DirectFB; Linux x86_64) Cobalt/4.13031-qa (unlike Gecko) Starboard/1";

typedef enum { FTClientTV, FTClientTVOld, FTClientPlayer } FTClient;

@implementation FTAPI

static void FTMain(dispatch_block_t b) { dispatch_async(dispatch_get_main_queue(), b); }

+ (NSString *)language {
    NSArray *l = [NSLocale preferredLanguages];
    return [l count] ? [[[l objectAtIndex:0] componentsSeparatedByString:@"-"] objectAtIndex:0] : @"ru";
}

+ (NSDictionary *)context:(FTClient)client visitor:(NSString *)visitor {
    NSMutableDictionary *c;
    if (client == FTClientPlayer) {
        c = [NSMutableDictionary dictionaryWithObjectsAndKeys:@"VISIONOS", @"clientName", @"1.02", @"clientVersion", @"Apple", @"deviceMake",
             @"RealityDevice17,1", @"deviceModel", @"visionOS", @"osName", @"26.5.23O471", @"osVersion", nil];
    } else {
        c = [NSMutableDictionary dictionaryWithObjectsAndKeys:@"TVHTML5", @"clientName",
             client == FTClientTV ? @"7.20260901.15.00" : @"5.20260901", @"clientVersion", nil];
        if (client == FTClientTV) {
            [c setObject:[NSDictionary dictionaryWithObjectsAndKeys:@"TV_APP_QUALITY_FULL_ANIMATION", @"appQuality",
                          (id)kCFBooleanTrue, @"zylonLeftNav", nil] forKey:@"tvAppInfo"];
            [c setObject:(id)kCFBooleanFalse forKey:@"webpSupport"];
        }
    }
    [c setObject:[self language] forKey:@"hl"];
    [c setObject:[[NSLocale currentLocale] objectForKey:NSLocaleCountryCode] ?: @"US" forKey:@"gl"];
    [c setObject:[NSNumber numberWithInteger:[[NSTimeZone localTimeZone] secondsFromGMT] / 60] forKey:@"utcOffsetMinutes"];
    if (visitor) [c setObject:visitor forKey:@"visitorData"];
    return [NSDictionary dictionaryWithObject:c forKey:@"client"];
}

// Blocks run on a background queue.
+ (void)post:(NSString *)endpoint client:(FTClient)client body:(NSDictionary *)body mask:(NSString *)mask auth:(NSString *)auth
     visitor:(NSString *)visitor completion:(void (^)(id json, NSInteger status, NSError *error))block {
    NSMutableDictionary *full = [NSMutableDictionary dictionaryWithDictionary:body];
    [full setObject:[self context:client visitor:visitor] forKey:@"context"];
    NSString *url = [NSString stringWithFormat:@"https://www.youtube.com/youtubei/v1/%@?prettyPrint=false", endpoint];
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    [r setHTTPMethod:@"POST"];
    [r setTimeoutInterval:30];
    [r setHTTPBody:[NSJSONSerialization dataWithJSONObject:full options:0 error:NULL]];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [r setValue:client == FTClientPlayer ? FTUserAgentPlayer : client == FTClientTV ? FTUserAgentTV : kUserAgentTVOld forHTTPHeaderField:@"User-Agent"];
    // The server drops everything outside the mask. It keeps answers small enough for 256 MB of RAM.
    if (mask) [r setValue:mask forHTTPHeaderField:@"X-Goog-FieldMask"];
    if (auth) [r setValue:auth forHTTPHeaderField:@"Authorization"];
    if (visitor) [r setValue:visitor forHTTPHeaderField:@"X-Goog-Visitor-Id"];
    [r setHTTPShouldHandleCookies:NO];
    [FTNet send:r completion:^(NSData *d, NSInteger status, NSError *e) {
        id j = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:NULL] : nil;
        if (!e && (status != 200 || !j)) e = FTError([NSString stringWithFormat:FTStr(@"YouTube did not accept the request (error %d). Try again later."), (int)status]);
        block(status == 200 ? j : nil, status, e);
    }];
}

// TV client request, signed when the user is signed in. Retries once when the token was refused.
+ (void)tv:(NSString *)endpoint body:(NSDictionary *)body mask:(NSString *)mask completion:(void (^)(id json, NSError *error))block {
    [self tv:endpoint client:FTClientTV body:body mask:mask visitor:nil completion:block];
}

+ (void)tv:(NSString *)endpoint client:(FTClient)client body:(NSDictionary *)body mask:(NSString *)mask visitor:(NSString *)visitor completion:(void (^)(id json, NSError *error))block {
    [[FTAuth shared] withHeader:^(NSString *header) {
        [self post:endpoint client:client body:body mask:mask auth:header visitor:header ? nil : visitor completion:^(id j, NSInteger status, NSError *e) {
            if (status != 401 || !header) { block(j, e); return; }
            [[FTAuth shared] invalidateHeader];
            [[FTAuth shared] withHeader:^(NSString *fresh) {
                [self post:endpoint client:client body:body mask:mask auth:fresh visitor:nil completion:^(id j2, NSInteger s2, NSError *e2) { block(j2, e2); }];
            }];
        }];
    }];
}

+ (void)page:(NSString *)endpoint body:(NSDictionary *)body mask:(NSString *)mask visitor:(NSString *)visitor completion:(void (^)(FTPage *, NSError *))block {
    [self tv:endpoint client:FTClientTV body:body mask:mask visitor:visitor completion:^(id j, NSError *e) {
        FTPage *p = j ? [FTPage pageWithJSON:j] : nil;
        if ([endpoint isEqualToString:@"search"]) [p merge];
        FTMain(^{ block(p, e); });
    }];
}

+ (void)browse:(NSString *)browseId completion:(void (^)(FTPage *, NSError *))block {
    NSString *mask = nil;
    if ([browseId hasPrefix:@"UC"]) {
        // Channel pages weigh over a megabyte without a mask.
        NSString *root = @"contents.tvBrowseRenderer.content.tvSurfaceContentRenderer.";
        NSString *shelf = [root stringByAppendingString:@"content.sectionListRenderer.contents.shelfRenderer."];
        mask = [NSString stringWithFormat:@"%@header.channelHeaderRenderer(title,subtitle,avatar),%@headerRenderer,"
                @"%@content.horizontalListRenderer.items.tileRenderer(contentId,contentType,metadata,header,onSelectCommand.reelWatchEndpoint.videoId),"
                @"%@content.sectionListRenderer.continuations", root, shelf, shelf, root];
    }
    [self page:@"browse" body:[NSDictionary dictionaryWithObject:browseId forKey:@"browseId"] mask:mask visitor:nil completion:block];
}

+ (void)search:(NSString *)query filter:(NSString *)filter completion:(void (^)(FTPage *, NSError *))block {
    [self page:@"search" body:[NSDictionary dictionaryWithObjectsAndKeys:query, @"query", filter, @"params", nil] mask:nil visitor:nil completion:block];
}

// Without an account YouTube goes on only for the visitor it gave the beginning to.
+ (void)more:(NSString *)continuation visitor:(NSString *)visitor search:(BOOL)search completion:(void (^)(FTPage *, NSError *))block {
    [self page:search ? @"search" : @"browse" body:[NSDictionary dictionaryWithObject:continuation forKey:@"continuation"] mask:nil visitor:visitor completion:block];
}

+ (void)shorts:(NSString *)continuation visitor:(NSString *)visitor completion:(void (^)(NSArray *, NSString *, NSString *, NSError *))block {
    // The constant asks for a new row of Shorts that begins with any of them.
    [self tv:@"reel/reel_watch_sequence" client:FTClientTV body:[NSDictionary dictionaryWithObject:continuation ?: @"CA8%3D" forKey:@"sequenceParams"]
        mask:@"entries.command.reelWatchEndpoint.videoId,continuation,responseContext.visitorData" visitor:visitor completion:^(id j, NSError *e) {
        NSMutableArray *ids = [NSMutableArray array];
        id entries = FTGet(j, @"entries");
        if ([entries isKindOfClass:[NSArray class]]) for (id x in entries) {
            NSString *i = FTGetString(x, @"command.reelWatchEndpoint.videoId");
            if (i) [ids addObject:i];
        }
        NSString *next = FTGetString(j, @"continuation"), *who = FTGetString(j, @"responseContext.visitorData") ?: visitor;
        FTMain(^{ block(ids, next, who, e); });
    }];
}

+ (void)suggest:(NSString *)query completion:(void (^)(NSArray *))block {
    NSString *u = [NSString stringWithFormat:@"https://suggestqueries.google.com/complete/search?client=firefox&ds=yt&oe=utf-8&hl=%@&q=%@", [self language], FTEscape(query)];
    [FTNet send:[NSURLRequest requestWithURL:[NSURL URLWithString:u]] completion:^(NSData *d, NSInteger status, NSError *e) {
        id words = d ? FTGet([NSJSONSerialization JSONObjectWithData:d options:0 error:NULL], @"1") : nil;
        FTMain(^{ block([words isKindOfClass:[NSArray class]] ? words : [NSArray array]); });
    }];
}

+ (void)watchInfo:(NSString *)videoId related:(BOOL)related completion:(void (^)(FTWatchInfo *, NSError *))block {
    [self tv:@"next" body:[NSDictionary dictionaryWithObject:videoId forKey:@"videoId"]
        mask:related ? nil : @"contents.singleColumnWatchNextResults.results,engagementPanels" completion:^(id j, NSError *e) {
        FTWatchInfo *w = j ? [FTWatchInfo infoWithJSON:j] : nil;
        FTMain(^{ block(w, e); });
    }];
}

+ (void)comments:(NSString *)token completion:(void (^)(NSArray *, NSString *, NSError *))block {
    NSString *common = @"commentId,authorText,authorThumbnail,contentText,publishedTimeText,voteCount";
    NSString *mask = [NSString stringWithFormat:@"continuationContents.itemSectionContinuation(contents(commentThreadRenderer.comment.commentRenderer(%@,replyCount,repliesCount,"
                      @"detailViewEndpoint),commentRenderer(%@)),continuations)", common, common];
    [self tv:@"next" body:[NSDictionary dictionaryWithObject:token forKey:@"continuation"] mask:mask completion:^(id j, NSError *e) {
        NSString *next = nil;
        NSArray *list = j ? [FTComment commentsWithJSON:j next:&next] : nil;
        FTMain(^{ block(list, next, list ? nil : e ?: FTError(FTStr(@"YouTube did not send the comments."))); });
    }];
}

#pragma mark Player

// An anonymous session id. YouTube refuses to play without one.
+ (void)visitor:(void (^)(NSString *))block {
    static NSString *cached;
    @synchronized(self) { if (cached) { NSString *v = cached; dispatch_async(dispatch_get_global_queue(0, 0), ^{ block(v); }); return; } }
    [self post:@"visitor_id" client:FTClientPlayer body:[NSDictionary dictionary] mask:nil auth:nil visitor:nil completion:^(id j, NSInteger s, NSError *e) {
        NSString *v = FTGetString(j, @"responseContext.visitorData");
        @synchronized(self) { if (v) cached = v; }
        block(v);
    }];
}

+ (NSDictionary *)playerBody:(NSString *)videoId {
    return [NSDictionary dictionaryWithObjectsAndKeys:videoId, @"videoId", (id)kCFBooleanTrue, @"contentCheckOk", (id)kCFBooleanTrue, @"racyCheckOk", nil];
}

+ (FTStream *)streamWithJSON:(id)j {
    FTStream *s = [[FTStream alloc] init];
    s.hls = FTGetString(j, @"streamingData.hlsManifestUrl");
    s.title = FTGetString(j, @"videoDetails.title");
    s.author = FTGetString(j, @"videoDetails.author");
    s.channelId = FTGetString(j, @"videoDetails.channelId");
    s.length = [FTGetString(j, @"videoDetails.lengthSeconds") doubleValue];
    s.live = [FTGet(j, @"videoDetails.isLive") boolValue];
    NSMutableArray *caps = [NSMutableArray array];
    id tracks = FTGet(j, @"captions.playerCaptionsTracklistRenderer.captionTracks");
    if ([tracks isKindOfClass:[NSArray class]]) for (id t in tracks) {
        NSString *url = FTGetString(t, @"baseUrl"), *name = FTText(FTGet(t, @"name")) ?: FTGetString(t, @"languageCode");
        if (url && name) [caps addObject:[NSDictionary dictionaryWithObjectsAndKeys:url, @"url", name, @"name", FTGetString(t, @"languageCode") ?: name, @"language", nil]];
    }
    s.captions = caps;
    return s;
}

static NSError *FTNoStream(id j) {
    NSError *e = FTError(FTGetString(j, @"playabilityStatus.reason") ?: FTStr(@"This video has no stream that plays on iOS 5."));
    // Signing in may help; anything else is about this video alone.
    BOOL login = [FTGetString(j, @"playabilityStatus.status") isEqualToString:@"LOGIN_REQUIRED"];
    return login ? e : [NSError errorWithDomain:e.domain code:FTErrorNoVideo userInfo:e.userInfo];
}

+ (void)stream:(NSString *)videoId preparing:(dispatch_block_t)preparing completion:(void (^)(FTStream *, NSError *))block {
    [self visitor:^(NSString *visitor) {
        [self post:@"player" client:FTClientPlayer body:[self playerBody:videoId] mask:@"playabilityStatus(status,reason),streamingData.hlsManifestUrl,videoDetails,captions.playerCaptionsTracklistRenderer.captionTracks"
              auth:nil visitor:visitor completion:^(id j, NSInteger status, NSError *e) {
            FTStream *s = j ? [self streamWithJSON:j] : nil;
            if (s && !s.hls && [FTAuth shared].signedIn && [FTGetString(j, @"playabilityStatus.status") isEqualToString:@"LOGIN_REQUIRED"]) {
                // Age-restricted and private videos. This client cannot sign in, so ask as a TV.
                [self accountStream:videoId newer:NO preparing:preparing completion:block];
                return;
            }
            FTMain(^{ block(s.hls ? s : nil, s ? FTNoStream(j) : e); });
        }];
    }];
}

// With the account YouTube gives plain files, whose addresses FTSolver has to complete.
// A refusal can mean that the player we have is too old: then it is replaced once.
+ (void)accountStream:(NSString *)videoId newer:(BOOL)newer preparing:(dispatch_block_t)preparing completion:(void (^)(FTStream *, NSError *))block {
    [[FTSolver shared] ready:newer preparing:^{ FTMain(preparing); } completion:^(NSNumber *timestamp) {
        if (!timestamp) { FTMain(^{ block(nil, FTError(FTStr(@"YouTube does not give this video to the iPad now. Try again later."))); }); return; }
        NSMutableDictionary *body = [NSMutableDictionary dictionaryWithDictionary:[self playerBody:videoId]];
        [body setObject:[NSDictionary dictionaryWithObject:[NSDictionary dictionaryWithObjectsAndKeys:timestamp, @"signatureTimestamp", @"HTML5_PREF_WANTS", @"html5Preference", nil]
                                                    forKey:@"contentPlaybackContext"] forKey:@"playbackContext"];
        [self tv:@"player" client:FTClientTVOld body:body
            mask:@"playabilityStatus(status,reason),streamingData(hlsManifestUrl,formats(itag,url,signatureCipher,height),adaptiveFormats(itag,url,signatureCipher,mimeType,width,height,fps,bitrate,indexRange,isDrc,audioTrack(id,displayName,audioIsDefault))),videoDetails,captions.playerCaptionsTracklistRenderer.captionTracks"
      visitor:nil completion:^(id j, NSError *e) {
            if (!j) { FTMain(^{ block(nil, e); }); return; }
            FTStream *s = [self streamWithJSON:j];
            if (s.hls) { FTMain(^{ block(s, nil); }); return; }
            BOOL playable = [FTGetString(j, @"playabilityStatus.status") isEqualToString:@"OK"];
            NSArray *parts = [self partsWithJSON:j];
            [self check:[[parts lastObject] objectForKey:@"address"] until:[NSDate timeIntervalSinceReferenceDate] + 10 completion:^(BOOL partsOpen) {
                if (partsOpen) { s.parts = parts; FTMain(^{ block(s, nil); }); return; }
                // Format 18 is one file: H.264 with sound, 360 lines.
                id format = nil, formats = FTGet(j, @"streamingData.formats");
                if ([formats isKindOfClass:[NSArray class]]) for (id f in formats) if ([FTGetString(f, @"itag") intValue] == 18) format = f;
                s.file = format ? [[FTSolver shared] addressOf:format] : nil;
                s.fileHeight = [FTGetString(format, @"height") intValue] ?: 360;
                [self check:s.file until:[NSDate timeIntervalSinceReferenceDate] + (parts ? 0 : 10) completion:^(BOOL opens) {
                    if (opens) { FTMain(^{ block(s, nil); }); return; }
                    // A refusal that needs the user (age, payment) is final.
                    BOOL login = [FTGetString(j, @"playabilityStatus.status") isEqualToString:@"LOGIN_REQUIRED"];
                    if (!newer && !login) {
                        [self accountStream:videoId newer:YES preparing:preparing completion:^(FTStream *s2, NSError *e2) { block(s2, s2 || playable ? e2 : FTNoStream(j)); }];
                        return;
                    }
                    FTMain(^{ block(nil, FTNoStream(j)); });
                }];
            }];
        }];
    }];
}

// Separate picture and sound that this iPad plays, for openParts: of FTProxy. The original sound is the last one.
+ (NSArray *)partsWithJSON:(id)j {
    id formats = FTGet(j, @"streamingData.adaptiveFormats"), sound = nil;
    NSMutableArray *dubs = [NSMutableArray array];
    if (![formats isKindOfClass:[NSArray class]]) return nil;
    NSMutableArray *chosen = [NSMutableArray array], *parts = [NSMutableArray array];
    for (id f in formats) {
        NSString *type = FTGetString(f, @"mimeType");
        if ([FTGetString(f, @"itag") intValue] == 140 && ![FTGet(f, @"isDrc") boolValue]) {
            // Dubbed videos have a sound for each language.
            if (!sound || [FTGet(f, @"audioTrack.audioIsDefault") boolValue]) sound = f;
            if (FTGetString(f, @"audioTrack.id")) [dubs addObject:f];
        } else if ([type rangeOfString:@"avc1"].length &&
                   [FTProxy canPlayWidth:[FTGetString(f, @"width") intValue] height:[FTGetString(f, @"height") intValue] fps:[FTGetString(f, @"fps") doubleValue]]) {
            [chosen addObject:f];
        }
    }
    if (!sound || ![chosen count]) return nil;
    // The same language can be listed twice.
    NSMutableSet *known = [NSMutableSet setWithObject:FTGetString(sound, @"audioTrack.id") ?: @""];
    for (id f in [NSArray arrayWithArray:dubs]) {
        NSString *identity = FTGetString(f, @"audioTrack.id");
        if ([known containsObject:identity]) [dubs removeObject:f]; else [known addObject:identity];
    }
    [chosen addObjectsFromArray:dubs];
    [chosen addObject:sound];
    for (id f in chosen) {
        NSArray *type = [FTGetString(f, @"mimeType") componentsSeparatedByString:@"\""];       // video/mp4; codecs="..."
        long long index = [FTGetString(f, @"indexRange.end") longLongValue];
        BOOL dub = [dubs containsObject:f];
        NSString *address = index && [type count] > 1 && !dub ? [[FTSolver shared] addressOf:f] : nil;
        if (!address && !dub) { if (f == sound) return nil; continue; }
        if (dub && (!index || [type count] < 2)) continue;
        NSMutableDictionary *part = [NSMutableDictionary dictionaryWithObjectsAndKeys:dub ? f : address, dub ? @"format" : @"address", [type objectAtIndex:1], @"codecs",
                          [NSNumber numberWithInt:[FTGetString(f, @"width") intValue]], @"width", [NSNumber numberWithInt:[FTGetString(f, @"height") intValue]], @"height",
                          [NSNumber numberWithInt:[FTGetString(f, @"bitrate") intValue]], @"bitrate", [NSNumber numberWithLongLong:index + 1], @"index", nil];
        if (dub || f == sound) {
            NSString *identity = FTGetString(f, @"audioTrack.id") ?: @"";       // en-US.4
            [part setObject:identity forKey:@"id"];
            [part setObject:[[identity componentsSeparatedByString:@"."] objectAtIndex:0] forKey:@"language"];
            [part setObject:FTGetString(f, @"audioTrack.displayName") ?: @"" forKey:@"name"];
            [part setObject:[NSNumber numberWithBool:f == sound] forKey:@"original"];
        }
        [parts addObject:part];
    }
    return [parts count] > 1 ? parts : nil;
}

// YouTube keeps some videos closed for the first seconds, the time its advertising would take. Waits for that.
+ (void)check:(NSString *)url until:(NSTimeInterval)deadline completion:(void (^)(BOOL opens))block {
    if (!url) { block(NO); return; }
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    [r setValue:FTUserAgentPlayer forHTTPHeaderField:@"User-Agent"];
    [r setValue:@"bytes=0-1" forHTTPHeaderField:@"Range"];
    [FTNet send:r completion:^(NSData *d, NSInteger status, NSError *e) {
        if (status == 403 && !e && [NSDate timeIntervalSinceReferenceDate] < deadline) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_global_queue(0, 0), ^{ [self check:url until:deadline completion:block]; });
            return;
        }
        // A failed connection is not a refusal: the player reports it itself.
        block(e || status < 400);
    }];
}

+ (void)captions:(NSString *)url completion:(void (^)(NSArray *))block {
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[url stringByAppendingString:@"&fmt=json3"]]];
    [r setValue:FTUserAgentPlayer forHTTPHeaderField:@"User-Agent"];
    [FTNet send:r completion:^(NSData *d, NSInteger status, NSError *e) {
        id events = d ? FTGet([NSJSONSerialization JSONObjectWithData:d options:0 error:NULL], @"events") : nil;
        NSMutableArray *cues = [NSMutableArray array];
        if ([events isKindOfClass:[NSArray class]]) for (id ev in events) {
            NSMutableString *text = [NSMutableString string];
            id segs = FTGet(ev, @"segs");
            if ([segs isKindOfClass:[NSArray class]]) for (id seg in segs) [text appendString:FTGetString(seg, @"utf8") ?: @""];
            NSString *t = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (![t length]) continue;
            double start = [FTGetString(ev, @"tStartMs") doubleValue] / 1000, len = [FTGetString(ev, @"dDurationMs") doubleValue] / 1000;
            [cues addObject:[NSDictionary dictionaryWithObjectsAndKeys:[NSNumber numberWithDouble:start], @"s",
                             [NSNumber numberWithDouble:start + len], @"e", t, @"t", nil]];
        }
        FTMain(^{ block(cues); });
    }];
}

#pragma mark Account

+ (void)account:(void (^)(NSString *, NSString *))block {
    NSDictionary *mask = [NSDictionary dictionaryWithObjectsAndKeys:(id)kCFBooleanTrue, @"returnOwner", (id)kCFBooleanTrue, @"returnBrandAccounts", nil];
    [self tv:@"account/accounts_list" body:[NSDictionary dictionaryWithObject:mask forKey:@"accountReadMask"] mask:nil completion:^(id j, NSError *e) {
        NSString *name = FTText(FTFind(j, @"accountName")), *photo = FTFixURL(FTGetString(FTFind(j, @"accountPhoto"), @"thumbnails.0.url"));
        FTMain(^{ block(name, photo); });
    }];
}

+ (void)rate:(NSString *)action video:(NSString *)videoId completion:(void (^)(NSError *))block {
    [self tv:[@"like/" stringByAppendingString:action]
        body:[NSDictionary dictionaryWithObject:[NSDictionary dictionaryWithObject:videoId forKey:@"videoId"] forKey:@"target"]
        mask:nil completion:^(id j, NSError *e) { FTMain(^{ block(e); }); }];
}

+ (void)setSubscribed:(BOOL)on channel:(NSString *)channelId completion:(void (^)(NSError *))block {
    [self tv:on ? @"subscription/subscribe" : @"subscription/unsubscribe"
        body:[NSDictionary dictionaryWithObject:[NSArray arrayWithObject:channelId] forKey:@"channelIds"]
        mask:nil completion:^(id j, NSError *e) { FTMain(^{ block(e); }); }];
}

// YouTube goes on telling the old state for a while after a change. Main queue only.
static NSMutableDictionary *changes;        // "playlist video" -> the time of the change, below zero when the video was taken out
static void FTRecall(NSArray *playlists, NSString *videoId) {
    for (FTAccountList *p in playlists) {
        double t = [[changes objectForKey:[NSString stringWithFormat:@"%@ %@", p.playlistId, videoId]] doubleValue];
        if (t != 0 && fabs(CFAbsoluteTimeGetCurrent() - fabs(t)) < 600) p.contains = t > 0;
    }
}
static void FTRemember(NSString *playlistId, NSString *videoId, BOOL on) {
    if (!changes) changes = [[NSMutableDictionary alloc] init];
    double now = CFAbsoluteTimeGetCurrent();
    [changes setObject:[NSNumber numberWithDouble:on ? now : -now] forKey:[NSString stringWithFormat:@"%@ %@", playlistId, videoId]];
}

+ (void)playlistsFor:(NSString *)videoId completion:(void (^)(NSArray *, NSError *))block {
    [self tv:@"playlist/get_add_to_playlist" body:[NSDictionary dictionaryWithObject:[NSArray arrayWithObject:videoId] forKey:@"videoIds"]
        mask:nil completion:^(id j, NSError *e) { NSArray *all = [FTAccountList playlistsWithJSON:j]; FTMain(^{ FTRecall(all, videoId); block(all, e); }); }];
}

+ (void)setVideo:(NSString *)videoId in:(BOOL)on playlist:(NSString *)playlistId completion:(void (^)(NSError *))block {
    NSDictionary *action = [NSDictionary dictionaryWithObjectsAndKeys:on ? @"ACTION_ADD_VIDEO" : @"ACTION_REMOVE_VIDEO_BY_VIDEO_ID", @"action", videoId, on ? @"addedVideoId" : @"removedVideoId", nil];
    [self tv:@"browse/edit_playlist" body:[NSDictionary dictionaryWithObjectsAndKeys:playlistId, @"playlistId", [NSArray arrayWithObject:action], @"actions", nil] mask:nil completion:^(id j, NSError *e) {
        // A refusal comes as an answer without an error.
        if (!e && ![FTGetString(j, @"status") isEqualToString:@"STATUS_SUCCEEDED"]) e = FTError(FTStr(@"YouTube did not accept the change. Try again later."));
        FTMain(^{ if (!e) FTRemember(playlistId, videoId, on); block(e); });
    }];
}

+ (void)trackingFor:(NSString *)videoId completion:(void (^)(NSString *, NSString *))block {
    [[FTAuth shared] withHeader:^(NSString *header) {
        if (!header) return;
        [self post:@"player" client:FTClientTVOld body:[self playerBody:videoId] mask:@"playbackTracking" auth:header visitor:nil completion:^(id j, NSInteger s, NSError *e) {
            NSString *p = FTGetString(j, @"playbackTracking.videostatsPlaybackUrl.baseUrl");
            NSString *w = FTGetString(j, @"playbackTracking.videostatsWatchtimeUrl.baseUrl");
            if (p && w) FTMain(^{ block(p, w); });
        }];
    }];
}

+ (void)ping:(NSString *)url {
    [[FTAuth shared] withHeader:^(NSString *header) {
        NSURL *u = [NSURL URLWithString:url];
        // The account token goes to YouTube only.
        if (!header || ![[u host] hasSuffix:@".youtube.com"] || ![[u scheme] isEqualToString:@"https"]) return;
        NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:u];
        [r setValue:header forHTTPHeaderField:@"Authorization"];
        [r setValue:kUserAgentTVOld forHTTPHeaderField:@"User-Agent"];
        [FTNet send:r completion:^(NSData *d, NSInteger s, NSError *e) { if (s >= 400 || e) NSLog(@"FiveTube: history ping %d %@", (int)s, e); }];
    }];
}
@end
