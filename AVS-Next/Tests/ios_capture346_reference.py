"""Run the actual portable pixel conversion; check build and capture lifetime wiring.
No iOS SDK/ReplayKit runtime is used by these host tests."""
import ctypes, random, math, subprocess, tempfile, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
CLASSES=ROOT/'Adapters/Apple/avs_native/ios/Classes'
class IOSCapture(unittest.TestCase):
 def test_actual_pixels_and_fit(self):
  with tempfile.TemporaryDirectory() as tmp:
   tmp=Path(tmp);src=tmp/'test.c';lib=tmp/'test.so'
   src.write_text('#include "AvsCapture346Pixels.h"\nvoid flip(uint8_t *p,size_t w,size_t h){avs_capture346_top_left(p,w,h);}\ndouble fit(double w,double h){return avs_capture346_fit(w,h,768,432);}\n')
   subprocess.run(['cc','-shared','-fPIC','-I',str(CLASSES),str(src),'-lm','-o',str(lib)],check=True)
   dll=ctypes.CDLL(str(lib));flip=dll.flip;flip.argtypes=[ctypes.POINTER(ctypes.c_uint8),ctypes.c_size_t,ctypes.c_size_t];flip.restype=None;fit=dll.fit;fit.argtypes=[ctypes.c_double,ctypes.c_double];fit.restype=ctypes.c_double
   rng=random.Random(346)
   for _ in range(1000):
    w,h=rng.randrange(1,41),rng.randrange(1,41);raw=rng.randbytes(w*h*4);buf=(ctypes.c_uint8*len(raw)).from_buffer_copy(raw);flip(buf,w,h)
    expected=bytearray(b''.join(raw[y*w*4:(y+1)*w*4] for y in reversed(range(h))));expected[3::4]=b'\xff'*(w*h);self.assertEqual(bytes(buf),bytes(expected))
   for _ in range(10000):
    w,h=rng.randrange(1,16000),rng.randrange(1,16000);s=fit(w,h);self.assertEqual(s,min(768/w,432/h));self.assertLessEqual(w*s,768+1e-9);self.assertLessEqual(h*s,432+1e-9)
   for w,h in [(0,1),(-1,1),(1,0),(1,float('nan')),(float('inf'),1)]:self.assertEqual(fit(w,h),0)
 def test_lifecycle(self):
  n=(CLASSES/'AvsCapture346.m').read_text()
  for token in ['RPScreenRecorder.sharedRecorder','startCaptureWithHandler','stopCaptureWithHandler','UIApplicationDidEnterBackgroundNotification','r.microphoneEnabled=NO','type!=RPSampleBufferTypeVideo','if(audio)return 0','self.state=-1','if(!self.starting)[self stopOwned]','if(self.stopping){[self stopOwned];return;}','self.frame=nil','if(s.state==1)s.frame=data','avs_capture346_top_left','avs_capture346_fit','CACurrentMediaTime','1.0/30.0']:
   self.assertIn(token,n)
  self.assertNotIn('RPSampleBufferTypeAudioApp',n)
  self.assertNotIn('RPSampleBufferTypeAudioMic',n)
 def test_shared_abi_and_build(self):
  n=(CLASSES/'AvsCapture346.m').read_text();p=(CLASSES.parent/'avs_native.podspec').read_text();d=(ROOT/'Flutter/lib/platform/macos_capture_adapter.dart').read_text();a=(ROOT/'Flutter/lib/platform/capture_adapter.dart').read_text();b=(ROOT/'Tools/adapter_support.py').read_text();ui=(ROOT/'Flutter/lib/main.dart').read_text()
  for suffix in ['available','start','state','poll','stop']:
   symbol='avs_apple_capture346_'+suffix
   for text in [n,p,d]:self.assertIn(symbol,text)
  self.assertIn("'ReplayKit'",p);self.assertIn("target=='ios' and not all('_avs_apple_capture346_'",b);self.assertIn('||iosScreenCaptureAvailable',a);self.assertIn('Platform.isMacOS||Platform.isIOS?',a);self.assertIn('nativeScreenCapture&&!captureSelfOnly538',ui);self.assertIn('別アプリや端末全体の共有には未対応',ui)
 def test_ui_capability538(self):
  for name in ('Windows','Linux','Android','macOS','iOS'):
   self.assertIn('captureSelfOnly538=>'+str(name=='iOS').lower(),(ROOT/'Adapters'/name/'native_library.dart').read_text())
if __name__=='__main__':unittest.main()
