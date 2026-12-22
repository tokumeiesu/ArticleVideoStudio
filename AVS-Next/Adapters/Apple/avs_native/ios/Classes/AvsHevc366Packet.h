#ifndef AVS_HEVC366_PACKET_H
#define AVS_HEVC366_PACKET_H
#include <stdint.h>
#include <stddef.h>
// Validate a complete length-prefixed HEVC access unit. No unaligned reads.
// Returns NAL count, or zero for invalid/truncated input. Reject non-VCL-only
// samples: parameter sets alone are not a displayable encoded frame.
static inline size_t avs366_hevc_packet(const uint8_t *p,size_t n,unsigned lengthBytes){
 if(!p||!n||(lengthBytes!=1&&lengthBytes!=2&&lengthBytes!=4))return 0;
 size_t count=0;int vcl=0;
 while(n){
  if(n<lengthBytes)return 0;
  uint32_t len=0;for(unsigned i=0;i<lengthBytes;i++)len=(len<<8)|p[i];
  p+=lengthBytes;n-=lengthBytes;
  if(len<2||len>n||(p[0]&128)||!(p[1]&7))return 0;
  if(((p[0]>>1)&63)<32)vcl=1;
  p+=len;n-=len;count++;
 }
 return vcl?count:0;
}
#endif
