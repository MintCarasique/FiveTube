#import "FTCore.h"
#import <objc/runtime.h>

// iOS 5 has no -objectAtIndexedSubscript: and friends, and the SDK no longer ships the
// compatibility library that used to add them, so literals like dict[@"k"] need these.
@interface FTSubscripting : NSObject
@end

static id FTArrayGet(id self, SEL _cmd, NSUInteger i) { return [(NSArray *)self objectAtIndex:i]; }
static id FTDictGet(id self, SEL _cmd, id key) { return [(NSDictionary *)self objectForKey:key]; }
static void FTArraySet(id self, SEL _cmd, id obj, NSUInteger i) {
    NSMutableArray *a = self;
    if (i == [a count]) [a addObject:obj]; else [a replaceObjectAtIndex:i withObject:obj];
}
static void FTDictSet(id self, SEL _cmd, id obj, id key) {
    if (obj) [(NSMutableDictionary *)self setObject:obj forKey:key];
    else [(NSMutableDictionary *)self removeObjectForKey:key];
}

@implementation FTSubscripting
+ (void)load {
    // class_addMethod does nothing when the class already implements the method itself.
    struct { const char *cls; const char *sel; IMP imp; const char *types; } m[] = {
        {"NSArray", "objectAtIndexedSubscript:", (IMP)FTArrayGet, "@@:I"},
        {"NSDictionary", "objectForKeyedSubscript:", (IMP)FTDictGet, "@@:@"},
        {"NSMutableArray", "setObject:atIndexedSubscript:", (IMP)FTArraySet, "v@:@I"},
        {"NSMutableDictionary", "setObject:forKeyedSubscript:", (IMP)FTDictSet, "v@:@@"},
    };
    for (int i = 0; i < 4; i++) {
        Class c = objc_getClass(m[i].cls);
        SEL s = sel_registerName(m[i].sel);
        if (c && !class_getInstanceMethod(c, s)) class_addMethod(c, s, m[i].imp, m[i].types);
    }
}
@end

id FTGet(id root, NSString *path) {
    id cur = root;
    for (NSString *part in [path componentsSeparatedByString:@"."]) {
        if ([cur isKindOfClass:[NSDictionary class]]) {
            cur = [cur objectForKey:part];
        } else if ([cur isKindOfClass:[NSArray class]]) {
            NSInteger i = [part integerValue];
            cur = (i >= 0 && i < (NSInteger)[cur count]) ? [cur objectAtIndex:(NSUInteger)i] : nil;
        } else {
            return nil;
        }
    }
    return cur == [NSNull null] ? nil : cur;
}

NSString *FTGetString(id root, NSString *path) {
    id v = FTGet(root, path);
    if ([v isKindOfClass:[NSString class]]) return v;
    if ([v isKindOfClass:[NSNumber class]]) return [v stringValue];
    return nil;
}

id FTFind(id root, NSString *key) {
    if ([root isKindOfClass:[NSDictionary class]]) {
        id hit = [root objectForKey:key];
        if (hit && hit != [NSNull null]) return hit;
        for (id k in root) {
            hit = FTFind([root objectForKey:k], key);
            if (hit) return hit;
        }
    } else if ([root isKindOfClass:[NSArray class]]) {
        for (id v in root) {
            id hit = FTFind(v, key);
            if (hit) return hit;
        }
    }
    return nil;
}

NSString *FTText(id node) {
    if ([node isKindOfClass:[NSString class]]) return node;
    if (![node isKindOfClass:[NSDictionary class]]) return nil;
    NSString *s = FTGetString(node, @"simpleText") ?: FTGetString(node, @"content");
    if (s) return s;
    id runs = [node objectForKey:@"runs"];
    if (![runs isKindOfClass:[NSArray class]]) return nil;
    NSMutableString *out = [NSMutableString string];
    for (id r in runs) [out appendString:FTGetString(r, @"text") ?: @""];
    return out;
}

NSString *FTEscape(NSString *s) {
    return CFBridgingRelease(CFURLCreateStringByAddingPercentEscapes(NULL, (__bridge CFStringRef)s, NULL,
        CFSTR("!*'();:@&=+$,/?%#[]"), kCFStringEncodingUTF8));
}

NSString *FTTimeString(double seconds) {
    if (!(seconds > 0) || seconds > 1e7) seconds = 0;
    int t = (int)seconds;
    if (t >= 3600) return [NSString stringWithFormat:@"%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60];
    return [NSString stringWithFormat:@"%d:%02d", t / 60, t % 60];
}

double FTSeconds(NSString *time) {
    if (![time length] || [time rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789:"] invertedSet]].length) return 0;
    if ([time rangeOfString:@":"].location == NSNotFound) return 0;      // the number of videos in a playlist
    double t = 0;
    for (NSString *part in [time componentsSeparatedByString:@":"]) t = t * 60 + [part doubleValue];
    return t;
}

NSError *FTError(NSString *message) {
    return [NSError errorWithDomain:@"FiveTube" code:1
                           userInfo:[NSDictionary dictionaryWithObject:message ?: FTStr(@"Unknown error") forKey:NSLocalizedDescriptionKey]];
}

NSString *FTSupportPath(NSString *name) {
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) objectAtIndex:0];
    // A .deb install lives outside the sandbox and shares this folder with other apps.
    dir = [dir stringByAppendingPathComponent:@"FiveTube"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
    return [dir stringByAppendingPathComponent:name];
}

NSString *FTRandomHex(NSUInteger bytes) {
    NSMutableString *s = [NSMutableString string];
    for (NSUInteger i = 0; i < bytes; i++) [s appendFormat:@"%02x", (unsigned)(arc4random() & 0xff)];
    return s;
}

static UIColor *FTRGB(unsigned v) {
    return [UIColor colorWithRed:((v >> 16) & 255) / 255.0f green:((v >> 8) & 255) / 255.0f blue:(v & 255) / 255.0f alpha:1];
}

@implementation FTTheme
#define FT_COLOR(name, hex) + (UIColor *)name { static UIColor *c; if (!c) c = FTRGB(hex); return c; }
FT_COLOR(paper, 0xF4F1E9)
FT_COLOR(line, 0xCFC9BB)
FT_COLOR(accent, 0xFF4A3D)
FT_COLOR(accentInk, 0xB3170D)
FT_COLOR(text, 0x23272D)
FT_COLOR(secondary, 0x6C6F75)
FT_COLOR(light, 0xF1F4F7)
@end
