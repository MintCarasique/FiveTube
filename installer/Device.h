#import "Install.h"

// A device on a USB cable, reached through the system's MobileDevice framework.
@interface Device : NSObject
@property (nonatomic, readonly) NSString *udid, *name, *type, *os;
+ (BOOL)watch:(void (^)(NSArray<Device *> *devices))changed error:(NSError **)error;    // on the main queue; call once
- (BOOL)install:(Package *)package progress:(Progress)progress error:(NSError **)error; // blocks
@end
