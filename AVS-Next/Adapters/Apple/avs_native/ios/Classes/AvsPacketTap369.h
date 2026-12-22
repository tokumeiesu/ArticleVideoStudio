#import <Foundation/Foundation.h>
#import <CoreMedia/CoreMedia.h>
// Called under the recorder lock, no network operations. Failure detaches only
// the optional publication tap, never the MP4 writer.
@interface AvsPacketTap369 : NSObject
- (void)video:(CMSampleBufferRef)sample audioFormat:(CMAudioFormatDescriptionRef)audio;
- (void)audio:(CMSampleBufferRef)sample;
- (void)finish;
- (int)peek;
- (int)pop:(uint8_t *)out capacity:(uint32_t)cap type:(uint32_t *)type timestamp:(uint32_t *)ms;
@end
