#import <TargetConditionals.h>
#if TARGET_OS_IPHONE
#import <Flutter/Flutter.h>
#else
#import <FlutterMacOS/FlutterMacOS.h>
#endif
@interface AvsPreview381Plugin : NSObject<FlutterPlugin>
@end
