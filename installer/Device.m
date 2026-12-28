#import "Device.h"
#import <dlfcn.h>

// MobileDevice has no public header. These are the parts used here.
typedef const void *AMDeviceRef, *ServiceRef;
typedef struct { AMDeviceRef device; unsigned int message; } Event;     // 1 connected, 2 disconnected
static struct {
    int (*subscribe)(void (*)(Event *, void *), unsigned, unsigned, void *, void **);
    int (*interface)(AMDeviceRef);
    CFStringRef (*udid)(AMDeviceRef);
    int (*connect)(AMDeviceRef), (*disconnect)(AMDeviceRef), (*paired)(AMDeviceRef), (*pair)(AMDeviceRef), (*validate)(AMDeviceRef);
    int (*startSession)(AMDeviceRef), (*stopSession)(AMDeviceRef);
    CFTypeRef (*value)(AMDeviceRef, CFStringRef, CFStringRef);
    int (*startService)(AMDeviceRef, CFStringRef, CFDictionaryRef, ServiceRef *);
    ssize_t (*send)(ServiceRef, const void *, size_t);
    ssize_t (*receive)(ServiceRef, void *, size_t);
    void (*invalidate)(ServiceRef);
    CFStringRef (*errorText)(int);
} MD;

static BOOL Load(void) {
    void *h = dlopen("/System/Library/PrivateFrameworks/MobileDevice.framework/MobileDevice", RTLD_NOW)
        ?: dlopen("/Library/Apple/System/Library/PrivateFrameworks/MobileDevice.framework/MobileDevice", RTLD_NOW);
    if (!h) return NO;
#define GET(field, name) if (!(MD.field = dlsym(h, name))) return NO
    GET(subscribe, "AMDeviceNotificationSubscribe");
    GET(interface, "AMDeviceGetInterfaceType");
    GET(udid, "AMDeviceCopyDeviceIdentifier");
    GET(connect, "AMDeviceConnect");
    GET(disconnect, "AMDeviceDisconnect");
    GET(paired, "AMDeviceIsPaired");
    GET(pair, "AMDevicePair");
    GET(validate, "AMDeviceValidatePairing");
    GET(startSession, "AMDeviceStartSession");
    GET(stopSession, "AMDeviceStopSession");
    GET(value, "AMDeviceCopyValue");
    GET(startService, "AMDeviceSecureStartService");
    GET(send, "AMDServiceConnectionSend");
    GET(receive, "AMDServiceConnectionReceive");
    GET(invalidate, "AMDServiceConnectionInvalidate");
#undef GET
    MD.errorText = dlsym(h, "AMDCopyErrorText");
    return YES;
}

static NSError *Trouble(NSString *what, int code) {
    NSString *text = MD.errorText ? CFBridgingRelease(MD.errorText(code)) : nil;
    return Fail(@"%@ (0x%08x%@)", what, code, text.length ? [@": " stringByAppendingString:text] : @"");
}

@interface Service : NSObject <Link> {
@public
    ServiceRef ref;
}
@end
@implementation Service
- (BOOL)send:(const void *)bytes length:(size_t)length {
    for (const char *p = bytes; length;) {
        ssize_t n = MD.send(ref, p, length);
        if (n <= 0) return NO;
        p += n; length -= (size_t)n;
    }
    return YES;
}
- (BOOL)receive:(void *)bytes length:(size_t)length {
    for (char *p = bytes; length;) {
        ssize_t n = MD.receive(ref, p, length);
        if (n <= 0) return NO;
        p += n; length -= (size_t)n;
    }
    return YES;
}
- (void)dealloc { if (ref) { MD.invalidate(ref); CFRelease(ref); } }
@end

@implementation Device {
    AMDeviceRef _ref;
}
@synthesize name = _name;
static NSMutableArray<Device *> *devices;
static void (^changed)(NSArray *);

static void Notice(Event *e, void *context) {
    if (e->message != 1 && e->message != 2) return;
    NSString *udid = CFBridgingRelease(MD.udid(e->device));
    if (e->message == 1 && MD.interface(e->device) != 1) return;        // Wi-Fi
    for (Device *d in [devices copy]) if ([d.udid isEqual:udid] && (e->message == 1 || d->_ref == e->device)) [devices removeObject:d];
    if (e->message == 1) {
        Device *d = [[Device alloc] init];
        d->_ref = CFRetain(e->device);
        d->_udid = udid;
        [d describe];
        [devices addObject:d];
    }
    changed([devices copy]);
}

+ (BOOL)watch:(void (^)(NSArray<Device *> *))block error:(NSError **)error {
    static void *subscription;
    if (!Load()) { if (error) *error = Fail(@"Эта версия macOS не даёт доступа к устройствам iOS."); return NO; }
    devices = [NSMutableArray array];
    changed = [block copy];
    int e = MD.subscribe(Notice, 0, 0, NULL, &subscription);
    if (e) { if (error) *error = Trouble(@"Не удалось начать поиск устройств.", e); return NO; }
    return YES;
}

- (void)dealloc { if (_ref) CFRelease(_ref); }

- (void)describe {
    if (MD.connect(_ref)) return;
    _name = CFBridgingRelease(MD.value(_ref, NULL, CFSTR("DeviceName")));
    _type = CFBridgingRelease(MD.value(_ref, NULL, CFSTR("ProductType")));
    _os = CFBridgingRelease(MD.value(_ref, NULL, CFSTR("ProductVersion")));
    MD.disconnect(_ref);
}
- (NSString *)name { return _name ?: @"Устройство iOS"; }

// A session is needed only to start a service; the service then lives on its own.
- (Service *)start:(NSString *)name error:(NSError **)error {
    int e = MD.connect(_ref);
    if (e) { if (error) *error = Trouble(@"Устройство не отвечает. Переподключите кабель.", e); return nil; }
    Service *s = nil;
    NSString *stage = @"Нет доверия между Маком и устройством. Разблокируйте экран, подтвердите доверие, если устройство спросит, и повторите.";
    if (!MD.paired(_ref) || MD.validate(_ref)) e = MD.pair(_ref) ?: MD.validate(_ref);
    if (!e) {
        stage = @"Не удалось открыть защищённое соединение с устройством.";
        e = MD.startSession(_ref);
    }
    if (!e) {
        stage = @"Служба установки на устройстве не запустилась.";
        ServiceRef r = NULL;
        e = MD.startService(_ref, (__bridge CFStringRef)name, NULL, &r);
        if (!e && r) { s = [[Service alloc] init]; s->ref = r; }
        MD.stopSession(_ref);
    }
    MD.disconnect(_ref);
    if (!s && error) *error = Trouble(stage, e);
    return s;
}

- (BOOL)install:(Package *)p progress:(Progress)progress error:(NSError **)error {
    if (!_os) [self describe];
    NSError *no = [p refusalForOS:_os type:_type];
    if (no) { if (error) *error = no; return NO; }
    progress(0, @"Подключение");
    Service *afc = [self start:@"com.apple.afc" error:error];
    if (!afc) return NO;
    // Copying is the first half of the bar, installing the second.
    NSString *remote = Upload(afc, p, ^(double x, NSString *t) { progress(x / 2, t); }, error);
    afc = nil;
    Service *proxy = remote ? [self start:@"com.apple.mobile.installation_proxy" error:error] : nil;
    return proxy && Install(proxy, p, remote, ^(double x, NSString *t) { progress(0.5 + x / 2, t); }, error);
}
@end
