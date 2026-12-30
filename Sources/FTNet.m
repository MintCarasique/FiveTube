#import "FTNet.h"
#import <Security/Security.h>

@interface FTNet () {
    NSURLRequest *_request;
    NSURLConnection *_connection;
    NSMutableData *_data;
    NSInteger _status;
    FTDataBlock _completion;
    void (^_progress)(NSUInteger);
}
@end

@implementation FTNet

+ (void)threadMain {
    @autoreleasepool {
        [[NSThread currentThread] setName:@"FTNet"];
        [[NSRunLoop currentRunLoop] addPort:[NSPort port] forMode:NSDefaultRunLoopMode];
        while (YES) @autoreleasepool {
            [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate distantFuture]];
        }
    }
}

+ (NSThread *)thread {
    static NSThread *thread;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        thread = [[NSThread alloc] initWithTarget:self selector:@selector(threadMain) object:nil];
        [thread start];
    });
    return thread;
}

+ (NSArray *)anchors {
    static NSArray *anchors;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray *a = [NSMutableArray array];
        for (NSString *path in [[NSBundle mainBundle] pathsForResourcesOfType:@"cer" inDirectory:nil]) {
            SecCertificateRef c = SecCertificateCreateWithData(NULL, (__bridge CFDataRef)[NSData dataWithContentsOfFile:path]);
            if (c) [a addObject:CFBridgingRelease(c)];
        }
        anchors = a;
    });
    return anchors;
}

static BOOL onlyBundled;
+ (void)trustOnlyBundledRoots { onlyBundled = YES; }

+ (void)answerChallenge:(NSURLAuthenticationChallenge *)challenge {
    NSURLProtectionSpace *space = challenge.protectionSpace;
    if (![space.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust]) {
        [challenge.sender performDefaultHandlingForAuthenticationChallenge:challenge];
        return;
    }
    SecTrustRef trust = space.serverTrust;
    SecTrustResultType result = kSecTrustResultInvalid;
    SecTrustSetAnchorCertificates(trust, (__bridge CFArrayRef)[self anchors]);
    SecTrustSetAnchorCertificatesOnly(trust, onlyBundled);
    OSStatus err = SecTrustEvaluate(trust, &result);
    if (err == errSecSuccess && (result == kSecTrustResultUnspecified || result == kSecTrustResultProceed)) {
        [challenge.sender useCredential:[NSURLCredential credentialForTrust:trust] forAuthenticationChallenge:challenge];
    } else {
        [challenge.sender cancelAuthenticationChallenge:challenge];
    }
}

static void (^busyBlock)(BOOL);
+ (void)setBusyBlock:(void (^)(BOOL))block { busyBlock = [block copy]; }

+ (void)count:(NSInteger)change {
    dispatch_async(dispatch_get_main_queue(), ^{
        static NSInteger active;
        BOOL was = active > 0;
        active += change;
        if (was != active > 0) { if (busyBlock) busyBlock(active > 0); }
    });
}

+ (void)send:(NSURLRequest *)request completion:(FTDataBlock)completion { [self send:request progress:nil completion:completion]; }

+ (void)send:(NSURLRequest *)request progress:(void (^)(NSUInteger))progress completion:(FTDataBlock)completion {
    FTNet *op = [[FTNet alloc] init];
    op->_request = request;
    op->_completion = [completion copy];
    op->_progress = [progress copy];
    [self count:1];
    [op performSelector:@selector(start) onThread:[self thread] withObject:nil waitUntilDone:NO];
}

- (void)start {
    _data = [NSMutableData data];
    // The connection retains its delegate until it finishes.
    _connection = [[NSURLConnection alloc] initWithRequest:_request delegate:self startImmediately:YES];
    if (!_connection) [self finish:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorBadURL userInfo:nil]];
}

- (void)finish:(NSError *)error {
    FTDataBlock block = _completion;
    NSData *data = error ? nil : _data;
    NSInteger status = _status;
    _completion = nil;
    _progress = nil;
    _connection = nil;
    _data = nil;
    [FTNet count:-1];
    if (block) dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{ @autoreleasepool { block(data, status, error); } });
}

- (void)connection:(NSURLConnection *)c willSendRequestForAuthenticationChallenge:(NSURLAuthenticationChallenge *)challenge {
    [FTNet answerChallenge:challenge];
}
- (void)connection:(NSURLConnection *)c didReceiveResponse:(NSURLResponse *)response {
    _status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 200;
    [_data setLength:0];
}
- (void)connection:(NSURLConnection *)c didReceiveData:(NSData *)data {
    [_data appendData:data];
    if (_progress) _progress([_data length]);
}
- (void)connectionDidFinishLoading:(NSURLConnection *)c { [self finish:nil]; }
- (void)connection:(NSURLConnection *)c didFailWithError:(NSError *)error { [self finish:error]; }
@end
