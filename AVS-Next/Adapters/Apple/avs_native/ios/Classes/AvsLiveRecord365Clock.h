#ifndef AVS_LIVE_RECORD365_CLOCK_H
#define AVS_LIVE_RECORD365_CLOCK_H
#include <stdint.h>
#include <stddef.h>
// Recover integer sample/slot from floor-rounded microseconds. Reject gaps,
// repeats and noncanonical timestamps. Bound arithmetic before multiplying.
static inline int avs365_pts_matches(int64_t pts,int64_t index,int rate){
 return pts>=0 && index>=0 && rate>0 && index<=INT64_MAX/1000000 && pts==index*1000000/rate;
}
static inline int avs365_rgba_bgra(const uint8_t *src,size_t n,uint8_t *dst,size_t stride,int w,int h){
 if(!src||!dst||w<1||h<1||w>1920||h>1920||n!=(size_t)w*h*4||stride<(size_t)w*4)return 0;
 for(int y=0;y<h;y++)for(int x=0;x<w;x++){
  const uint8_t *p=src+((size_t)y*w+x)*4;uint8_t *q=dst+(size_t)y*stride+x*4;unsigned a=p[3];
  q[0]=(p[2]*a+127)/255;q[1]=(p[1]*a+127)/255;q[2]=(p[0]*a+127)/255;q[3]=255;
 }return 1;
}
#endif
