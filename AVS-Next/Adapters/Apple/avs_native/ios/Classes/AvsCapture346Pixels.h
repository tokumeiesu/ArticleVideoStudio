#ifndef AVS_CAPTURE346_PIXELS_H
#define AVS_CAPTURE346_PIXELS_H
#include <stddef.h>
#include <stdint.h>
#include <math.h>
// CoreImage bitmap origin -> top-left RGBA, including opaque letterbox.
static inline void avs_capture346_top_left(uint8_t *p, size_t w, size_t h) {
    for(size_t y=0;y<h/2;y++) for(size_t x=0;x<w*4;x++) {
        size_t a=y*w*4+x,b=(h-1-y)*w*4+x;uint8_t v=p[a];p[a]=p[b];p[b]=v;
    }
    for(size_t i=0;i<w*h;i++) p[i*4+3]=255;
}
static inline double avs_capture346_fit(double w,double h,double W,double H) {
    if(!isfinite(w)||!isfinite(h)||w<=0||h<=0)return 0;
    double s=fmin(W/w,H/h);return isfinite(s)&&s>0?s:0;
}
#endif
