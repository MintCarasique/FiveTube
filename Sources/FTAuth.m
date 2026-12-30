#import "FTAuth.h"
#import "FTAPI.h"
#import "FTCore.h"
#import "FTNet.h"
#import <Security/Security.h>

NSString *const FTAuthChanged = @"FTAuthChanged";
static NSString *const kService = @"FiveTube.refresh";
static NSString *const kScope = @"http://gdata.youtube.com https://www.googleapis.com/auth/youtube-paid-content";

@interface FTAuth () {
    NSString *_refresh, *_header;
    NSTimeInterval _expires;
    NSString *_clientId, *_clientSecret;
    NSUInteger _attempt;            // bumped to abandon a running sign-in
    NSMutableArray *_waiting;       // blocks waiting for the refresh in flight
}
@property (nonatomic, copy, readwrite) NSString *accountName;
@property (nonatomic, copy, readwrite) NSString *accountPhoto;
@end

@implementation FTAuth

+ (FTAuth *)shared {
    static FTAuth *a;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ a = [[FTAuth alloc] init]; });
    return a;
}

- (id)init {
    if ((self = [super init])) {
        _refresh = [self load];
        _accountName = [[NSUserDefaults standardUserDefaults] stringForKey:@"accountName"];
        _accountPhoto = [[NSUserDefaults standardUserDefaults] stringForKey:@"accountPhoto"];
    }
    return self;
}

- (BOOL)signedIn { @synchronized(self) { return _refresh != nil; } }

#pragma mark Token storage

- (NSMutableDictionary *)query {
    return [NSMutableDictionary dictionaryWithObjectsAndKeys:
            (__bridge id)kSecClassGenericPassword, (__bridge id)kSecClass,
            kService, (__bridge id)kSecAttrService, @"token", (__bridge id)kSecAttrAccount, nil];
}

- (NSString *)load {
    NSMutableDictionary *q = [self query];
    [q setObject:(id)kCFBooleanTrue forKey:(__bridge id)kSecReturnData];
    CFTypeRef out = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &out) != errSecSuccess || !out) return nil;
    return [[NSString alloc] initWithData:CFBridgingRelease(out) encoding:NSUTF8StringEncoding];
}

- (BOOL)save:(NSString *)token {
    SecItemDelete((__bridge CFDictionaryRef)[self query]);
    if (!token) return YES;
    NSMutableDictionary *q = [self query];
    [q setObject:[token dataUsingEncoding:NSUTF8StringEncoding] forKey:(__bridge id)kSecValueData];
    [q setObject:(__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly forKey:(__bridge id)kSecAttrAccessible];
    OSStatus s = SecItemAdd((__bridge CFDictionaryRef)q, NULL);
    if (s != errSecSuccess) NSLog(@"FiveTube: keychain error %d, sign-in lasts until the app quits", (int)s);
    return s == errSecSuccess;
}

#pragma mark Client parameters (read from the public YouTube TV page, as SmartTube does)

static NSString *FTMatch(NSString *text, NSString *pattern, NSUInteger group) {
    if (!text) return nil;
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:pattern options:0 error:NULL];
    NSTextCheckingResult *m = [re firstMatchInString:text options:0 range:NSMakeRange(0, [text length])];
    return m && [m rangeAtIndex:group].location != NSNotFound ? [text substringWithRange:[m rangeAtIndex:group]] : nil;
}

- (void)get:(NSString *)url text:(void (^)(NSString *))block {
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    [r setValue:FTUserAgentTV forHTTPHeaderField:@"User-Agent"];
    [r setTimeoutInterval:40];
    [FTNet send:r completion:^(NSData *d, NSInteger status, NSError *e) {
        // Latin-1 never fails and is enough to look for ASCII patterns.
        block(d && status == 200 ? [[NSString alloc] initWithData:d encoding:NSISOLatin1StringEncoding] : nil);
    }];
}

- (void)loadClient:(void (^)(BOOL ok))block {
    if (_clientId) { block(YES); return; }
    [self get:@"https://www.youtube.com/tv" text:^(NSString *page) {
        NSString *js = FTMatch(page, @"id=\"base-js\" src=\"(.*?)\"", 1) ?: FTMatch(page, @"\\.src = '([^']*?m=base)'", 1) ?:
                       FTMatch(page, @"\\.src = '([^']*?)'; ?.\\.id = 'base-js'", 1);
        if (!js) { block(NO); return; }
        if ([js hasPrefix:@"//"]) js = [@"https:" stringByAppendingString:js];
        else if ([js hasPrefix:@"/"]) js = [@"https://www.youtube.com" stringByAppendingString:js];
        [self get:js text:^(NSString *code) {
            NSString *re = @"clientId:\"([-\\w]+\\.apps\\.googleusercontent\\.com)\",\\n?[$\\w]+:\"(\\w+)\"";
            NSString *cid = FTMatch(code, re, 1), *secret = FTMatch(code, re, 2);
            if (cid && secret) { self->_clientSecret = secret; self->_clientId = cid; }
            block(cid && secret);
        }];
    }];
}

- (void)oauth:(NSString *)path body:(NSDictionary *)body done:(void (^)(NSDictionary *json, NSError *error))block {
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[@"https://www.youtube.com/o/oauth2/" stringByAppendingString:path]]];
    [r setHTTPMethod:@"POST"];
    [r setHTTPBody:[NSJSONSerialization dataWithJSONObject:body options:0 error:NULL]];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [r setValue:FTUserAgentTV forHTTPHeaderField:@"User-Agent"];
    [FTNet send:r completion:^(NSData *d, NSInteger status, NSError *e) {
        id j = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:NULL] : nil;
        block([j isKindOfClass:[NSDictionary class]] ? j : nil, e);
    }];
}

#pragma mark Sign-in

static void FTMain(dispatch_block_t b) { dispatch_async(dispatch_get_main_queue(), b); }

- (void)beginWithCode:(void (^)(NSString *, NSString *))onCode done:(void (^)(NSError *))done {
    NSUInteger attempt = ++_attempt;
    [self loadClient:^(BOOL ok) {
        if (!ok) { FTMain(^{ if (attempt == self->_attempt) done(FTError(FTStr(@"Could not prepare the sign-in. Check your internet connection and try again."))); }); return; }
        NSDictionary *body = [NSDictionary dictionaryWithObjectsAndKeys:self->_clientId, @"client_id", [self deviceId], @"device_id",
                              @"ytlr::", @"model_name", kScope, @"scope", nil];
        [self oauth:@"device/code" body:body done:^(NSDictionary *j, NSError *e) {
            NSString *device = FTGetString(j, @"device_code"), *code = FTGetString(j, @"user_code");
            FTMain(^{
                if (attempt != self->_attempt) return;
                if (!device || !code) { done(e ?: FTError(FTStr(@"YouTube did not provide a sign-in code."))); return; }
                onCode(code, FTGetString(j, @"verification_url") ?: @"https://www.google.com/device");
                [self poll:device interval:MAX(5, [FTGetString(j, @"interval") doubleValue])
                     until:[NSDate timeIntervalSinceReferenceDate] + [FTGetString(j, @"expires_in") doubleValue] attempt:attempt done:done];
            });
        }];
    }];
}

- (void)poll:(NSString *)device interval:(double)interval until:(NSTimeInterval)until attempt:(NSUInteger)attempt done:(void (^)(NSError *))done {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(interval * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (attempt != self->_attempt) return;
        if ([NSDate timeIntervalSinceReferenceDate] > until) { done(FTError(FTStr(@"The code has expired. Request a new one."))); return; }
        NSDictionary *body = [NSDictionary dictionaryWithObjectsAndKeys:device, @"code", self->_clientId, @"client_id",
                              self->_clientSecret, @"client_secret", @"http://oauth.net/grant_type/device/1.0", @"grant_type", nil];
        [self oauth:@"token" body:body done:^(NSDictionary *j, NSError *e) {
            FTMain(^{
                if (attempt != self->_attempt) return;
                NSString *refresh = FTGetString(j, @"refresh_token");
                NSString *error = FTGetString(j, @"error");
                if (refresh) {
                    @synchronized(self) { self->_refresh = refresh; }
                    [self save:refresh];
                    [self accept:j];
                    [self loadAccount];
                    done(nil);
                    [[NSNotificationCenter defaultCenter] postNotificationName:FTAuthChanged object:nil];
                } else if (!error || [error isEqualToString:@"authorization_pending"] || [error isEqualToString:@"slow_down"]) {
                    BOOL slow = [error isEqualToString:@"slow_down"];
                    [self poll:device interval:interval + (slow ? 5 : 0) until:until attempt:attempt done:done];
                } else {
                    done(FTError([error isEqualToString:@"access_denied"] ? FTStr(@"The sign-in was declined.") : [NSString stringWithFormat:FTStr(@"Sign-in failed: %@"), error]));
                }
            });
        }];
    });
}

- (void)cancel { _attempt++; }

- (void)signOut {
    _attempt++;
    @synchronized(self) { _refresh = nil; _header = nil; }
    [self save:nil];
    self.accountName = self.accountPhoto = nil;
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"accountName"];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"accountPhoto"];
    [[NSNotificationCenter defaultCenter] postNotificationName:FTAuthChanged object:nil];
}

- (NSString *)deviceId {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    NSString *s = [d stringForKey:@"deviceId"];
    if (!s) { s = CFBridgingRelease(CFUUIDCreateString(NULL, (__bridge CFUUIDRef)CFBridgingRelease(CFUUIDCreate(NULL)))); [d setObject:s forKey:@"deviceId"]; }
    return s;
}

- (void)loadAccount {
    if (!self.signedIn) return;
    [FTAPI account:^(NSString *name, NSString *photo) {
        if (!name || !self.signedIn) return;
        if ([name isEqualToString:self.accountName] && (photo == self.accountPhoto || [photo isEqualToString:self.accountPhoto])) return;
        self.accountName = name;
        self.accountPhoto = photo;
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        [d setObject:name forKey:@"accountName"];
        if (photo) [d setObject:photo forKey:@"accountPhoto"]; else [d removeObjectForKey:@"accountPhoto"];
        [[NSNotificationCenter defaultCenter] postNotificationName:FTAuthChanged object:@"name"];
    }];
}

#pragma mark Access token

- (void)accept:(NSDictionary *)j {
    NSString *token = FTGetString(j, @"access_token");
    if (!token) return;
    double life = [FTGetString(j, @"expires_in") doubleValue] ?: 3600;
    @synchronized(self) {
        _header = [@"Bearer " stringByAppendingString:token];
        _expires = [NSDate timeIntervalSinceReferenceDate] + life - MIN(600, life / 6);
    }
}

- (void)invalidateHeader { @synchronized(self) { _header = nil; } }

- (void)withHeader:(void (^)(NSString *))block {
    NSString *refresh, *ready = nil;
    BOOL start = NO;
    block = [block copy];
    @synchronized(self) {
        refresh = _refresh;
        if (_header && [NSDate timeIntervalSinceReferenceDate] < _expires) ready = _header;
        if (refresh && !ready) {
            if (!_waiting) { _waiting = [NSMutableArray array]; start = YES; }
            [_waiting addObject:block];
        }
    }
    if (!refresh || ready) {
        dispatch_async(dispatch_get_global_queue(0, 0), ^{ block(ready); });
        return;
    }
    if (!start) return;
    void (^flush)(void) = ^{
        NSArray *blocks; NSString *h;
        @synchronized(self) { blocks = self->_waiting; self->_waiting = nil; h = self->_header; }
        for (void (^b)(NSString *) in blocks) b(h);
    };
    [self loadClient:^(BOOL ok) {
        if (!ok) { flush(); return; }
        NSDictionary *body = [NSDictionary dictionaryWithObjectsAndKeys:refresh, @"refresh_token", self->_clientId, @"client_id",
                              self->_clientSecret, @"client_secret", @"refresh_token", @"grant_type", nil];
        [self oauth:@"token" body:body done:^(NSDictionary *j, NSError *e) {
            [self accept:j];
            // The user revoked access in the Google account.
            if ([FTGetString(j, @"error") isEqualToString:@"invalid_grant"]) FTMain(^{ [self signOut]; });
            flush();
        }];
    }];
}
@end
