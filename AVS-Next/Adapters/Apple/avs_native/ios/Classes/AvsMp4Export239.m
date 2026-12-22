#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import <CoreGraphics/CoreGraphics.h>
#import <AudioToolbox/AudioToolbox.h>
#include <string.h>
#include <unistd.h>
// Reused Foundation AvsAudioUnit386.m timeline433 writer; changed FPS bounds and file source.
// Native timeline writer. CPU BGRA callback into pooled IOSurface buffers; not a zero-copy compositor.
#import <AVFoundation/AVFoundation.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreMedia/CoreMedia.h>
#include <stdio.h>
typedef int (*AvsFrame388)(void*,int,void*,int);
typedef int (*AvsCancel388)(void*);
static int avs_apple_timeline433(const char* output,const char* wav,int w,int h,int fps,int count,int codec433,void* context,AvsFrame388 frame,AvsCancel388 cancelled,char* error,int cap){@autoreleasepool{
 if(error&&cap>0)error[0]=0;
 if(!output||!wav||!frame||!cancelled||w<2||h<2||w>4096||h>4096||(w&1)||(h&1)||(fps!=24&&fps!=25&&fps!=30&&fps!=48&&fps!=50&&fps!=60&&fps!=120)||count<1||(codec433!=0&&codec433!=1))return -1;
 NSString* path=[NSString stringWithUTF8String:output];if(!path||[[NSFileManager defaultManager] fileExistsAtPath:path])return -1;
 NSError* err=nil;AVAssetWriter* writer=[[AVAssetWriter alloc]initWithURL:[NSURL fileURLWithPath:path] fileType:AVFileTypeMPEG4 error:&err];
 if(!writer){if(error&&cap>0)snprintf(error,cap,"%s",err.localizedDescription.UTF8String?:"writer unavailable");return -1;}
 AVAssetReader* reader=nil;AVAssetReaderTrackOutput* audioOutput=nil;AVAssetWriterInput* audioInput=nil;
 // The bounded temporary buffer is needed when CoreVideo row stride differs from w*4.
 NSMutableData* packed=[NSMutableData dataWithLength:(NSUInteger)w*h*4];
 NSDictionary* settings=@{AVVideoCodecKey:(codec433==1?AVVideoCodecTypeHEVC:AVVideoCodecTypeH264),AVVideoWidthKey:@(w),AVVideoHeightKey:@(h),AVVideoCompressionPropertiesKey:@{AVVideoAverageBitRateKey:@((int64_t)((double)w*h*fps/5*(codec433==1?.65:1.0))),AVVideoExpectedSourceFrameRateKey:@(fps)}};
 AVAssetWriterInput* videoInput=[AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:settings];videoInput.expectsMediaDataInRealTime=NO;
 NSDictionary* attrs=@{(__bridge NSString*)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA),(__bridge NSString*)kCVPixelBufferWidthKey:@(w),(__bridge NSString*)kCVPixelBufferHeightKey:@(h),(__bridge NSString*)kCVPixelBufferIOSurfacePropertiesKey:@{}};
 AVAssetWriterInputPixelBufferAdaptor* adaptor=[AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:videoInput sourcePixelBufferAttributes:attrs];
 NSString* failure=@"Native timeline output failed";
 if(![writer canAddInput:videoInput])goto failed;[writer addInput:videoInput];
 if(*wav){NSString* audioPath=[NSString stringWithUTF8String:wav];if(!audioPath)goto failed;AVURLAsset* asset=[AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:audioPath] options:nil];AVAssetTrack* track=[[asset tracksWithMediaType:AVMediaTypeAudio] firstObject];if(!track){failure=@"WAV track unavailable";goto failed;}
  reader=[[AVAssetReader alloc]initWithAsset:asset error:&err];if(!reader)goto failed;
  reader.timeRange=CMTimeRangeMake(kCMTimeZero,CMTimeMake(count,fps));
  audioOutput=[[AVAssetReaderTrackOutput alloc]initWithTrack:track outputSettings:@{AVFormatIDKey:@(kAudioFormatLinearPCM),AVLinearPCMBitDepthKey:@16,AVLinearPCMIsFloatKey:@NO,AVLinearPCMIsBigEndianKey:@NO,AVLinearPCMIsNonInterleaved:@NO}];
  if(![reader canAddOutput:audioOutput])goto failed;[reader addOutput:audioOutput];
  audioInput=[AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeAudio outputSettings:@{AVFormatIDKey:@(kAudioFormatMPEG4AAC),AVSampleRateKey:@48000,AVNumberOfChannelsKey:@2,AVEncoderBitRateKey:@192000}];audioInput.expectsMediaDataInRealTime=NO;
  if(![writer canAddInput:audioInput])goto failed;[writer addInput:audioInput];if(![reader startReading])goto failed;
 }
 if(![writer startWriting])goto failed;[writer startSessionAtSourceTime:kCMTimeZero];
 {int i=0;int64_t audioSamples=0;BOOL audioDone=audioInput==nil,videoDone=NO;CFAbsoluteTime last=CFAbsoluteTimeGetCurrent();while(!audioDone||!videoDone){@autoreleasepool{
  if(cancelled(context)||writer.status!=AVAssetWriterStatusWriting||CFAbsoluteTimeGetCurrent()-last>60){failure=@"Encoder cancelled or stalled";goto failed;}
  BOOL advanced=NO;
  if(!videoDone&&videoInput.readyForMoreMediaData){CVPixelBufferRef pixel=NULL;CVPixelBufferPoolRef pool=adaptor.pixelBufferPool;
   if(!pool||CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault,pool,&pixel)!=kCVReturnSuccess||!pixel)goto failed;
   BOOL ok=NO;if(CVPixelBufferLockBaseAddress(pixel,0)==kCVReturnSuccess){size_t stride=CVPixelBufferGetBytesPerRow(pixel);uint8_t* dst=CVPixelBufferGetBaseAddress(pixel);void* data=stride==(size_t)w*4?dst:packed.mutableBytes;
    if(dst&&stride>=(size_t)w*4&&frame(context,i,data,w*h*4)){if(data!=dst)for(int y=0;y<h;y++)memcpy(dst+y*stride,(uint8_t*)data+y*w*4,w*4);ok=YES;}CVPixelBufferUnlockBaseAddress(pixel,0);}
   if(ok)ok=[adaptor appendPixelBuffer:pixel withPresentationTime:CMTimeMake(i,fps)];CVPixelBufferRelease(pixel);if(!ok){failure=@"Frame read or append failed";goto failed;}i++;advanced=YES;if(i==count){[videoInput markAsFinished];videoDone=YES;}
  }
  if(!audioDone&&audioInput.readyForMoreMediaData){CMSampleBufferRef sample=[audioOutput copyNextSampleBuffer];if(sample){audioSamples+=CMSampleBufferGetNumSamples(sample);BOOL ok=[audioInput appendSampleBuffer:sample];CFRelease(sample);if(!ok){failure=@"AAC append failed";goto failed;}}else{if(reader.status!=AVAssetReaderStatusCompleted||audioSamples<=0){failure=@"WAV read failed or contained no samples";goto failed;}[audioInput markAsFinished];audioDone=YES;}advanced=YES;}
  if(advanced)last=CFAbsoluteTimeGetCurrent();else [NSThread sleepForTimeInterval:.005];
 }}}
 [writer endSessionAtSourceTime:CMTimeMake(count,fps)];
 {dispatch_semaphore_t done=dispatch_semaphore_create(0);[writer finishWritingWithCompletionHandler:^{dispatch_semaphore_signal(done);}];CFAbsoluteTime start=CFAbsoluteTimeGetCurrent();while(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,50*NSEC_PER_MSEC))!=0){if(cancelled(context)||CFAbsoluteTimeGetCurrent()-start>60){failure=@"Finalization cancelled or stalled";goto failed;}}}
 if(writer.status==AVAssetWriterStatusCompleted&&!cancelled(context))return count;
 failed: if(writer.error)failure=writer.error.localizedDescription;else if(reader.error)failure=reader.error.localizedDescription;else if(err)failure=err.localizedDescription;
 if(error&&cap>0)snprintf(error,cap,"%s",failure.UTF8String?:"Native timeline output failed");[reader cancelReading];[writer cancelWriting];[[NSFileManager defaultManager] removeItemAtPath:path error:nil];return -1;
}}


struct AvsPngJob239 { const char* frames; const char* cancel; int width,height; };
static int avs_cancel239(void* raw){@autoreleasepool{
 struct AvsPngJob239* j=raw;NSString* dir=[NSString stringWithUTF8String:j->frames];return access(j->cancel,F_OK)==0||[[NSFileManager defaultManager] fileExistsAtPath:[dir stringByAppendingPathComponent:@"abort"]];
}}
static void avs_rgba_bgra241(void* data,int capacity){
  uint8_t* p=data;for(int i=0;i<capacity;i+=4){uint32_t a=p[i+3],r=p[i],g=p[i+1],b=p[i+2];p[i]=(uint8_t)((b*a+127)/255);p[i+1]=(uint8_t)((g*a+127)/255);p[i+2]=(uint8_t)((r*a+127)/255);p[i+3]=255;}
}
static int avs_read239(void* raw,int index,void* data,int capacity){@autoreleasepool{
 struct AvsPngJob239* j=raw;if(avs_cancel239(raw)||capacity!=j->width*j->height*4)return 0;
 NSString* dir=[NSString stringWithUTF8String:j->frames];
 if([[NSFileManager defaultManager] fileExistsAtPath:[dir stringByAppendingPathComponent:@".raw-queue"]]){
  NSString* name=[NSString stringWithFormat:@"frame-%06d.rgba",index];NSString* file=[dir stringByAppendingPathComponent:name];CFAbsoluteTime start=CFAbsoluteTimeGetCurrent();
  while(![[NSFileManager defaultManager] fileExistsAtPath:file]){if(avs_cancel239(raw)||CFAbsoluteTimeGetCurrent()-start>120)return 0;[NSThread sleepForTimeInterval:.005];}
  if(avs_cancel239(raw))return 0;FILE* f=fopen(file.fileSystemRepresentation,"rb");if(!f)return 0;BOOL ok=fread(data,1,(size_t)capacity,f)==(size_t)capacity&&fgetc(f)==EOF&&!ferror(f);fclose(f);if(!ok)return 0;
  // Same black compositing as the legacy PNG reader, RGBA -> opaque BGRA.
  avs_rgba_bgra241(data,capacity);
  return unlink(file.fileSystemRepresentation)==0;
 }
 NSString* name=[NSString stringWithFormat:@"frame-%06d.png",index];
 NSURL* url=[NSURL fileURLWithPath:[dir stringByAppendingPathComponent:name]];
 CGImageSourceRef source=CGImageSourceCreateWithURL((__bridge CFURLRef)url,NULL);if(!source)return 0;
 CGImageRef img=CGImageSourceCreateImageAtIndex(source,0,NULL);CFRelease(source);if(!img)return 0;
 if(CGImageGetWidth(img)!=(size_t)j->width||CGImageGetHeight(img)!=(size_t)j->height){CGImageRelease(img);return 0;}
 CGColorSpaceRef space=CGColorSpaceCreateDeviceRGB();CGContextRef ctx=CGBitmapContextCreate(data,j->width,j->height,8,j->width*4,space,kCGImageAlphaPremultipliedFirst|kCGBitmapByteOrder32Little);CGColorSpaceRelease(space);
 if(!ctx){CGImageRelease(img);return 0;}
 memset(data,0,(size_t)capacity);CGContextSetRGBFillColor(ctx,0,0,0,1);CGContextFillRect(ctx,CGRectMake(0,0,j->width,j->height));CGContextDrawImage(ctx,CGRectMake(0,0,j->width,j->height),img);CGContextRelease(ctx);CGImageRelease(img);return 1;
}}
__attribute__((visibility("default"))) int avs_next_apple_mp4_export(const char* frames,const char* wave,const char* output,const char* cancel,int w,int h,int fps,int count,int hevc,char* error,int cap){
 if(!frames||!wave||!output||!cancel)return -1;struct AvsPngJob239 job={frames,cancel,w,h};return avs_apple_timeline433(output,wave,w,h,fps,count,hevc,&job,avs_read239,avs_cancel239,error,cap);
}
