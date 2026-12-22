// Foundation05.39 native PCM reader (verbatim implementation), plus file bridge.
#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "AvsPcmWindow402.h"
#define API __attribute__((visibility("default")))
typedef int (*AvsCancel388)(void*);
// A sequential AVAssetReader owns one pending sample across adjacent PCM pages.
// Non-adjacent requests are opened afresh by the managed adapter. ARC owns the reader;
// the CoreMedia buffer is explicitly retained/released, including cancellation paths.
@interface AvsVideoSequence402 : NSObject {
@public
 AVAssetReader* reader;
 AVAssetReaderTrackOutput* output;
 CMSampleBufferRef pending;
 int64_t at, count, next;
 BOOL ended;
}
@end
@implementation AvsVideoSequence402
-(void)dealloc { if(pending)CFRelease(pending);[reader cancelReading]; }
@end
static void error402(char* error,int cap,NSString* message){if(error&&cap>0)snprintf(error,cap,"%s",message.UTF8String?:"Video PCM sequence failed");}
API void* avs_apple_video_pcm_open402(const char* path,int64_t first,char* error,int cap){@autoreleasepool{
 if(error&&cap>0)error[0]=0;
 if(!path||first<0)return NULL;
 NSString* file=[NSString stringWithUTF8String:path];if(!file)return NULL;
 AVURLAsset* asset=[AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:file] options:@{AVURLAssetPreferPreciseDurationAndTimingKey:@YES}];
 AVAssetTrack* track=[[asset tracksWithMediaType:AVMediaTypeAudio] firstObject];if(!track){if([[asset tracksWithMediaType:AVMediaTypeVideo] count]==0){error402(error,cap,@"Unreadable video asset");return NULL;}AvsVideoSequence402* empty=[AvsVideoSequence402 new];empty->ended=YES;empty->next=first;return (__bridge_retained void*)empty;}
 NSError* err=nil;AvsVideoSequence402* s=[AvsVideoSequence402 new];s->reader=[[AVAssetReader alloc]initWithAsset:asset error:&err];if(!s->reader){error402(error,cap,err.localizedDescription);return NULL;}
 s->output=[[AVAssetReaderTrackOutput alloc]initWithTrack:track outputSettings:@{AVFormatIDKey:@(kAudioFormatLinearPCM),AVSampleRateKey:@48000,AVNumberOfChannelsKey:@2,AVLinearPCMBitDepthKey:@32,AVLinearPCMIsFloatKey:@YES,AVLinearPCMIsBigEndianKey:@NO,AVLinearPCMIsNonInterleaved:@NO}];
 s->output.alwaysCopiesSampleData=NO;if(![s->reader canAddOutput:s->output]){error402(error,cap,@"Reader cannot add PCM output");return NULL;}[s->reader addOutput:s->output];
 CMTime start=CMTimeMake(first,48000),duration=asset.duration;
 if(CMTIME_IS_NUMERIC(duration)&&CMTimeCompare(start,duration)>=0){s->ended=YES;s->next=first;return (__bridge_retained void*)s;}
 if(!CMTIME_IS_NUMERIC(duration)){error402(error,cap,@"Video duration unavailable");return NULL;}
 s->reader.timeRange=CMTimeRangeMake(start,CMTimeSubtract(duration,start));
 if(![s->reader startReading]){error402(error,cap,s->reader.error.localizedDescription?:@"Reader start failed");return NULL;}
 s->next=first;return (__bridge_retained void*)s;
}}
API int avs_apple_video_pcm_read402(void* handle,int64_t first,int frames,float* pcm,void* context,AvsCancel388 cancelled,char* error,int cap){@autoreleasepool{
 if(error&&cap>0)error[0]=0;
 if(!handle||first<0||frames<1||frames>48000*12||first>INT64_MAX-frames||!pcm||!cancelled)return -1;
 AvsVideoSequence402* s=(__bridge AvsVideoSequence402*)handle;if(first!=s->next){error402(error,cap,@"Non-contiguous PCM request");return -1;}
 memset(pcm,0,(size_t)frames*8);int64_t pos=first,end=first+frames;
 while(pos<end){@autoreleasepool{
  if(cancelled(context)){error402(error,cap,@"Video PCM cancelled");return -1;}
  if(!s->pending){if(s->ended)break;s->pending=[s->output copyNextSampleBuffer];if(!s->pending){if(s->reader.status!=AVAssetReaderStatusCompleted){error402(error,cap,s->reader.error.localizedDescription?:@"Reader failed");return -1;}s->ended=YES;break;}
   const AudioStreamBasicDescription* fmt=CMAudioFormatDescriptionGetStreamBasicDescription(CMSampleBufferGetFormatDescription(s->pending));CMTime pts=CMSampleBufferGetPresentationTimeStamp(s->pending);CMItemCount n=CMSampleBufferGetNumSamples(s->pending);
   BOOL valid=fmt&&fmt->mFormatID==kAudioFormatLinearPCM&&fmt->mSampleRate==48000&&fmt->mChannelsPerFrame==2&&fmt->mBitsPerChannel==32&&fmt->mBytesPerFrame==8&&(fmt->mFormatFlags&kAudioFormatFlagIsFloat)&&!(fmt->mFormatFlags&(kAudioFormatFlagIsNonInterleaved|kAudioFormatFlagIsBigEndian))&&CMTIME_IS_NUMERIC(pts)&&n>0&&n<=48000*60&&CMSampleBufferGetDataBuffer(s->pending);
   if(!valid){error402(error,cap,@"Reader did not produce 48kHz stereo float PCM");return -1;}
   s->at=CMTimeConvertScale(pts,48000,kCMTimeRoundingMethod_RoundHalfAwayFromZero).value;s->count=n;if(s->at<0||s->at>INT64_MAX-n){error402(error,cap,@"Invalid audio timestamps");return -1;}
  }
  AvsPcmSpan402 span;if(!avs_pcm_span402(pos,end,s->at,s->count,&span)){error402(error,cap,@"Invalid PCM window");return -1;}
  if(span.end>span.begin){CMBlockBufferRef block=CMSampleBufferGetDataBuffer(s->pending);if(CMBlockBufferCopyDataBytes(block,(size_t)(span.begin-s->at)*8,(size_t)(span.end-span.begin)*8,pcm+(span.begin-first)*2)!=kCMBlockBufferNoErr){error402(error,cap,@"PCM buffer copy failed");return -1;}}
  pos=span.end;if(span.exhausted){CFRelease(s->pending);s->pending=NULL;}
 }}
 if(cancelled(context)){error402(error,cap,@"Video PCM cancelled");return -1;}s->next=end;return (int)(pos-first);
}}
API void avs_apple_video_pcm_close402(void* handle){@autoreleasepool{if(handle){AvsVideoSequence402* s=(__bridge_transfer AvsVideoSequence402*)handle;[s->reader cancelReading];}}}

// Stream to RF64, so a long recording does not require a single PCM allocation.
static int noCancel237(void* p){(void)p;return 0;}
static void le237(uint8_t* b,uint64_t n,int size){for(int i=0;i<size;i++)b[i]=(uint8_t)(n>>(8*i));}
API int avs_next_apple_audio_normalize(const char* input,const char* output,char* error,int cap){@autoreleasepool{
 if(!input||!output)return -1;
 void* source=avs_apple_video_pcm_open402(input,0,error,cap);if(!source)return -1;
 FILE* f=fopen(output,"wbx");if(!f){avs_apple_video_pcm_close402(source);error402(error,cap,@"Cannot create PCM output");return -1;}
 uint8_t h[80]={0};memcpy(h,"RF64",4);le237(h+4,UINT32_MAX,4);memcpy(h+8,"WAVEds64",8);le237(h+16,28,4);memcpy(h+48,"fmt ",4);le237(h+52,16,4);le237(h+56,3,2);le237(h+58,2,2);le237(h+60,48000,4);le237(h+64,384000,4);le237(h+68,8,2);le237(h+70,32,2);memcpy(h+72,"data",4);le237(h+76,UINT32_MAX,4);
 int ok=fwrite(h,1,sizeof(h),f)==sizeof(h);int64_t at=0;float page[4096*2];
 while(ok){int n=avs_apple_video_pcm_read402(source,at,4096,page,NULL,noCancel237,error,cap);if(n<0){ok=0;break;}if(n==0)break;if(fwrite(page,8,(size_t)n,f)!=(size_t)n){ok=0;break;}at+=n;if(n<4096)break;}
 if(ok&&at>0){uint64_t bytes=(uint64_t)at*8;le237(h+20,bytes+72,8);le237(h+28,bytes,8);le237(h+36,(uint64_t)at,8);ok=fseeko(f,0,SEEK_SET)==0&&fwrite(h,1,sizeof(h),f)==sizeof(h)&&fflush(f)==0;}else ok=0;
 if(fclose(f)!=0)ok=0;avs_apple_video_pcm_close402(source);if(!ok){remove(output);if(error&&cap>0&&error[0]==0)error402(error,cap,@"PCM output failed");return -1;}return 0;
}}
