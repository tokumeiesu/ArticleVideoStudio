
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "AvsScPcm785.h"
int main(void){
 AvsScPcm785 q={0};
 uint8_t dst[3840], mono[1920];
 for(size_t i=0;i<960;i++){mono[i*2]=0xf0;mono[i*2+1]=0xd8;}
 AvsScBuffer785 in={mono,sizeof(mono),1};
 assert(avs_sc_audio_push785(&q,&in,1,480,1,2,0));
 assert(avs_sc_audio_pop785(&q,dst,sizeof(dst))==0);
 assert(avs_sc_audio_push785(&q,&in,1,480,1,2,1));
 assert(avs_sc_audio_pop785(&q,dst,sizeof(dst))==3840);
 for(size_t i=0;i<960;i++)assert(memcmp(dst+4*i,"\xf0\xd8\xf0\xd8",4)==0);
 float l[960],r[960],stereo[1920];
 for(size_t i=0;i<960;i++){
  l[i]=.5f;r[i]=-.25f;stereo[2*i]=l[i];stereo[2*i+1]=r[i];
 }
 AvsScBuffer785 planar[2]={{l,sizeof(l),1},{r,sizeof(r),1}}, packed={stereo,sizeof(stereo),2};
 assert(avs_sc_audio_push785(&q,planar,2,960,2,4,1));
 assert(avs_sc_audio_pop785(&q,dst,sizeof(dst))==3840);
 for(size_t i=0;i<960;i++)assert(memcmp(dst+4*i,"\0\x40\0\xe0",4)==0);
 for(int i=0;i<10;i++)assert(avs_sc_audio_push785(&q,&packed,1,960,2,4,0));
 assert(q.count==6&&q.used==0);
 packed.bytes--;
 assert(!avs_sc_audio_push785(&q,&packed,1,960,2,4,0)&&q.count==6);
 assert(!avs_sc_audio_push785(&q,&in,1,960,2,2,0));
 assert(!avs_sc_audio_push785(&q,&in,1,960,1,3,0));
 assert(avs_sc_audio_pop785(&q,dst,100)==-1&&q.count==6);
 puts("Apple capture PCM: mono exact duplication, float stereo layouts, bounds and queue PASS");
}

