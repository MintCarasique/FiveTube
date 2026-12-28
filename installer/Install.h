#import <Foundation/Foundation.h>

// A byte stream to one service on the device.
@protocol Link <NSObject>
- (BOOL)send:(const void *)bytes length:(size_t)length;
- (BOOL)receive:(void *)bytes length:(size_t)length;     // exactly that many bytes
@end

NSError *Fail(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);

// What the archive says about the app in it.
@interface Package : NSObject
@property (nonatomic, readonly) NSString *path, *bundleId, *name, *version, *minimumOS;
@property (nonatomic, readonly) NSArray<NSNumber *> *families;      // 1 iPhone, 2 iPad
@property (nonatomic, readonly) NSData *sinf, *metadata;            // only in App Store copies
+ (Package *)open:(NSString *)path error:(NSError **)error;
- (NSError *)refusalForOS:(NSString *)version type:(NSString *)productType;
@end

typedef void (^Progress)(double part, NSString *text);              // part is 0...1

// Copies the archive into the device's PublicStaging folder (AFC protocol). Returns the path there.
NSString *Upload(id<Link> afc, Package *package, Progress progress, NSError **error);
// Asks installation_proxy to install it and follows its reports to the end.
BOOL Install(id<Link> proxy, Package *package, NSString *remotePath, Progress progress, NSError **error);
