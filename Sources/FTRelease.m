#import "FTRelease.h"
#import "FTNet.h"
#import <CommonCrypto/CommonDigest.h>

static NSString *const kLatest = @"https://api.github.com/repos/MintCarasique/FiveTube/releases/latest";
static NSString *const kFiles = @"https://github.com/MintCarasique/FiveTube/releases/download/";

static id FTTyped(id value, Class kind) { return [value isKindOfClass:kind] ? value : nil; }
static NSError *FTReleaseError(NSInteger code) { return [NSError errorWithDomain:@"FTRelease" code:code userInfo:nil]; }

@implementation FTRelease { NSArray *_files; }
@synthesize version = _version, notes = _notes;

+ (NSURLRequest *)request:(NSString *)address {
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:address] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:30];
    [r setValue:@"FiveTube" forHTTPHeaderField:@"User-Agent"];
    return r;
}

+ (void)latest:(void (^)(FTRelease *, NSError *))block {
    [FTNet send:[self request:kLatest] completion:^(NSData *data, NSInteger status, NSError *error) {
        NSDictionary *d = data && status == 200 ? FTTyped([NSJSONSerialization JSONObjectWithData:data options:0 error:NULL], [NSDictionary class]) : nil;
        NSString *tag = FTTyped([d objectForKey:@"tag_name"], [NSString class]);
        if (![tag hasPrefix:@"v"]) { block(nil, error ?: FTReleaseError(status)); return; }
        FTRelease *r = [[FTRelease alloc] init];
        r->_version = [tag substringFromIndex:1];
        r->_notes = FTTyped([d objectForKey:@"body"], [NSString class]) ?: @"";
        r->_files = FTTyped([d objectForKey:@"assets"], [NSArray class]);
        block(r, nil);
    }];
}

- (BOOL)isNewerThan:(NSString *)version { return [_version compare:version options:NSNumericSearch] == NSOrderedDescending; }

- (void)download:(NSString *)name progress:(void (^)(float))progress completion:(void (^)(NSData *, NSError *))block {
    NSString *address = nil, *digest = nil;
    double size = 0;
    for (NSDictionary *f in _files) {
        if (![FTTyped(f, [NSDictionary class]) isEqual:f] || ![[f objectForKey:@"name"] isEqual:name]) continue;
        address = FTTyped([f objectForKey:@"browser_download_url"], [NSString class]);
        digest = FTTyped([f objectForKey:@"digest"], [NSString class]);
        size = [FTTyped([f objectForKey:@"size"], [NSNumber class]) doubleValue];
    }
    if (![address hasPrefix:kFiles] || ![digest hasPrefix:@"sha256:"] || size <= 0 || size > 30e6) { block(nil, FTReleaseError(404)); return; }
    [FTNet send:[FTRelease request:address] progress:^(NSUInteger have) { if (progress) progress((float)MIN(1, have / size)); }
     completion:^(NSData *data, NSInteger status, NSError *error) {
        if (!data || status != 200) { block(nil, error ?: FTReleaseError(status)); return; }
        unsigned char sum[CC_SHA256_DIGEST_LENGTH];
        CC_SHA256([data bytes], (CC_LONG)[data length], sum);
        NSMutableString *have = [NSMutableString stringWithString:@"sha256:"];
        for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [have appendFormat:@"%02x", sum[i]];
        if ([have isEqualToString:[digest lowercaseString]]) block(data, nil); else block(nil, FTReleaseError(1));
    }];
}
@end
