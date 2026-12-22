#ifndef AVS_CAPTURE345_PCM_H
#define AVS_CAPTURE345_PCM_H
#include <stdint.h>
#include <math.h>
static inline int16_t avs_capture345_pcm(float x) {
    if (!isfinite(x)) return 0;
    if (x >= 1.f) return 32767;
    if (x <= -1.f) return -32768;
    return (int16_t)lrintf(x * 32768.f < 32767.f ? x * 32768.f : 32767.f);
}
#endif
