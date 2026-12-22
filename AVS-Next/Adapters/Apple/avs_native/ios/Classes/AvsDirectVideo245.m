#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreVideo/CoreVideo.h>
#import "AvsSurfaceBridge752.h"
#import <CoreGraphics/CoreGraphics.h>
#include <stdio.h>
#include <stdint.h>
#include <math.h>
#include <string.h>
#import "AvsDirectRgba245.h"
#define API __attribute__((visibility("default")))
extern int avs_next_apple_audio_normalize(const char*,const char*,char*,int);
// Reuse the AvsVideoSequence402 ownership pattern and the 00.242 native
// AVAssetReaderTrackOutput settings. The scan and playback use the same reader.
@interface AvsDirectSequence245 : NSObject {
@public
 AVURLAsset* asset;
 AVAssetReader* reader;
 AVAssetReaderTrackOutput* output;
 uint32_t width,height;
 int64_t last;
}
@end
@implementation AvsDirectSequence245
-(void)dealloc { [reader cancelReading]; }
@end
static AvsDirectSequence245* open245(const char* path,uint32_t w,uint32_t h,uint64_t seek){
 if(!path)return nil;NSString* name=[NSString stringWithUTF8String:path];if(!name)return nil;
 AvsDirectSequence245* s=[AvsDirectSequence245 new];s->last=-1;
 s->asset=[AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:name] options:@{AVURLAssetPreferPreciseDurationAndTimingKey:@YES}];
 AVAssetTrack* track=[s->asset tracksWithMediaType:AVMediaTypeVideo].firstObject;
 if(!track||!CGAffineTransformIsIdentity(track.preferredTransform))return nil;
 CGSize size=track.naturalSize;if(!isfinite(size.width)||!isfinite(size.height)||size.width<1||size.height<1||size.width*size.height>33554432.0)return nil;
 s->width=(uint32_t)llround(size.width);s->height=(uint32_t)llround(size.height);
 if((w&&w!=s->width)||(h&&h!=s->height)||(uint64_t)s->width*s->height>33554432)return nil;
 // Keep HDR on the prior compatibility path rather than silently assume SDR.
 for(id raw in track.formatDescriptions){CMFormatDescriptionRef fmt=(__bridge CMFormatDescriptionRef)raw;
  CFTypeRef transfer=CMFormatDescriptionGetExtension(fmt,kCMFormatDescriptionExtension_TransferFunction);
  if(transfer&&(CFEqual(transfer,kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ)||CFEqual(transfer,kCMFormatDescriptionTransferFunction_ITU_R_2100_HLG)))return nil;
 }
 NSError* error=nil;s->reader=[[AVAssetReader alloc]initWithAsset:s->asset error:&error];if(!s->reader)return nil;
 s->output=[[AVAssetReaderTrackOutput alloc]initWithTrack:track outputSettings:@{(__bridge NSString*)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA),(__bridge NSString*)kCVPixelBufferIOSurfacePropertiesKey:@{},(__bridge NSString*)kCVPixelBufferMetalCompatibilityKey:@YES}];
 if(![s->reader canAddOutput:s->output])s->output=[[AVAssetReaderTrackOutput alloc]initWithTrack:track outputSettings:@{(__bridge NSString*)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA)}];
 s->output.alwaysCopiesSampleData=NO;if(![s->reader canAddOutput:s->output])return nil;[s->reader addOutput:s->output];
 if(seek){if(seek>3600000000000ULL)return nil;CMTime start=CMTimeMake((int64_t)seek,1000000);CMTime end=s->asset.duration;if(!CMTIME_IS_NUMERIC(end)||CMTimeCompare(start,end)>=0)return nil;s->reader.timeRange=CMTimeRangeFromTimeToTime(start,end);}
 if(![s->reader startReading])return nil;return s;
}
API void* avs_next_apple_direct_open(const char* path,uint32_t w,uint32_t h){@autoreleasepool{
 AvsDirectSequence245* s=open245(path,w,h,0);return s?(__bridge_retained void*)s:NULL;
}}
API void* avs_next_apple_direct_open_at(const char* path,uint32_t w,uint32_t h,uint64_t seek){@autoreleasepool{
 AvsDirectSequence245* s=open245(path,w,h,seek);return s?(__bridge_retained void*)s:NULL;
}}
// Return 1=frame, 0=clean EOF, -1=error. NULL output scans PTS without a pixel copy.
API int avs_next_apple_direct_read(void* handle,uint8_t* rgba,size_t cap,uint64_t* pts){@autoreleasepool{
 if(!handle||!pts||(!rgba&&cap))return -1;AvsDirectSequence245* s=(__bridge AvsDirectSequence245*)handle;
 CMSampleBufferRef sample=[s->output copyNextSampleBuffer];if(!sample)return s->reader.status==AVAssetReaderStatusCompleted?0:-1;
 CVPixelBufferRef pixel=CMSampleBufferGetImageBuffer(sample);CMTime time=CMSampleBufferGetPresentationTimeStamp(sample);
 int64_t t=CMTIME_IS_NUMERIC(time)?CMTimeConvertScale(time,1000000,kCMTimeRoundingMethod_RoundHalfAwayFromZero).value:-1;
 int ok=pixel&&CVPixelBufferGetPixelFormatType(pixel)==kCVPixelFormatType_32BGRA&&CVPixelBufferGetWidth(pixel)==s->width&&CVPixelBufferGetHeight(pixel)==s->height&&t>=0&&t>=s->last&&t<3600000000000LL;
 if(ok&&rgba){ok=CVPixelBufferLockBaseAddress(pixel,kCVPixelBufferLock_ReadOnly)==kCVReturnSuccess;if(ok){ok=avs_direct_rgba245(CVPixelBufferGetBaseAddress(pixel),CVPixelBufferGetBytesPerRow(pixel),rgba,cap,s->width,s->height);CVPixelBufferUnlockBaseAddress(pixel,kCVPixelBufferLock_ReadOnly);}}
 CFRelease(sample);if(!ok)return -1;s->last=t;*pts=(uint64_t)t;return 1;
}}
// Retain the original decoder buffer without locking its base address.
API int avs_next_apple_direct_surface(void* handle,void** owner,void** surface,uint64_t* pts){@autoreleasepool{
 if(!handle||!owner||!surface||!pts)return -1;*owner=NULL;*surface=NULL;
 AvsDirectSequence245* s=(__bridge AvsDirectSequence245*)handle;
 CMSampleBufferRef sample=[s->output copyNextSampleBuffer];if(!sample)return -1;
 CVPixelBufferRef pixel=CMSampleBufferGetImageBuffer(sample);CMTime time=CMSampleBufferGetPresentationTimeStamp(sample);
 int64_t t=CMTIME_IS_NUMERIC(time)?CMTimeConvertScale(time,1000000,kCMTimeRoundingMethod_RoundHalfAwayFromZero).value:-1;
 IOSurfaceRef io=pixel?CVPixelBufferGetIOSurface(pixel):NULL;
 BOOL ok=io&&CVPixelBufferGetPixelFormatType(pixel)==kCVPixelFormatType_32BGRA&&CVPixelBufferGetWidth(pixel)==s->width&&CVPixelBufferGetHeight(pixel)==s->height&&t>=0&&t>=s->last&&t<3600000000000LL;
 if(ok){*owner=(void*)CVPixelBufferRetain(pixel);*surface=(void*)io;s->last=t;*pts=(uint64_t)t;}
 CFRelease(sample);return ok?1:-1;
}}
API void avs_next_apple_direct_surface_release(void* owner){if(owner)CVPixelBufferRelease((CVPixelBufferRef)owner);}
API void avs_next_apple_direct_close(void* handle){@autoreleasepool{if(handle){AvsDirectSequence245* s=(__bridge_transfer AvsDirectSequence245*)handle;[s->reader cancelReading];}}}
static void le245(uint8_t* b,uint64_t n,int len){for(int i=0;i<len;i++)b[i]=(uint8_t)(n>>(8*i));}
API int avs_next_apple_direct_index(const char* input,const char* spool,const char* audio,char* error,int cap){@autoreleasepool{
 if(error&&cap>0)error[0]=0;if(!input||!spool||!audio)return -1;
 AvsDirectSequence245* s=open245(input,0,0,0);if(!s)return -1;
 AVAssetTrack* track=[s->asset tracksWithMediaType:AVMediaTypeVideo].firstObject;double fps=track.nominalFrameRate;
 CMTime end=s->asset.duration;int64_t duration=CMTIME_IS_NUMERIC(end)?CMTimeConvertScale(end,1000000,kCMTimeRoundingMethod_RoundTowardPositiveInfinity).value:0;
 if(!isfinite(fps)||fps<1||fps>480||duration<=0||duration>3600000000000LL)return -1;
 uint32_t rate=(uint32_t)llround(fps*1000),scale=1000;for(int n=24;n<=120;n+=6){if((n==24||n==30||n==60||n==120)&&fabs(fps-n*1000.0/1001.0)<0.015){rate=n*1000;scale=1001;break;}}
 BOOL hasAudio=[s->asset tracksWithMediaType:AVMediaTypeAudio].count>0;
 FILE* f=fopen(spool,"wbx");if(!f)return -1;uint8_t header[40]={0};memcpy(header,"AVSI245",7);le245(header+8,s->width,4);le245(header+12,s->height,4);le245(header+16,rate,4);le245(header+20,scale,4);le245(header+28,hasAudio?1:0,4);
 int ok=fwrite(header,1,40,f)==40;uint32_t count=0;uint64_t pts=0;
 while(ok){int rc=avs_next_apple_direct_read((__bridge void*)s,NULL,0,&pts);if(rc==0)break;if(rc!=1||count==UINT32_MAX){ok=0;break;}uint8_t b[8];le245(b,pts,8);ok=fwrite(b,1,8,f)==8;count++;if(pts>=(uint64_t)duration)duration=(int64_t)pts+1;}
 if(ok&&count){le245(header+24,count,4);le245(header+32,(uint64_t)duration,8);ok=fseeko(f,0,SEEK_SET)==0&&fwrite(header,1,40,f)==40;}else ok=0;
 if(fclose(f)!=0)ok=0;[s->reader cancelReading];
 if(ok&&hasAudio)ok=avs_next_apple_audio_normalize(input,audio,error,cap)==0;
 if(!ok){remove(spool);if(hasAudio)remove(audio);if(error&&cap>0&&!error[0])snprintf(error,cap,"Apple direct index failed");return -1;}return hasAudio?1:0;
}}
