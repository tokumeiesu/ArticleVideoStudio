#import "AvsPreview381Plugin.h"
#import <CoreVideo/CoreVideo.h>
#import "AvsSurfaceBridge752.h"
extern int avs_next_gpu_apple_present(const char*,void*,uint32_t,uint32_t);


#import <TargetConditionals.h>
#if TARGET_OS_IOS
#import <UIKit/UIKit.h>
@interface AvsExportDocuments946 : NSObject<UIDocumentPickerDelegate>
@property(nonatomic,copy) FlutterResult pending;
@end
@implementation AvsExportDocuments946
- (void)done:(BOOL)copied {
  FlutterResult pending=self.pending;self.pending=nil;
  if(pending)pending(@(copied));
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController*)controller { [self done:NO]; }
- (void)documentPicker:(UIDocumentPickerViewController*)controller didPickDocumentsAtURLs:(NSArray<NSURL*>*)urls { [self done:urls.count>0]; }
- (void)save:(FlutterMethodCall*)call result:(FlutterResult)result {
  if(![call.method isEqualToString:@"save"]){result(FlutterMethodNotImplemented);return;}
  if(self.pending){result([FlutterError errorWithCode:@"BUSY" message:@"A save dialog is open" details:nil]);return;}
  NSDictionary* args=[call.arguments isKindOfClass:NSDictionary.class]?call.arguments:@{};
  NSString* raw=[args[@"path"] isKindOfClass:NSString.class]?args[@"path"]:nil;
  NSFileManager* fm=NSFileManager.defaultManager;
  NSURL* documents=[[fm URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] firstObject];
  NSString* root=[[[documents URLByAppendingPathComponent:@"AVSNext/exports"]
    URLByResolvingSymlinksInPath] path];
  NSURL* src=raw?[[NSURL fileURLWithPath:raw] URLByResolvingSymlinksInPath]:nil;
  NSString* ext=src.pathExtension.lowercaseString;
  BOOL isDir=NO;
  if(!root||!src||![src.path hasPrefix:[root stringByAppendingString:@"/"]]||
     ![@[@"mp4",@"avi",@"srt",@"vtt",@"txt"] containsObject:ext]||[src.lastPathComponent hasPrefix:@"."]||
     ![fm fileExistsAtPath:src.path isDirectory:&isDir]||isDir){
    result([FlutterError errorWithCode:@"EXPORT_FILE" message:@"No published AVS export file" details:nil]);return;
  }
  UIViewController* presenter=nil;
  for(UIScene* scene in UIApplication.sharedApplication.connectedScenes){
    if(![scene isKindOfClass:UIWindowScene.class]||scene.activationState!=UISceneActivationStateForegroundActive)continue;
    for(UIWindow* window in ((UIWindowScene*)scene).windows)if(window.isKeyWindow){presenter=window.rootViewController;break;}
    if(presenter)break;
  }
  while(presenter.presentedViewController)presenter=presenter.presentedViewController;
  if(!presenter||!presenter.viewIfLoaded.window){
    result([FlutterError errorWithCode:@"EXPORT_WINDOW" message:@"No active AVS window" details:nil]);return;
  }
  self.pending=result;
  UIDocumentPickerViewController* picker=[[UIDocumentPickerViewController alloc] initForExportingURLs:@[src] asCopy:YES];
  picker.delegate=self;picker.modalPresentationStyle=UIModalPresentationFullScreen;
  [presenter presentViewController:picker animated:YES completion:nil];
}
@end
#endif
// Current and staged images are immutable after publication. A CVPixelBufferPool
// reuses only returned buffers, never a buffer still retained by the raster thread.
@interface AvsPreview381Texture : NSObject<FlutterTexture> {
 @public CVPixelBufferRef current,staged;
 @public CVPixelBufferPoolRef pool;
 @public size_t width,height;
 @public BOOL closed,busy;
}
@end
@implementation AvsPreview381Texture
- (CVPixelBufferRef)copyPixelBuffer { @synchronized(self){return current?CVPixelBufferRetain(current):NULL;} }
- (void)dealloc { if(current)CVPixelBufferRelease(current);if(staged)CVPixelBufferRelease(staged);if(pool)CVPixelBufferPoolRelease(pool); }
@end

@interface AvsPreview381Plugin ()
@property(nonatomic,strong) NSObject<FlutterTextureRegistry>* textures;
@property(nonatomic,strong) NSMutableDictionary<NSNumber*,AvsPreview381Texture*>* entries;
@property(nonatomic,strong) dispatch_queue_t worker;
@end
@implementation AvsPreview381Plugin
+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar>*)registrar {
 AvsPreview381Plugin* plugin=[AvsPreview381Plugin new];plugin.textures=registrar.textures;plugin.entries=[NSMutableDictionary new];plugin.worker=dispatch_queue_create("avs.preview381",DISPATCH_QUEUE_SERIAL);
 FlutterMethodChannel* channel=[FlutterMethodChannel methodChannelWithName:@"avs.gpu.preview381" binaryMessenger:registrar.messenger];
 [registrar addMethodCallDelegate:plugin channel:channel];
#if TARGET_OS_IOS
 AvsExportDocuments946* exporter=[AvsExportDocuments946 new];
 FlutterMethodChannel* save=[FlutterMethodChannel methodChannelWithName:@"avs.export.documents946" binaryMessenger:registrar.messenger];
 [save setMethodCallHandler:^(FlutterMethodCall* call,FlutterResult result){
  dispatch_async(dispatch_get_main_queue(),^{[exporter save:call result:result];});
 }];
#endif

}
- (void)handleMethodCall:(FlutterMethodCall*)call result:(FlutterResult)result {
 NSDictionary* args=[call.arguments isKindOfClass:NSDictionary.class]?call.arguments:@{};
 if([call.method isEqualToString:@"create"]){
  if(self.entries.count>=4){result([FlutterError errorWithCode:@"busy" message:@"preview slots full" details:nil]);return;}
  AvsPreview381Texture* t=[AvsPreview381Texture new];int64_t ident=[self.textures registerTexture:t];if(ident<0){result([FlutterError errorWithCode:@"texture" message:@"registration failed" details:nil]);return;}
  self.entries[@(ident)]=t;result(@(ident));return;
 }
 NSNumber* ident=[args[@"id"] isKindOfClass:NSNumber.class]?args[@"id"]:nil;
 AvsPreview381Texture* t=ident?self.entries[ident]:nil;
 if(!t){result([call.method isEqualToString:@"close"]?@YES:[FlutterError errorWithCode:@"closed" message:@"preview closed" details:nil]);return;}
 if([call.method isEqualToString:@"close"]){
  @synchronized(t){t->closed=YES;if(t->current){CVPixelBufferRelease(t->current);t->current=NULL;}if(t->staged){CVPixelBufferRelease(t->staged);t->staged=NULL;}}
  [self.entries removeObjectForKey:ident];[self.textures unregisterTexture:ident.longLongValue];result(@YES);return;
 }
 if([call.method isEqualToString:@"discard"]||[call.method isEqualToString:@"commit"]){
  BOOL publish=[call.method isEqualToString:@"commit"];BOOL ok=NO;
  @synchronized(t){if(!t->closed&&!t->busy&&t->staged){if(publish){if(t->current)CVPixelBufferRelease(t->current);t->current=t->staged;}else{CVPixelBufferRelease(t->staged);}t->staged=NULL;ok=YES;}}
  if(publish&&ok)[self.textures textureFrameAvailable:ident.longLongValue];result(@(ok));return;
 }
 if(![call.method isEqualToString:@"stage"]){result(FlutterMethodNotImplemented);return;}
 NSString* request=[args[@"request"] isKindOfClass:NSString.class]?args[@"request"]:nil;
 NSInteger w=[args[@"width"] integerValue],h=[args[@"height"] integerValue];
 if(!request||[request lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>2*1024*1024||w<1||h<1||w>4096||h>4096||(uint64_t)w*h>4194304){result([FlutterError errorWithCode:@"arguments" message:@"invalid preview dimensions" details:nil]);return;}
 @synchronized(t){if(t->closed||t->busy||t->staged){result(@NO);return;}t->busy=YES;}
 dispatch_async(self.worker,^{@autoreleasepool{
  CVPixelBufferRef frame=NULL;BOOL ok=NO;
  if(!t->pool||t->width!=(size_t)w||t->height!=(size_t)h){
   if(t->pool){CVPixelBufferPoolRelease(t->pool);t->pool=NULL;}
   NSDictionary* properties=@{(__bridge NSString*)kCVPixelBufferWidthKey:@(w),(__bridge NSString*)kCVPixelBufferHeightKey:@(h),(__bridge NSString*)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA),(__bridge NSString*)kCVPixelBufferIOSurfacePropertiesKey:@{},(__bridge NSString*)kCVPixelBufferMetalCompatibilityKey:@YES};
   CVPixelBufferPoolCreate(kCFAllocatorDefault,NULL,(__bridge CFDictionaryRef)properties,&t->pool);t->width=w;t->height=h;
  }
  if(t->pool){NSDictionary* limit=@{(__bridge NSString*)kCVPixelBufferPoolAllocationThresholdKey:@3};
   if(CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(kCFAllocatorDefault,t->pool,(__bridge CFDictionaryRef)limit,&frame)==kCVReturnSuccess){
    IOSurfaceRef surface=CVPixelBufferGetIOSurface(frame);
    ok=surface&&avs_next_gpu_apple_present(request.UTF8String,(void*)surface,(uint32_t)w,(uint32_t)h)==0;
   }
  }
  @synchronized(t){t->busy=NO;if(ok&&!t->closed){t->staged=frame;frame=NULL;}else ok=NO;}
  if(frame)CVPixelBufferRelease(frame);
  dispatch_async(dispatch_get_main_queue(),^{result(@(ok));});
 }});
}
@end
