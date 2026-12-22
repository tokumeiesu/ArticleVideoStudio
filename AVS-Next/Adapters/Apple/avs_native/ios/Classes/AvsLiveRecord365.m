#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreMedia/CoreMedia.h>
#import "AvsSurfaceBridge752.h"
#include <string.h>
extern int32_t avs_next_gpu_apple_present(const char *,void *,uint32_t,uint32_t);
#import <UIKit/UIKit.h>
#import "AvsLiveRecord365Clock.h"
#import "AvsHevc366.h"
#import "AvsAac367.h"
#import "AvsHybrid368Policy.h"
#import "AvsPacketTap369.h"
#import "AvsLivePublication371.h"
#import "AvsStreamOnly372.h"
// Single foreground session. No native waits for input readiness; callers retry
// with a bounded deadline. The writer owns copies of every accepted packet.
@interface AvsLiveRecord365 : NSObject
@property(nonatomic,strong) AVAssetWriter *writer;
@property(nonatomic,strong) AVAssetWriterInput *video,*audio;
@property(nonatomic,strong) AVAssetWriterInputPixelBufferAdaptor *pixels;
@property(nonatomic,strong) id backgroundObserver;
@property(nonatomic,strong) AvsHevc366 *direct;
@property(nonatomic,strong) AvsAac367 *directAudio;
@property(nonatomic,strong) AvsPacketTap369 *packetTap;
@property(nonatomic,strong) AvsLivePublication371 *publication;
@property(nonatomic,strong) NSMutableArray *pendingAudio;
@property(nonatomic) BOOL audioEos;
@property(nonatomic,strong) id directFormat;
@property(nonatomic,strong) id gpuLastPixel;
@property(nonatomic) uint64_t token;
@property(nonatomic) int width,height,fps;
@property(nonatomic) int64_t frames,samples;
@property(nonatomic) BOOL finishing,failed,hybrid,interrupted,streamOnly;
@end
@implementation AvsLiveRecord365
@end
static AvsLiveRecord365 *active365;
static uint64_t serial365;
static NSObject *gate365(void){static NSObject *g;static dispatch_once_t once;dispatch_once(&once,^{g=[NSObject new];});return g;}
static AvsLiveRecord365 *session365(uint64_t token){return token&&active365.token==token?active365:nil;}
static void release365(AvsLiveRecord365 *s){
 if(s.backgroundObserver){[NSNotificationCenter.defaultCenter removeObserver:s.backgroundObserver];s.backgroundObserver=nil;}
 s.gpuLastPixel=nil;[s.direct close];s.direct=nil;[s.directAudio close];s.directAudio=nil;[s.pendingAudio removeAllObjects];
 [s.publication cancel];s.publication=nil;
 s.packetTap=nil;
 if(active365==s)active365=nil;
}
// All calls are serialized by gate365. Completion owns the interrupted
// writer until it has finished; do not cancel a fragment-enabled writer
// that has begun writing (cancelWriting deletes its output).
static void complete365(AvsLiveRecord365 *s){
 if(!s.hybrid){[s.writer finishWritingWithCompletionHandler:^{}];return;}
 [s.writer finishWritingWithCompletionHandler:^{@synchronized(gate365()){
  if(s.interrupted)release365(s);
 }}];
}
static void interrupt368(AvsLiveRecord365 *s){
 s.failed=YES;s.interrupted=YES;[s.publication cancel];
 AVAssetWriterStatus status=s.writer.status;
 Avs368Action action=avs368_stop_action(status==AVAssetWriterStatusWriting,status==AVAssetWriterStatusUnknown,s.finishing);
 if(action==AVS368_WAIT)return; // normal or interrupted completion already in progress
 if(action==AVS368_FINISH){
  s.finishing=YES;[s.direct close];[s.directAudio close];[s.pendingAudio removeAllObjects];
  // No new samples; finish accepted data without imposing a synthetic end PTS.
  complete365(s);return;
 }
 if(action==AVS368_CANCEL)[s.writer cancelWriting]; // no session started yet
 release365(s);
}
#define API365 __attribute__((visibility("default")))
static uint64_t open365(const char *path,int32_t w,int32_t h,int32_t fps,int32_t bitrate,BOOL direct,BOOL directAudio,BOOL hybrid){@autoreleasepool{@synchronized(gate365()){
 if(active365||!path||w<64||h<64||w>1920||h>1920||(w&1)||(h&1)||!(fps==24||fps==25||fps==30||fps==50||fps==60)||bitrate<400||bitrate>50000)return 0;
 NSString *p=[NSString stringWithUTF8String:path];if(!p||!p.isAbsolutePath||![[p.pathExtension lowercaseString] isEqualToString:@"mp4"]||[NSFileManager.defaultManager fileExistsAtPath:p])return 0;
 NSError *err=nil;AVAssetWriter *writer=[[AVAssetWriter alloc]initWithURL:[NSURL fileURLWithPath:p] fileType:AVFileTypeMPEG4 error:&err];if(!writer)return 0;
 // AVAssetWriter's fragment mode writes recoverable movie fragments and
 // defragments on successful finish. Do not request an HLS/CMAF profile.
 if(hybrid){writer.movieFragmentInterval=CMTimeMake(2,1);writer.initialMovieFragmentInterval=CMTimeMake(1,1);}
 NSDictionary *v=@{AVVideoCodecKey:AVVideoCodecTypeHEVC,AVVideoWidthKey:@(w),AVVideoHeightKey:@(h),AVVideoCompressionPropertiesKey:@{AVVideoAverageBitRateKey:@(bitrate*1000),AVVideoExpectedSourceFrameRateKey:@(fps),AVVideoMaxKeyFrameIntervalKey:@(fps*2),AVVideoAllowFrameReorderingKey:@NO}};
 NSDictionary *a=@{AVFormatIDKey:@(kAudioFormatMPEG4AAC),AVSampleRateKey:@48000,AVNumberOfChannelsKey:@2,AVEncoderBitRateKey:@192000};
 if((!direct&&![writer canApplyOutputSettings:v forMediaType:AVMediaTypeVideo])||(!directAudio&&![writer canApplyOutputSettings:a forMediaType:AVMediaTypeAudio]))return 0;
 AvsLiveRecord365 *s=[AvsLiveRecord365 new];s.writer=writer;s.hybrid=hybrid;s.width=w;s.height=h;s.fps=fps;
 if(direct){s.direct=[[AvsHevc366 alloc]initWithWidth:w height:h fps:fps bitrate:bitrate];if(!s.direct)return 0;}
 else {s.video=[AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:v];}
 if(directAudio){
  s.directAudio=[AvsAac367 new];if(!s.directAudio)return 0;
  s.pendingAudio=[NSMutableArray array];
  s.audio=[AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeAudio outputSettings:nil sourceFormatHint:s.directAudio.format];
 }else s.audio=[AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeAudio outputSettings:a];
 s.video.expectsMediaDataInRealTime=YES;s.audio.expectsMediaDataInRealTime=YES;
 NSDictionary *attrs=@{(__bridge NSString*)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA),(__bridge NSString*)kCVPixelBufferWidthKey:@(w),(__bridge NSString*)kCVPixelBufferHeightKey:@(h),(__bridge NSString*)kCVPixelBufferIOSurfacePropertiesKey:@{}};
 if(!direct)s.pixels=[AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:s.video sourcePixelBufferAttributes:attrs];
 if((!direct&&![writer canAddInput:s.video])||![writer canAddInput:s.audio])return 0;
 if(!direct)[writer addInput:s.video];[writer addInput:s.audio];
 if(!direct){if(![writer startWriting])return 0;[writer startSessionAtSourceTime:kCMTimeZero];}
 s.token=++serial365;if(!s.token)s.token=++serial365;active365=s;
 __weak AvsLiveRecord365 *weak=s;
 s.backgroundObserver=[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:nil usingBlock:^(NSNotification *note){@synchronized(gate365()){
  AvsLiveRecord365 *q=weak;if(q&&active365==q&&!q.finishing){if(q.hybrid){interrupt368(q);return;}q.failed=YES;[q.publication cancel];[q.direct close];[q.directAudio close];[q.pendingAudio removeAllObjects];[q.writer cancelWriting];}
 }}];return s.token;
}}}
// A writer-less session is only for direct HEVC + AAC publication.
// No temporary file or AVAssetWriter is created.
API365 uint64_t avs_apple_live372_open_stream(int32_t w,int32_t h,int32_t fps,int32_t bitrate){@autoreleasepool{@synchronized(gate365()){
 if(active365||w<64||h<64||w>1920||h>1920||(w&1)||(h&1)||!(fps==24||fps==25||fps==30||fps==50||fps==60)||bitrate<400||bitrate>50000)return 0;
 AvsLiveRecord365 *s=[AvsLiveRecord365 new];s.streamOnly=YES;s.width=w;s.height=h;s.fps=fps;
 s.direct=[[AvsHevc366 alloc]initWithWidth:w height:h fps:fps bitrate:bitrate];
 if(!s.direct)return 0;
 s.directAudio=[AvsAac367 new];if(!s.directAudio){[s.direct close];return 0;}
 s.pendingAudio=[NSMutableArray array];s.token=++serial365;if(!s.token)s.token=++serial365;active365=s;
 __weak AvsLiveRecord365 *weak=s;
 s.backgroundObserver=[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:nil usingBlock:^(NSNotification *note){@synchronized(gate365()){
  AvsLiveRecord365 *q=weak;if(q&&active365==q){q.failed=YES;release365(q);}
 }}];return s.token;
}}}
static BOOL streamReady372(AvsLiveRecord365 *s){
 return s.publication&&s.packetTap&&avs372_input_ready([s.publication status])&&[s.packetTap peek]>=0;
}
API365 uint64_t avs_apple_live365_open(const char *path,int32_t w,int32_t h,int32_t fps,int32_t bitrate){return open365(path,w,h,fps,bitrate,NO,NO,NO);}
API365 uint64_t avs_apple_live366_open_direct(const char *path,int32_t w,int32_t h,int32_t fps,int32_t bitrate){return open365(path,w,h,fps,bitrate,YES,NO,NO);}
API365 uint64_t avs_apple_live367_open_direct(const char *path,int32_t w,int32_t h,int32_t fps,int32_t bitrate){return open365(path,w,h,fps,bitrate,YES,YES,NO);}
API365 uint64_t avs_apple_live368_open_hybrid(const char *path,int32_t w,int32_t h,int32_t fps,int32_t bitrate,int32_t mode){
 if(mode<0||mode>2)return 0;
 return open365(path,w,h,fps,bitrate,mode!=0,mode==2,YES);
}
// Drain accepted encoded samples before admitting more PCM. Zero = backpressure.
static int drain367(AvsLiveRecord365 *s){
 while(s.pendingAudio.count){
  if(s.streamOnly){if(!streamReady372(s)){s.failed=YES;return -1;}[s.packetTap audio:(__bridge CMSampleBufferRef)s.pendingAudio.firstObject];[s.pendingAudio removeObjectAtIndex:0];if(!streamReady372(s)){s.failed=YES;return -1;}continue;}
  if(!s.audio.readyForMoreMediaData)return 0;
  if(![s.audio appendSampleBuffer:(__bridge CMSampleBufferRef)s.pendingAudio.firstObject]){s.failed=YES;return -1;}
  [s.packetTap audio:(__bridge CMSampleBufferRef)s.pendingAudio.firstObject];
  [s.pendingAudio removeObjectAtIndex:0];
 }return 1;
}
static int32_t directVideo382(AvsLiveRecord365 *s,const uint8_t *data,uint32_t n,CVPixelBufferRef pixel){
 if(s.streamOnly){
  if(!streamReady372(s))return -1;
  CMSampleBufferRef sample=(pixel?[s.direct encodePixel:pixel index:s.frames]:[s.direct encode:data size:n index:s.frames]);if(!sample){s.failed=YES;return -1;}
  CMFormatDescriptionRef fmt=CMSampleBufferGetFormatDescription(sample);BOOL ok=fmt!=NULL;
  if(ok&&s.frames==0)s.directFormat=(__bridge id)fmt;else if(ok)ok=CFEqual((__bridge CFTypeRef)s.directFormat,fmt);
  if(ok)[s.packetTap video:sample audioFormat:s.directAudio.format];CFRelease(sample);
  if(!ok||!streamReady372(s)){s.failed=YES;return -1;}s.frames++;return 1;
 }
 if(s.direct){
  if(s.frames>0&&!s.video.readyForMoreMediaData)return 0;
  CMSampleBufferRef sample=(pixel?[s.direct encodePixel:pixel index:s.frames]:[s.direct encode:data size:n index:s.frames]);if(!sample){s.failed=YES;return -1;}
  CMFormatDescriptionRef fmt=CMSampleBufferGetFormatDescription(sample);BOOL ok=YES;
  if(s.frames==0){
   s.directFormat=(__bridge id)fmt;
   s.video=[AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:nil sourceFormatHint:fmt];
   s.video.expectsMediaDataInRealTime=YES;
   ok=[s.writer canAddInput:s.video];if(ok){[s.writer addInput:s.video];ok=[s.writer startWriting];if(ok)[s.writer startSessionAtSourceTime:kCMTimeZero];}
  }else ok=CFEqual((__bridge CFTypeRef)s.directFormat,fmt);
  if(ok)ok=s.video.readyForMoreMediaData&&[s.video appendSampleBuffer:sample];
  if(ok&&s.packetTap)[s.packetTap video:sample audioFormat:s.directAudio.format];CFRelease(sample);
  if(!ok){s.failed=YES;return -1;}s.frames++;return 1;
 }
 return -1;
}
// 1 accepted, 0 retry later, -1 fatal. No implicit dropping or timestamp repair.
API365 int32_t avs_apple_live365_video(uint64_t token,const uint8_t *data,uint32_t n,int64_t pts){@autoreleasepool{@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);if(!s||s.failed||s.finishing||(!s.streamOnly&&(s.writer.status!=AVAssetWriterStatusWriting&&!(s.direct&&s.frames==0&&s.writer.status==AVAssetWriterStatusUnknown)))||!data||n!=(size_t)s.width*s.height*4||!avs365_pts_matches(pts,s.frames,s.fps))return -1;
 if(s.direct)return directVideo382(s,data,n,NULL);
 if(!s.video.readyForMoreMediaData)return 0;
 CVPixelBufferPoolRef pool=s.pixels.pixelBufferPool;CVPixelBufferRef pixel=NULL;
 if(!pool||CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault,pool,&pixel)!=kCVReturnSuccess||!pixel)return -1;
 BOOL ok=NO;if(CVPixelBufferLockBaseAddress(pixel,0)==kCVReturnSuccess){ok=avs365_rgba_bgra(data,n,CVPixelBufferGetBaseAddress(pixel),CVPixelBufferGetBytesPerRow(pixel),s.width,s.height);CVPixelBufferUnlockBaseAddress(pixel,0);}
 if(ok)ok=[s.pixels appendPixelBuffer:pixel withPresentationTime:CMTimeMake(s.frames,s.fps)];CVPixelBufferRelease(pixel);
 if(!ok){s.failed=YES;return -1;}s.frames++;return 1;
}}}
// GPU frame submission: -2 means no sample was submitted (first-frame fallback only).
// NULL repeats the last accepted pixel; empty string is an intentional black slot.
API365 int32_t avs_apple_live382_gpu_video(uint64_t token,const char *request,int64_t pts){@autoreleasepool{@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);
 if(!s||!s.direct||s.failed||s.finishing||(!s.streamOnly&&(s.writer.status!=AVAssetWriterStatusWriting&&!(s.frames==0&&s.writer.status==AVAssetWriterStatusUnknown)))||!avs365_pts_matches(pts,s.frames,s.fps))return -1;
 if(s.streamOnly){if(!streamReady372(s))return -1;}else if(s.frames>0&&!s.video.readyForMoreMediaData)return 0;
 CVPixelBufferRef pixel=NULL;
 if(!request){if(!s.gpuLastPixel)return -1;pixel=(CVPixelBufferRef)CFRetain((__bridge CFTypeRef)s.gpuLastPixel);}
 else{
  pixel=[s.direct newGpuPixel];if(!pixel)return s.frames==0?-2:0;
  BOOL ok=NO;
  if(*request){IOSurfaceRef surface=CVPixelBufferGetIOSurface(pixel);ok=surface&&avs_next_gpu_apple_present(request,(void*)surface,s.width,s.height)==0;}
  else if(CVPixelBufferLockBaseAddress(pixel,0)==kCVReturnSuccess){
   uint8_t *p=CVPixelBufferGetBaseAddress(pixel);size_t stride=CVPixelBufferGetBytesPerRow(pixel);
   if(p&&stride>=(size_t)s.width*4){for(int y=0;y<s.height;y++){uint8_t *row=p+y*stride;memset(row,0,stride);for(int x=0;x<s.width;x++)row[x*4+3]=255;}ok=YES;}
   CVPixelBufferUnlockBaseAddress(pixel,0);
  }
  if(!ok){CVPixelBufferRelease(pixel);return -2;}
 }
 int32_t status=directVideo382(s,NULL,0,pixel);
 if(status==1)s.gpuLastPixel=(__bridge id)pixel;
 CVPixelBufferRelease(pixel);return status;
}}}
API365 int32_t avs_apple_live365_audio(uint64_t token,const uint8_t *data,uint32_t n,int64_t pts){@autoreleasepool{@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);if(!s||s.failed||s.finishing||(!s.streamOnly&&s.writer.status!=AVAssetWriterStatusWriting)||!data||!n||n%8||n>48000*8||!avs365_pts_matches(pts,s.samples,48000))return -1;
 if(s.directAudio){
  if(s.audioEos||(s.streamOnly&&(!s.frames||!streamReady372(s))))return -1;
  int ready=drain367(s);if(ready!=1)return ready;
  if(!s.streamOnly&&!s.audio.readyForMoreMediaData)return 0;
  NSArray *packets=[s.directAudio encode:data size:n];if(!packets){s.failed=YES;return -1;}
  [s.pendingAudio addObjectsFromArray:packets];s.samples+=n/8;
  // PCM has been consumed: never ask the caller to submit this block again.
  return drain367(s)<0?-1:1;
 }
 if(!s.audio.readyForMoreMediaData)return 0;
 AudioStreamBasicDescription asbd={0};asbd.mSampleRate=48000;asbd.mFormatID=kAudioFormatLinearPCM;asbd.mFormatFlags=kAudioFormatFlagIsFloat|kAudioFormatFlagIsPacked;asbd.mBytesPerPacket=8;asbd.mFramesPerPacket=1;asbd.mBytesPerFrame=8;asbd.mChannelsPerFrame=2;asbd.mBitsPerChannel=32;
 CMAudioFormatDescriptionRef fmt=NULL;CMBlockBufferRef block=NULL;CMSampleBufferRef sample=NULL;
 OSStatus status=CMAudioFormatDescriptionCreate(kCFAllocatorDefault,&asbd,0,NULL,0,NULL,NULL,&fmt);
 if(!status)status=CMBlockBufferCreateWithMemoryBlock(kCFAllocatorDefault,NULL,n,kCFAllocatorDefault,NULL,0,n,kCMBlockBufferAssureMemoryNowFlag,&block);
 if(!status)status=CMBlockBufferReplaceDataBytes(data,block,0,n);
 CMSampleTimingInfo timing={CMTimeMake(1,48000),CMTimeMake(s.samples,48000),kCMTimeInvalid};size_t size=8;
 if(!status)status=CMSampleBufferCreateReady(kCFAllocatorDefault,block,fmt,n/8,1,&timing,1,&size,&sample);
 BOOL ok=!status&&sample&&[s.audio appendSampleBuffer:sample];
 if(sample)CFRelease(sample);if(block)CFRelease(block);if(fmt)CFRelease(fmt);
 if(!ok){s.failed=YES;return -1;}s.samples+=n/8;return 1;
}}}
API365 int32_t avs_apple_live365_finish(uint64_t token){@autoreleasepool{@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);if(!s||s.failed||s.finishing||(!s.streamOnly&&s.writer.status!=AVAssetWriterStatusWriting)||(s.streamOnly&&!streamReady372(s))||s.frames<=0||s.samples<=0||s.frames%s.fps||s.samples%48000||s.frames/s.fps!=s.samples/48000)return -1;
 if(s.directAudio){
  int ready=drain367(s);if(ready!=1)return ready;
  if(!s.audioEos){NSArray *tail=[s.directAudio finish];if(!tail){s.failed=YES;return -1;}s.audioEos=YES;[s.pendingAudio addObjectsFromArray:tail];}
  ready=drain367(s);if(ready!=1)return ready;
  [s.directAudio close];
 }
 [s.packetTap finish];s.finishing=YES;[s.direct close];
 if(s.streamOnly)return 1;
 [s.video markAsFinished];[s.audio markAsFinished];[s.writer endSessionAtSourceTime:CMTimeMake(s.frames,s.fps)];
 complete365(s);return 1;
}}}
API365 int32_t avs_apple_live365_state(uint64_t token){@autoreleasepool{@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);if(!s||s.failed)return -1;
 if(s.streamOnly){int status=avs372_finish_state(s.publication?[s.publication status]:-1,s.finishing);if(status==1)release365(s);return status;}
 if(s.writer.status==AVAssetWriterStatusCompleted){
  int publicationStatus=[s.publication status];if(s.publication&&(publicationStatus==0||publicationStatus==1))return 0;
  release365(s);return 1;}
 if(s.writer.status==AVAssetWriterStatusFailed||s.writer.status==AVAssetWriterStatusCancelled)return -1;return 0;
}}}
API365 void avs_apple_live365_abort(uint64_t token){@autoreleasepool{@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);if(!s)return;
 if(s.streamOnly){release365(s);return;}
 if(s.hybrid){interrupt368(s);return;}
 if(s.writer.status==AVAssetWriterStatusWriting||s.writer.status==AVAssetWriterStatusUnknown)[s.writer cancelWriting];release365(s);
}}}

// Optional packet consumer; must be attached before the first frame. No network
// or GUI activation yet. Poll and drain before state() releases the session.
API365 int32_t avs_apple_live369_enable(uint64_t token){@autoreleasepool{@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);if(!s||s.failed||s.finishing||s.frames||s.samples||!s.direct||!s.directAudio||s.packetTap)return -1;
 s.packetTap=[AvsPacketTap369 new];return s.packetTap?1:-1;
}}}
API365 int32_t avs_apple_live369_peek(uint64_t token){@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);return s&&!s.failed&&s.packetTap?[s.packetTap peek]:-1;
}}
API365 int32_t avs_apple_live369_pop(uint64_t token,uint8_t *out,uint32_t cap,uint32_t *type,uint32_t *ms){@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);return s&&!s.failed&&s.packetTap?[s.packetTap pop:out capacity:cap type:type timestamp:ms]:-1;
}}
API365 void avs_apple_live369_disable(uint64_t token){@synchronized(gate365()){session365(token).packetTap=nil;}}

// Start before the first frame; the network worker alone owns connection I/O.
API365 int32_t avs_apple_live371_start(uint64_t token,const char *key){@autoreleasepool{@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);if(!s||s.publication||!key)return -1;
 NSString *k=[NSString stringWithUTF8String:key];if(!k.length||k.length>1024)return -1;
 if(avs_apple_live369_enable(token)!=1)return -1;
 s.publication=[[AvsLivePublication371 alloc]initWithToken:token key:k];
 if(!s.publication){s.packetTap=nil;return -1;}[s.publication start];return 1;
}}}
API365 int32_t avs_apple_live371_status(uint64_t token){@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);return s&&!s.failed&&s.publication?[s.publication status]:-1;
}}
API365 void avs_apple_live371_cancel(uint64_t token){@synchronized(gate365()){
 AvsLiveRecord365 *s=session365(token);[s.publication cancel];s.packetTap=nil;
}}
