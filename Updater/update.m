// Puts the newest FiveTube.deb in place. The app runs as the user "mobile" and may not write into /Applications, so
// this small program belongs to root and has the setuid bit, like the one of Cydia. Any app on the iPad can start it.
// That is why it takes no arguments and no environment, and installs nothing but a newer release from our own page.
//
// Writes lines for FTUpdate.m: "progress 0.42", "install", then "done", or "error network|current|install".
#import "../Sources/FTNet.h"
#import "../Sources/FTRelease.h"
#import <dlfcn.h>
#import <signal.h>
#import <spawn.h>
#import <sys/file.h>
#import <sys/stat.h>
#import <sys/wait.h>
#import <unistd.h>

#define APP "/Applications/FiveTube.app"

static char *const kClean[] = {"PATH=/usr/bin:/bin:/usr/sbin:/sbin", "HOME=/var/root", NULL};

static void Say(NSString *line) { printf("%s\n", [line UTF8String]); fflush(stdout); }

static int Fail(NSString *why) { Say([@"error " stringByAppendingString:why]); return 1; }

static BOOL Run(char *const args[]) {
    posix_spawn_file_actions_t files;
    posix_spawn_file_actions_init(&files);
    for (int fd = 0; fd < 3; fd++) posix_spawn_file_actions_addopen(&files, fd, "/dev/null", O_RDWR, 0);
    pid_t pid;
    int status = -1;
    BOOL ok = posix_spawn(&pid, args[0], &files, NULL, args, kClean) == 0;
    while (ok && waitpid(pid, &status, 0) < 0) if (errno != EINTR) ok = NO;
    posix_spawn_file_actions_destroy(&files);
    return ok && WIFEXITED(status) && WEXITSTATUS(status) == 0;
}

static BOOL Install(NSData *deb) {
    char folder[] = "/private/var/root/fivetube.XXXXXX";       // nobody else can write there
    if (!mkdtemp(folder)) return NO;
    NSString *file = [[NSString stringWithUTF8String:folder] stringByAppendingPathComponent:@"FiveTube.deb"];
    char *args[] = {"/usr/bin/dpkg", "-i", (char *)[file fileSystemRepresentation], NULL};
    BOOL ok = [deb writeToFile:file atomically:NO] && Run(args);
    unlink([file fileSystemRepresentation]);
    rmdir(folder);
    return ok;
}

// The old version goes, the new one comes. Nothing to do if it was closed in the meantime: its number may already
// belong to another process.
static void Restart(pid_t app) {
    if (app <= 1 || getppid() != app) return;
    kill(app, SIGTERM);
    for (int i = 0; i < 20 && getppid() == app; i++) usleep(100000);
    if (getppid() == app) kill(app, SIGKILL);
    void *board = dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_LAZY);
    int (*launch)(CFStringRef, Boolean) = board ? (int (*)(CFStringRef, Boolean))dlsym(board, "SBSLaunchApplicationWithIdentifier") : NULL;
    for (int i = 0; launch && i < 15; i++) {
        sleep(1);
        if (launch(CFSTR("app.fivetube"), false) == 0) return;
    }
}

int main(int argc, char **argv) {
    if (geteuid() != 0) { printf("error install\n"); return 1; }
    if (getuid() != 0) {
        // Begins again as root proper, with nothing left of what the caller has set.
        char *args[] = {APP "/update", NULL};
        for (int fd = 3; fd < getdtablesize(); fd++) close(fd);
        while (true) { int fd = open("/dev/null", O_RDWR); if (fd < 0 || fd > 2) { close(fd); break; } }     // 0 to 2 are taken
        for (int s = 1; s < NSIG; s++) signal(s, SIG_DFL);
        sigset_t none;
        sigemptyset(&none);
        sigprocmask(SIG_SETMASK, &none, NULL);
        umask(022);
        if (chdir("/") || setgid(0) || setuid(0)) { printf("error install\n"); return 1; }
        execve(args[0], args, kClean);
        printf("error install\n");
        return 1;
    }
    @autoreleasepool {
        pid_t app = getppid();
        setsid();                               // the end of the app must not be ours
        signal(SIGPIPE, SIG_IGN);
        int lock = open("/private/var/run/fivetube-update.lock", O_CREAT | O_RDWR | O_NOFOLLOW, 0600);
        if (lock < 0 || flock(lock, LOCK_EX | LOCK_NB)) return Fail(@"install");

        NSString *have = [[NSDictionary dictionaryWithContentsOfFile:@APP "/Info.plist"] objectForKey:@"CFBundleShortVersionString"];
        [FTNet trustOnlyBundledRoots];
        dispatch_semaphore_t wait = dispatch_semaphore_create(0);
        __block NSData *deb = nil;
        __block NSString *problem = nil;
        [FTRelease latest:^(FTRelease *release, NSError *error) {
            if (!release || ![release isNewerThan:have ?: @"0"]) {
                problem = release ? @"current" : @"network";
                dispatch_semaphore_signal(wait);
                return;
            }
            __block int shown = -1;
            [release download:@"FiveTube.deb" progress:^(float part) {
                int now = (int)(part * 50);
                if (now != shown) { shown = now; Say([NSString stringWithFormat:@"progress %.2f", part]); }
            } completion:^(NSData *data, NSError *e) {
                deb = data;
                if (!data) problem = @"network";
                dispatch_semaphore_signal(wait);
            }];
        }];
        dispatch_semaphore_wait(wait, DISPATCH_TIME_FOREVER);
        if (!deb) return Fail(problem);
        Say(@"install");
        if (!Install(deb)) return Fail(@"install");
        Say(@"done");
        sleep(1);
        Restart(app);
    }
    return 0;
}
