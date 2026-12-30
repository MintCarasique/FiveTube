#import <Foundation/Foundation.h>

// The newest version in the Releases of the repository on GitHub. Used by the app and by Updater/update.m.
@interface FTRelease : NSObject
@property (nonatomic, readonly) NSString *version, *notes;
// Blocks are called on background queues.
+ (void)latest:(void (^)(FTRelease *release, NSError *error))block;
- (BOOL)isNewerThan:(NSString *)version;
// Loads FiveTube.ipa or FiveTube.deb and compares it with the checksum GitHub gives.
- (void)download:(NSString *)name progress:(void (^)(float part))progress completion:(void (^)(NSData *data, NSError *error))block;
@end
