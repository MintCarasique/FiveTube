#import "Install.h"
#import <zlib.h>

NSError *Fail(NSString *format, ...) {
    va_list a;
    va_start(a, format);
    NSString *s = [[NSString alloc] initWithFormat:format arguments:a];
    va_end(a);
    return [NSError errorWithDomain:@"IPAInstaller" code:1 userInfo:@{NSLocalizedDescriptionKey: s}];
}

#pragma mark Archive

// Only what an .ipa needs: the central directory, stored and deflated entries, no zip64.
static uint32_t Num(const uint8_t *p, int size) { return size == 2 ? p[0] | p[1] << 8 : p[0] | p[1] << 8 | p[2] << 16 | (uint32_t)p[3] << 24; }

// Calls back with every entry's name (raw bytes read as Latin-1, so any name survives) and directory record.
static BOOL List(NSData *zip, void (^each)(NSString *name, const uint8_t *record)) {
    const uint8_t *b = zip.bytes;
    NSUInteger n = zip.length;
    if (n < 22) return NO;
    NSUInteger end = n - 22, lowest = end > 65535 ? end - 65535 : 0;
    while (Num(b + end, 4) != 0x06054b50) if (end-- == lowest) return NO;
    uint32_t count = Num(b + end + 10, 2);
    uint64_t at = Num(b + end + 16, 4);
    if (count == 0xFFFF || at == 0xFFFFFFFF) return NO;
    while (count--) {
        if (at + 46 > n || Num(b + at, 4) != 0x02014b50) return NO;
        uint32_t name = Num(b + at + 28, 2);
        if (at + 46 + name > n) return NO;
        each([[NSString alloc] initWithBytes:b + at + 46 length:name encoding:NSISOLatin1StringEncoding], b + at);
        at += 46 + name + Num(b + at + 30, 2) + Num(b + at + 32, 2);
    }
    return YES;
}

static NSData *Entry(NSData *zip, const uint8_t *record) {
    if (!record) return nil;
    const uint8_t *b = zip.bytes;
    uint32_t method = Num(record + 10, 2), packed = Num(record + 20, 4), size = Num(record + 24, 4);
    uint64_t at = Num(record + 42, 4);
    if (at + 30 > zip.length || Num(b + at, 4) != 0x04034b50 || size > 64 << 20) return nil;
    at += 30 + Num(b + at + 26, 2) + Num(b + at + 28, 2);
    if (at + packed > zip.length) return nil;
    if (method == 0) return [NSData dataWithBytes:b + at length:packed];
    if (method != 8) return nil;
    NSMutableData *d = [NSMutableData dataWithLength:size];
    z_stream z = {.next_in = (Bytef *)b + at, .avail_in = packed, .next_out = d.mutableBytes, .avail_out = size};
    if (inflateInit2(&z, -15) != Z_OK) return nil;
    int r = inflate(&z, Z_FINISH);
    inflateEnd(&z);
    return r == Z_STREAM_END && z.total_out == size ? d : nil;
}

@implementation Package
+ (Package *)open:(NSString *)path error:(NSError **)error {
    path = path.stringByStandardizingPath;
    if (![path hasPrefix:@"/"]) path = [NSFileManager.defaultManager.currentDirectoryPath stringByAppendingPathComponent:path];
    NSData *zip = [NSData dataWithContentsOfFile:path options:NSDataReadingMappedAlways error:NULL];
    __block const uint8_t *info = NULL, *sinf = NULL, *metadata = NULL;
    BOOL read = zip && List(zip, ^(NSString *n, const uint8_t *record) {
        NSArray *p = [n componentsSeparatedByString:@"/"];
        BOOL app = p.count > 2 && [p[0] isEqual:@"Payload"] && [p[1] hasSuffix:@".app"];
        if (app && p.count == 3 && [p[2] isEqual:@"Info.plist"]) info = record;
        if (app && p.count == 4 && [p[2] isEqual:@"SC_Info"] && [n hasSuffix:@".sinf"]) sinf = record;
        if ([n isEqual:@"iTunesMetadata.plist"]) metadata = record;
    });
    if (!read) { if (error) *error = Fail(@"Не удалось прочитать «%@»: это не архив .ipa или он больше 4 ГБ.", path.lastPathComponent); return nil; }
    NSData *raw = Entry(zip, info);
    NSDictionary *d = raw ? [NSPropertyListSerialization propertyListWithData:raw options:0 format:NULL error:NULL] : nil;
    if (![d isKindOfClass:NSDictionary.class] || ![d[@"CFBundleIdentifier"] isKindOfClass:NSString.class]) {
        if (error) *error = Fail(@"В «%@» нет приложения iOS.", path.lastPathComponent);
        return nil;
    }
    Package *me = [[Package alloc] init];
    me->_path = path;
    me->_bundleId = d[@"CFBundleIdentifier"];
    me->_name = [d[@"CFBundleDisplayName"] length] ? d[@"CFBundleDisplayName"] : d[@"CFBundleName"] ?: me->_bundleId;
    me->_version = d[@"CFBundleShortVersionString"] ?: d[@"CFBundleVersion"] ?: @"";
    me->_minimumOS = d[@"MinimumOSVersion"];
    me->_families = [d[@"UIDeviceFamily"] isKindOfClass:NSArray.class] ? d[@"UIDeviceFamily"] : @[];
    me->_sinf = Entry(zip, sinf);
    me->_metadata = Entry(zip, metadata);
    return me;
}

- (NSError *)refusalForOS:(NSString *)os type:(NSString *)type {
    if (_minimumOS && os && [os compare:_minimumOS options:NSNumericSearch] == NSOrderedAscending && ![[os stringByAppendingString:@".0"] isEqual:_minimumOS])
        return Fail(@"«%@» требует iOS %@, а на устройстве %@.", _name, _minimumOS, os);
    BOOL iPadOnly = _families.count && ![[_families valueForKey:@"intValue"] containsObject:@1];
    if (iPadOnly && type && ![type hasPrefix:@"iPad"]) return Fail(@"«%@» работает только на iPad.", _name);
    return nil;
}
@end

#pragma mark AFC

typedef struct { char magic[8]; uint64_t total, header, number, operation; } AFCHead;   // little-endian, as are all Macs
enum { AFCStatus = 1, AFCRemove = 8, AFCMakeDir = 9, AFCOpen = 13, AFCOpened = 14, AFCWrite = 16, AFCClose = 20 };

// One request and its answer. `body` counts as part of the header, `payload` follows it.
static BOOL Ask(id<Link> l, uint64_t *number, uint64_t op, NSData *body, NSData *payload, uint64_t *value, NSError **error) {
    AFCHead h = {{'C','F','A','6','L','P','A','A'}, 40 + body.length + payload.length, 40 + body.length, (*number)++, op};
    AFCHead r;
    uint64_t code = 0;
    BOOL ok = [l send:&h length:sizeof h] && [l send:body.bytes length:body.length] && (!payload.length || [l send:payload.bytes length:payload.length])
        && [l receive:&r length:sizeof r];
    if (ok && (memcmp(r.magic, h.magic, 8) || r.total < 40 || r.total > 1 << 20)) ok = NO;
    if (ok) {
        NSMutableData *rest = [NSMutableData dataWithLength:r.total - 40];
        ok = !rest.length || [l receive:rest.mutableBytes length:rest.length];
        if (rest.length >= 8) memcpy(&code, rest.bytes, 8);
    }
    if (!ok) { if (error) *error = Fail(@"Связь с устройством прервалась при копировании."); return NO; }
    if (r.operation == AFCStatus && code) {
        if (error) *error = code == 18 ? Fail(@"На устройстве не хватает места.") : Fail(@"Устройство отказалось принять файл (AFC %llu).", code);
        return NO;
    }
    if (value) *value = code;
    return YES;
}

NSString *Upload(id<Link> l, Package *p, Progress progress, NSError **error) {
    NSFileHandle *f = [NSFileHandle fileHandleForReadingAtPath:p.path];
    uint64_t size = [[NSFileManager.defaultManager attributesOfItemAtPath:p.path error:NULL] fileSize], sent = 0, n = 0, file = 0;
    if (!f || !size) { if (error) *error = Fail(@"Не удалось прочитать «%@».", p.path.lastPathComponent); return nil; }
    // The bundle id gives a plain name, whatever the file on the Mac is called.
    NSString *remote = [NSString stringWithFormat:@"PublicStaging/%@.ipa", p.bundleId];
    NSData *(^text)(NSString *) = ^(NSString *s) { const char *c = s.UTF8String; return [NSData dataWithBytes:c length:strlen(c) + 1]; };
    Ask(l, &n, AFCMakeDir, text(@"PublicStaging"), nil, NULL, NULL);     // usually exists already
    uint64_t mode = 3;                                                   // write, create, truncate
    NSMutableData *open = [NSMutableData dataWithBytes:&mode length:8];
    [open appendData:text(remote)];
    if (!Ask(l, &n, AFCOpen, open, nil, &file, error)) return nil;
    NSData *handle = [NSData dataWithBytes:&file length:8];
    NSError *bad = nil;         // set outside the pool, which would free an autoreleased one
    while (sent < size && !bad) @autoreleasepool {
        NSData *d = [f readDataOfLength:64 * 1024];
        if (!d.length) { bad = Fail(@"Файл изменился во время копирования."); break; }
        NSError *e = nil;
        if (!Ask(l, &n, AFCWrite, handle, d, NULL, &e)) { bad = e; break; }
        sent += d.length;
        progress((double)sent / size, @"Копирование");
    }
    if (bad) { if (error) *error = bad; return nil; }
    return Ask(l, &n, AFCClose, handle, nil, NULL, error) ? remote : nil;
}

#pragma mark installation_proxy

static NSString *Explain(NSString *code, NSString *details) {
    NSDictionary *known = @{
        @"ApplicationVerificationFailed": @"Устройство не приняло подпись приложения. Для неподписанных .ipa нужны jailbreak и AppSync под вашу версию iOS.",
        @"DeviceOSVersionTooLow": @"На устройстве слишком старая iOS для этого приложения.",
        @"IncorrectArchitecture": @"Приложение собрано для другого процессора.",
        @"DeviceNotSupportedByThinning": @"Это приложение не подходит к вашему устройству.",
        @"MismatchedApplicationIdentifierEntitlement": @"Приложение уже стоит с другой подписью. Удалите его с устройства и попробуйте снова.",
        @"PackageExtractionFailed": @"Устройство не смогло распаковать архив. Возможно, не хватает места или файл повреждён.",
    };
    NSString *s = known[code] ?: @"Устройство не установило приложение.";
    return [NSString stringWithFormat:@"%@ (%@%@)", s, code, details.length ? [@": " stringByAppendingString:details] : @""];
}

BOOL Install(id<Link> l, Package *p, NSString *remote, Progress progress, NSError **error) {
    NSMutableDictionary *options = [@{@"CFBundleIdentifier": p.bundleId} mutableCopy];
    if (p.sinf) options[@"ApplicationSINF"] = p.sinf;
    if (p.metadata) options[@"iTunesMetadata"] = p.metadata;
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:@{@"Command": @"Install", @"PackagePath": remote, @"ClientOptions": options}
                                                           format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL];
    uint32_t len = htonl((uint32_t)d.length);
    BOOL ok = [l send:&len length:4] && [l send:d.bytes length:d.length];
    NSError *bad = nil;
    while (ok) @autoreleasepool {
        if (![l receive:&len length:4] || ntohl(len) > 16 << 20) break;
        NSMutableData *r = [NSMutableData dataWithLength:ntohl(len)];
        if (![l receive:r.mutableBytes length:r.length]) break;
        NSDictionary *m = [NSPropertyListSerialization propertyListWithData:r options:0 format:NULL error:NULL];
        if (![m isKindOfClass:NSDictionary.class]) break;
        if (m[@"Error"]) { bad = Fail(@"%@", Explain([m[@"Error"] description], m[@"ErrorDescription"])); break; }
        if ([m[@"Status"] isEqual:@"Complete"]) { progress(1, @"Готово"); return YES; }
        if (m[@"PercentComplete"]) progress([m[@"PercentComplete"] doubleValue] / 100, @"Установка");
    }
    if (error) *error = bad ?: Fail(@"Связь с устройством прервалась во время установки.");
    return NO;
}
