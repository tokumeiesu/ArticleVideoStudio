#ifndef AVS_AAC367_PACKET_H
#define AVS_AAC367_PACKET_H
#include <stdint.h>
#include <stddef.h>
// PCM is interleaved little-endian float32 stereo; one frame is eight bytes.
static inline uint32_t avs367_pcm_take(uint32_t total,uint32_t *cursor,uint32_t requested){
 if(!cursor||*cursor>total||total>48000)return 0;
 uint32_t n=total-*cursor;if(n>requested)n=requested;*cursor+=n;return n;
}
static inline int avs367_packet_valid(int64_t offset,uint32_t size,uint32_t written,uint32_t frames){
 return offset>=0&&size>0&&(uint64_t)offset<=written&&size<=written-(uint32_t)offset&&(frames==0||frames==1024);
}
static inline int avs367_packet_pts(int64_t packets,uint32_t leading,int64_t *pts){
 if(!pts||packets<0||packets>INT64_MAX/1024||leading>48000)return 0;
 *pts=packets*1024-(int64_t)leading;return 1;
}
#endif
