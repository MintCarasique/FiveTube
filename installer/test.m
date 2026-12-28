// Runs the transfer over a TCP connection to the fake device in test.py: test FILE.ipa AFC_PORT PROXY_PORT
#import "Install.h"
#import <arpa/inet.h>
#import <unistd.h>
@interface Tcp : NSObject <Link> { int fd; }
@end
@implementation Tcp
- (id)initWithPort:(int)port {
    self = [super init];
    struct sockaddr_in a = {.sin_family = AF_INET, .sin_port = htons(port), .sin_addr.s_addr = htonl(INADDR_LOOPBACK)};
    fd = socket(AF_INET, SOCK_STREAM, 0);
    return connect(fd, (void *)&a, sizeof a) ? nil : self;
}
- (BOOL)send:(const void *)b length:(size_t)n { for (const char *p = b; n;) { ssize_t k = write(fd, p, n); if (k <= 0) return NO; p += k; n -= k; } return YES; }
- (BOOL)receive:(void *)b length:(size_t)n { for (char *p = b; n;) { ssize_t k = read(fd, p, n); if (k <= 0) return NO; p += k; n -= k; } return YES; }
- (void)dealloc { close(fd); }
@end
int main(int c, const char **v) { @autoreleasepool {
    signal(SIGPIPE, SIG_IGN);
    NSError *e = nil;
    Package *p = [Package open:@(v[1]) error:&e];
    if (p && c > 5) e = [p refusalForOS:@(v[4]) type:@(v[5])];
    __block double last = 0;
    Progress up = ^(double x, NSString *t) { if (x < last) abort(); last = x; };
    NSString *r = p && !e ? Upload([[Tcp alloc] initWithPort:atoi(v[2])], p, up, &e) : nil;
    last = 0;
    BOOL ok = r && Install([[Tcp alloc] initWithPort:atoi(v[3])], p, r, up, &e);
    printf("%s", ok ? "OK" : e.localizedDescription.UTF8String);
    return !ok;
} }
