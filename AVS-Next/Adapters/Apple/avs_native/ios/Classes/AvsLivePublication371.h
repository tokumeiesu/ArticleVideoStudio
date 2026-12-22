#import <Foundation/Foundation.h>
@interface AvsLivePublication371 : NSObject
- (instancetype)initWithToken:(uint64_t)token key:(NSString *)key;
- (void)start;
- (int)status; // 0 connecting, 1 publishing, 2 drained, -1 detached
- (void)cancel;
@end
