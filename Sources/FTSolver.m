#import "FTSolver.h"
#import "FTAPI.h"
#import "FTCore.h"
#import "FTNet.h"
#import "solver.h"

// Part of the file name: raise it when solver.c, solver.js or QuickJS change, so old files are not read.
static NSString *const kFormat = @"1";

@interface FTSolver () {
    NSThread *_thread;          // the engine lives here: it needs a bigger stack than a queue gives
    Solver *_solver;
    NSString *_version;
    NSNumber *_timestamp;
}
@end

@implementation FTSolver

+ (FTSolver *)shared {
    static FTSolver *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [[FTSolver alloc] init]; });
    return s;
}

- (id)init {
    if ((self = [super init])) {
        _thread = [[NSThread alloc] initWithTarget:self selector:@selector(threadMain) object:nil];
        [_thread setStackSize:2 * 1024 * 1024];
        [_thread start];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(unload) name:UIApplicationDidReceiveMemoryWarningNotification object:nil];
    }
    return self;
}

- (void)threadMain {
    @autoreleasepool {
        [NSThread setThreadPriority:0.3];       // one core: the interface goes first
        [[NSRunLoop currentRunLoop] addPort:[NSPort port] forMode:NSDefaultRunLoopMode];
        while (YES) @autoreleasepool { [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate distantFuture]]; }
    }
}

- (void)run:(dispatch_block_t)block { block(); }
- (void)onThread:(dispatch_block_t)block wait:(BOOL)wait {
    [self performSelector:@selector(run:) onThread:_thread withObject:[block copy] waitUntilDone:wait];
}

// The saved file brings the engine back in a third of a second.
- (void)unload { [self onThread:^{ SolverClose(self->_solver); self->_solver = NULL; } wait:NO]; }

#pragma mark Files

- (NSString *)folder { return FTSupportPath(@"Player"); }
- (NSString *)infoPath { return [[self folder] stringByAppendingPathComponent:@"info.plist"]; }
- (NSString *)codePath:(NSString *)version {
    return [[self folder] stringByAppendingPathComponent:[NSString stringWithFormat:@"%@-%@.bin", version, kFormat]];
}

- (BOOL)openSaved {
    if (_solver) return YES;
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[self infoPath]];
    NSString *version = [info objectForKey:@"version"];
    if (!version || ![[info objectForKey:@"format"] isEqual:kFormat]) return NO;
    _solver = SolverOpen([[self codePath:version] fileSystemRepresentation]);
    if (!_solver) return NO;
    _version = version;
    _timestamp = [info objectForKey:@"timestamp"];
    return YES;
}

#pragma mark Preparing

- (NSData *)get:(NSString *)url {
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    [r setValue:FTUserAgentTV forHTTPHeaderField:@"User-Agent"];
    [r setTimeoutInterval:60];
    __block NSData *data = nil;
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    [FTNet send:r completion:^(NSData *d, NSInteger status, NSError *e) {
        if (status == 200) data = d;
        dispatch_semaphore_signal(done);
    }];
    dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
    return data;
}

// First group of the pattern. Latin-1 never fails and is enough to look for ASCII patterns.
static NSString *Match(NSData *data, NSString *pattern) {
    NSString *text = data ? [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding] : nil;
    if (!text) return nil;
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:pattern options:0 error:NULL];
    NSTextCheckingResult *m = [re firstMatchInString:text options:0 range:NSMakeRange(0, [text length])];
    return m ? [text substringWithRange:[m rangeAtIndex:1]] : nil;
}

- (NSString *)resource:(NSString *)name {
    return [NSString stringWithContentsOfFile:[[NSBundle mainBundle] pathForResource:name ofType:@"js"] encoding:NSUTF8StringEncoding error:NULL];
}

- (BOOL)prepare:(dispatch_block_t)preparing {
    NSString *path, *version;
    @autoreleasepool {
        path = [Match([self get:@"https://www.youtube.com/tv"], @"\"(?:jsUrl|PLAYER_JS_URL)\":\"([^\"]+)\"") stringByReplacingOccurrencesOfString:@"\\/" withString:@"/"];
        NSArray *parts = [path componentsSeparatedByString:@"/"];       // /s/player/VERSION/...
        version = [path hasPrefix:@"/s/player/"] && [parts count] > 4 ? [parts objectAtIndex:3] : nil;
        NSCharacterSet *odd = [[NSCharacterSet alphanumericCharacterSet] invertedSet];
        if (![version length] || [version rangeOfCharacterFromSet:odd].length) { NSLog(@"FiveTube: no player on the page"); return NO; }
    }
    if ([version isEqualToString:_version]) return NO;       // nothing newer than what was refused
    if (preparing) dispatch_async(dispatch_get_global_queue(0, 0), preparing);

    int failed;
    NSNumber *timestamp;
    @autoreleasepool {
        NSData *player = [self get:[@"https://www.youtube.com" stringByAppendingString:path]];
        timestamp = [NSNumber numberWithInt:[Match(player, @"signatureTimestamp:(\\d+)") intValue]];
        if (![timestamp intValue]) { NSLog(@"FiveTube: no player at %@", path); return NO; }
        [[NSFileManager defaultManager] createDirectoryAtPath:[self folder] withIntermediateDirectories:YES attributes:nil error:NULL];
        SolverClose(_solver);
        _solver = NULL;
        _version = nil;
        NSMutableData *text = [player mutableCopy];
        player = nil;
        [text appendBytes:"" length:1];
        char reason[200] = "";
        NSTimeInterval start = [NSDate timeIntervalSinceReferenceDate];
        failed = SolverPrepare([text bytes], [text length] - 1, [[self resource:@"parser"] UTF8String], [[self resource:@"solver"] UTF8String],
                               [[self codePath:version] fileSystemRepresentation], NULL, reason, sizeof reason);
        NSLog(@"FiveTube: player %@ prepared in %.0f s %s", version, [NSDate timeIntervalSinceReferenceDate] - start, reason);
    }
    if (failed) return NO;
    [[NSDictionary dictionaryWithObjectsAndKeys:version, @"version", timestamp, @"timestamp", kFormat, @"format", nil] writeToFile:[self infoPath] atomically:YES];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *keep = [[self codePath:version] lastPathComponent];
    for (NSString *f in [fm contentsOfDirectoryAtPath:[self folder] error:NULL])
        if ([f hasSuffix:@".bin"] && ![f isEqualToString:keep]) [fm removeItemAtPath:[[self folder] stringByAppendingPathComponent:f] error:NULL];
    return [self openSaved];
}

- (void)ready:(BOOL)newer preparing:(dispatch_block_t)preparing completion:(void (^)(NSNumber *))block {
    [self onThread:^{
        BOOL ok = newer ? ([self openSaved], [self prepare:preparing]) : [self openSaved] || [self prepare:preparing];
        NSNumber *t = ok ? self->_timestamp : nil;
        dispatch_async(dispatch_get_global_queue(0, 0), ^{ block(t); });
    } wait:NO];
}

#pragma mark Addresses

static NSString *Decode(NSString *s) { return [s stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding]; }

- (NSString *)solve:(NSString *)kind value:(NSString *)value {
    if (!value) return nil;
    __block NSString *out = nil;
    [self onThread:^{
        if (![self openSaved]) return;
        char *s = SolverRun(self->_solver, [kind UTF8String], [value UTF8String]);
        if (s) out = [NSString stringWithUTF8String:s];
        free(s);
    } wait:YES];
    return out;
}

- (NSString *)addressOf:(NSDictionary *)format {
    NSString *url = FTGetString(format, @"url"), *cipher = FTGetString(format, @"signatureCipher");
    if (!url && cipher) {
        // s=SIGNATURE&sp=NAME&url=ADDRESS
        NSMutableDictionary *part = [NSMutableDictionary dictionary];
        for (NSString *p in [cipher componentsSeparatedByString:@"&"]) {
            NSRange r = [p rangeOfString:@"="];
            NSString *v = r.length ? Decode([p substringFromIndex:NSMaxRange(r)]) : nil;
            if (v) [part setObject:v forKey:[p substringToIndex:r.location]];
        }
        NSString *sig = [self solve:@"sig" value:[part objectForKey:@"s"]];
        if (!sig || ![part objectForKey:@"url"]) return nil;
        url = [NSString stringWithFormat:@"%@&%@=%@", [part objectForKey:@"url"], [part objectForKey:@"sp"] ?: @"signature", FTEscape(sig)];
    }
    NSRange r = [url rangeOfString:@"[?&]n=[^&]+" options:NSRegularExpressionSearch];
    if (!url || !r.length) return url;
    r = NSMakeRange(r.location + 3, r.length - 3);
    NSString *n = [self solve:@"n" value:Decode([url substringWithRange:r])];
    return n ? [url stringByReplacingCharactersInRange:r withString:FTEscape(n)] : nil;
}
@end
