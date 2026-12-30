#import "FTStore.h"
#import "FTCore.h"

NSString *const FTStoreChanged = @"FTStoreChanged";

@interface FTStore () { NSMutableDictionary *_d; dispatch_queue_t _disk; }
@end

@implementation FTStore

+ (FTStore *)shared {
    static FTStore *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [[FTStore alloc] init]; });
    return s;
}

- (id)init {
    if ((self = [super init])) {
        _disk = dispatch_queue_create("FTStore", NULL);
        NSData *data = [NSData dataWithContentsOfFile:FTSupportPath(@"library.plist")];
        id d = data ? [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListMutableContainers format:NULL error:NULL] : nil;
        _d = [d isKindOfClass:[NSDictionary class]] ? d : [NSMutableDictionary dictionary];
    }
    return self;
}

- (NSMutableArray *)list:(NSString *)key {
    NSMutableArray *a = [_d objectForKey:key];
    if (!a) { a = [NSMutableArray array]; [_d setObject:a forKey:key]; }
    return a;
}

- (void)write {
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:_d format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
    // The flash of the iPad can take a tenth of a second.
    if (data) dispatch_async(_disk, ^{ [data writeToFile:FTSupportPath(@"library.plist") atomically:YES]; });
    [[NSNotificationCenter defaultCenter] postNotificationName:FTStoreChanged object:nil];
}

- (void)flush { dispatch_sync(_disk, ^{}); }

- (NSUInteger)indexOf:(NSString *)itemId in:(NSArray *)list {
    for (NSUInteger i = 0; i < [list count]; i++) if ([[[list objectAtIndex:i] objectForKey:@"itemId"] isEqual:itemId]) return i;
    return NSNotFound;
}

- (NSArray *)items:(NSString *)key {
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *p in [self list:key]) {
        FTItem *i = [FTItem itemWithPlist:p];
        double len = [[p objectForKey:@"length"] doubleValue];
        if (len > 0) i.progress = (float)([[p objectForKey:@"position"] doubleValue] / len);
        if (i) [out addObject:i];
    }
    return out;
}

- (NSArray *)history { return [self items:@"history"]; }
- (NSArray *)saved { return [self items:@"saved"]; }
- (NSArray *)channels { return [self items:@"channels"]; }

- (void)watched:(FTItem *)item position:(double)position length:(double)length {
    if (!item.itemId) return;
    NSMutableArray *h = [self list:@"history"];
    NSUInteger i = [self indexOf:item.itemId in:h];
    if (i != NSNotFound) [h removeObjectAtIndex:i];
    NSMutableDictionary *p = [NSMutableDictionary dictionaryWithDictionary:[item plist]];
    [p setObject:[NSNumber numberWithDouble:position] forKey:@"position"];
    [p setObject:[NSNumber numberWithDouble:length] forKey:@"length"];
    [h insertObject:p atIndex:0];
    while ([h count] > 200) [h removeLastObject];
    [self write];
}

- (double)positionFor:(NSString *)videoId {
    NSArray *h = [self list:@"history"];
    NSUInteger i = [self indexOf:videoId in:h];
    if (i == NSNotFound) return 0;
    double pos = [[[h objectAtIndex:i] objectForKey:@"position"] doubleValue], len = [[[h objectAtIndex:i] objectForKey:@"length"] doubleValue];
    return [FTItem resume:pos length:len];
}

- (void)clearHistory { [[self list:@"history"] removeAllObjects]; [[self list:@"searches"] removeAllObjects]; [self write]; }

- (void)forget:(NSString *)videoId {
    NSMutableArray *h = [self list:@"history"];
    NSUInteger i = [self indexOf:videoId in:h];
    if (i == NSNotFound) return;
    [h removeObjectAtIndex:i];
    [self write];
}

- (void)toggle:(FTItem *)item in:(NSString *)key {
    if (!item.itemId || !item.title) return;
    NSMutableArray *l = [self list:key];
    NSUInteger i = [self indexOf:item.itemId in:l];
    if (i == NSNotFound) [l insertObject:[item plist] atIndex:0]; else [l removeObjectAtIndex:i];
    [self write];
}
- (BOOL)isSaved:(NSString *)videoId { return [self indexOf:videoId in:[self list:@"saved"]] != NSNotFound; }
- (void)toggleSaved:(FTItem *)item { [self toggle:item in:@"saved"]; }
- (BOOL)isSubscribed:(NSString *)channelId { return [self indexOf:channelId in:[self list:@"channels"]] != NSNotFound; }
- (void)toggleChannel:(FTItem *)channel { [self toggle:channel in:@"channels"]; }

// The page of a video names several channels at once when they made it together, and shows no picture then.
- (void)refreshChannel:(NSString *)channelId title:(NSString *)title thumb:(NSString *)thumb {
    NSMutableArray *l = [self list:@"channels"];
    NSUInteger i = [self indexOf:channelId in:l];
    if (i == NSNotFound) return;
    NSDictionary *old = [l objectAtIndex:i];
    NSMutableDictionary *p = [NSMutableDictionary dictionaryWithDictionary:old];
    if ([title length]) [p setObject:title forKey:@"title"];
    if (thumb && ![p objectForKey:@"thumb"]) [p setObject:thumb forKey:@"thumb"];
    if ([p isEqual:old]) return;
    [l replaceObjectAtIndex:i withObject:p];
    [self write];
}

- (NSArray *)recentSearches { return [NSArray arrayWithArray:[self list:@"searches"]]; }
- (void)addSearch:(NSString *)query {
    NSMutableArray *l = [self list:@"searches"];
    [l removeObject:query];
    [l insertObject:query atIndex:0];
    while ([l count] > 15) [l removeLastObject];
    [self write];
}
@end
