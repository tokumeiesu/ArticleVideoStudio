#include "AvsPublication371.h"
#include <stdlib.h>
int avs371_step(void *ctx,Avs371Peek peek,Avs371Pop pop,Avs371Send send){
 if(!peek||!pop||!send)return -1;
 int n=peek(ctx);if(n==0)return 0;if(n==-3)return 2;if(n<0||n>0xffffff)return -1;
 uint8_t *buf=malloc((size_t)n);if(!buf)return -1;
 uint32_t type=0,ms=0;int got=pop(ctx,buf,(uint32_t)n,&type,&ms);
 int ok=got==n&&(type==8||type==9)&&send(ctx,type,ms,buf,(size_t)n);
 free(buf);return ok?1:-1;
}
