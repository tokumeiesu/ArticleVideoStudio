#import "AvsLivePublication371.h"
#import "AvsPublication371.h"
#import "AvsRtmps370.h"
#include <stdint.h>
extern int32_t avs_apple_live369_peek(uint64_t);
extern int32_t avs_apple_live369_pop(uint64_t,uint8_t *,uint32_t,uint32_t *,uint32_t *);
extern void avs_apple_live369_disable(uint64_t);
@interface AvsLivePublication371 ()
@property(nonatomic) uint64_t token;
@property(nonatomic,copy) NSString *key;
@property(nonatomic,strong) AvsRtmps370 *transport;
@property(nonatomic) int phase;
- (BOOL)sendType:(uint32_t)type ms:(uint32_t)ms bytes:(const uint8_t *)p length:(size_t)n;
@end
static int peek371(void *ctx){AvsLivePublication371 *w=(__bridge AvsLivePublication371 *)ctx;return avs_apple_live369_peek(w.token);}
static int pop371(void *ctx,uint8_t *p,uint32_t n,uint32_t *t,uint32_t *ms){AvsLivePublication371 *w=(__bridge AvsLivePublication371 *)ctx;return avs_apple_live369_pop(w.token,p,n,t,ms);}
static int send371(void *ctx,uint32_t t,uint32_t ms,const uint8_t *p,size_t n){return [(__bridge AvsLivePublication371 *)ctx sendType:t ms:ms bytes:p length:n];}
@implementation AvsLivePublication371
- (instancetype)initWithToken:(uint64_t)token key:(NSString *)key {if((self=[super init])){_token=token;_key=[key copy];}return self;}
- (int)status {@synchronized(self){return _phase;}}
- (void)cancel {AvsRtmps370 *t;@synchronized(self){if(_phase!=2)_phase=-1;_key=nil;t=_transport;_transport=nil;}[t close];}
- (BOOL)sendType:(uint32_t)type ms:(uint32_t)ms bytes:(const uint8_t *)p length:(size_t)n {
 AvsRtmps370 *t;@synchronized(self){if(_phase!=1)return NO;t=_transport;}
 // No recorder or worker lock held during network I/O.
 return [t tag:type timestamp:ms body:[NSData dataWithBytes:p length:n]];
}
- (void)start {dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{@autoreleasepool{
 NSString *key;@synchronized(self){if(self->_phase!=0)return;key=self->_key;self->_key=nil;}
 AvsRtmps370 *t=[AvsRtmps370 openYouTubeWithKey:key];key=nil;
 BOOL ready=NO;@synchronized(self){if(self->_phase==0&&t){self->_transport=t;self->_phase=1;ready=YES;}else self->_phase=-1;}
 if(!ready){[t close];avs_apple_live369_disable(self.token);return;}
 int result=0;
 while([self status]==1){@autoreleasepool{
  result=avs371_step((__bridge void *)self,peek371,pop371,send371);
  if(result<0||result==2)break;
  if(result==0)[NSThread sleepForTimeInterval:0.004];
 }}
 [t close];@synchronized(self){self->_transport=nil;if(self->_phase==1)self->_phase=result==2?2:-1;}
 if([self status]!=2)avs_apple_live369_disable(self.token);
 }});}
@end
