#import "AvsPacketTap369.h"
#import "AvsPacket369.h"
#import <AudioToolbox/AudioToolbox.h>
@interface AvsPacketTap369 () { Avs369Queue _queue; unsigned _nalLength; }
@end
@implementation AvsPacketTap369
static NSData *bytes369(CMSampleBufferRef sample,size_t max){
 if(!sample||!CMSampleBufferDataIsReady(sample)||CMSampleBufferGetNumSamples(sample)!=1)return nil;
 CMBlockBufferRef b=CMSampleBufferGetDataBuffer(sample);size_t n=b?CMBlockBufferGetDataLength(b):0;
 if(!n||n>max||CMSampleBufferGetSampleSize(sample,0)!=n)return nil;
 NSMutableData *data=[NSMutableData dataWithLength:n];
 return CMBlockBufferCopyDataBytes(b,0,n,data.mutableBytes)?nil:data;
}
static BOOL millis369(CMTime pts,uint32_t *ms){
 if(!CMTIME_IS_NUMERIC(pts)||pts.epoch!=0||pts.value<0)return NO;
 CMTime t=CMTimeConvertScale(pts,1000,kCMTimeRoundingMethod_RoundTowardZero);
 if(!CMTIME_IS_NUMERIC(t)||t.value<0||t.value>UINT32_MAX)return NO;
 *ms=(uint32_t)t.value;return YES;
}
static BOOL aac369(CMAudioFormatDescriptionRef fmt){
 const AudioStreamBasicDescription *a=fmt?CMAudioFormatDescriptionGetStreamBasicDescription(fmt):NULL;
 return a&&a->mFormatID==kAudioFormatMPEG4AAC&&a->mFormatFlags==kMPEG4Object_AAC_LC&&a->mSampleRate==48000&&a->mChannelsPerFrame==2&&a->mFramesPerPacket==1024;
}
- (void)video:(CMSampleBufferRef)sample audioFormat:(CMAudioFormatDescriptionRef)audio {
 if(_queue.failed||_queue.finished)return;
 CMFormatDescriptionRef fmt=CMSampleBufferGetFormatDescription(sample);
 CMTime pts=CMSampleBufferGetPresentationTimeStamp(sample),dts=CMSampleBufferGetDecodeTimeStamp(sample);uint32_t ms;
 if(!fmt||CMFormatDescriptionGetMediaSubType(fmt)!=kCMVideoCodecType_HEVC||!millis369(pts,&ms)||(CMTIME_IS_VALID(dts)&&(!CMTIME_IS_NUMERIC(dts)||CMTimeCompare(dts,pts)!=0))){avs369_fail(&_queue);return;}
 CFArrayRef attachments=CMSampleBufferGetSampleAttachmentsArray(sample,false);BOOL key=YES;
 if(attachments&&CFArrayGetCount(attachments)){CFTypeRef notSync=CFDictionaryGetValue(CFArrayGetValueAtIndex(attachments,0),kCMSampleAttachmentKey_NotSync);key=!notSync||CFEqual(notSync,kCFBooleanFalse);}
 if(!_nalLength){
  CFTypeRef ext=CMFormatDescriptionGetExtension(fmt,kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms);
  if(!key||!aac369(audio)||!ext||CFGetTypeID(ext)!=CFDictionaryGetTypeID()){avs369_fail(&_queue);return;}
  CFTypeRef cfg=CFDictionaryGetValue((CFDictionaryRef)ext,CFSTR("hvcC"));
  if(!cfg||CFGetTypeID(cfg)!=CFDataGetTypeID()){avs369_fail(&_queue);return;}
  NSData *c=(__bridge NSData*)cfg;_nalLength=avs369_hvcc(c.bytes,c.length);
  int length=0;size_t count=0;const uint8_t *param=NULL;size_t size=0;
  if(!_nalLength||CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(fmt,0,&param,&size,&count,&length)||length!=(int)_nalLength){avs369_fail(&_queue);return;}
  NSMutableData *body=[NSMutableData dataWithLength:c.length+5];uint8_t a[4];
  size_t n=avs369_video_config(c.bytes,c.length,body.mutableBytes,body.length);
  if(!n||!avs369_push(&_queue,9,0,1,body.bytes,n)||!avs369_audio_config(a,sizeof(a))||!avs369_push(&_queue,8,0,1,a,sizeof(a))){avs369_fail(&_queue);return;}
 }
 NSData *raw=bytes369(sample,AVS369_MAX_BODY-5);size_t count=avs366_hevc_packet(raw.bytes,raw.length,_nalLength);
 if(!count){avs369_fail(&_queue);return;}
 size_t cap=raw.length+count*(4-_nalLength)+5;
 if(cap>AVS369_MAX_BODY){avs369_fail(&_queue);return;}
 NSMutableData *body=[NSMutableData dataWithLength:cap];size_t n=avs369_video(raw.bytes,raw.length,_nalLength,key,body.mutableBytes,cap);
 if(!n||!avs369_push(&_queue,9,ms,0,body.bytes,n))avs369_fail(&_queue);
}
- (void)audio:(CMSampleBufferRef)sample {
 if(_queue.failed||_queue.finished)return;
 CMTime pts=CMSampleBufferGetPresentationTimeStamp(sample);uint32_t ms;
 // Live RTMP timestamps are unsigned. Discard AAC priming packets whose
 // starting PTS is negative (may also discard a partial real audio frame).
 if(CMTIME_IS_NUMERIC(pts)&&pts.epoch==0&&pts.value<0)return;
 if(!_nalLength||!aac369(CMSampleBufferGetFormatDescription(sample))||!millis369(pts,&ms)){avs369_fail(&_queue);return;}
 NSData *raw=bytes369(sample,65536);NSMutableData *body=[NSMutableData dataWithLength:raw.length+2];
 size_t n=avs369_audio(raw.bytes,raw.length,body.mutableBytes,body.length);
 if(!n||!avs369_push(&_queue,8,ms,0,body.bytes,n))avs369_fail(&_queue);
}
- (void)finish{_queue.finished=1;}
- (int)peek{return avs369_peek(&_queue);}
- (int)pop:(uint8_t *)out capacity:(uint32_t)cap type:(uint32_t *)type timestamp:(uint32_t *)ms{return avs369_pop(&_queue,out,cap,type,ms);}
- (void)dealloc{avs369_clear(&_queue);}
@end
