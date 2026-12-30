#import "FTProxy.h"
#import "FTAPI.h"
#import "FTCore.h"
#import "FTNet.h"
#import "FTSolver.h"
#import "remux.h"
#import <arpa/inet.h>
#import <sys/socket.h>
#import <sys/time.h>
#import <unistd.h>

@interface FTVariant : NSObject {
@public
    int height, bandwidth;
    double fps;
    NSString *codecs, *resolution, *url, *audio;
}
@end
@implementation FTVariant
@end

// One media playlist: remote address and the segments seen in it.
@interface FTPlaylist : NSObject {
@public
    NSString *url, *prefix, *ext;
    NSDictionary *format;            // gives the url when it is first needed: solving takes the A4 a while
    NSMutableDictionary *segments;   // sequence number -> address without the common prefix
    // For an MP4 file, whose parts are converted into segments:
    long long index;                 // where its index ends, 0 for a real playlist
    Track *track;
    double lap;                      // after so many seconds it begins again
}
@end
@implementation FTPlaylist
- (void)dealloc { TrackClose(track); }
@end

// Streams one remote file into a socket. Lives on the thread of that socket.
@interface FTPipe : NSObject {
@public
    int fd;
    BOOL done, started, failed;
    long long sent;                  // of the body
    NSString *type;
    Remux *remux;                    // converts the file on its way, or NULL
}
@end

static BOOL FTWrite(int fd, const void *bytes, size_t len) {
    const char *p = bytes;
    while (len) {
        ssize_t n = send(fd, p, len, 0);
        if (n <= 0) return NO;
        p += n;
        len -= (size_t)n;
    }
    return YES;
}

static BOOL FTWriteString(int fd, NSString *s) {
    NSData *d = [s dataUsingEncoding:NSUTF8StringEncoding];
    return FTWrite(fd, [d bytes], [d length]);
}

// The size after conversion is not known in advance, so it goes in chunks.
static int FTWriteChunk(void *context, const void *bytes, size_t len) {
    int fd = *(int *)context;
    char size[16];
    snprintf(size, sizeof size, "%lx\r\n", (unsigned long)len);
    return FTWrite(fd, size, strlen(size)) && FTWrite(fd, bytes, len) && FTWrite(fd, "\r\n", 2);
}

@implementation FTPipe
- (void)connection:(NSURLConnection *)c willSendRequestForAuthenticationChallenge:(NSURLAuthenticationChallenge *)ch { [FTNet answerChallenge:ch]; }
- (NSCachedURLResponse *)connection:(NSURLConnection *)c willCacheResponse:(NSCachedURLResponse *)r { return nil; }
- (void)connection:(NSURLConnection *)c didReceiveResponse:(NSURLResponse *)response {
    NSHTTPURLResponse *r = (NSHTTPURLResponse *)response;
    NSInteger status = [r statusCode];
    if (status >= 400) { failed = YES; done = YES; [c cancel]; NSLog(@"FiveTube: segment %d", (int)status); return; }
    if (started) {
        // Going on after a lost connection: the player already has the headers.
        if (status != 206) { failed = YES; done = YES; [c cancel]; }
        return;
    }
    if (remux) {
        started = YES;
        if (status != 206 || !FTWriteString(fd, [NSString stringWithFormat:@"HTTP/1.1 200 OK\r\nContent-Type: %@\r\nConnection: close\r\nTransfer-Encoding: chunked\r\n\r\n", type])) { done = YES; [c cancel]; }
        return;
    }
    NSMutableString *h = [NSMutableString stringWithFormat:@"HTTP/1.1 %d %@\r\nContent-Type: %@\r\nConnection: close\r\nAccept-Ranges: bytes\r\n",
                          (int)status, status == 206 ? @"Partial Content" : @"OK", type];
    if ([r expectedContentLength] >= 0) [h appendFormat:@"Content-Length: %lld\r\n", [r expectedContentLength]];
    NSString *range = [[r allHeaderFields] objectForKey:@"Content-Range"];
    if (range) [h appendFormat:@"Content-Range: %@\r\n", range];
    [h appendString:@"\r\n"];
    started = YES;
    if (!FTWriteString(fd, h)) { done = YES; [c cancel]; }
}
- (void)connection:(NSURLConnection *)c didReceiveData:(NSData *)data {
    // The player closed the connection: stop downloading.
    if (!done && !(remux ? RemuxFeed(remux, [data bytes], [data length]) : FTWrite(fd, [data bytes], [data length]))) { done = YES; [c cancel]; }
    sent += [data length];
}
- (void)connectionDidFinishLoading:(NSURLConnection *)c { done = YES; }
- (void)connection:(NSURLConnection *)c didFailWithError:(NSError *)e { failed = YES; done = YES; }
@end

@interface FTProxy () {
    int _listen;
    uint16_t _port;
    NSString *_token;               // keeps other apps on the device out
    NSArray *_variants;             // FTVariant, one per quality
    NSMutableDictionary *_playlists;
    NSDictionary *_audioNames;      // group -> id of a sound -> name of its playlist
    NSArray *_sounds;
    NSString *_sound;
    NSString *_file;                // set instead of the playlists
    int _height;                    // the quality asked for, 0 = any
    NSMutableDictionary *_served;           // name -> data
}
@property double lap;
@end

@implementation FTProxy

+ (FTProxy *)shared {
    static FTProxy *p;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ p = [[FTProxy alloc] init]; });
    return p;
}

- (id)init {
    if ((self = [super init])) { _listen = -1; _token = FTRandomHex(12); [self ensureRunning]; }
    return self;
}

#pragma mark Server

- (void)ensureRunning {
    @synchronized(self) {
        if (_listen >= 0) {
            // iOS may kill the socket of a suspended app; accepting stays set only while it is alive.
            int v = 0; socklen_t l = sizeof v;
            if (getsockopt(_listen, SOL_SOCKET, SO_ACCEPTCONN, &v, &l) == 0 && v) return;
            close(_listen);
            _listen = -1;
        }
        int s = socket(AF_INET, SOCK_STREAM, 0), one = 1;
        setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
        struct sockaddr_in a;
        memset(&a, 0, sizeof a);
        a.sin_len = sizeof a;
        a.sin_family = AF_INET;
        a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        a.sin_port = htons(_port);   // the same port after a restart, so running players keep working
        socklen_t len = sizeof a;
        if (bind(s, (struct sockaddr *)&a, sizeof a) || listen(s, 16) || getsockname(s, (struct sockaddr *)&a, &len)) {
            NSLog(@"FiveTube: proxy failed, errno %d", errno);
            close(s);
            return;
        }
        _listen = s;
        _port = ntohs(a.sin_port);
        NSThread *t = [[NSThread alloc] initWithTarget:self selector:@selector(acceptLoop:) object:[NSNumber numberWithInt:s]];
        [t setStackSize:128 * 1024];
        [t start];
    }
}

- (void)acceptLoop:(NSNumber *)socket {
    int s = [socket intValue];
    while (YES) @autoreleasepool {
        int c = accept(s, NULL, NULL);
        if (c < 0) { if (errno == EINTR || errno == ECONNABORTED) continue; break; }
        int one = 1;
        struct timeval tv = {60, 0};
        setsockopt(c, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof one);
        setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
        NSThread *t = [[NSThread alloc] initWithTarget:self selector:@selector(serve:) object:[NSNumber numberWithInt:c]];
        [t setStackSize:256 * 1024];
        [t start];
    }
}

- (void)serve:(NSNumber *)socket {
    @autoreleasepool {
        int fd = [socket intValue];
        char buf[8192];
        size_t have = 0;
        while (have < sizeof buf - 1) {
            ssize_t n = recv(fd, buf + have, sizeof buf - 1 - have, 0);
            if (n <= 0) break;
            have += (size_t)n;
            buf[have] = 0;
            if (strstr(buf, "\r\n\r\n")) break;
        }
        buf[have] = 0;
        NSString *req = [[NSString alloc] initWithBytes:buf length:have encoding:NSISOLatin1StringEncoding];
        NSArray *lines = [req componentsSeparatedByString:@"\r\n"];
        NSArray *first = [[lines objectAtIndex:0] componentsSeparatedByString:@" "];
        NSString *range = nil;
        for (NSString *l in lines) if ([[l lowercaseString] hasPrefix:@"range:"]) range = [[l substringFromIndex:6] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([first count] >= 2) [self route:[first objectAtIndex:1] head:[[first objectAtIndex:0] isEqualToString:@"HEAD"] range:range fd:fd];
        close(fd);
    }
}

- (void)route:(NSString *)path head:(BOOL)head range:(NSString *)range fd:(int)fd {
    // /token/master-360.m3u8, /token/p/NAME.m3u8, /token/s/NAME/SEQUENCE.ts, /token/file-360-RANDOM.mp4
    NSArray *p = [path componentsSeparatedByString:@"/"];
    NSString *kind = [p count] > 2 ? [p objectAtIndex:2] : @"";
    if ([p count] < 3 || ![[p objectAtIndex:1] isEqualToString:_token]) { [self fail:404 fd:fd]; return; }
    if ([kind hasPrefix:@"master-"]) {
        [self sendPlaylist:[self master:[[kind substringFromIndex:7] intValue]] head:head fd:fd];
    } else if ([kind isEqualToString:@"p"] && [p count] == 4) {
        NSString *name = [[p objectAtIndex:3] stringByDeletingPathExtension];
        NSString *text = [self mediaPlaylist:name];
        if (text) [self sendPlaylist:text head:head fd:fd]; else [self fail:502 fd:fd];
    } else if ([kind isEqualToString:@"s"] && [p count] == 5) {
        FTPlaylist *pl;
        NSString *url = nil, *ext;
        int number = [[p objectAtIndex:4] intValue];
        @synchronized(self) {
            pl = [_playlists objectForKey:[p objectAtIndex:3]];
            NSString *tail = !pl ? nil : [pl->segments objectForKey:[NSNumber numberWithLongLong:[[p objectAtIndex:4] longLongValue]]];
            if (tail) url = [pl->prefix stringByAppendingString:tail];
            ext = pl ? pl->ext : @"ts";
        }
        NSString *type = [ext isEqualToString:@"aac"] ? @"audio/aac" : @"video/MP2T";
        if (pl && pl->index) { [self convert:number of:pl type:type fd:fd]; return; }
        if (!url) { [self fail:404 fd:fd]; return; }
        [self pipe:url type:type range:range remux:NULL fd:fd];
    } else if ([kind isEqualToString:@"given"] && [p count] == 4) {
        NSData *d;
        @synchronized(self) { d = [_served objectForKey:[p objectAtIndex:3]]; }
        if (d) [self send:d type:[path hasSuffix:@".plist"] ? @"text/xml" : @"application/octet-stream" head:head fd:fd]; else [self fail:404 fd:fd];
    } else if ([kind hasPrefix:@"file-"]) {
        NSString *file;
        @synchronized(self) { file = _file; }
        if (file) [self pipe:file type:@"video/mp4" range:range ?: @"bytes=0-" remux:NULL fd:fd]; else [self fail:404 fd:fd];
    } else {
        [self fail:404 fd:fd];
    }
}

- (void)fail:(int)code fd:(int)fd {
    FTWriteString(fd, [NSString stringWithFormat:@"HTTP/1.1 %d Error\r\nContent-Length: 0\r\nConnection: close\r\n\r\n", code]);
}

- (void)sendPlaylist:(NSString *)text head:(BOOL)head fd:(int)fd {
    [self send:[text dataUsingEncoding:NSUTF8StringEncoding] type:@"application/vnd.apple.mpegurl" head:head fd:fd];
}
- (void)send:(NSData *)d type:(NSString *)type head:(BOOL)head fd:(int)fd {
    if (FTWriteString(fd, [NSString stringWithFormat:@"HTTP/1.1 200 OK\r\nContent-Type: %@\r\nContent-Length: %lu\r\nCache-Control: no-cache\r\nConnection: close\r\n\r\n", type, (unsigned long)[d length]]) && !head)
        FTWrite(fd, [d bytes], [d length]);
}

- (NSString *)serve:(NSData *)data as:(NSString *)name {
    [self ensureRunning];
    @synchronized(self) {
        if (!_served) _served = [NSMutableDictionary dictionary];
        [_served setObject:data forKey:name];
        return [NSString stringWithFormat:@"http://127.0.0.1:%d/%@/given/%@", _port, _token, name];
    }
}

- (void)convert:(int)number of:(FTPlaylist *)p type:(NSString *)type fd:(int)fd {
    if (![self loadTrack:p]) { [self fail:502 fd:fd]; return; }
    int count = TrackCount(p->track), place = number;
    number = place % count;
    Remux *remux = RemuxOpen(p->track, number, place / count * p->lap, place, FTWriteChunk, &fd);
    if (!remux) { [self fail:404 fd:fd]; return; }
    uint64_t offset;
    uint32_t size;
    double duration;
    TrackPart(p->track, number, &offset, &size, &duration);
    [self pipe:p->url type:type range:[NSString stringWithFormat:@"bytes=%llu-%llu", offset, offset + size - 1] remux:remux fd:fd];
    if (RemuxFinish(remux)) FTWrite(fd, "0\r\n\r\n", 5);     // without this the player knows that it was cut
    RemuxClose(remux);
}

- (void)pipe:(NSString *)url type:(NSString *)type range:(NSString *)range remux:(Remux *)remux fd:(int)fd {
    long long sent = 0;
    // "bytes=FROM-" and "bytes=FROM-TO" can go on from the middle.
    NSArray *bounds = [range hasPrefix:@"bytes="] ? [[range substringFromIndex:6] componentsSeparatedByString:@"-"] : nil;
    BOOL resumable = [bounds count] == 2 && [[bounds objectAtIndex:0] length];
    for (int attempt = 0; attempt < 3; attempt++) @autoreleasepool {
        if (sent) range = [NSString stringWithFormat:@"bytes=%lld-%@", [[bounds objectAtIndex:0] longLongValue] + sent, [bounds objectAtIndex:1]];
        NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:30];
        [r setValue:FTUserAgentPlayer forHTTPHeaderField:@"User-Agent"];
        [r setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
        if (range) [r setValue:range forHTTPHeaderField:@"Range"];
        FTPipe *pipe = [[FTPipe alloc] init];
        pipe->fd = fd;
        pipe->type = type;
        pipe->remux = remux;
        pipe->started = sent > 0;
        NSURLConnection *c = [[NSURLConnection alloc] initWithRequest:r delegate:pipe startImmediately:NO];
        [c scheduleInRunLoop:[NSRunLoop currentRunLoop] forMode:NSDefaultRunLoopMode];
        [c start];
        while (!pipe->done) @autoreleasepool {
            [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:5]];
        }
        if (!pipe->failed || (pipe->started && !resumable)) return;   // finished, or too late to start over
        if (pipe->sent) attempt = 0;
        sent += pipe->sent;
        [NSThread sleepForTimeInterval:0.5 * (attempt + 1)];
    }
    if (!sent) [self fail:502 fd:fd];
}

#pragma mark Playlists

// NAME=value,NAME="quoted, value"
static NSDictionary *FTAttributes(NSString *line) {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    NSScanner *s = [NSScanner scannerWithString:line];
    [s setCharactersToBeSkipped:nil];
    [s scanUpToString:@":" intoString:NULL];
    [s scanString:@":" intoString:NULL];
    while (![s isAtEnd]) {
        NSString *k = nil, *v = @"";
        if (![s scanUpToString:@"=" intoString:&k]) break;
        [s scanString:@"=" intoString:NULL];
        if ([s scanString:@"\"" intoString:NULL]) {
            [s scanUpToString:@"\"" intoString:&v];
            [s scanString:@"\"" intoString:NULL];
        } else {
            [s scanUpToString:@"," intoString:&v];
        }
        [s scanString:@"," intoString:NULL];
        [out setObject:v ?: @"" forKey:k];
    }
    return out;
}

- (NSURL *)urlForHeight:(int)height {
    [self ensureRunning];
    @synchronized(self) {
        _height = height;
        if (_file) return [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%d/%@/file-%d-%@.mp4", _port, _token, height, FTRandomHex(4)]];
    }
    // The changing tail keeps the system player from reusing the playlist of another video.
    return [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%d/%@/master-%d-%@.m3u8", _port, _token, height, FTRandomHex(4)]];
}

- (void)openFile:(NSString *)address height:(int)height {
    @synchronized(self) { self.lap = 0; _file = [address copy]; _variants = nil; _playlists = nil; _audioNames = nil; _sounds = nil; _sound = nil; }
}

// The A4 decodes H.264 up to 1280x720 at 30 fps.
+ (BOOL)canPlayWidth:(int)w height:(int)h fps:(double)fps {
    return w > 0 && h > 0 && (long)w * h <= 1280 * 720 && MAX(w, h) <= 1280 && ((long)w * h <= 860 * 484 || fps <= 31);
}

- (NSArray *)openParts:(NSArray *)parts {
    NSMutableDictionary *best = [NSMutableDictionary dictionary], *playlists = [NSMutableDictionary dictionary];
    NSString *session = FTRandomHex(4), *soundCodecs = nil;
    NSMutableArray *sounds = [NSMutableArray array];
    NSMutableDictionary *names = [NSMutableDictionary dictionary];
    int soundRate = 0;
    for (NSDictionary *d in parts) {
        if ([[d objectForKey:@"height"] intValue]) continue;
        FTPlaylist *p = [self playlist:[d objectForKey:@"address"] ext:@"aac"];
        p->index = [[d objectForKey:@"index"] longLongValue];
        p->format = [d objectForKey:@"format"];
        NSString *name = [NSString stringWithFormat:@"%@a%lu", session, (unsigned long)[sounds count]];
        [playlists setObject:p forKey:name];
        [names setObject:name forKey:[d objectForKey:@"id"]];
        [sounds addObject:d];
        soundCodecs = [d objectForKey:@"codecs"];
        soundRate = [[d objectForKey:@"bitrate"] intValue];
    }
    for (NSDictionary *d in parts) {
        int w = [[d objectForKey:@"width"] intValue], h = [[d objectForKey:@"height"] intValue];
        if (!h) continue;
        FTVariant *v = [[FTVariant alloc] init];
        v->height = MIN(w, h);
        v->bandwidth = [[d objectForKey:@"bitrate"] intValue] + soundRate;
        v->codecs = [NSString stringWithFormat:@"%@,%@", [d objectForKey:@"codecs"], soundCodecs];
        v->resolution = [NSString stringWithFormat:@"%dx%d", w, h];
        v->audio = @"sound";
        v->url = [NSString stringWithFormat:@"%@v%d", session, v->height];
        FTPlaylist *p = [self playlist:[d objectForKey:@"address"] ext:@"ts"];
        p->index = [[d objectForKey:@"index"] longLongValue];
        [playlists setObject:p forKey:v->url];
        [best setObject:v forKey:[NSNumber numberWithInt:v->height]];
    }
    NSArray *heights = [[best allKeys] sortedArrayUsingSelector:@selector(compare:)];
    @synchronized(self) {
        self.lap = 0;
        _file = nil;
        _variants = [best objectsForKeys:heights notFoundMarker:[NSNull null]];
        _playlists = playlists;
        _audioNames = [NSDictionary dictionaryWithObject:names forKey:@"sound"];
        _sounds = sounds;
        _sound = nil;
    }
    return heights;
}

- (void)open:(NSString *)master completion:(void (^)(NSArray *, NSError *))block {
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:master]];
    [r setValue:FTUserAgentPlayer forHTTPHeaderField:@"User-Agent"];
    [FTNet send:r completion:^(NSData *d, NSInteger status, NSError *e) {
        NSString *text = d && status == 200 ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : nil;
        NSArray *heights = text ? [self parseMaster:text] : nil;
        if (![heights count] && !e) e = FTError(FTStr(@"There is no quality this iPad can play."));
        dispatch_async(dispatch_get_main_queue(), ^{ block(heights, [heights count] ? nil : e); });
    }];
}

- (NSArray *)parseMaster:(NSString *)text {
    NSMutableDictionary *audio = [NSMutableDictionary dictionary];   // group -> id of a sound -> url
    NSMutableArray *sounds = [NSMutableArray array];
    NSMutableDictionary *best = [NSMutableDictionary dictionary];    // height -> variant
    NSArray *lines = [text componentsSeparatedByString:@"\n"];
    for (NSUInteger i = 0; i < [lines count]; i++) {
        NSString *l = [lines objectAtIndex:i];
        if ([l hasPrefix:@"#EXT-X-MEDIA:"]) {
            NSDictionary *a = FTAttributes(l);
            NSString *group = [a objectForKey:@"GROUP-ID"], *uri = [a objectForKey:@"URI"];
            if (![[a objectForKey:@"TYPE"] isEqualToString:@"AUDIO"] || !group || !uri) continue;
            // Dubbed videos list many languages. None is the default one, only the name tells: "English - original".
            NSArray *name = [[a objectForKey:@"NAME"] componentsSeparatedByString:@" - "];
            NSString *language = [a objectForKey:@"LANGUAGE"] ?: @"", *identity = [a objectForKey:@"YT-EXT-AUDIO-CONTENT-ID"] ?: language;
            BOOL original = [[name lastObject] isEqualToString:@"original"] || [[a objectForKey:@"DEFAULT"] isEqualToString:@"YES"];
            if (![audio objectForKey:group]) [audio setObject:[NSMutableDictionary dictionary] forKey:group];
            [[audio objectForKey:group] setObject:uri forKey:identity];
            if (![[sounds valueForKey:@"id"] containsObject:identity])
                [sounds addObject:[NSDictionary dictionaryWithObjectsAndKeys:identity, @"id", language, @"language", [NSNumber numberWithBool:original], @"original",
                                   [name count] ? [name objectAtIndex:0] : language, @"name", nil]];
        } else if ([l hasPrefix:@"#EXT-X-STREAM-INF:"] && i + 1 < [lines count]) {
            NSDictionary *a = FTAttributes(l);
            FTVariant *v = [[FTVariant alloc] init];
            v->codecs = [a objectForKey:@"CODECS"];
            v->resolution = [a objectForKey:@"RESOLUTION"];
            v->bandwidth = [[a objectForKey:@"BANDWIDTH"] intValue];
            v->fps = [[a objectForKey:@"FRAME-RATE"] doubleValue];
            v->audio = [a objectForKey:@"AUDIO"];
            v->url = [[lines objectAtIndex:i + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            NSArray *wh = [v->resolution componentsSeparatedByString:@"x"];
            if ([wh count] != 2 || [v->codecs rangeOfString:@"avc1"].location == NSNotFound) continue;
            int w = [[wh objectAtIndex:0] intValue], h = [[wh objectAtIndex:1] intValue];
            if (![FTProxy canPlayWidth:w height:h fps:v->fps]) continue;
            v->height = MIN(w, h);
            FTVariant *old = [best objectForKey:[NSNumber numberWithInt:v->height]];
            // The same picture comes with two audio qualities: keep the better one.
            if (!old || v->bandwidth > old->bandwidth) [best setObject:v forKey:[NSNumber numberWithInt:v->height]];
        }
    }
    NSArray *heights = [[best allKeys] sortedArrayUsingSelector:@selector(compare:)];
    NSMutableArray *variants = [NSMutableArray array];
    NSMutableDictionary *playlists = [NSMutableDictionary dictionary], *names = [NSMutableDictionary dictionary];
    NSString *session = FTRandomHex(4);
    for (NSNumber *h in heights) {
        FTVariant *v = [best objectForKey:h];
        [variants addObject:v];
        [playlists setObject:[self playlist:v->url ext:@"ts"] forKey:[NSString stringWithFormat:@"%@v%@", session, h]];
        NSDictionary *a = v->audio ? [audio objectForKey:v->audio] : nil;
        if (a && ![names objectForKey:v->audio]) {
            NSMutableDictionary *group = [NSMutableDictionary dictionary];
            for (NSString *identity in a) {
                NSString *name = [NSString stringWithFormat:@"%@a%lu-%lu", session, (unsigned long)[names count], (unsigned long)[group count]];
                [group setObject:name forKey:identity];
                [playlists setObject:[self playlist:[a objectForKey:identity] ext:@"aac"] forKey:name];
            }
            [names setObject:group forKey:v->audio];
        }
        v->url = [NSString stringWithFormat:@"%@v%@", session, h];
    }
    @synchronized(self) { self.lap = 0; _file = nil; _variants = variants; _playlists = playlists; _audioNames = names; _sounds = sounds; _sound = nil; }
    return heights;
}

- (FTPlaylist *)playlist:(NSString *)url ext:(NSString *)ext {
    FTPlaylist *p = [[FTPlaylist alloc] init];
    p->url = url;
    p->ext = ext;
    p->prefix = @"";
    p->segments = [NSMutableDictionary dictionary];
    return p;
}

- (NSArray *)sounds { @synchronized(self) { return _sounds; } }
- (NSString *)sound { @synchronized(self) { return _sound; } }
- (void)setSound:(NSString *)identity { @synchronized(self) { _sound = [identity copy]; } }

- (void)chooseUsualSound {
    NSString *language = [[NSUserDefaults standardUserDefaults] stringForKey:@"sound"], *found = nil;
    NSString *(^family)(NSString *) = ^(NSString *l) { return (NSString *)[[l componentsSeparatedByString:@"-"] objectAtIndex:0]; };
    NSArray *sounds = language ? self.sounds : nil;
    for (NSDictionary *s in sounds) if (!found && [[s objectForKey:@"language"] isEqual:language]) found = [s objectForKey:@"id"];
    // es-419 will do for es, and the other way round.
    for (NSDictionary *s in sounds) if (!found && [family([s objectForKey:@"language"]) isEqual:family(language)]) found = [s objectForKey:@"id"];
    self.sound = found;
}

// The playlist of the chosen sound in this group, else of the original. Call it while locked.
- (NSString *)audioName:(NSString *)group {
    NSDictionary *names = group ? [_audioNames objectForKey:group] : nil;
    NSString *name = _sound ? [names objectForKey:_sound] : nil;
    for (NSDictionary *s in _sounds) if (!name && [[s objectForKey:@"original"] boolValue]) name = [names objectForKey:[s objectForKey:@"id"]];
    for (NSDictionary *s in _sounds) if (!name) name = [names objectForKey:[s objectForKey:@"id"]];
    return name;
}

- (NSString *)master:(int)height {
    NSMutableString *m = [NSMutableString stringWithString:@"#EXTM3U\n#EXT-X-VERSION:4\n"];
    @synchronized(self) {
        for (NSString *group in _audioNames)
            [m appendFormat:@"#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"%@\",NAME=\"Audio\",DEFAULT=YES,AUTOSELECT=YES,URI=\"/%@/p/%@.m3u8\"\n",
             group, _token, [self audioName:group]];
        // The player starts with the first variant listed, so lead with 360p.
        NSMutableArray *order = [NSMutableArray array];
        for (FTVariant *v in _variants) {
            if (height && v->height != height) continue;
            if (v->height == 360) [order insertObject:v atIndex:0]; else [order addObject:v];
        }
        for (FTVariant *v in order) {
            [m appendFormat:@"#EXT-X-STREAM-INF:PROGRAM-ID=1,BANDWIDTH=%d,CODECS=\"%@\",RESOLUTION=%@", v->bandwidth, [v->codecs lowercaseString], v->resolution];
            if ([self audioName:v->audio]) [m appendFormat:@",AUDIO=\"%@\"", v->audio];
            [m appendFormat:@"\n/%@/p/%@.m3u8\n", _token, v->url];
        }
    }
    return m;
}

// Reads the index of an MP4 file, once. Blocks the calling thread.
- (BOOL)loadTrack:(FTPlaylist *)p {
    @synchronized(p) {
        if (!p->url && p->format) p->url = [[FTSolver shared] addressOf:p->format];
        if (!p->url) return NO;
        for (int attempt = 0; attempt < 3 && !p->track; attempt++) @autoreleasepool {
            dispatch_semaphore_t sem = dispatch_semaphore_create(0);
            NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:p->url] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20];
            [r setValue:FTUserAgentPlayer forHTTPHeaderField:@"User-Agent"];
            [r setValue:[NSString stringWithFormat:@"bytes=0-%lld", p->index - 1] forHTTPHeaderField:@"Range"];
            [FTNet send:r completion:^(NSData *d, NSInteger status, NSError *e) {
                if (d && status == 206) p->track = TrackOpen([d bytes], [d length]);
                if (!p->track) NSLog(@"FiveTube: index %d", (int)status);
                dispatch_semaphore_signal(sem);
            }];
            dispatch_semaphore_wait(sem, DISPATCH_TIME_FOREVER);
        }
        return p->track != NULL;
    }
}

// iOS 5 fails near the end of a playlist whose sound is apart from the picture. When it has downloaded everything the
// picture goes black, some 35 seconds before the end. A video below some 25 seconds does not even begin: the player
// waits for more, for ever, and the media server takes memory until the system kills the app. So the list never ends
// where the video does: it begins again, for two minutes more, and a short video goes round for ten.
// FTPlayerView stops at the true end, or lets a short go round.
static double FTListed(double length) { return length <= 180 ? 600 : length + 120; }

static double FTLengthOf(Track *t) {
    double sum = 0;
    for (int i = 0; i < TrackCount(t); i++) {
        uint64_t offset;
        uint32_t size;
        double duration;
        TrackPart(t, i, &offset, &size, &duration);
        sum += duration;
    }
    return sum;
}

// The times go on from lap to lap, so picture and sound, which differ by a moment, need laps of one length.
// Blocks the calling thread.
- (double)lapWith:(FTPlaylist *)p {
    FTPlaylist *other = nil;
    @synchronized(self) {
        BOOL picture = [p->ext isEqualToString:@"ts"];
        for (FTVariant *v in _variants) {
            if (_height && v->height != _height) continue;
            NSString *name = picture ? [self audioName:v->audio] : v->url;
            if (name && !other) other = [_playlists objectForKey:name];
        }
    }
    double lap = FTLengthOf(p->track);
    return other && other->index && [self loadTrack:other] ? MAX(lap, FTLengthOf(other->track)) : lap;
}

- (NSString *)playlistOfTrack:(FTPlaylist *)p name:(NSString *)name {
    if (![self loadTrack:p]) return nil;
    NSMutableString *list = [NSMutableString string];
    double longest = 1, lap = [self lapWith:p], listed = 0, end = FTListed(lap);
    int count = TrackCount(p->track);
    if (lap < 0.1) return nil;
    p->lap = lap;
    @synchronized(self) {
        if ([[_playlists allValues] containsObject:p]) self.lap = lap;      // else another video is open by now
    }
    for (int n = 0; listed < end; n++) @autoreleasepool {
        uint64_t offset;
        uint32_t size;
        double duration;
        TrackPart(p->track, n % count, &offset, &size, &duration);
        if (n % count == count - 1) duration = (n / count + 1) * lap - listed;
        listed += duration;
        longest = MAX(longest, duration);
        [list appendFormat:@"#EXTINF:%.3f,\n/%@/s/%@/%d.%@\n", duration, _token, name, n, p->ext];
    }
    return [NSString stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-PLAYLIST-TYPE:VOD\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n%@#EXT-X-ENDLIST\n", (int)ceil(longest), list];
}

// Downloads a media playlist and points its segments at this server. Blocks the calling thread.
- (NSString *)mediaPlaylist:(NSString *)name {
    FTPlaylist *p;
    @synchronized(self) { p = [_playlists objectForKey:name]; }
    if (!p) return nil;
    if (p->index) return [self playlistOfTrack:p name:name];
    __block NSString *text = nil;
    for (int attempt = 0; attempt < 3 && !text; attempt++) {
        dispatch_semaphore_t sem = dispatch_semaphore_create(0);
        NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:p->url] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20];
        [r setValue:FTUserAgentPlayer forHTTPHeaderField:@"User-Agent"];
        [FTNet send:r completion:^(NSData *d, NSInteger status, NSError *e) {
            if (d && status == 200) text = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
            dispatch_semaphore_signal(sem);
        }];
        dispatch_semaphore_wait(sem, DISPATCH_TIME_FOREVER);
    }
    if (!text) return nil;

    NSArray *lines = [text componentsSeparatedByString:@"\n"];
    text = nil;
    BOOL vod = NO;
    NSString *prefix = nil;
    for (NSString *l in lines) {
        if ([l hasPrefix:@"#EXT-X-ENDLIST"]) vod = YES;
        // Long videos have thousands of addresses that differ only at the end.
        if ([l hasPrefix:@"http"]) prefix = prefix ? [prefix commonPrefixWithString:l options:NSLiteralSearch] : l;
    }
    if (!vod) prefix = @"";
    long long seq = 0;
    double length = 0;
    NSMutableString *out = [NSMutableString string];
    NSMutableDictionary *found = [NSMutableDictionary dictionary];
    for (NSString *l in lines) @autoreleasepool {
        if ([l hasPrefix:@"#EXT-X-MEDIA-SEQUENCE:"]) seq = [[l substringFromIndex:22] longLongValue];
        if ([l hasPrefix:@"#EXTINF:"]) length += [[l substringFromIndex:8] doubleValue];
        if ([l hasPrefix:@"http"]) {
            NSString *tail = [NSString stringWithString:[l substringFromIndex:[prefix length]]];
            [found setObject:tail forKey:[NSNumber numberWithLongLong:seq]];
            [out appendFormat:@"/%@/s/%@/%lld.%@\n", _token, name, seq, p->ext];
            seq++;
        } else if ([l length]) {
            [out appendFormat:@"%@\n", l];
        }
    }
    @synchronized(self) {
        p->prefix = prefix ?: @"";
        if (vod) [p->segments removeAllObjects];
        else for (NSNumber *k in [p->segments allKeys]) if ([k longLongValue] < seq - 2000) [p->segments removeObjectForKey:k];
        [p->segments addEntriesFromDictionary:found];
    }
    // Here too the list goes on behind the end. These segments keep their times, so a lap is a discontinuity.
    NSUInteger from = [out rangeOfString:@"#EXTINF:"].location, to = [out rangeOfString:@"#EXT-X-ENDLIST"].location;
    if (vod && length > 1 && from < to && to != NSNotFound) {
        NSArray *one = [[out substringWithRange:NSMakeRange(from, to - from)] componentsSeparatedByString:@"\n"];
        NSMutableString *more = [NSMutableString string];
        for (double listed = length, end = FTListed(length); listed < end;) @autoreleasepool {
            [more appendString:@"#EXT-X-DISCONTINUITY\n"];
            for (NSString *l in one) {
                if ([l hasPrefix:@"#EXTINF:"]) {
                    if (listed >= end) break;
                    listed += [[l substringFromIndex:8] doubleValue];
                }
                if ([l length]) [more appendFormat:@"%@\n", l];
            }
        }
        [out insertString:more atIndex:to];
        @synchronized(self) {
            if ([p->ext isEqualToString:@"ts"] && [[_playlists allValues] containsObject:p]) self.lap = length;
        }
    }
    return out;
}
@end
