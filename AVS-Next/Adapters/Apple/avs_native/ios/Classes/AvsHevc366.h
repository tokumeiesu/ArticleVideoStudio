#import <Foundation/Foundation.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
// Single-caller encoder. Returns a retained compressed sample, including its
// format description (VPS/SPS/PPS) and timing. No caller-owned frame buffers
// survive encode. The caller releases the sample. Never shares the writer lock
// with the VideoToolbox callback.
@interface AvsHevc366 : NSObject
- (instancetype)initWithWidth:(int)w height:(int)h fps:(int)fps bitrate:(int)bitrate;
- (CMSampleBufferRef)encode:(const uint8_t *)rgba size:(size_t)n index:(int64_t)index CF_RETURNS_RETAINED;
- (CVPixelBufferRef)newGpuPixel CF_RETURNS_RETAINED;
- (CMSampleBufferRef)encodePixel:(CVPixelBufferRef)pixel index:(int64_t)index CF_RETURNS_RETAINED;
- (void)close;
@end
