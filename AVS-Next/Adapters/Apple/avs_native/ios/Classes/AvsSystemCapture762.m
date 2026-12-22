#import <Foundation/Foundation.h>
#import <CoreImage/CoreImage.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <UIKit/UIKit.h>
#import <AudioToolbox/AudioToolbox.h>
#include "AvsScPcm785.h"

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


#import <QuartzCore/QuartzCore.h>
#include "AvsCapture346Pixels.h"
#include <string.h>
#define AVS_EXPORT __attribute__((visibility("default")))
#define W 768
#define H 432
#define FRAME (W*H*4)

#if __has_include(<ScreenCaptureKit/ScreenCaptureKit.h>) && __IPHONE_OS_VERSION_MAX_ALLOWED >= 270000
#import <ScreenCaptureKit/ScreenCaptureKit.h>
API_AVAILABLE(ios(27.0))
@interface AvsSystemCapture762 : NSObject<SCContentSharingPickerObserver,SCStreamOutput,SCStreamDelegate>
@property(nonatomic) uint64_t token;
@property(atomic) int state;
@property(nonatomic) BOOL starting,stopping,audio;
@property(nonatomic) BOOL audioFailed;
@property(nonatomic,strong) SCStream *stream;
@property(nonatomic,strong) CIContext *context;
@property(nonatomic,strong) NSData *frame;
@property(nonatomic) CFTimeInterval lastFrame;
-(void)finish;
-(void)consumeAudio776:(CMSampleBufferRef)sample;
-(int32_t)pollAudio776:(uint8_t*)dst capacity:(uint32_t)capacity;
@end
static AvsSystemCapture762 *active API_AVAILABLE(ios(27.0));
static uint64_t generation;
static NSObject *gate762(void){static NSObject *g;static dispatch_once_t once;dispatch_once(&once,^{g=[NSObject new];});return g;}
API_AVAILABLE(ios(27.0))
static AvsSystemCapture762 *session762(uint64_t t){@synchronized(gate762()){return t&&active.token==t?active:nil;}}

@implementation AvsSystemCapture762 { AvsScPcm785 audioQueue; }
-(void)releaseSlot { @synchronized(gate762()){if(active==self)active=nil;} }
-(void)finish {
    if(self.stopping)return;
    self.stopping=YES;self.state=-1;
    SCContentSharingPicker *picker=SCContentSharingPicker.sharedPicker;
    [picker removeObserver:self];picker.active=NO;
    @synchronized(self){self.frame=nil;memset(&audioQueue,0,sizeof(audioQueue));}
    if(self.starting)return;
    SCStream *s=self.stream;self.stream=nil;
    if(s)[s stopCaptureWithCompletionHandler:^(NSError *err){[self releaseSlot];}];
    else [self releaseSlot];
}
-(void)contentSharingPicker:(SCContentSharingPicker *)picker didCancelForStream:(SCStream *)stream {
    dispatch_async(dispatch_get_main_queue(),^{if(!self.stream||stream==self.stream)[self finish];});
}
-(void)contentSharingPickerStartDidFailWithError:(NSError *)error {
    dispatch_async(dispatch_get_main_queue(),^{[self finish];});
}
-(void)contentSharingPicker:(SCContentSharingPicker *)picker didUpdateWithFilter:(SCContentFilter *)filter forStream:(SCStream *)stream {
    dispatch_async(dispatch_get_main_queue(),^{
        if(self.stopping||self.stream||stream)return;
        if(filter.style!=SCShareableContentStyleDisplay){[self finish];return;}
        CGRect rect=filter.contentRect;
        CGFloat scale=avs_capture346_fit(rect.size.width,rect.size.height,W,H);
        if(scale<=0||CGRectIsInfinite(rect)){[self finish];return;}
        SCStreamConfiguration *c=[SCStreamConfiguration new];
        c.width=MAX(2,(NSInteger)(rect.size.width*scale)/2*2);
        c.height=MAX(2,(NSInteger)(rect.size.height*scale)/2*2);
        // iOS negotiates the native pixel format and frame cadence.
        c.capturesAudio=self.audio;
        if(self.audio){c.sampleRate=48000;c.channelCount=2;c.excludesCurrentProcessAudio=YES;}
        self.stream=[[SCStream alloc]initWithFilter:filter configuration:c delegate:self];
        dispatch_queue_t q=dispatch_queue_create("avs.ios.capture762",DISPATCH_QUEUE_SERIAL);
        NSError *error=nil;
        if(![self.stream addStreamOutput:self type:SCStreamOutputTypeScreen sampleHandlerQueue:q error:&error]){
            [self finish];return;
        }
        if(self.audio && ![self.stream addStreamOutput:self type:SCStreamOutputTypeAudio sampleHandlerQueue:q error:&error]){
            @synchronized(self){self.audioFailed=YES;}
        }
        self.starting=YES;
        [self.stream startCaptureWithCompletionHandler:^(NSError *err){dispatch_async(dispatch_get_main_queue(),^{
            self.starting=NO;
            if(self.stopping){SCStream *s=self.stream;self.stream=nil;
                if(err||!s)[self releaseSlot];else [s stopCaptureWithCompletionHandler:^(NSError *e){[self releaseSlot];}];
                return;
            }
            if(err){self.stream=nil;[self finish];return;}
            self.state=1;
        });}];
    });
}
-(void)stream:(SCStream *)s didStopWithError:(NSError *)error {
    dispatch_async(dispatch_get_main_queue(),^{if(s==self.stream)[self finish];});
}
-(void)stream:(SCStream *)s didOutputSampleBuffer:(CMSampleBufferRef)sample ofType:(SCStreamOutputType)type {
    if(self.state!=1||!sample||!CMSampleBufferIsValid(sample)||!CMSampleBufferDataIsReady(sample))return;
    if(type==SCStreamOutputTypeAudio){if(self.audio)[self consumeAudio776:sample];return;}
    if(type!=SCStreamOutputTypeScreen)return;
    CVPixelBufferRef pixel=CMSampleBufferGetImageBuffer(sample);if(!pixel)return;
    @autoreleasepool{
        CIImage *image=[CIImage imageWithCVPixelBuffer:pixel];
        NSArray *attachments=(__bridge NSArray *)CMSampleBufferGetSampleAttachmentsArray(sample,false);
        NSDictionary *info=attachments.firstObject;
        NSNumber *status=info[SCStreamFrameInfoStatus];
        if(status&&status.integerValue!=SCFrameStatusComplete)return;
        const CFTimeInterval now=CACurrentMediaTime();
        if(s==nil||now-self.lastFrame<1.0/30.0)return;
        self.lastFrame=now;
        NSNumber *orientation=info[SCStreamFrameInfoVideoOrientation];
        if(orientation.intValue>=2&&orientation.intValue<=8)
            image=[image imageByApplyingOrientation:orientation.intValue];
        CGRect r=image.extent;CGFloat scale=avs_capture346_fit(r.size.width,r.size.height,W,H);
        if(scale<=0||CGRectIsInfinite(r))return;
        image=[image imageByApplyingTransform:CGAffineTransformMakeTranslation(-r.origin.x,-r.origin.y)];
        image=[image imageByApplyingTransform:CGAffineTransformMakeScale(scale,scale)];
        image=[image imageByApplyingTransform:CGAffineTransformMakeTranslation((W-r.size.width*scale)/2,(H-r.size.height*scale)/2)];
        CGRect bounds=CGRectMake(0,0,W,H);
        CIImage *black=[[CIImage imageWithColor:[CIColor colorWithRed:0 green:0 blue:0 alpha:1]] imageByCroppingToRect:bounds];
        NSMutableData *frame=[NSMutableData dataWithLength:FRAME];
        CGColorSpaceRef color=CGColorSpaceCreateDeviceRGB();
        [self.context render:[image imageByCompositingOverImage:black] toBitmap:frame.mutableBytes rowBytes:W*4 bounds:bounds format:kCIFormatRGBA8 colorSpace:color];
        CGColorSpaceRelease(color);avs_capture346_top_left(frame.mutableBytes,W,H);
        @synchronized(self){if(self.state==1)self.frame=frame;}
    }
}
-(void)consumeAudio776:(CMSampleBufferRef)sample {
    @synchronized(self){
        if(self.state==1&&!self.audioFailed&&!avs_sc_receive785(&audioQueue,sample)){
            self.audioFailed=YES;memset(&audioQueue,0,sizeof(audioQueue));
        }
    }
}
-(int32_t)pollAudio776:(uint8_t*)dst capacity:(uint32_t)capacity {
    @synchronized(self){
        if(self.state<0||!self.audio)return -1;
        if(self.audioFailed)return -2;
        return avs_sc_audio_pop785(&audioQueue,dst,capacity);
    }
}
@end
// This runner is also linked without clang-driver runtime helpers. Check the
// public OS version and weak-linked classes before any ScreenCaptureKit access.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
static BOOL systemCapable762(void){
    const NSOperatingSystemVersion minimum={27,0,0};
    return [NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:minimum]
        && NSClassFromString(@"SCContentSharingPicker")!=Nil
        && NSClassFromString(@"SCStream")!=Nil;
}
AVS_EXPORT int32_t avs_apple_capture762_available(void){
    if(systemCapable762()){
        NSArray *modes=[NSBundle.mainBundle objectForInfoDictionaryKey:@"UIBackgroundModes"];
        return [modes isKindOfClass:NSArray.class]&&[modes containsObject:@"screen-capture"]?1:0;
    }
    return 0;
}
AVS_EXPORT uint64_t avs_apple_capture762_start(int32_t audio){
    if((audio!=0&&audio!=1)||!avs_apple_capture762_available())return 0;
    if(systemCapable762()){
        AvsSystemCapture762 *s;
        @synchronized(gate762()){
            if(active)return 0;
            s=[AvsSystemCapture762 new];s.audio=audio!=0;s.token=++generation;s.context=[CIContext contextWithOptions:nil];active=s;
        }
        dispatch_async(dispatch_get_main_queue(),^{
            if(s.stopping)return;
            if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){[s finish];return;}
            SCContentSharingPicker *picker=SCContentSharingPicker.sharedPicker;
            SCContentSharingPickerConfiguration *c=[SCContentSharingPickerConfiguration new];
            c.showsMicrophoneControl=NO;c.showsCameraControl=NO;
            picker.defaultConfiguration=c;[picker addObserver:s];picker.active=YES;
            [picker presentPickerUsingContentStyle:SCShareableContentStyleDisplay]; // User confirms the display in the system picker.
        });
        return s.token;
    }
    return 0;
}
AVS_EXPORT int32_t avs_apple_capture762_state(uint64_t t){
    if(systemCapable762()){AvsSystemCapture762 *s=session762(t);return s?s.state:-1;}return -1;
}
AVS_EXPORT int32_t avs_apple_capture762_poll(uint64_t t,uint8_t *dst,uint32_t cap,int32_t audio){
    if(systemCapable762()){
        AvsSystemCapture762 *s=session762(t);if(!s||!dst)return -1;
        if(audio)return [s pollAudio776:dst capacity:cap];
        @synchronized(s){if(s.state<0)return -1;if(!s.frame)return 0;if(cap<FRAME)return -1;memcpy(dst,s.frame.bytes,FRAME);return FRAME;}
    }
    return -1;
}
AVS_EXPORT void avs_apple_capture762_stop(uint64_t t){
    if(systemCapable762()){AvsSystemCapture762 *s=session762(t);if(s)dispatch_async(dispatch_get_main_queue(),^{[s finish];});}
}
AVS_EXPORT int32_t avs_apple_capture776_audio_available(void){return avs_apple_capture762_available();}
#pragma clang diagnostic pop
#else
AVS_EXPORT int32_t avs_apple_capture776_audio_available(void){return 0;}
AVS_EXPORT int32_t avs_apple_capture762_available(void){return 0;}
AVS_EXPORT uint64_t avs_apple_capture762_start(int32_t audio){return 0;}
AVS_EXPORT int32_t avs_apple_capture762_state(uint64_t t){return -1;}
AVS_EXPORT int32_t avs_apple_capture762_poll(uint64_t t,uint8_t *dst,uint32_t cap,int32_t audio){return -1;}
AVS_EXPORT void avs_apple_capture762_stop(uint64_t t){}
#endif

