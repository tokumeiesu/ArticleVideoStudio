#include "../Adapters/Apple/avs_native/ios/Classes/AvsPcmWindow402.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
/* Run: cc -std=c11 -Wall -Wextra -Werror test_pcm_window402.c -o /tmp/avs_pcm_test && /tmp/avs_pcm_test */
static void test(int64_t pos,int64_t limit,int64_t at,int64_t n,int64_t b,int64_t e,int done){AvsPcmSpan402 s;assert(avs_pcm_span402(pos,limit,at,n,&s));assert(s.begin==b&&s.end==e&&s.exhausted==done);}
int main(void){
 test(0,5,10,4,5,5,0); /* whole page is a leading gap */
 test(5,12,10,4,10,12,0); /* next page retains suffix */
 test(12,20,10,4,12,14,1); /* consume exactly once */
 test(20,25,10,4,20,20,1); /* old block, no duplicate samples */
 test(100,120,99,21,100,120,1);
 test(100,120,120,21,120,120,0);
 AvsPcmSpan402 s;assert(!avs_pcm_span402(0,10,INT64_MAX,2,&s));assert(!avs_pcm_span402(10,0,0,1,&s));assert(!avs_pcm_span402(0,10,0,0,&s));
 int source[9]={11,12,13,14,15,16,17,18,19},whole[14]={0},split[14]={0};
 assert(avs_pcm_span402(0,14,3,9,&s));memcpy(whole+s.begin,source+s.begin-3,(s.end-s.begin)*sizeof(int));
 for(int pos=0;pos<14;pos+=2){assert(avs_pcm_span402(pos,pos+2,3,9,&s));if(s.end>s.begin)memcpy(split+s.begin,source+s.begin-3,(s.end-s.begin)*sizeof(int));}
 assert(!memcmp(whole,split,sizeof(whole)));assert(split[2]==0&&split[3]==11&&split[11]==19&&split[12]==0);
 puts("PASS: actual Apple PCM span helper; gaps, boundaries, retained suffix, overflow, split/whole equality");return 0;
}
