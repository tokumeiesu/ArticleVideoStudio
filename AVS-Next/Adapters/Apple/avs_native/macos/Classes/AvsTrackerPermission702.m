#import <AVFoundation/AVFoundation.h>
#import <Foundation/Foundation.h>
#include <stdint.h>
// Called from Dart; the authorization request itself is dispatched to the
// platform main queue. A stop never waits for the OS permission dialog.
__attribute__((visibility("default"),used))
int32_t avs_macos_tracker_permission702(int32_t request) {
    switch ([AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo]) {
        case AVAuthorizationStatusAuthorized: return 1;
        case AVAuthorizationStatusDenied: case AVAuthorizationStatusRestricted: return 0;
        case AVAuthorizationStatusNotDetermined:
            if (request) dispatch_async(dispatch_get_main_queue(), ^{
                if ([AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo] == AVAuthorizationStatusNotDetermined)
                    [AVCaptureDevice requestAccessForMediaType:AVMediaTypeVideo completionHandler:^(BOOL granted) { (void)granted; }];
            });
            return 2;
        default: return 0;
    }
}
