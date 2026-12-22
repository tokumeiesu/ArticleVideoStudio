"""Host policy and queue/pump tests; does not execute Apple APIs."""
import pathlib, subprocess, tempfile, unittest
R=pathlib.Path(__file__).resolve().parents[1]
CL=R/'Adapters/Apple/avs_native/ios/Classes'
class StreamOnly372(unittest.TestCase):
 def test_policy_and_queue(self):
  with tempfile.TemporaryDirectory() as t:
   p=pathlib.Path(t);src=p/'test.c';exe=p/'test'
   src.write_text(r'''
#include <assert.h>
#include "AvsStreamOnly372.h"
#include "AvsPacket369.h"
#include "AvsPublication371.h"
static int peek(void *q){return avs369_peek(q);}
static int pop(void *q,uint8_t *p,uint32_t n,uint32_t *type,uint32_t *ms){return avs369_pop(q,p,n,type,ms);}
static int sent,fail;
static int send(void *q,uint32_t type,uint32_t ms,const uint8_t *p,size_t n){(void)q;(void)ms;assert(type==8||type==9);assert(n==1&&p[0]==42);sent++;return !fail;}
int main(void){
 for(int p=-4;p<=4;p++)for(int finishing=0;finishing<=1;finishing++){
 assert(avs372_input_ready(p)==(p==1));
 assert(avs372_finish_state(p,finishing)==(p==0||p==1?0:p==2&&finishing?1:-1));}
 Avs369Queue q={0};uint8_t b=42;
 assert(avs369_push(&q,9,0,1,&b,1));assert(avs369_push(&q,8,0,1,&b,1));
 assert(avs369_push(&q,9,0,0,&b,1));assert(avs369_push(&q,8,0,0,&b,1));
 for(int i=0;i<4;i++)assert(avs371_step(&q,peek,pop,send)==1);
 assert(sent==4);assert(avs371_step(&q,peek,pop,send)==0);
 assert(avs369_push(&q,9,33,0,&b,1));assert(avs371_step(&q,peek,pop,send)==0);
 q.finished=1;assert(avs371_step(&q,peek,pop,send)==1);assert(avs371_step(&q,peek,pop,send)==2);assert(sent==5);assert(q.bytes==0);avs369_clear(&q);
 q=(Avs369Queue){0};assert(avs369_push(&q,9,0,1,&b,1));fail=1;assert(avs371_step(&q,peek,pop,send)==-1);assert(avs372_finish_state(-1,1)==-1);avs369_clear(&q);
 q=(Avs369Queue){0};assert(avs369_push(&q,9,0,1,&b,1));assert(avs369_push(&q,8,0,1,&b,1));
 for(unsigned i=2;i<AVS369_QUEUE_COUNT;i++)assert(avs369_push(&q,9,i,0,&b,1));
 assert(!avs369_push(&q,9,10000,0,&b,1));assert(avs371_step(&q,peek,pop,send)==-1);assert(q.bytes==0);avs369_clear(&q);
 return 0;}
''')
   subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror','-I',str(CL),str(src),str(CL/'AvsPublication371.c'),'-o',str(exe)],check=True)
   subprocess.run([str(exe)],check=True)
 def test_wiring(self):
  n=(CL/'AvsLiveRecord365.m').read_text();d=(R/'Flutter/lib/platform/ios_live_recording.dart').read_text();r=(R/'Flutter/lib/live_recording.dart').read_text();m=(R/'Flutter/lib/main.dart').read_text();pod=(CL.parent/'avs_native.podspec').read_text();builder=(R/'Tools/adapter_support.py').read_text()
  symbol='avs_apple_live372_open_stream'
  for text in (n,d,pod,builder):self.assertIn(symbol,text)
  standalone=n.split('API365 uint64_t '+symbol,1)[1].split('static BOOL streamReady372',1)[0]
  for forbidden in ('AVAssetWriter','fileURLWithPath','s.writer','s.video=','s.audio='):self.assertNotIn(forbidden,standalone)
  self.assertIn('release365(q)',standalone)
  self.assertIn('if(s.streamOnly)return 1;',n);self.assertIn('avs372_finish_state(s.publication?',n);self.assertIn('if(s.streamOnly){release365(s);return;}',n)
  self.assertIn('if(path==null)',d);self.assertIn('_pubStatus(id)!=2',d);self.assertIn('if(_streamOnly&&_detached)',d)
  self.assertIn('(ios&&iosHybrid&&destination!=null)',r);self.assertIn('if(destination!=null){await verifyFinalHybrid',r)
  self.assertIn('value:recordTogether,onChanged:(v)',m);self.assertIn('if(nativeIosRecording&&recordTogether)SwitchListTile',m)
if __name__=='__main__':unittest.main(verbosity=2)
