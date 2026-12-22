#ifndef AVS_IOS_DISPLAY_AUDIO776_H
#define AVS_IOS_DISPLAY_AUDIO776_H
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <math.h>

enum { AVS_PACKET776=3840, AVS_PACKETS776=6 };
typedef struct {
    uint8_t packets[AVS_PACKETS776][AVS_PACKET776], partial[AVS_PACKET776];
    size_t head, count, used;
} AvsDisplayAudio776;

static inline int16_t avs_display_s16776(float sample) {
    if(!isfinite(sample))return 0;
    if(sample>=1.f)return 32767;
    if(sample<=-1.f)return -32768;
    return (int16_t)lrintf(fminf(32767.f,sample*32768.f));
}
static inline void avs_display_audio_push776(AvsDisplayAudio776 *q,const float *left,const float *right,size_t stride,size_t frames) {
    if(!q||!left||!right||(stride!=1&&stride!=2)||frames>12000)return;
    for(size_t i=0;i<frames;i++){
        uint16_t l=(uint16_t)avs_display_s16776(left[i*stride]),r=(uint16_t)avs_display_s16776(right[i*stride]);
        uint8_t *p=q->partial+q->used;
        p[0]=(uint8_t)l;p[1]=(uint8_t)(l>>8);p[2]=(uint8_t)r;p[3]=(uint8_t)(r>>8);
        q->used+=4;
        if(q->used!=AVS_PACKET776)continue;
        if(q->count==AVS_PACKETS776){q->head=(q->head+1)%AVS_PACKETS776;q->count--;}
        memcpy(q->packets[(q->head+q->count)%AVS_PACKETS776],q->partial,AVS_PACKET776);
        q->count++;q->used=0;
    }
}
static inline int avs_display_audio_pop776(AvsDisplayAudio776 *q,uint8_t *dst,size_t cap) {
    if(!q||!dst)return -1;
    if(!q->count)return 0;
    if(cap<AVS_PACKET776)return -1;
    memcpy(dst,q->packets[q->head],AVS_PACKET776);
    q->head=(q->head+1)%AVS_PACKETS776;q->count--;
    return AVS_PACKET776;
}
#endif