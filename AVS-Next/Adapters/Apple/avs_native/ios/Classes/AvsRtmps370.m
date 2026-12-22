#import "AvsRtmps370.h"
#import "AvsRtmp370.h"
#import <Network/Network.h>
#import <Security/Security.h>
#import <stdatomic.h>
#import <stdbool.h>
#import <stdlib.h>
#import <string.h>

@interface AvsRtmps370 () {
    nw_connection_t _connection;
    dispatch_queue_t _io;
    Avs370 *_protocol;
    atomic_bool _closed;
    atomic_bool _published;
    CFTimeInterval _startDeadline;
}
- (BOOL)readExact:(uint8_t *)out length:(size_t)n;
- (BOOL)writeExact:(const uint8_t *)inBytes length:(size_t)n;
@end
static int avs370_read(void *ctx,uint8_t *p,size_t n){return [(__bridge AvsRtmps370 *)ctx readExact:p length:n];}
static int avs370_write(void *ctx,const uint8_t *p,size_t n){return [(__bridge AvsRtmps370 *)ctx writeExact:p length:n];}
@implementation AvsRtmps370
- (instancetype)init {if((self=[super init])){atomic_init(&_closed,false);atomic_init(&_published,false);}return self;}
- (dispatch_time_t)deadline:(double)seconds {
    if(!atomic_load(&_published))seconds=MIN(seconds,MAX(0,_startDeadline-NSProcessInfo.processInfo.systemUptime));
    return dispatch_time(DISPATCH_TIME_NOW,(int64_t)(seconds*NSEC_PER_SEC));
}
- (BOOL)readExact:(uint8_t *)out length:(size_t)n {
    if(atomic_load(&_closed)||n>UINT32_MAX)return NO;
    if(!n)return YES;
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    __block NSData *bytes=nil;
    nw_connection_receive(_connection,(uint32_t)n,(uint32_t)n,^(dispatch_data_t data,nw_content_context_t context,bool complete,nw_error_t error){
        (void)context;(void)complete;
        if(!error&&data&&dispatch_data_get_size(data)==n){const void *p=NULL;size_t length=0;dispatch_data_t mapped=dispatch_data_create_map(data,&p,&length);if(mapped&&length==n)bytes=[NSData dataWithBytes:p length:length];}
        dispatch_semaphore_signal(done);
    });
    if(dispatch_semaphore_wait(done,[self deadline:atomic_load(&_published)?60:10])||bytes.length!=n){[self close];return NO;}
    memcpy(out,bytes.bytes,n);return YES;
}
- (BOOL)writeExact:(const uint8_t *)inBytes length:(size_t)n {
    if(atomic_load(&_closed))return NO;
    if(!n)return YES;
    void *copy=malloc(n);if(!copy){[self close];return NO;}memcpy(copy,inBytes,n);
    dispatch_data_t data=dispatch_data_create(copy,n,_io,^{free(copy);});
    if(!data){free(copy);[self close];return NO;}
    dispatch_semaphore_t done=dispatch_semaphore_create(0);__block BOOL ok=NO;
    nw_connection_send(_connection,data,NW_CONNECTION_DEFAULT_STREAM_CONTEXT,true,^(nw_error_t error){ok=error==NULL;dispatch_semaphore_signal(done);});
    if(dispatch_semaphore_wait(done,[self deadline:5])||!ok){[self close];return NO;}return YES;
}
+ (instancetype)openYouTubeWithKey:(NSString *)key {
    // Fixed destination; never expose credentials in URL, log or diagnostics.
    if(!key.length||key.length>1024||[key rangeOfCharacterFromSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].location!=NSNotFound||[key rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location!=NSNotFound)return nil;
    AvsRtmps370 *s=[self new];s->_startDeadline=NSProcessInfo.processInfo.systemUptime+15;
    s->_io=dispatch_queue_create("avs.rtmps370.network",DISPATCH_QUEUE_SERIAL);
    const char *host="a.rtmps.youtube.com";
    nw_parameters_t params=nw_parameters_create_secure_tcp(^(nw_protocol_options_t opts){
        sec_protocol_options_t tls=nw_tls_copy_sec_protocol_options(opts);
        sec_protocol_options_set_tls_server_name(tls,host);
        sec_protocol_options_set_min_tls_protocol_version(tls,tls_protocol_version_TLSv12);
        sec_protocol_options_set_peer_authentication_required(tls,true);
        // Default platform trust and hostname verification; no override.
    },NW_PARAMETERS_DEFAULT_CONFIGURATION);
    nw_endpoint_t endpoint=nw_endpoint_create_host(host,"443");
    s->_connection=nw_connection_create(endpoint,params);
    if(!s->_connection)return nil;
    dispatch_semaphore_t ready=dispatch_semaphore_create(0);__block BOOL ok=NO,signaled=NO;
    nw_connection_set_queue(s->_connection,s->_io);
    nw_connection_set_state_changed_handler(s->_connection,^(nw_connection_state_t state,nw_error_t error){
        (void)error;if(!signaled&&(state==nw_connection_state_ready||state==nw_connection_state_failed||state==nw_connection_state_cancelled)){signaled=YES;ok=state==nw_connection_state_ready;dispatch_semaphore_signal(ready);}
    });
    nw_connection_start(s->_connection);
    if(dispatch_semaphore_wait(ready,[s deadline:10])||!ok){[s close];return nil;}
    uint8_t random[1528];if(SecRandomCopyBytes(kSecRandomDefault,sizeof(random),random)!=errSecSuccess){[s close];return nil;}
    s->_protocol=avs370_new((__bridge void *)s,avs370_read,avs370_write);
    if(!s->_protocol||!avs370_start(s->_protocol,"live2",key.UTF8String,"rtmps://a.rtmps.youtube.com:443/live2",random)){[s close];return nil;}
    atomic_store(&s->_published,true);
    // Dedicated control reader; retains session until close cancels receive.
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{@autoreleasepool{
        while(!atomic_load(&s->_closed)){@autoreleasepool{if(!avs370_control(s->_protocol))break;}}
        [s close];
    }});
    return s;
}
- (BOOL)tag:(uint32_t)type timestamp:(uint32_t)ms body:(NSData *)body {
    if(atomic_load(&_closed)||!_protocol)return NO;
    BOOL ok=avs370_tag(_protocol,type,ms,body.bytes,body.length);if(!ok)[self close];return ok;
}
- (void)close {if(!atomic_exchange(&_closed,true)&&_connection)nw_connection_cancel(_connection);}
- (void)dealloc {[self close];avs370_free(_protocol);}
@end
