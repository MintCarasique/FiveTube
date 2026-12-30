#import "FTUpdate.h"
#import "FTCore.h"
#import "FTProxy.h"
#import "FTRelease.h"
#import "FTStore.h"
#import <spawn.h>
#import <sys/stat.h>
#import <sys/wait.h>

NSString *const FTUpdateChanged = @"FTUpdateChanged";
static NSString *const kOff = @"noUpdateCheck", *const kLast = @"updateChecked", *const kLater = @"updateLater";

@interface FTUpdate () <UIAlertViewDelegate> {
    FTRelease *_release;
    UIAlertView *_question, *_working;
    UIProgressView *_bar;
    UIBackgroundTaskIdentifier _task;
}
@end

@implementation FTUpdate
@synthesize status = _status, checking = _checking;

+ (FTUpdate *)shared {
    static FTUpdate *u;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ u = [[FTUpdate alloc] init]; u->_task = UIBackgroundTaskInvalid; });
    return u;
}

- (NSString *)installed { return [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"]; }
- (NSString *)offered { return _release.version; }
- (BOOL)automatic { return ![[NSUserDefaults standardUserDefaults] boolForKey:kOff]; }
- (void)setAutomatic:(BOOL)on { [[NSUserDefaults standardUserDefaults] setBool:!on forKey:kOff]; }
- (void)changed { [[NSNotificationCenter defaultCenter] postNotificationName:FTUpdateChanged object:self]; }

// Only the .deb brings it, and it is of use only as root's.
- (NSString *)helper {
    NSString *path = [[[NSBundle mainBundle] bundlePath] stringByAppendingPathComponent:@"update"];
    struct stat s;
    return stat([path fileSystemRepresentation], &s) == 0 && s.st_uid == 0 && (s.st_mode & S_ISUID) ? path : nil;
}

#pragma mark Looking

- (void)checkDaily {
    double now = [NSDate timeIntervalSinceReferenceDate], last = [[NSUserDefaults standardUserDefaults] doubleForKey:kLast];
    if (!self.automatic || _checking || _working || (now - last < 86400 && last <= now)) return;
    [self checkByHand:NO];
}
- (void)check { if (!_checking && !_working) [self checkByHand:YES]; }

- (void)checkByHand:(BOOL)byHand {
    _checking = YES;
    _status = nil;
    [self changed];
    [FTRelease latest:^(FTRelease *release, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
            self->_checking = NO;
            if (release) {
                self->_release = [release isNewerThan:self.installed] ? release : nil;
                [d setDouble:[NSDate timeIntervalSinceReferenceDate] forKey:kLast];
            }
            if (byHand && !release) self->_status = FTStr(@"GitHub cannot be reached. Try again later.");
            else if (byHand && !self->_release) self->_status = FTStr(@"This is the latest version.");
            [self changed];
            // "Later" is an answer: that version is not offered again unasked.
            if (self->_release && (byHand || ![self->_release.version isEqualToString:[d stringForKey:kLater]])) [self offer];
        });
    }];
}

// The headings of the lists in the release notes. They come from CHANGELOG.md and end before "Install".
- (NSString *)news {
    NSMutableArray *news = [NSMutableArray array];
    BOOL inside = NO;
    for (NSString *line in [_release.notes componentsSeparatedByString:@"\n"]) {
        if ([line hasPrefix:@"### Install"] || [news count] == 8) break;
        if ([line hasPrefix:@"### "]) inside = YES;
        if (!inside || ![line hasPrefix:@"- "]) continue;
        NSArray *parts = [[line substringFromIndex:2] componentsSeparatedByString:@"**"];
        NSString *text = [parts count] > 2 && ![[parts objectAtIndex:0] length] ? [parts objectAtIndex:1] : [parts componentsJoinedByString:@""];
        text = [text stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@" .\r"]];
        [news addObject:[@"• " stringByAppendingString:text]];
    }
    return [news componentsJoinedByString:@"\n"];
}

- (void)offer {
    if (!_release || _question || _working) return;
    _question = [[UIAlertView alloc] initWithTitle:[NSString stringWithFormat:FTStr(@"FiveTube %@ is available"), _release.version]
        message:[self news] delegate:self cancelButtonTitle:FTStr(@"Later") otherButtonTitles:FTStr(@"Update"), nil];
    [_question show];
}
- (void)alertView:(UIAlertView *)a didDismissWithButtonIndex:(NSInteger)i {
    if (a != _question) return;
    _question = nil;
    if (i == a.cancelButtonIndex) [[NSUserDefaults standardUserDefaults] setObject:_release.version forKey:kLater];
    else [self install];
}

#pragma mark Installing

- (void)install {
    _working = [[UIAlertView alloc] initWithTitle:[@"FiveTube " stringByAppendingString:_release.version]
        message:[FTStr(@"Loading…") stringByAppendingString:@"\n\n"] delegate:nil cancelButtonTitle:nil otherButtonTitles:nil];
    [_working show];
    _bar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleBar];
    CGSize s = _working.bounds.size;
    _bar.frame = CGRectMake(24, s.height - 62, s.width - 48, 11);
    _bar.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    [_working addSubview:_bar];
    [UIApplication sharedApplication].idleTimerDisabled = YES;
    NSString *helper = [self helper];
    if (helper) [NSThread detachNewThreadSelector:@selector(runHelper:) toTarget:self withObject:helper];
    else [self loadPackage];
}

- (void)failed:(NSString *)text {
    [_working dismissWithClickedButtonIndex:0 animated:YES];
    _working = nil;
    _bar = nil;
    [UIApplication sharedApplication].idleTimerDisabled = NO;
    if (text) [[[UIAlertView alloc] initWithTitle:FTStr(@"FiveTube was not updated") message:text delegate:nil cancelButtonTitle:FTStr(@"OK") otherButtonTitles:nil] show];
}

- (void)runHelper:(NSString *)path {
    @autoreleasepool {
        int ends[2];
        pid_t pid = 0;
        FILE *lines = NULL;
        if (pipe(ends) == 0) {
            posix_spawn_file_actions_t files;
            posix_spawn_file_actions_init(&files);
            posix_spawn_file_actions_adddup2(&files, ends[1], 1);
            posix_spawn_file_actions_addclose(&files, ends[0]);
            char *args[] = {(char *)[path fileSystemRepresentation], NULL}, *env[] = {NULL};
            if (posix_spawn(&pid, args[0], &files, NULL, args, env)) pid = 0;
            posix_spawn_file_actions_destroy(&files);
            close(ends[1]);
            lines = fdopen(ends[0], "r");
        }
        char line[128];
        BOOL told = NO;
        while (pid && lines && fgets(line, sizeof line, lines)) @autoreleasepool {
            NSString *s = [[NSString stringWithUTF8String:line] stringByTrimmingCharactersInSet:[NSCharacterSet newlineCharacterSet]];
            if ([s hasPrefix:@"error"] || [s isEqualToString:@"done"]) told = YES;
            dispatch_async(dispatch_get_main_queue(), ^{ [self heard:s]; });
        }
        if (lines) fclose(lines);
        if (pid) waitpid(pid, NULL, 0);
        if (!told) dispatch_async(dispatch_get_main_queue(), ^{ [self heard:@"error install"]; });
    }
}

- (void)heard:(NSString *)line {
    if ([line hasPrefix:@"progress "]) _bar.progress = [[line substringFromIndex:9] floatValue];
    else if ([line isEqualToString:@"install"]) {
        _bar.progress = 1;
        _working.message = [FTStr(@"Installing, about half a minute…") stringByAppendingString:@"\n\n"];
        [[FTStore shared] flush];       // the app will be closed and opened again
    }
    else if ([line isEqualToString:@"error network"]) [self failed:FTStr(@"The connection was lost. Try again later.")];
    else if ([line isEqualToString:@"error current"]) [self failed:FTStr(@"This is the latest version.")];
    else if ([line hasPrefix:@"error"]) [self failed:FTStr(@"The package could not be installed. You can install it by hand from the Releases page on GitHub.")];
}

- (void)loadPackage {
    [_release download:@"FiveTube.ipa" progress:^(float part) {
        dispatch_async(dispatch_get_main_queue(), ^{ self->_bar.progress = part; });
    } completion:^(NSData *data, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (data) [self handOver:data]; else [self failed:FTStr(@"The connection was lost. Try again later.")];
        });
    }];
}

// iOS loads the package from the app itself, because iOS 5 does not trust GitHub.
- (void)handOver:(NSData *)ipa {
    [self failed:nil];
    [[FTStore shared] flush];
    NSString *address = [[FTProxy shared] serve:ipa as:@"FiveTube.ipa"];
    NSDictionary *item = [NSDictionary dictionaryWithObjectsAndKeys:
        [NSArray arrayWithObject:[NSDictionary dictionaryWithObjectsAndKeys:@"software-package", @"kind", address, @"url", nil]], @"assets",
        [NSDictionary dictionaryWithObjectsAndKeys:[[NSBundle mainBundle] bundleIdentifier], @"bundle-identifier", _release.version, @"bundle-version",
            @"software", @"kind", @"FiveTube", @"title", nil], @"metadata", nil];
    NSData *list = [NSPropertyListSerialization dataWithPropertyList:[NSDictionary dictionaryWithObject:[NSArray arrayWithObject:item] forKey:@"items"]
        format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL];
    NSString *where = [[FTProxy shared] serve:list as:@"FiveTube.plist"];
    UIApplication *app = [UIApplication sharedApplication];
    // Goes on giving out the package behind the home screen.
    if (_task == UIBackgroundTaskInvalid) _task = [app beginBackgroundTaskWithExpirationHandler:^{
        [app endBackgroundTask:self->_task];
        self->_task = UIBackgroundTaskInvalid;
    }];
    [app openURL:[NSURL URLWithString:[@"itms-services://?action=download-manifest&url=" stringByAppendingString:FTEscape(where)]]];
}
@end
