#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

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
@property (nonatomic) double startAt;              // the same in seconds, when the account knows it
- (double)resumeAt:(double)length;                 // where to go on, 0 for the beginning
+ (double)resume:(double)position length:(double)length;
- (NSDictionary *)plist;
+ (FTItem *)itemWithPlist:(NSDictionary *)plist;
@end

@class FTPage;

@interface FTShelf : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, strong) NSMutableArray *items;
@property (nonatomic, copy) NSString *continuation;
@property (nonatomic, copy) NSString *visitor;          // who YouTube took us for when it sent the shelf
@property (nonatomic) BOOL loading, failed, expanded;   // its next part: on its way, did not come, came at least once
- (NSUInteger)add:(FTPage *)next;                       // how many of its videos are new here
@end

@interface FTPage : NSObject
@property (nonatomic, strong) NSMutableArray *shelves;
@property (nonatomic, copy) NSString *continuation;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic, copy) NSString *avatar;
@property (nonatomic, copy) NSString *visitor;      // the same for the page
+ (FTPage *)pageWithJSON:(id)json;
- (void)merge;                  // one list of everything: a search comes in parts that repeat the query and each other
- (void)append:(FTPage *)next;
@end

// A playlist of the account, and whether the video asked about is in it.
@interface FTAccountList : NSObject
@property (nonatomic, copy) NSString *playlistId, *title;
@property (nonatomic) BOOL contains;
+ (NSArray *)playlistsWithJSON:(id)json;     // nil when the answer is something else
@end

@interface FTChapter : NSObject
@property (nonatomic) double start;
@property (nonatomic, copy) NSString *title;
@end

@interface FTWatchInfo : NSObject
@property (nonatomic, strong) NSArray *chapters;        // FTChapter in the order of time, nil without any
@property (nonatomic, copy) NSString *title, *views, *date, *details, *channel, *channelId, *subscribers, *avatar, *likeStatus, *likes, *commentsToken, *commentCount;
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

@interface FTComment : NSObject
@property (nonatomic, copy) NSString *commentId, *author, *text, *date, *avatar;
@property (nonatomic, copy) NSString *likes, *replyCount, *repliesToken;   // nil when there are none
// State of the list that shows it.
@property (nonatomic, strong) NSArray *replies;
@property (nonatomic, copy) NSString *nextReplies;
@property (nonatomic) BOOL isReply, open, loading, isLong;
@property (nonatomic) CGFloat measuredWidth, otherWidth, otherHeight, textHeight;
+ (NSArray *)commentsWithJSON:(id)json next:(NSString **)next;     // nil when the answer is something else
@end
