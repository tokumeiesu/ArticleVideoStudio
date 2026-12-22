#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#include <stdint.h>
#include <string.h>

// UIKit/WebKit calls run on main; FFI only accesses synchronized session state.
@interface AvsWebCapture373 : NSObject<WKNavigationDelegate, WKUIDelegate>
@property(nonatomic) uint64_t token, generation;
@property(nonatomic) BOOL ready, failed, busy, stopped, transparent;
@property(nonatomic,strong) WKWebView *view;
@property(nonatomic,strong) NSData *latest;
@end
static AvsWebCapture373 *current373;
static uint64_t serial373;
static NSObject *gate373(void){static NSObject *g;static dispatch_once_t once;dispatch_once(&once,^{g=[NSObject new];});return g;}
static AvsWebCapture373 *session373(uint64_t token){@synchronized(gate373()){return token&&current373.token==token?current373:nil;}}
static BOOL allowed373(NSURL *url){return url.host.length>0&&url.user.length==0&&url.password.length==0&&([url.scheme.lowercaseString isEqualToString:@"https"]||[url.scheme.lowercaseString isEqualToString:@"http"]);}
@implementation AvsWebCapture373
- (void)fail { @synchronized(self){self.failed=YES;self.latest=nil;self.ready=NO;} }
- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)action decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    BOOL allow=action.targetFrame!=nil&&allowed373(action.request.URL);decisionHandler(allow?WKNavigationActionPolicyAllow:WKNavigationActionPolicyCancel);
}
- (void)webView:(WKWebView *)webView decidePolicyForNavigationResponse:(WKNavigationResponse *)response decisionHandler:(void (^)(WKNavigationResponsePolicy))decisionHandler {
    BOOL allow=response.canShowMIMEType&&allowed373(response.response.URL);
    if([response.response isKindOfClass:NSHTTPURLResponse.class]&&[(NSHTTPURLResponse *)response.response statusCode]>=400)allow=NO;
    if(!allow&&response.isForMainFrame)[self fail];decisionHandler(allow?WKNavigationResponsePolicyAllow:WKNavigationResponsePolicyCancel);
}
- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation { @synchronized(self){self.ready=NO;self.latest=nil;self.generation++;} }
- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation { @synchronized(self){self.ready=allowed373(webView.URL)&&!self.failed;} }
- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error { [self fail]; }
- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error { [self fail]; }
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView { [self fail]; }
- (void)webView:(WKWebView *)webView didReceiveAuthenticationChallenge:(NSURLAuthenticationChallenge *)challenge completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential *))completionHandler {
    // Let the OS verify TLS. Never accept a custom trust exception or credentials.
    BOOL trust=[challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust];
    completionHandler(trust?NSURLSessionAuthChallengePerformDefaultHandling:NSURLSessionAuthChallengeCancelAuthenticationChallenge,nil);
}
- (void)webView:(WKWebView *)webView runJavaScriptAlertPanelWithMessage:(NSString *)message initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(void))completionHandler {completionHandler();}
- (void)webView:(WKWebView *)webView runJavaScriptConfirmPanelWithMessage:(NSString *)message initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(BOOL))completionHandler {completionHandler(NO);}
- (void)webView:(WKWebView *)webView runJavaScriptTextInputPanelWithPrompt:(NSString *)prompt defaultText:(NSString *)defaultText initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(NSString *))completionHandler {completionHandler(nil);}
- (void)webView:(WKWebView *)webView requestMediaCapturePermissionForOrigin:(WKSecurityOrigin *)origin initiatedByFrame:(WKFrameInfo *)frame type:(WKMediaCaptureType)type decisionHandler:(void (^)(WKPermissionDecision))decisionHandler API_AVAILABLE(ios(15.0)) {decisionHandler(WKPermissionDecisionDeny);}
- (void)snapshot {
    uint64_t generation;@synchronized(self){if(self.stopped||self.failed||!self.ready){self.busy=NO;return;}generation=self.generation;}
    WKSnapshotConfiguration *config=[WKSnapshotConfiguration new];config.rect=CGRectMake(0,0,768,432);config.snapshotWidth=@768;config.afterScreenUpdates=YES;
    [self.view takeSnapshotWithConfiguration:config completionHandler:^(UIImage *image,NSError *error){
        @synchronized(self){
            self.busy=NO;if(self.stopped||self.failed||!self.ready||generation!=self.generation)return;
            if(error||!image){self.failed=YES;return;}
            UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat];format.scale=1;format.opaque=!self.transparent;
            UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(768,432) format:format];
            UIImage *scaled=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){if(!self.transparent){[[UIColor blackColor] setFill];UIRectFill(CGRectMake(0,0,768,432));}[image drawInRect:CGRectMake(0,0,768,432)];}];
            NSData *png=UIImagePNGRepresentation(scaled);if(!png.length||png.length>4*1024*1024){self.failed=YES;return;}self.latest=png;
        }
    }];
}
@end
__attribute__((visibility("default"))) uint64_t avs_apple_web373_start(const char *address,int32_t transparent){
    if(!address)return 0;NSString *text=[NSString stringWithUTF8String:address];if(!text.length||text.length>8192)return 0;NSURL *url=[NSURL URLWithString:text];if(!allowed373(url))return 0;
    AvsWebCapture373 *s;
    @synchronized(gate373()){if(current373)return 0;s=[AvsWebCapture373 new];s.token=++serial373;s.transparent=transparent!=0;current373=s;}
    dispatch_async(dispatch_get_main_queue(),^{@synchronized(s){if(s.stopped)return;WKWebViewConfiguration *c=[WKWebViewConfiguration new];c.websiteDataStore=[WKWebsiteDataStore nonPersistentDataStore];c.mediaTypesRequiringUserActionForPlayback=WKAudiovisualMediaTypeAll;c.preferences.javaScriptCanOpenWindowsAutomatically=NO;
        s.view=[[WKWebView alloc]initWithFrame:CGRectMake(0,0,768,432) configuration:c];s.view.navigationDelegate=s;s.view.UIDelegate=s;s.view.userInteractionEnabled=NO;s.view.opaque=!s.transparent;s.view.backgroundColor=s.transparent?UIColor.clearColor:UIColor.blackColor;s.view.scrollView.backgroundColor=s.view.backgroundColor;[s.view loadRequest:[NSURLRequest requestWithURL:url]];}});
    return s.token;
}
__attribute__((visibility("default"))) int32_t avs_apple_web373_poll(uint64_t token,uint8_t *dst,uint32_t capacity){
    AvsWebCapture373 *s=session373(token);if(!s||!dst)return -1;
    @synchronized(s){if(s.failed||s.stopped)return -1;int32_t n=0;if(s.latest){if(s.latest.length>capacity)return -1;n=(int32_t)s.latest.length;memcpy(dst,s.latest.bytes,n);s.latest=nil;}
        if(s.ready&&!s.busy){s.busy=YES;dispatch_async(dispatch_get_main_queue(),^{[s snapshot];});}return n;}
}
__attribute__((visibility("default"))) void avs_apple_web373_stop(uint64_t token){
    AvsWebCapture373 *s;@synchronized(gate373()){if(!token||current373.token!=token)return;s=current373;current373=nil;}
    @synchronized(s){s.stopped=YES;s.latest=nil;}dispatch_async(dispatch_get_main_queue(),^{[s.view stopLoading];s.view.navigationDelegate=nil;s.view.UIDelegate=nil;s.view=nil;});
}
