
#ifndef AVS_SC_PCM785_H
#define AVS_SC_PCM785_H
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <math.h>
enum { AVS_PACKET785=3840, AVS_PACKETS785=6, AVS_F32785=4, AVS_S16785=2 };
typedef struct {
    uint8_t packets[AVS_PACKETS785][AVS_PACKET785],partial[AVS_PACKET785];
    size_t head,count,used;
} AvsScPcm785;
typedef struct { const void *data; size_t bytes; unsigned channels; } AvsScBuffer785;
static inline uint16_t avs_sample785(const uint8_t *p,unsigned sampleBytes) {
    if(sampleBytes==AVS_S16785)return (uint16_t)p[0]|((uint16_t)p[1]<<8);
    float f; memcpy(&f,p,sizeof(f));
    if(!isfinite(f))return 0;
    if(f<=-1.f)return 32768;
    if(f>=1.f)return 32767;
    return (uint16_t)(int16_t)lrintf(fminf(32767.f,f*32768.f));
}
static inline int avs_sc_audio_push785(AvsScPcm785 *q,const AvsScBuffer785 *inputs,
        size_t count,size_t frames,unsigned channels,unsigned sampleBytes,int planar) {
    if(!q||!inputs||frames>48000||(channels!=1&&channels!=2)||
       (sampleBytes!=AVS_F32785&&sampleBytes!=AVS_S16785)||count!=(planar?channels:1))return 0;
    const size_t step=sampleBytes*(planar?1:channels);
    for(size_t k=0;k<count;k++)
        if(!inputs[k].data||inputs[k].channels!=(planar?1:channels)||inputs[k].bytes<frames*step)return 0;
    const uint8_t *a=inputs[0].data;
    const uint8_t *b=channels==1?a:planar?inputs[1].data:a+sampleBytes;
    for(size_t i=0;i<frames;i++){
        uint16_t l=avs_sample785(a+i*step,sampleBytes),r=avs_sample785(b+i*step,sampleBytes);
        uint8_t *p=q->partial+q->used;
        p[0]=(uint8_t)l;p[1]=(uint8_t)(l>>8);
        p[2]=(uint8_t)r;p[3]=(uint8_t)(r>>8);
        q->used+=4;
        if(q->used!=AVS_PACKET785)continue;
        if(q->count==AVS_PACKETS785){q->head=(q->head+1)%AVS_PACKETS785;q->count--;}
        memcpy(q->packets[(q->head+q->count)%AVS_PACKETS785],q->partial,AVS_PACKET785);
        q->count++;q->used=0;
    }
    return 1;
}
static inline int avs_sc_audio_pop785(AvsScPcm785 *q,uint8_t *dst,size_t cap) {
    if(!q||!dst)return -1;
    if(!q->count)return 0;
    if(cap<AVS_PACKET785)return -1;
    memcpy(dst,q->packets[q->head],AVS_PACKET785);
    q->head=(q->head+1)%AVS_PACKETS785;q->count--;
    return AVS_PACKET785;
}
#endif

