#ifndef AVS_PUBLICATION371_H
#define AVS_PUBLICATION371_H
#include <stdint.h>
#include <stddef.h>
/* Single consumer. peek/pop must refer to the same queue. Send runs outside
 * the producer lock. 0 wait, 1 sent, 2 EOS, -1 detach. */
typedef int (*Avs371Peek)(void *);
typedef int (*Avs371Pop)(void *,uint8_t *,uint32_t,uint32_t *,uint32_t *);
typedef int (*Avs371Send)(void *,uint32_t,uint32_t,const uint8_t *,size_t);
int avs371_step(void *ctx,Avs371Peek peek,Avs371Pop pop,Avs371Send send);
#endif
