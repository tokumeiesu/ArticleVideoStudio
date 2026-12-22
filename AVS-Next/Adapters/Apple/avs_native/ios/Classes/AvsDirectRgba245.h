#ifndef AVS_DIRECT_RGBA245_H
#define AVS_DIRECT_RGBA245_H
#include <stddef.h>
#include <stdint.h>
/* CPU-side BGRA -> RGBA; do not reinterpret padded rows as packed pixels. */
static inline int avs_direct_rgba245(const uint8_t* src,size_t stride,uint8_t* dst,size_t cap,size_t w,size_t h){
 if(!src||!dst||!w||!h||w>SIZE_MAX/4||h>SIZE_MAX/(w*4)||stride<w*4||h>SIZE_MAX/stride||cap!=w*h*4)return 0;
 for(size_t y=0;y<h;y++){const uint8_t* s=src+y*stride;uint8_t* d=dst+y*w*4;
  for(size_t x=0;x<w;x++,s+=4,d+=4){d[0]=s[2];d[1]=s[1];d[2]=s[0];d[3]=255;}}
 return 1;
}
#endif
