#ifndef AVS_PACKET369_H
#define AVS_PACKET369_H
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include "AvsHevc366Packet.h"
// Enhanced RTMP message bodies. No FLV file framing or network I/O.
#define AVS369_MAX_BODY 0xffffffu
#define AVS369_QUEUE_BYTES (16u*1024u*1024u)
#define AVS369_QUEUE_COUNT 120u
static inline unsigned avs369_hvcc(const uint8_t *p,size_t n){
 if(!p||n<23||n>512*1024||p[0]!=1)return 0;
 unsigned len=(p[21]&3)+1,groups=p[22],seen=0;size_t i=23;
 if(len==3)return 0;
 for(unsigned a=0;a<groups;a++){
  if(n-i<3)return 0;
  unsigned t=p[i++]&63,c=(unsigned)p[i]<<8|p[i+1];i+=2;
  if(!c||c>4096)return 0;
  for(unsigned k=0;k<c;k++){
   if(n-i<2)return 0;
   unsigned z=(unsigned)p[i]<<8|p[i+1];i+=2;
   if(z<2||z>n-i||(p[i]&128)||!(p[i+1]&7)||((p[i]>>1)&63)!=t)return 0;
   i+=z;
  }
  if(t>=32&&t<=34)seen|=1u<<(t-32);
 }
 return i==n&&seen==7?len:0;
}
// Output always uses 4-byte NAL lengths. Return zero for invalid/capacity.
static inline size_t avs369_video_config(const uint8_t *p,size_t n,uint8_t *out,size_t cap){
 if(!avs369_hvcc(p,n)||!out||cap<n+5)return 0;
 out[0]=0x90;memcpy(out+1,"hvc1",4);memcpy(out+5,p,n);out[26]|=3;return n+5;
}
static inline size_t avs369_video(const uint8_t *p,size_t n,unsigned len,int key,uint8_t *out,size_t cap){
 if(!out||cap<5||n>AVS369_MAX_BODY-5||!avs366_hevc_packet(p,n,len))return 0;
 size_t at=5;out[0]=(uint8_t)(key?0x93:0xa3);memcpy(out+1,"hvc1",4);
 while(n){uint32_t z=0;for(unsigned j=0;j<len;j++)z=(z<<8)|p[j];p+=len;n-=len;
  if(cap-at<4||z>cap-at-4||at+4+z>AVS369_MAX_BODY)return 0;
  out[at++]=(uint8_t)(z>>24);out[at++]=(uint8_t)(z>>16);out[at++]=(uint8_t)(z>>8);out[at++]=(uint8_t)z;
  memcpy(out+at,p,z);at+=z;p+=z;n-=z;
 }return at;
}
static inline size_t avs369_audio_config(uint8_t *out,size_t cap){if(!out||cap<4)return 0;out[0]=0xaf;out[1]=0;out[2]=0x11;out[3]=0x90;return 4;}
static inline size_t avs369_audio(const uint8_t *p,size_t n,uint8_t *out,size_t cap){if(!p||!n||n>65536||!out||cap<n+2)return 0;out[0]=0xaf;out[1]=1;memcpy(out+2,p,n);return n+2;}
// Single caller, protected by existing session lock. No waiting or network.
// Configuration messages are ordered before data; then sort by millisecond.
typedef struct {uint8_t *body;uint32_t size,ms;uint8_t type,config;} Avs369Message;
typedef struct {Avs369Message items[AVS369_QUEUE_COUNT];size_t count,bytes;uint32_t latest[2];unsigned seen,configs;int failed,finished;} Avs369Queue;
static inline void avs369_clear(Avs369Queue *q){while(q->count)free(q->items[--q->count].body);q->bytes=0;}
static inline int avs369_fail(Avs369Queue *q){avs369_clear(q);q->failed=1;return 0;}
static inline int avs369_push(Avs369Queue *q,unsigned type,uint32_t ms,int config,const uint8_t *body,size_t n){
 if(q->failed||q->finished)return 0;
 if((type!=8&&type!=9)||!body||!n||n>AVS369_MAX_BODY||q->count>=AVS369_QUEUE_COUNT||n>AVS369_QUEUE_BYTES-q->bytes)return avs369_fail(q);
 unsigned track=type==9?0:1,bit=1u<<track;
 if(config){if(ms||q->configs&bit||q->seen)return avs369_fail(q);q->configs|=bit;}
 else{if(q->configs!=3||((q->seen&bit)&&ms<q->latest[track]))return avs369_fail(q);q->latest[track]=ms;q->seen|=bit;}
 uint8_t *copy=malloc(n);if(!copy)return avs369_fail(q);memcpy(copy,body,n);
 size_t i=q->count;while(i&&(!q->items[i-1].config&&(config||q->items[i-1].ms>ms))){q->items[i]=q->items[i-1];i--;}
 q->items[i]=(Avs369Message){copy,(uint32_t)n,ms,(uint8_t)type,(uint8_t)!!config};q->count++;q->bytes+=n;return 1;
}
// Positive size = ready, zero = waiting, -1 = detached, -3 = drained EOS.
static inline int avs369_peek(const Avs369Queue *q){
 if(q->failed)return -1;
 if(!q->count)return q->finished?-3:0;
 const Avs369Message *m=q->items;
 if(m->config||q->finished||(q->seen==3&&m->ms<=q->latest[0]&&m->ms<=q->latest[1]))return (int)m->size;
 return 0;
}
static inline int avs369_pop(Avs369Queue *q,uint8_t *out,size_t cap,uint32_t *type,uint32_t *ms){
 int n=avs369_peek(q);if(n<=0)return n;
 if(!out||!type||!ms||cap<(size_t)n)return -2;
 Avs369Message m=q->items[0];memcpy(out,m.body,m.size);*type=m.type;*ms=m.ms;free(m.body);q->bytes-=m.size;
 q->count--;memmove(q->items,q->items+1,q->count*sizeof(*q->items));return n;
}
#endif
