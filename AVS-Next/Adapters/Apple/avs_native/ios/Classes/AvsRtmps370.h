#import <Foundation/Foundation.h>
// Internal transport. All open/tag calls must run on a dedicated publication
// worker, not UI or encoder/recorder lock. Always call close (even on failure).
@interface AvsRtmps370 : NSObject
+ (nullable instancetype)openYouTubeWithKey:(NSString * _Nonnull)key;
- (BOOL)tag:(uint32_t)type timestamp:(uint32_t)ms body:(NSData * _Nonnull)body;
- (void)close;
@end
