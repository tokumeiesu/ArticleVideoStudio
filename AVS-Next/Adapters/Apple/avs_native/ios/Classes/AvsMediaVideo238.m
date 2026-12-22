#import <AVFoundation/AVFoundation.h>
#import <ImageIO/ImageIO.h>
#import <Foundation/Foundation.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreGraphics/CoreGraphics.h>
#include <stdio.h>
#include <stdint.h>
#include <math.h>
#include <string.h>
#include <unistd.h>
extern int avs_next_apple_audio_normalize(const char*,const char*,char*,int);
static void put64(uint8_t* p,uint64_t v){for(int i=0;i<8;i++)p[i]=(uint8_t)(v>>(8*i));}
static void put32(uint8_t* p,uint32_t v){for(int i=0;i<4;i++)p[i]=(uint8_t)(v>>(8*i));}
// Port the persistent AVAssetReader/pending-sample pattern from
// Foundation AvsVideoSequence402. Only the selected frame is JPEG encoded.
// Retain AVAssetImageGenerator for transformed/unsupported tracks.
static NSData* avs_sample_jpeg241(CMSampleBufferRef sample,size_t* w,size_t* h){
 CVPixelBufferRef pixel=CMSampleBufferGetImageBuffer(sample);if(!pixel||CVPixelBufferGetPixelFormatType(pixel)!=kCVPixelFormatType_32BGRA)return nil;
 *w=CVPixelBufferGetWidth(pixel);*h=CVPixelBufferGetHeight(pixel);if(!*w||!*h||*w>4096||*h>4096)return nil;
 if(CVPixelBufferLockBaseAddress(pixel,kCVPixelBufferLock_ReadOnly)!=kCVReturnSuccess)return nil;
 NSMutableData* data=nil;CGColorSpaceRef space=CGColorSpaceCreateDeviceRGB();
 CGContextRef ctx=CGBitmapContextCreate(CVPixelBufferGetBaseAddress(pixel),*w,*h,8,CVPixelBufferGetBytesPerRow(pixel),space,kCGImageAlphaNoneSkipFirst|kCGBitmapByteOrder32Little);CGColorSpaceRelease(space);
 if(ctx){CGImageRef image=CGBitmapContextCreateImage(ctx);if(image){data=[NSMutableData data];CGImageDestinationRef writer=CGImageDestinationCreateWithData((__bridge CFMutableDataRef)data,CFSTR("public.jpeg"),1,NULL);
  if(writer){CGImageDestinationAddImage(writer,image,(__bridge CFDictionaryRef)@{(__bridge NSString*)kCGImageDestinationLossyCompressionQuality:@0.9});if(!CGImageDestinationFinalize(writer))data=nil;CFRelease(writer);}else data=nil;CGImageRelease(image);}CGContextRelease(ctx);}
 CVPixelBufferUnlockBaseAddress(pixel,kCVPixelBufferLock_ReadOnly);return data;
}
static BOOL avs_video_sequence242(AVURLAsset* asset,AVAssetTrack* track,FILE* f,uint32_t fps,uint32_t scale,BOOL hasAudio){@autoreleasepool{
 if(!CGAffineTransformIsIdentity(track.preferredTransform))return NO;
 NSError* error=nil;AVAssetReader* reader=[[AVAssetReader alloc]initWithAsset:asset error:&error];if(!reader)return NO;
 AVAssetReaderTrackOutput* output=[[AVAssetReaderTrackOutput alloc]initWithTrack:track outputSettings:@{(__bridge NSString*)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA)}];output.alwaysCopiesSampleData=NO;
 if(![reader canAddOutput:output])return NO;[reader addOutput:output];if(![reader startReading])return NO;
 CMTime trackEnd=CMTimeRangeGetEnd(track.timeRange);if(!CMTIME_IS_NUMERIC(trackEnd)){[reader cancelReading];return NO;}
 if(CMTIME_IS_NUMERIC(asset.duration)&&CMTimeCompare(asset.duration,trackEnd)>0)trackEnd=asset.duration;
 int64_t duration=CMTimeConvertScale(trackEnd,1000000,kCMTimeRoundingMethod_RoundTowardPositiveInfinity).value;
 if(duration<=0||duration>3600000000000LL){[reader cancelReading];return NO;}
 uint8_t header[40]={0};memcpy(header,"AVSJ242",7);put32(header+16,fps);put32(header+20,scale);put32(header+28,hasAudio?1:0);
 BOOL ok=fseeko(f,0,SEEK_SET)==0&&fwrite(header,1,40,f)==40;int64_t last=-1;uint32_t count=0;size_t width=0,height=0;
 while(ok){@autoreleasepool{
  CMSampleBufferRef sample=[output copyNextSampleBuffer];if(!sample){ok=reader.status==AVAssetReaderStatusCompleted;break;}
  CMTime time=CMSampleBufferGetPresentationTimeStamp(sample);size_t w=0,h=0;NSData* jpeg=avs_sample_jpeg241(sample,&w,&h);CFRelease(sample);
  int64_t pts=CMTIME_IS_NUMERIC(time)?CMTimeConvertScale(time,1000000,kCMTimeRoundingMethod_RoundHalfAwayFromZero).value:-1;
  if(pts<0||pts<last||pts>=3600000000000LL||!jpeg||jpeg.length<4||jpeg.length>128*1024*1024||count==UINT32_MAX){ok=NO;break;}
  if(!count){width=w;height=h;}if(w!=width||h!=height){ok=NO;break;}
  uint8_t n[12];put64(n,(uint64_t)pts);put32(n+8,(uint32_t)jpeg.length);ok=fwrite(n,1,12,f)==12&&fwrite(jpeg.bytes,1,jpeg.length,f)==jpeg.length;
  last=pts;count++;if(pts>=duration)duration=pts+1;
 }}
 if(ok&&count){put32(header+8,(uint32_t)width);put32(header+12,(uint32_t)height);put32(header+24,count);put64(header+32,(uint64_t)duration);ok=fseeko(f,0,SEEK_SET)==0&&fwrite(header,1,40,f)==40;}else ok=NO;
 [reader cancelReading];return ok;
}}
__attribute__((visibility("default"))) int avs_next_apple_video_normalize(const char* input,const char* output,const char* audio,char* error,int cap){@autoreleasepool{
 if(error&&cap>0)error[0]=0;if(!input||!output||!audio)return -1;
 AVURLAsset* asset=[AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:[NSString stringWithUTF8String:input]] options:nil];
 AVAssetTrack* track=[asset tracksWithMediaType:AVMediaTypeVideo].firstObject;BOOL hasAudio=[asset tracksWithMediaType:AVMediaTypeAudio].count>0;
 double seconds=CMTimeGetSeconds(track.timeRange.duration), nominal=track.nominalFrameRate;
 if(!track||!isfinite(seconds)||seconds<=0||!isfinite(nominal)||nominal<1||nominal>480){if(error&&cap>0)snprintf(error,cap,"Video track/time unavailable");return -1;}
 uint32_t fps=(uint32_t)llround(nominal*1000),scale=1000;for(int n=24;n<=120;n+=6){if((n==24||n==30||n==60||n==120)&&fabs(nominal-n*1000.0/1001.0)<0.015){fps=n*1000;scale=1001;break;}}double total=ceil(seconds*fps/scale);if(total<1||total>UINT32_MAX)return -1;uint32_t count=(uint32_t)total;
 FILE* f=fopen(output,"wbx");if(!f){if(error&&cap>0)snprintf(error,cap,"Cannot create frame spool");return -1;}
 uint8_t header[32]={0};memcpy(header,"AVSJ238",7);put32(header+16,fps);put32(header+20,scale);put32(header+24,count);put32(header+28,hasAudio?1:0);BOOL ok=fwrite(header,1,32,f)==32;size_t width=0,height=0;
 if(ok)ok=avs_video_sequence242(asset,track,f,fps,scale,hasAudio);
 if(!ok){
 // Reset the incomplete spool before the existing image generator fallback.
 ok=fflush(f)==0&&ftruncate(fileno(f),0)==0&&fseeko(f,0,SEEK_SET)==0&&fwrite(header,1,32,f)==32;
 AVAssetImageGenerator* gen=[[AVAssetImageGenerator alloc] initWithAsset:asset];gen.appliesPreferredTrackTransform=YES;gen.requestedTimeToleranceBefore=CMTimeMake(scale,fps);gen.requestedTimeToleranceAfter=CMTimeMake(scale,fps);
 for(uint32_t i=0;i<count&&ok;i++){@autoreleasepool{
   NSError* err=nil;CMTime time=CMTimeAdd(track.timeRange.start,CMTimeMake((int64_t)i*scale,fps));CGImageRef image=[gen copyCGImageAtTime:time actualTime:NULL error:&err];
   if(!image){if(error&&cap>0)snprintf(error,cap,"Frame decode: %s",err.localizedDescription.UTF8String?:"unknown");ok=NO;break;}
   size_t w=CGImageGetWidth(image),h=CGImageGetHeight(image);if(i==0){width=w;height=h;put32(header+8,(uint32_t)w);put32(header+12,(uint32_t)h);ok=w>0&&h>0&&w<=4096&&h<=4096&&fseeko(f,0,SEEK_SET)==0&&fwrite(header,1,32,f)==32;}
   if(w!=width||h!=height)ok=NO;
   NSMutableData* data=[NSMutableData data];CGImageDestinationRef writer=CGImageDestinationCreateWithData((__bridge CFMutableDataRef)data,CFSTR("public.jpeg"),1,NULL);
   if(writer){CGImageDestinationAddImage(writer,image,(__bridge CFDictionaryRef)@{(__bridge NSString*)kCGImageDestinationLossyCompressionQuality:@0.9});ok=ok&&CGImageDestinationFinalize(writer);CFRelease(writer);}else ok=NO;CGImageRelease(image);
   if(ok&&data.length>=4&&data.length<=128*1024*1024){uint8_t n[4];put32(n,(uint32_t)data.length);ok=fwrite(n,1,4,f)==4&&fwrite(data.bytes,1,data.length,f)==data.length;}else ok=NO;
 }}
 }
 if(fclose(f)!=0)ok=NO;if(ok&&hasAudio)ok=avs_next_apple_audio_normalize(input,audio,error,cap)==0;
 if(!ok){remove(output);remove(audio);if(error&&cap>0&&error[0]==0)snprintf(error,cap,"Native video normalization failed");return -1;}return hasAudio?1:0;
}}
