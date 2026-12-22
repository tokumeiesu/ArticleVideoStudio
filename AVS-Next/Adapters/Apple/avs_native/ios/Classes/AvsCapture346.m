#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <ReplayKit/ReplayKit.h>
#import <CoreImage/CoreImage.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import "AvsCapture346Pixels.h"
#include <string.h>
#define W 768
#define H 432
#define FRAME (W*H*4)
// Own-app only; do not capture app audio (would feed back into AVS's mixer).
// Main queue owns ReplayKit. Sample callbacks are bounded to one retained frame.
@interface AvsCapture346 : NSObject<RPScreenRecorderDelegate>
@property(nonatomic) uint64_t token;
@property(atomic) int state;
@property(nonatomic) BOOL starting, stopping, owned, changedRecorder, previousMic;
@property(nonatomic,weak) id<RPScreenRecorderDelegate> previousDelegate;
@property(nonatomic,strong) CIContext *context;
@property(nonatomic,strong) NSData *frame;
@property(nonatomic,strong) id backgroundObserver;
@property(nonatomic) CFTimeInterval lastRender;
-(void)finish;
-(void)begin;
@end
static AvsCapture346 *current;
static uint64_t nextToken;
static NSObject *gate(void){static NSObject *g;static dispatch_once_t once;dispatch_once(&once,^{g=[NSObject new];});return g;}
static AvsCapture346 *session(uint64_t token){@synchronized(gate()){return token&&current.token==token?current:nil;}}
@implementation AvsCapture346
-(void)releaseSlot {
    if(self.backgroundObserver){[[NSNotificationCenter defaultCenter] removeObserver:self.backgroundObserver];self.backgroundObserver=nil;}
    if(self.changedRecorder){RPScreenRecorder *r=RPScreenRecorder.sharedRecorder;if(r.delegate==self)r.delegate=self.previousDelegate;r.microphoneEnabled=self.previousMic;self.changedRecorder=NO;}
    @synchronized(gate()){if(current==self)current=nil;}
}
-(void)stopOwned {
    if(!self.owned){[self releaseSlot];return;}
    self.owned=NO;
    [RPScreenRecorder.sharedRecorder stopCaptureWithHandler:^(NSError *error){dispatch_async(dispatch_get_main_queue(), ^{[self releaseSlot];});}];
}
-(void)finish {
    if(self.stopping)return;self.stopping=YES;self.state=-1;
    @synchronized(self){self.frame=nil;}
    if(!self.starting)[self stopOwned];
}
-(void)begin {
    if(self.stopping)return;
    RPScreenRecorder *r=RPScreenRecorder.sharedRecorder;
    if(!r.available||r.recording||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){[self finish];return;}
    self.previousMic=r.microphoneEnabled;self.previousDelegate=r.delegate;self.changedRecorder=YES;
    r.microphoneEnabled=NO;r.delegate=self;
    __weak AvsCapture346 *weakSelf=self;
    self.backgroundObserver=[[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){[weakSelf finish];}];
    self.starting=YES;
    [r startCaptureWithHandler:^(CMSampleBufferRef sample,RPSampleBufferType type,NSError *error){
        AvsCapture346 *s=weakSelf;if(!s)return;
        if(error){dispatch_async(dispatch_get_main_queue(), ^{[s finish];});return;}
        if(type!=RPSampleBufferTypeVideo||s.state!=1||!sample||!CMSampleBufferIsValid(sample)||!CMSampleBufferDataIsReady(sample))return;
        CVPixelBufferRef pixel=CMSampleBufferGetImageBuffer(sample);if(!pixel)return;
        @autoreleasepool { @synchronized(s){
            if(s.state!=1)return;CFTimeInterval now=CACurrentMediaTime();if(now>=s.lastRender&&now-s.lastRender<1.0/30.0)return;s.lastRender=now;
            CIImage *image=[CIImage imageWithCVPixelBuffer:pixel];CGRect r=image.extent;
            CGFloat scale=avs_capture346_fit(r.size.width,r.size.height,W,H);if(scale<=0||CGRectIsInfinite(r))return;
            image=[image imageByApplyingTransform:CGAffineTransformMakeTranslation(-r.origin.x,-r.origin.y)];
            image=[image imageByApplyingTransform:CGAffineTransformMakeScale(scale,scale)];
            image=[image imageByApplyingTransform:CGAffineTransformMakeTranslation((W-r.size.width*scale)/2,(H-r.size.height*scale)/2)];
            CGRect bounds=CGRectMake(0,0,W,H);
            CIImage *black=[[CIImage imageWithColor:[CIColor colorWithRed:0 green:0 blue:0 alpha:1]] imageByCroppingToRect:bounds];
            NSMutableData *data=[NSMutableData dataWithLength:FRAME];CGColorSpaceRef color=CGColorSpaceCreateDeviceRGB();
            [s.context render:[image imageByCompositingOverImage:black] toBitmap:data.mutableBytes rowBytes:W*4 bounds:bounds format:kCIFormatRGBA8 colorSpace:color];CGColorSpaceRelease(color);
            avs_capture346_top_left(data.mutableBytes,W,H);
            if(s.state==1)s.frame=data;
        }}
    } completionHandler:^(NSError *error){dispatch_async(dispatch_get_main_queue(), ^{
        self.starting=NO;self.owned=error==nil;
        if(self.stopping){[self stopOwned];return;}if(error){[self finish];return;}self.state=1;
    });}];
}
-(void)screenRecorder:(RPScreenRecorder *)screenRecorder didStopRecordingWithError:(NSError *)error previewViewController:(RPPreviewViewController *)previewViewController {
    dispatch_async(dispatch_get_main_queue(), ^{if(!self.stopping){self.owned=NO;[self finish];}});
}
-(void)screenRecorderDidChangeAvailability:(RPScreenRecorder *)screenRecorder {
    dispatch_async(dispatch_get_main_queue(), ^{if(!screenRecorder.available&&!self.starting)[self finish];});
}
@end
__attribute__((visibility("default"))) int32_t avs_apple_capture346_available(void){return 1;} // runtime availability checked on main queue at start
__attribute__((visibility("default"))) uint64_t avs_apple_capture346_start(int32_t audio){
    if(audio)return 0;AvsCapture346 *s;
    @synchronized(gate()){if(current)return 0;s=[AvsCapture346 new];s.token=++nextToken;s.context=[CIContext contextWithOptions:nil];current=s;}
    dispatch_async(dispatch_get_main_queue(), ^{[s begin];});return s.token;
}
__attribute__((visibility("default"))) int32_t avs_apple_capture346_state(uint64_t token){AvsCapture346 *s=session(token);return s?s.state:-1;}
__attribute__((visibility("default"))) int32_t avs_apple_capture346_poll(uint64_t token,uint8_t *dst,uint32_t capacity,int32_t audio){
    AvsCapture346 *s=session(token);if(!s||s.state<0||!dst||audio)return -1;
    @synchronized(s){if(s.state<0)return -1;NSData *d=s.frame;if(!d)return 0;if(d.length>capacity)return -1;memcpy(dst,d.bytes,d.length);return (int32_t)d.length;}
}
__attribute__((visibility("default"))) void avs_apple_capture346_stop(uint64_t token){AvsCapture346 *s=session(token);if(s)dispatch_async(dispatch_get_main_queue(), ^{[s finish];});}
