#import <Foundation/Foundation.h>

typedef enum { FTItemVideo, FTItemChannel, FTItemPlaylist } FTItemKind;

@interface FTItem : NSObject
@property (nonatomic) FTItemKind kind;
@property (nonatomic, copy) NSString *itemId;      // video id or browse id
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *byline;      // channel name
@property (nonatomic, copy) NSString *meta;        // views, date
@property (nonatomic, copy) NSString *badge;       // duration, LIVE, number of videos
@property (nonatomic, copy) NSString *channelId;
@property (nonatomic, copy) NSString *thumb;
@property (nonatomic) BOOL live;
@property (nonatomic) BOOL isShort;
@property (nonatomic) float progress;              // 0..1, part already watched
- (NSDictionary *)plist;
+ (FTItem *)itemWithPlist:(NSDictionary *)plist;
@end

@interface FTShelf : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, strong) NSMutableArray *items;
@property (nonatomic, copy) NSString *continuation;
@end

@interface FTPage : NSObject
@property (nonatomic, strong) NSMutableArray *shelves;
@property (nonatomic, copy) NSString *continuation;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic, copy) NSString *avatar;
+ (FTPage *)pageWithJSON:(id)json;
- (void)append:(FTPage *)next;
@end

@interface FTWatchInfo : NSObject
@property (nonatomic, copy) NSString *title, *views, *date, *details, *channel, *channelId, *subscribers, *avatar, *likeStatus;
@property (nonatomic) BOOL subscribed;
@property (nonatomic, strong) NSArray *related;
+ (FTWatchInfo *)infoWithJSON:(id)json;
@end

@interface FTStream : NSObject
@property (nonatomic, copy) NSString *hls, *title, *author, *channelId;
// Instead of hls for videos that need the account: separate picture and sound (see openParts: of FTProxy),
// or one MP4 when there are none.
@property (nonatomic, copy) NSArray *parts;
@property (nonatomic, copy) NSString *file;
@property (nonatomic) int fileHeight;
@property (nonatomic) double length;
@property (nonatomic) BOOL live;
@property (nonatomic, strong) NSArray *captions;   // {name, url}
@end
