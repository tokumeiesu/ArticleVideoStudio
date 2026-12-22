#pragma once
// Use Apple's public CoreVideo declaration; the legacy IOSurface umbrella
// header is not present in all device or cross SDKs.
#import <CoreVideo/CoreVideo.h>
#if __has_include(<CoreVideo/CVPixelBufferIOSurface.h>)
#import <CoreVideo/CVPixelBufferIOSurface.h>
#endif
