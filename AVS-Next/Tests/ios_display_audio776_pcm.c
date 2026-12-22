#include "../Adapters/Apple/avs_native/ios/Classes/AvsSystemCapture776PCM.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 AvsDisplayAudio776 q={0};uint8_t b[3840];
 float l[960],r[960],mix[1920];
 for(int i=0;i<960;i++){l[i]=.25;r[i]=-.5;mix[2*i]=.25;mix[2*i+1]=-.5;}
 avs_display_audio_push776(&q,l,r,1,300);assert(avs_display_audio_pop776(&q,b,sizeof(b))==0);
 avs_display_audio_push776(&q,mix,mix+1,2,660);assert(avs_display_audio_pop776(&q,b,3839)==-1);assert(q.count==1);
 assert(avs_display_audio_pop776(&q,b,sizeof(b))==3840);
 for(int i=0;i<3840;i+=4)assert(b[i]==0&&b[i+1]==32&&b[i+2]==0&&b[i+3]==192);
 for(int j=0;j<7;j++){l[0]=(float)j/8;avs_display_audio_push776(&q,l,r,1,960);}
 assert(q.count==6);assert(avs_display_audio_pop776(&q,b,sizeof(b))==3840&&b[1]==16);
 assert(avs_display_s16776(NAN)==0&&avs_display_s16776(2)==32767&&avs_display_s16776(-2)==-32768);
 puts("PASS: 48 kHz stereo, planar/interleaved, partial, queue bound and PCM clipping");
}