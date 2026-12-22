#import "AvsHevc366.h"
#import <VideoToolbox/VideoToolbox.h>
#import <CoreVideo/CoreVideo.h>
#import "AvsLiveRecord365Clock.h"
#import "AvsHevc366Packet.h"
#import <dlfcn.h>
// Resolve hardware selection keys from the runtime, avoiding assumptions about
// availability in a particular iOS SDK. Missing keys fail closed.
static CFStringRef key366(const char *name){
 const CFStringRef *p=(const CFStringRef *)dlsym(RTLD_DEFAULT,name);return p?*p:NULL;
}
@interface AvsHevc366 () {
 VTCompressionSessionRef _session;
 CMSampleBufferRef _pending;
 NSObject *_callbackGate;
 BOOL _failed;
 int _w,_h,_fps;
}
- (void)received:(CMSampleBufferRef)sample status:(OSStatus)status flags:(VTEncodeInfoFlags)flags;
@end
static void callback366(void *ref,void *frame,OSStatus status,VTEncodeInfoFlags flags,CMSampleBufferRef sample){
 (void)frame;[(__bridge AvsHevc366 *)ref received:sample status:status flags:flags];
}
@implementation AvsHevc366
- (instancetype)initWithWidth:(int)w height:(int)h fps:(int)fps bitrate:(int)bitrate{
 if(!(self=[super init]))return nil;
 _callbackGate=[NSObject new];_w=w;_h=h;_fps=fps;
 CFStringRef require=key366("kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder");
 CFStringRef using=key366("kVTCompressionPropertyKey_UsingHardwareAcceleratedVideoEncoder");
 if(!require||!using)return nil;
 NSDictionary *spec=@{(__bridge NSString*)require:@YES};
 NSDictionary *attrs=@{(__bridge NSString*)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA),(__bridge NSString*)kCVPixelBufferWidthKey:@(w),(__bridge NSString*)kCVPixelBufferHeightKey:@(h),(__bridge NSString*)kCVPixelBufferIOSurfacePropertiesKey:@{},(__bridge NSString*)kCVPixelBufferMetalCompatibilityKey:@YES};
 if(VTCompressionSessionCreate(kCFAllocatorDefault,w,h,kCMVideoCodecType_HEVC,(__bridge CFDictionaryRef)spec,(__bridge CFDictionaryRef)attrs,NULL,callback366,(__bridge void*)self,&_session))return nil;
 NSDictionary *settings=@{(__bridge NSString*)kVTCompressionPropertyKey_RealTime:@YES,(__bridge NSString*)kVTCompressionPropertyKey_AllowFrameReordering:@NO,(__bridge NSString*)kVTCompressionPropertyKey_ExpectedFrameRate:@(fps),(__bridge NSString*)kVTCompressionPropertyKey_MaxKeyFrameInterval:@(fps*2),(__bridge NSString*)kVTCompressionPropertyKey_AverageBitRate:@(bitrate*1000),(__bridge NSString*)kVTCompressionPropertyKey_ProfileLevel:(__bridge NSString*)kVTProfileLevel_HEVC_Main_AutoLevel};
 if(VTSessionSetProperties(_session,(__bridge CFDictionaryRef)settings)||VTCompressionSessionPrepareToEncodeFrames(_session))return nil;
 CFTypeRef value=NULL;OSStatus st=VTSessionCopyProperty(_session,using,kCFAllocatorDefault,&value);
 BOOL hardware=!st&&value&&CFEqual(value,kCFBooleanTrue);if(value)CFRelease(value);
 if(!hardware)return nil;
 return self;
}
- (void)received:(CMSampleBufferRef)sample status:(OSStatus)status flags:(VTEncodeInfoFlags)flags{
 @synchronized(_callbackGate){
  if(status||(flags&kVTEncodeInfo_FrameDropped)||!sample||!CMSampleBufferDataIsReady(sample)||_pending){_failed=YES;return;}
  _pending=(CMSampleBufferRef)CFRetain(sample);
 }
}
- (CMSampleBufferRef)encode:(const uint8_t *)rgba size:(size_t)n index:(int64_t)index{
 if(!_session||!rgba||n!=(size_t)_w*_h*4||index<0)return NULL;
 @synchronized(_callbackGate){if(_failed||_pending)return NULL;}
 CVPixelBufferPoolRef pool=VTCompressionSessionGetPixelBufferPool(_session);CVPixelBufferRef pixel=NULL;
 if(!pool||CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault,pool,&pixel)!=kCVReturnSuccess||!pixel)return NULL;
 BOOL ok=NO;if(CVPixelBufferLockBaseAddress(pixel,0)==kCVReturnSuccess){ok=avs365_rgba_bgra(rgba,n,CVPixelBufferGetBaseAddress(pixel),CVPixelBufferGetBytesPerRow(pixel),_w,_h);CVPixelBufferUnlockBaseAddress(pixel,0);}
 CMSampleBufferRef result=ok?[self encodePixel:pixel index:index]:NULL;
 CVPixelBufferRelease(pixel);return result;
}
// A bounded codec-owned pool. Keep at most the last accepted frame pinned.
- (CVPixelBufferRef)newGpuPixel{
 if(!_session)return NULL;
 CVPixelBufferPoolRef pool=VTCompressionSessionGetPixelBufferPool(_session);CVPixelBufferRef pixel=NULL;
 NSDictionary *limit=@{(__bridge NSString*)kCVPixelBufferPoolAllocationThresholdKey:@3};
 if(!pool||CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(kCFAllocatorDefault,pool,(__bridge CFDictionaryRef)limit,&pixel)!=kCVReturnSuccess)return NULL;
 return pixel;
}
- (CMSampleBufferRef)encodePixel:(CVPixelBufferRef)pixel index:(int64_t)index{
 if(!_session||!pixel||index<0||CVPixelBufferGetWidth(pixel)!=(size_t)_w||CVPixelBufferGetHeight(pixel)!=(size_t)_h||CVPixelBufferGetPixelFormatType(pixel)!=kCVPixelFormatType_32BGRA)return NULL;
 @synchronized(_callbackGate){if(_failed||_pending)return NULL;}
 CMTime pts=CMTimeMake(index,_fps);VTEncodeInfoFlags flags=0;
 NSDictionary *props=index==0?@{(__bridge NSString*)kVTEncodeFrameOptionKey_ForceKeyFrame:@YES}:nil;
 OSStatus status=VTCompressionSessionEncodeFrame(_session,pixel,pts,CMTimeMake(1,_fps),(__bridge CFDictionaryRef)props,NULL,&flags);
 // Deliberately synchronous experimental mode; callback uses its own lock.
 if(!status)status=VTCompressionSessionCompleteFrames(_session,pts);
 @synchronized(_callbackGate){
  CMSampleBufferRef sample=_pending;_pending=NULL;
  if(status||(flags&kVTEncodeInfo_FrameDropped)||_failed||!sample){_failed=YES;if(sample)CFRelease(sample);return NULL;}
  CMFormatDescriptionRef fmt=CMSampleBufferGetFormatDescription(sample);
  CMTime dts=CMSampleBufferGetDecodeTimeStamp(sample), actual=CMSampleBufferGetPresentationTimeStamp(sample);
  int nalLength=0;size_t count=0,parameterSize=0;const uint8_t *parameter=NULL;
  BOOL valid=fmt&&CMFormatDescriptionGetMediaSubType(fmt)==kCMVideoCodecType_HEVC&&CMSampleBufferGetNumSamples(sample)==1&&CMTIME_IS_NUMERIC(actual)&&CMTimeCompare(actual,pts)==0&&(!CMTIME_IS_VALID(dts)||(CMTIME_IS_NUMERIC(dts)&&CMTimeCompare(dts,pts)==0))&&!CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(fmt,0,&parameter,&parameterSize,&count,&nalLength)&&parameter&&parameterSize>=2&&count>=3;
  CMBlockBufferRef block=CMSampleBufferGetDataBuffer(sample);size_t size=block?CMBlockBufferGetDataLength(block):0;
  if(valid&&size&&size<=16*1024*1024){NSMutableData *bytes=[NSMutableData dataWithLength:size];valid=!CMBlockBufferCopyDataBytes(block,0,size,bytes.mutableBytes)&&avs366_hevc_packet(bytes.bytes,size,(unsigned)nalLength)>0;}else valid=NO;
  if(index==0){CFArrayRef a=CMSampleBufferGetSampleAttachmentsArray(sample,false);if(a&&CFArrayGetCount(a)>0){CFTypeRef notSync=CFDictionaryGetValue(CFArrayGetValueAtIndex(a,0),kCMSampleAttachmentKey_NotSync);if(notSync&&!CFEqual(notSync,kCFBooleanFalse))valid=NO;}}
  if(!valid){CFRelease(sample);_failed=YES;return NULL;}
  return sample;
 }
}
- (void)close{
 if(_session){VTCompressionSessionInvalidate(_session);CFRelease(_session);_session=NULL;}
 @synchronized(_callbackGate){if(_pending){CFRelease(_pending);_pending=NULL;}_failed=YES;}
}
- (void)dealloc{[self close];}
@end
