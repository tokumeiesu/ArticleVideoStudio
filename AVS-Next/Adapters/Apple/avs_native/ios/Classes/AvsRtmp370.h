#ifndef AVS_RTMP370_H
#define AVS_RTMP370_H
#include <stdint.h>
#include <stddef.h>
/* Exact read/write callbacks return 1 on success; 0 on failure. Caller supplies
 * deadline/cancellation and authenticated TLS. One reader, serialized writers. */
typedef int (*Avs370Read)(void *,uint8_t *,size_t);
typedef int (*Avs370Write)(void *,const uint8_t *,size_t);
typedef struct Avs370 Avs370;
Avs370 *avs370_new(void *ctx,Avs370Read rd,Avs370Write wr);
void avs370_free(Avs370 *s); /* only after all operations stop */
int avs370_start(Avs370 *s,const char *app,const char *key,const char *tcurl,const uint8_t random[1528]);
int avs370_tag(Avs370 *s,unsigned type,uint32_t ms,const uint8_t *body,size_t n);
int avs370_control(Avs370 *s); /* blocking: one incoming message; failure => close */
#endif
