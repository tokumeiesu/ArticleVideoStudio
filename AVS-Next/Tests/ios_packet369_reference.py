"""Portable production C packetizer and queue. Apple sample adapter is source-only."""
import ctypes as C, pathlib, subprocess, tempfile, unittest, json, struct
R=pathlib.Path(__file__).resolve().parents[1]; CL=R/'Adapters/Apple/avs_native/ios/Classes'
class PacketTap(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory(); self.t=pathlib.Path(self.tmp.name)
  src=self.t/'wrap.c';src.write_text('''#include "AvsPacket369.h"
size_t vc(const uint8_t*p,size_t n,uint8_t*o,size_t c){return avs369_video_config(p,n,o,c);}
size_t v(const uint8_t*p,size_t n,unsigned l,int k,uint8_t*o,size_t c){return avs369_video(p,n,l,k,o,c);}
size_t ac(uint8_t*o,size_t c){return avs369_audio_config(o,c);}
size_t a(const uint8_t*p,size_t n,uint8_t*o,size_t c){return avs369_audio(p,n,o,c);}
Avs369Queue *create(void){return calloc(1,sizeof(Avs369Queue));}
void destroy(Avs369Queue*q){avs369_clear(q);free(q);}
int push(Avs369Queue*q,unsigned t,uint32_t ms,int c,const uint8_t*p,size_t n){return avs369_push(q,t,ms,c,p,n);}
int peek(Avs369Queue*q){return avs369_peek(q);}
int pop(Avs369Queue*q,uint8_t*o,size_t c,uint32_t*t,uint32_t*m){return avs369_pop(q,o,c,t,m);}
void end(Avs369Queue*q){q->finished=1;}
''');lib=self.t/'wrap.so';subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror','-shared','-fPIC','-O2','-I',str(CL),str(src),'-o',str(lib)],check=True)
  self.d=C.CDLL(str(lib));p=C.c_void_p;z=C.c_size_t;u=C.c_uint32;i=C.c_int
  for name,args,ret in [('vc',[p,z,p,z],z),('v',[p,z,u,i,p,z],z),('a',[p,z,p,z],z),('ac',[p,z],z),('create',[],p),('destroy',[p],None),('push',[p,u,u,i,p,z],i),('peek',[p],i),('pop',[p,p,z,C.POINTER(u),C.POINTER(u)],i),('end',[p],None)]:
   f=getattr(self.d,name);f.argtypes=args;f.restype=ret
 def tearDown(self):self.tmp.cleanup()
 def body(self,name,p,*args):
  out=C.create_string_buffer(len(p)*3+64);n=getattr(self.d,name)(p,len(p),*args,out,len(out));self.assertGreater(n,0);return out.raw[:n]
 def drain(self,q):
  out=[]
  while (n:=self.d.peek(q))>0:
   b=C.create_string_buffer(n);t=C.c_uint32();m=C.c_uint32();self.assertEqual(self.d.pop(q,b,n,C.byref(t),C.byref(m)),n);out.append((t.value,m.value,b.raw))
  return out
 def test_real_hevc_aac(self):
  v=self.t/'v.mp4';a=self.t/'a.aac';out=self.t/'o.flv'
  subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','testsrc2=size=160x96:rate=30','-frames:v','60','-c:v','libx265','-x265-params','pools=1:frame-threads=1:bframes=0:log-level=error','-tag:v','hvc1',str(v)],check=True)
  subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','sine=frequency=440:sample_rate=48000:duration=2','-ac','2','-c:a','aac','-b:a','192k','-f','adts',str(a)],check=True)
  raw=v.read_bytes();i=raw.index(b'hvcC');n=int.from_bytes(raw[i-4:i],'big');hvcc=raw[i+4:i-4+n];cfg=self.body('vc',hvcc);self.assertEqual(cfg[:5],b'\x90hvc1')
  # All prefix truncations of a valid hvcC must be rejected.
  scratch=C.create_string_buffer(len(hvcc)+5)
  for j in range(len(hvcc)):self.assertEqual(self.d.vc(hvcc,j,scratch,len(scratch)),0)
  ac=C.create_string_buffer(4);self.assertEqual(self.d.ac(ac,4),4)
  vp=json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','v','-show_packets','-show_entries','packet=pos,size,flags','-of','json',str(v)]))['packets'];self.assertEqual(len(vp),60)
  video=[]
  for i,p in enumerate(vp):
   pos,n=int(p['pos']),int(p['size']);frame=raw[pos:pos+n];key='K' in p['flags'];body=self.body('v',frame,4,key);self.assertEqual(body[5:],frame);video.append((9,i*1000//30,body))
  audio=[];raw=a.read_bytes();i=0
  while i<len(raw):
   self.assertEqual(raw[i:i+2],b'\xff\xf1');n=((raw[i+3]&3)<<11)|(raw[i+4]<<3)|(raw[i+5]>>5);frame=raw[i+7:i+n];audio.append((8,len(audio)*1024*1000//48000,self.body('a',frame)));i+=n
  self.assertEqual(len(audio),95);q=self.d.create();messages=[]
  try:
   for t,b in [(9,cfg),(8,ac.raw)]:self.assertEqual(self.d.push(q,t,0,1,b,len(b)),1)
   messages+=self.drain(q)
   # Deliberately deliver two tracks in uneven batches; watermark orders them.
   for k in range(0,60,3):
    for t,ms,b in video[k:k+3]+audio[k*95//60:(k+3)*95//60]:self.assertEqual(self.d.push(q,t,ms,0,b,len(b)),1)
    messages+=self.drain(q)
   self.d.end(q);messages+=self.drain(q);self.assertEqual(self.d.peek(q),-3)
  finally:self.d.destroy(q)
  self.assertEqual(len(messages),157);self.assertEqual([m for _,m,_ in messages],sorted(m for _,m,_ in messages))
  with out.open('wb') as f:
   f.write(b'FLV\x01\x05\x00\x00\x00\x09\x00\x00\x00\x00')
   for t,ms,b in messages:f.write(bytes([t])+len(b).to_bytes(3,'big')+(ms&0xffffff).to_bytes(3,'big')+bytes([ms>>24])+b'\0'*3+b+struct.pack('>I',11+len(b)))
  def decoded(path,track,fmt):return subprocess.check_output(['ffmpeg','-v','error','-i',str(path),'-map','0:'+track, '-f',fmt,'-'])
  self.assertEqual(decoded(v,'v:0','rawvideo'),decoded(out,'v:0','rawvideo'))
  self.assertEqual(decoded(a,'a:0','s16le'),decoded(out,'a:0','s16le'))
  print('real HEVC 60 frames / AAC 95 packets, decoded byte equality')
 def test_queue_bounds_and_format(self):
  for length in (1,2,4):
   nal=b'\x26\x01\x90';p=len(nal).to_bytes(length,'big')+nal;self.assertEqual(self.body('v',p,length,1),b'\x93hvc1\0\0\0\x03'+nal)
  q=self.d.create();b=b'abc';d=self.d
  try:
   self.assertEqual(d.push(q,9,0,1,b,3),1);self.assertEqual(d.push(q,8,0,1,b,3),1)
   buf=C.create_string_buffer(2);t=C.c_uint32();m=C.c_uint32();self.assertEqual(d.pop(q,buf,2,C.byref(t),C.byref(m)),-2);self.assertEqual(len(self.drain(q)),2)
   for j in range(120):self.assertEqual(d.push(q,9,j,0,b,3),1)
   self.assertEqual(d.peek(q),0);self.assertEqual(d.push(q,9,120,0,b,3),0);self.assertEqual(d.peek(q),-1)
  finally:d.destroy(q)
  q=d.create();big=b'x'*(8*1024*1024)
  try:
   for t in (9,8):self.assertEqual(d.push(q,t,0,1,b,3),1)
   self.drain(q);self.assertEqual(d.push(q,9,0,0,big,len(big)),1);self.assertEqual(d.push(q,9,1,0,big,len(big)),1);self.assertEqual(d.push(q,9,2,0,b,3),0);self.assertEqual(d.peek(q),-1)
  finally:d.destroy(q)
 def test_wiring(self):
  n=(CL/'AvsLiveRecord365.m').read_text();tap=(CL/'AvsPacketTap369.m').read_text();d=(R/'Flutter/lib/platform/ios_live_recording.dart').read_text();pod=(CL.parent/'avs_native.podspec').read_text();builder=(R/'Tools/adapter_support.py').read_text()
  for name in ('enable','peek','pop','disable'):
   for s in (n,d,pod):self.assertIn('avs_apple_live369_'+name,s)
  self.assertIn("('enable','peek','pop','disable')",builder)
  for token in ('CMFormatDescriptionGetExtension','CFSTR("hvcC")','CMBlockBufferCopyDataBytes','pts.value<0','avs369_fail(&_queue)'):self.assertIn(token,tap)
  for token in ('if(ok&&s.packetTap)[s.packetTap video:', '[s.packetTap audio:', '[s.packetTap finish]', 's.packetTap=nil', '!s.direct||!s.directAudio||s.packetTap'):self.assertIn(token,n)
  self.assertNotIn('enablePacketTap', (R/'Flutter/lib/live_recording.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
