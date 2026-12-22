#import <Foundation/Foundation.h>
#import <CoreMedia/CoreMedia.h>
// Single caller. Each returned NSArray owns its compressed CMSampleBuffers.
// nil is fatal; an empty array is a valid encoder priming result.
@interface AvsAac367 : NSObject
@property(nonatomic,readonly) CMAudioFormatDescriptionRef format;
- (NSArray *)encode:(const uint8_t *)pcm size:(size_t)n;
- (NSArray *)finish;
- (void)close;
@end
