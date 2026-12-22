#import <Foundation/Foundation.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <CoreImage/CoreImage.h>
#import <CoreMedia/CoreMedia.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreVideo/CoreVideo.h>
#import "AvsScPcm785.h"

static BOOL avs_sc_receive785(AvsScPcm785 *queue,CMSampleBufferRef sample){
    CMFormatDescriptionRef desc=CMSampleBufferGetFormatDescription(sample);
    const AudioStreamBasicDescription *fmt=desc?CMAudioFormatDescriptionGetStreamBasicDescription(desc):NULL;
    CMItemCount frames=CMSampleBufferGetNumSamples(sample);
    if(!frames)return YES;
    if(!fmt||frames<0||frames>48000||fmt->mFormatID!=kAudioFormatLinearPCM||
        !(fmt->mFormatFlags&kAudioFormatFlagIsPacked)||(fmt->mFormatFlags&kAudioFormatFlagIsBigEndian)||
        fmt->mSampleRate!=48000||(fmt->mChannelsPerFrame!=1&&fmt->mChannelsPerFrame!=2))return NO;
    BOOL isFloat=(fmt->mFormatFlags&kAudioFormatFlagIsFloat)!=0;
    unsigned size=isFloat?AVS_F32785:AVS_S16785;
    if(fmt->mBitsPerChannel!=size*8||(!isFloat&&!(fmt->mFormatFlags&kAudioFormatFlagIsSignedInteger)))return NO;
    BOOL planar=(fmt->mFormatFlags&kAudioFormatFlagIsNonInterleaved)!=0;
    if(fmt->mBytesPerFrame!=size*(planar?1:fmt->mChannelsPerFrame))return NO;
    struct {AudioBufferList list;AudioBuffer extra;} storage={0};
    CMBlockBufferRef block=NULL;
    OSStatus rc=CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(sample,NULL,&storage.list,sizeof(storage),NULL,NULL,kCMSampleBufferFlag_AudioBufferList_Assure16ByteAlignment,&block);
    BOOL valid=NO;
    if(rc==noErr&&storage.list.mNumberBuffers<=2){
        AvsScBuffer785 inputs[2]={0};
        AudioBuffer *buffers=storage.list.mBuffers;
        for(unsigned i=0;i<storage.list.mNumberBuffers;i++){
            inputs[i]=(AvsScBuffer785){buffers[i].mData,buffers[i].mDataByteSize,buffers[i].mNumberChannels};
        }
        valid=avs_sc_audio_push785(queue,inputs,storage.list.mNumberBuffers,(size_t)frames,fmt->mChannelsPerFrame,size,planar);
    }
    if(block)CFRelease(block);
    return valid;
}


#include <string.h>
#define W 768
#define H 432
#define FRAME (W*H*4)
// All picker/stream lifetime operations execute on the main queue. Frame and PCM
// delivery are bounded and synchronized separately; stale callbacks never publish.
API_AVAILABLE(macos(14.0))
@interface AvsCapture345 : NSObject<SCContentSharingPickerObserver,SCStreamOutput,SCStreamDelegate>
@property(nonatomic) uint64_t token;
@property(atomic) int state; // pending=0, ready=1, stopped/error=-1
@property(nonatomic) BOOL audio;
@property(nonatomic) int32_t scope;
@property(nonatomic) BOOL starting;
@property(nonatomic) BOOL stopping;
@property(nonatomic,strong) SCStream *stream;
@property(nonatomic,strong) CIContext *context;
@property(nonatomic,strong) NSData *frame;
@property(nonatomic) BOOL audioFailed;
-(int32_t)pollAudio785:(uint8_t*)dst capacity:(uint32_t)capacity;
-(void)finish;
@end
static AvsCapture345 *current;
static uint64_t nextToken;
static NSObject *gate(void) { static NSObject *g; static dispatch_once_t once; dispatch_once(&once, ^{g=[NSObject new];}); return g; }
API_AVAILABLE(macos(14.0))
static AvsCapture345 *session(uint64_t token) { @synchronized(gate()) { return token!=0&&current.token==token ? current : nil; } }
@implementation AvsCapture345 { AvsScPcm785 audioQueue; }
-(void)releaseSlot {
    @synchronized(gate()) { if (current==self) current=nil; }
}
-(void)finish {
    // main queue only. Keep the slot until any asynchronous start/stop completes.
    if (self.stopping) return;
    self.stopping=YES; self.state=-1;
    SCContentSharingPicker *picker=SCContentSharingPicker.sharedPicker;
    [picker removeObserver:self]; picker.active=NO;
    @synchronized(self) { self.frame=nil; memset(&audioQueue,0,sizeof(audioQueue)); }
    if (self.starting) return;
    SCStream *stream=self.stream; self.stream=nil;
    if(stream) [stream stopCaptureWithCompletionHandler:^(NSError *error){ [self releaseSlot]; }];
    else [self releaseSlot];
}
-(void)contentSharingPicker:(SCContentSharingPicker *)picker didCancelForStream:(SCStream *)stream { dispatch_async(dispatch_get_main_queue(), ^{[self finish];}); }
-(void)contentSharingPickerStartDidFailWithError:(NSError *)error { dispatch_async(dispatch_get_main_queue(), ^{[self finish];}); }
-(void)contentSharingPicker:(SCContentSharingPicker *)picker didUpdateWithFilter:(SCContentFilter *)filter forStream:(SCStream *)stream {
    dispatch_async(dispatch_get_main_queue(), ^{
        if(self.stopping || self.stream || stream) return;
        CGRect rect=filter.contentRect;
        if(!isfinite(rect.size.width)||!isfinite(rect.size.height)||rect.size.width<=0||rect.size.height<=0){[self finish];return;}
        double scale=fmin(W/rect.size.width,H/rect.size.height);
        SCStreamConfiguration *config=[SCStreamConfiguration new];
        config.width=MAX(2,(NSInteger)(rect.size.width*scale)/2*2);
        config.height=MAX(2,(NSInteger)(rect.size.height*scale)/2*2);
        config.pixelFormat=kCVPixelFormatType_32BGRA;
        config.minimumFrameInterval=CMTimeMake(1,30); config.queueDepth=3;
        config.capturesAudio=self.audio; config.excludesCurrentProcessAudio=YES;
        config.sampleRate=48000; config.channelCount=2;
        self.stream=[[SCStream alloc] initWithFilter:filter configuration:config delegate:self];
        dispatch_queue_t queue=dispatch_queue_create("avs.capture345.samples",DISPATCH_QUEUE_SERIAL);
        NSError *error=nil;
        if(![self.stream addStreamOutput:self type:SCStreamOutputTypeScreen sampleHandlerQueue:queue error:&error]) { [self finish];return; }
        if(self.audio && ![self.stream addStreamOutput:self type:SCStreamOutputTypeAudio sampleHandlerQueue:queue error:&error]){
            @synchronized(self){self.audioFailed=YES;}
        }
        self.starting=YES;
        [self.stream startCaptureWithCompletionHandler:^(NSError *err){dispatch_async(dispatch_get_main_queue(), ^{
            self.starting=NO;
            if(self.stopping){SCStream *s=self.stream;self.stream=nil;if(err||!s)[self releaseSlot];else [s stopCaptureWithCompletionHandler:^(NSError *e){[self releaseSlot];}];return;}
            if(err){self.stream=nil;[self finish];return;} self.state=1;
        });}];
    });
}
-(void)stream:(SCStream *)stream didStopWithError:(NSError *)error { dispatch_async(dispatch_get_main_queue(), ^{[self finish];}); }
-(void)stream:(SCStream *)stream didOutputSampleBuffer:(CMSampleBufferRef)sample ofType:(SCStreamOutputType)type {
    if(self.state!=1||!CMSampleBufferIsValid(sample)||!CMSampleBufferDataIsReady(sample))return;
    if(type==SCStreamOutputTypeScreen){
        CVPixelBufferRef pixel=CMSampleBufferGetImageBuffer(sample); if(!pixel)return;
        CIImage *image=[CIImage imageWithCVPixelBuffer:pixel]; CGRect r=image.extent;
        if(CGRectIsEmpty(r)||CGRectIsInfinite(r))return;
        CGFloat scale=fmin(W/r.size.width,H/r.size.height);
        image=[image imageByApplyingTransform:CGAffineTransformMakeTranslation(-r.origin.x,-r.origin.y)];
        image=[image imageByApplyingTransform:CGAffineTransformMakeScale(scale,scale)];
        image=[image imageByApplyingTransform:CGAffineTransformMakeTranslation((W-r.size.width*scale)/2,(H-r.size.height*scale)/2)];
        CGRect bounds=CGRectMake(0,0,W,H);
        CIImage *black=[[CIImage imageWithColor:[CIColor colorWithRed:0 green:0 blue:0 alpha:1]] imageByCroppingToRect:bounds];
        NSMutableData *data=[NSMutableData dataWithLength:FRAME]; CGColorSpaceRef color=CGColorSpaceCreateDeviceRGB();
        [self.context render:[image imageByCompositingOverImage:black] toBitmap:data.mutableBytes rowBytes:W*4 bounds:bounds format:kCIFormatRGBA8 colorSpace:color]; CGColorSpaceRelease(color);
        @synchronized(self){if(self.state==1)self.frame=data;} return;
    }
    if(type!=SCStreamOutputTypeAudio||!self.audio)return;
    @synchronized(self){
        if(self.state==1&&!self.audioFailed&&!avs_sc_receive785(&audioQueue,sample)){
            self.audioFailed=YES;memset(&audioQueue,0,sizeof(audioQueue));
        }
    }
}
-(int32_t)pollAudio785:(uint8_t*)dst capacity:(uint32_t)capacity {
    @synchronized(self){
        if(self.state<0||!self.audio)return -1;
        if(self.audioFailed)return -2;
        return avs_sc_audio_pop785(&audioQueue,dst,capacity);
    }
}
@end
// C ABI intentionally does not expose OS handles or edit state to Flutter.
__attribute__((visibility("default"))) int32_t avs_apple_capture345_available(void){if(@available(macOS 14.0,*))return 1;return 0;}
__attribute__((visibility("default"))) uint64_t avs_apple_capture761_start_scoped(int32_t audio,int32_t scope){
    if(scope<0||scope>3)return 0;
    if(@available(macOS 14.0,*)){
        AvsCapture345 *s; @synchronized(gate()){if(current)return 0;s=[AvsCapture345 new];s.token=++nextToken;s.audio=audio!=0;s.scope=scope;s.context=[CIContext contextWithOptions:nil];current=s;}
        dispatch_async(dispatch_get_main_queue(), ^{if(s.stopping)return;SCContentSharingPicker *p=SCContentSharingPicker.sharedPicker;SCContentSharingPickerConfiguration *c=[SCContentSharingPickerConfiguration new];switch(s.scope){
            case 1: c.allowedPickerModes=SCContentSharingPickerModeSingleDisplay;break;
            case 2: c.allowedPickerModes=SCContentSharingPickerModeSingleWindow;break;
            case 3: c.allowedPickerModes=SCContentSharingPickerModeSingleApplication;break;
            default: c.allowedPickerModes=SCContentSharingPickerModeSingleWindow|SCContentSharingPickerModeSingleDisplay|SCContentSharingPickerModeSingleApplication;break;
        }c.allowsChangingSelectedContent=NO;p.defaultConfiguration=c;[p addObserver:s];p.active=YES;[p present];});return s.token;
    }return 0;
}
__attribute__((visibility("default"))) uint64_t avs_apple_capture345_start(int32_t audio){return avs_apple_capture761_start_scoped(audio,0);}
__attribute__((visibility("default"))) int32_t avs_apple_capture345_state(uint64_t token){if(@available(macOS 14.0,*)){AvsCapture345 *s=session(token);return s?s.state:-1;}return -1;}
__attribute__((visibility("default"))) int32_t avs_apple_capture345_poll(uint64_t token,uint8_t *dst,uint32_t capacity,int32_t audio){
    if(@available(macOS 14.0,*)){AvsCapture345 *s=session(token);if(!s||s.state<0||!dst)return -1;@synchronized(s){if(s.state<0)return -1;if(audio)return [s pollAudio785:dst capacity:capacity];NSData *d=s.frame;if(!d)return 0;if(d.length>capacity)return -1;memcpy(dst,d.bytes,d.length);return (int32_t)d.length;}}
    return -1;
}
__attribute__((visibility("default"))) void avs_apple_capture345_stop(uint64_t token){if(@available(macOS 14.0,*)){AvsCapture345 *s=session(token);if(s)dispatch_async(dispatch_get_main_queue(), ^{[s finish];});}}
