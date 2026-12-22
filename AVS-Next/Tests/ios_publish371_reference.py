"""Portable production pump tests. Apple SDK/native worker not executed."""
import ctypes as C, pathlib, subprocess, tempfile, unittest
R=pathlib.Path(__file__).resolve().parents[1];CL=R/'Adapters/Apple/avs_native/ios/Classes';p=C.c_void_p
PEEK=C.CFUNCTYPE(C.c_int,p);POP=C.CFUNCTYPE(C.c_int,p,p,C.c_uint32,C.POINTER(C.c_uint32),C.POINTER(C.c_uint32));SEND=C.CFUNCTYPE(C.c_int,p,C.c_uint32,C.c_uint32,p,C.c_size_t)
class Publication371(unittest.TestCase):
 def test_pump(self):
  with tempfile.TemporaryDirectory() as tmp:
   lib=pathlib.Path(tmp)/'pump.so';subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror','-shared','-fPIC',str(CL/'AvsPublication371.c'),'-o',str(lib)],check=True)
   d=C.CDLL(str(lib));step=d.avs371_step;step.argtypes=[p,PEEK,POP,SEND];step.restype=C.c_int
   for peek_value,pop_value,kind,send_value,expected,calls in [(0,0,9,1,0,[]),(-3,0,9,1,2,[]),(-1,0,9,1,-1,[]),(0x1000000,0,9,1,-1,[]),(3,-2,9,1,-1,['pop']),(3,2,9,1,-1,['pop']),(3,3,7,1,-1,['pop']),(3,3,9,0,-1,['pop','send']),(3,3,8,1,1,['pop','send']),(3,3,9,1,1,['pop','send'])]:
    observed=[]
    @PEEK
    def peek(_):return peek_value
    @POP
    def pop(_,buf,n,t,ms):
     observed.append('pop');t[0]=kind;ms[0]=1234;C.memmove(buf,b'abc',3);return pop_value
    @SEND
    def send(_,t,ms,buf,n):
     observed.append('send');self.assertEqual((t,ms,C.string_at(buf,n)),(kind,1234,b'abc'));return send_value
    self.assertEqual(step(None,peek,pop,send),expected);self.assertEqual(observed,calls)
 def test_wiring(self):
  n=(CL/'AvsLiveRecord365.m').read_text();w=(CL/'AvsLivePublication371.m').read_text();d=(R/'Flutter/lib/platform/ios_live_recording.dart').read_text();r=(R/'Flutter/lib/live_recording.dart').read_text();m=(R/'Flutter/lib/main.dart').read_text();pod=(CL.parent/'avs_native.podspec').read_text();builder=(R/'Tools/adapter_support.py').read_text()
  for name in ('start','status','cancel'):
   for text in (n,d,pod):self.assertIn('avs_apple_live371_'+name,text)
  self.assertIn("('start','status','cancel')",builder)
  for token in ('avs371_step','openYouTubeWithKey','avs_apple_live369_disable(self.token)','dispatch_async','[t close]'):self.assertIn(token,w)
  self.assertIn('publicationStatus==0||publicationStatus==1',n);self.assertIn('[s.publication cancel]',n)
  self.assertLess(d.index('deadline.elapsedMilliseconds>=6000'),d.index('final status=_state(id)'));self.assertIn('_onDetached?.call()',d)
  self.assertLess(r.index('.startPublication(stream._androidKey'),r.index('if(primed){await native.video'))
  self.assertIn('streamKey:android?stream?._androidKey:null',r);self.assertIn('encoderMode!=LiveEncoderMode.hardware||!iosDirectAudio',r)
  self.assertIn('recordTogether=nativeIosRecording',m);self.assertIn('value:recordTogether,onChanged:(v)',m)
if __name__=='__main__':unittest.main(verbosity=2)
