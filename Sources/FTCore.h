// FiveTube: common helpers. Deployment target is iOS 5.0, so nothing newer may be called unguarded.
#import <UIKit/UIKit.h>

// Texts are written in English in the code; Resources/ru.lproj holds the Russian ones. toolchain/strings.py checks them.
#define FTStr(text) [[NSBundle mainBundle] localizedStringForKey:(text) value:nil table:nil]

// The same values iOS 5 knows as UITextAlignmentCenter, UILineBreakModeWordWrap and UILineBreakModeTailTruncation.
#define FTAlignCenter 1
#define FTBreakWords 0
#define FTBreakTail 4

// Type-safe lookup in parsed JSON: FTGet(json, @"a.b.0.c"). Returns nil on any mismatch.
id FTGet(id root, NSString *path);
NSString *FTGetString(id root, NSString *path);
// First value stored under `key` anywhere below `root`.
id FTFind(id root, NSString *key);
// Text out of {simpleText}, {runs:[{text}]} or {content}.
NSString *FTText(id node);
NSString *FTFixURL(NSString *u);     // adds the "https:" that some addresses come without
NSString *FTEscape(NSString *s);
NSString *FTTimeString(double seconds);
double FTSeconds(NSString *time);           // the way back, 0 for anything else
NSError *FTError(NSString *message);
NSString *FTSupportPath(NSString *name);
NSString *FTRandomHex(NSUInteger bytes);

@interface FTTheme : NSObject
+ (UIColor *)paper;
+ (UIColor *)line;
+ (UIColor *)accent;
+ (UIColor *)accentInk;     // the accent as text on paper
+ (UIColor *)text;          // on paper and metal
+ (UIColor *)secondary;
+ (UIColor *)light;         // on fabric and black
@end
