#import <Foundation/Foundation.h>

extern NSString *const FTAuthChanged;

// Sign-in by code, the same flow SmartTube and TV apps use: the user confirms the code
// at the address we show, on another device. The password never passes through this app.
@interface FTAuth : NSObject
+ (FTAuth *)shared;
@property (nonatomic, readonly) BOOL signedIn;
@property (nonatomic, copy, readonly) NSString *accountName;
@property (nonatomic, copy, readonly) NSString *accountPhoto;   // address of the picture, nil when there is none
- (void)loadAccount;            // asks for both; FTAuthChanged with an object says that they are new
// All blocks are called on the main queue.
- (void)beginWithCode:(void (^)(NSString *code, NSString *url))onCode done:(void (^)(NSError *error))done;
- (void)cancel;
- (void)signOut;
// Fresh "Bearer ..." header, or nil when signed out. Called on a background queue.
- (void)withHeader:(void (^)(NSString *header))block;
- (void)invalidateHeader;
@end
