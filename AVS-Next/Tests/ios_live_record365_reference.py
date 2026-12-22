"""Portable code executes on host; Apple SDK and Dart runtime are not exercised."""
import ctypes as C, pathlib, random, subprocess, tempfile, unittest, importlib.util, plistlib, types
from unittest.mock import patch
R=pathlib.Path(__file__).resolve().parents[1]
CL=R/'Adapters/Apple/avs_native/ios/Classes'
class IosLiveRecording(unittest.TestCase):
 def test_portable_pixels_clock(self):
  with tempfile.TemporaryDirectory() as t:
   t=pathlib.Path(t);src=t/'test.c';lib=t/'test.so'
   src.write_text('#include "AvsLiveRecord365Clock.h"\nint rgba(const uint8_t *s,size_t n,uint8_t *d,size_t stride,int w,int h){return avs365_rgba_bgra(s,n,d,stride,w,h);}\nint pts(int64_t p,int64_t i,int r){return avs365_pts_matches(p,i,r);}\n')
   subprocess.run(['cc','-Wall','-Wextra','-Werror','-shared','-fPIC','-O2','-I',str(CL),str(src),'-o',str(lib)],check=True)
   d=C.CDLL(str(lib));rgba=d.rgba;rgba.argtypes=[C.c_void_p,C.c_size_t,C.c_void_p,C.c_size_t,C.c_int,C.c_int];d.pts.argtypes=[C.c_int64,C.c_int64,C.c_int]
   rng=random.Random(365)
   for _ in range(1000):
    w,h=rng.randint(1,40),rng.randint(1,40);stride=w*4+rng.randint(0,63);raw=rng.randbytes(w*h*4);buf=C.create_string_buffer(raw);out=(C.c_uint8*(stride*h))(*([0xa5]*(stride*h)))
    expected=bytearray(bytes(out))
    for y in range(h):
     for x in range(w):
      r,g,b,a=raw[(y*w+x)*4:(y*w+x)*4+4];expected[y*stride+x*4:y*stride+x*4+4]=bytes([(b*a+127)//255,(g*a+127)//255,(r*a+127)//255,255])
    self.assertEqual(rgba(buf,len(raw),out,stride,w,h),1);self.assertEqual(bytes(out),bytes(expected));self.assertEqual(rgba(buf,len(raw)-1,out,stride,w,h),0)
   for _ in range(10000):
    r=rng.choice([24,25,30,50,60,48000]);i=rng.randrange(0,10**10);p=i*1000000//r;self.assertEqual(d.pts(p,i,r),1);self.assertEqual(d.pts(p+1,i,r),0)
   for p,i,r in [(-1,0,30),(0,-1,30),(0,0,0),(0,2**63-1,30)]:self.assertEqual(d.pts(p,i,r),0)
 def test_common_wiring(self):
  n=(CL/'AvsLiveRecord365.m').read_text();pod=(CL.parent/'avs_native.podspec').read_text();d=(R/'Flutter/lib/platform/ios_live_recording.dart').read_text();r=(R/'Flutter/lib/live_recording.dart').read_text();m=(R/'Flutter/lib/main.dart').read_text();dock=(R/'Flutter/lib/media_source_dock.dart').read_text();builder=(R/'Tools/adapter_support.py').read_text()
  for name in ('open','video','audio','finish','state','abort'):
   symbol='avs_apple_live365_'+name
   for t in [n,pod,d]:self.assertIn(symbol,t)
  for token in ['AVVideoCodecTypeHEVC','AVVideoAllowFrameReorderingKey:@NO','kAudioFormatMPEG4AAC','readyForMoreMediaData','CMSampleBufferCreateReady','CMBlockBufferReplaceDataBytes','CMTimeMake(s.frames,s.fps)','CMTimeMake(s.samples,48000)','UIApplicationDidEnterBackgroundNotification','s.frames/s.fps!=s.samples/48000','finishWritingWithCompletionHandler','fileExistsAtPath:p','avs365_pts_matches']:
   self.assertIn(token,n)
  self.assertNotIn('removeItemAtPath',n)
  for token in ['nativeIosRecording=>platform.nativeIosRecording534','NativeLiveRecording? native=','android&&androidHybrid','if(android&&!androidHybrid)','ios&&(!hevc||encoderMode==LiveEncoderMode.software','await native.finish()','await fillNative(stats.audioFrames~/48000*fps)']:self.assertIn(token,r)
  for osname in ('Windows','Linux','Android','macOS','iOS'):
   adapter=(R/'Adapters'/osname/'native_library.dart').read_text()
   self.assertIn('nativeIosRecording534=>'+str(osname=='iOS').lower(),adapter);self.assertIn('nativeAndroidRecording534=>'+str(osname=='Android').lower(),adapter)
  self.assertIn('if(!nativeIosRecording)DropdownButton<bool>',m);self.assertIn('if(nativeAndroidRecording||nativeIosRecording)',m);self.assertIn("Platform.isIOS?'MP4 / Hybrid MP4 録画",dock);self.assertIn("'_avs_apple_live365_'+n",builder)
  self.assertIn("(mode!='automatic'&&mode!='hardware')",d);self.assertIn('timer.elapsedMilliseconds>=deadlineMs',d)
 def test_link_guard(self):
  spec=importlib.util.spec_from_file_location('adapter_support365',R/'Tools/adapter_support.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
  with tempfile.TemporaryDirectory() as t:
   root=pathlib.Path(t);app=root/'build/Runner.app';app.mkdir(parents=True);(app/'Runner').write_bytes(b'fake')
   with (app/'Info.plist').open('wb') as f:plistlib.dump({'CFBundleExecutable':'Runner'},f)
   ctx=types.SimpleNamespace(app=root)
   symbols=['avs_apple_live382_gpu_video','avs_next_gpu_apple_present','avs_next_apple_direct_surface','avs_next_apple_direct_surface_release']+['avs_apple_web373_'+n for n in ('start','poll','stop')]+['avs_apple_live372_open_stream']+['avs_apple_live371_'+n for n in ('start','status','cancel')]+['avs_apple_live369_'+n for n in ('enable','peek','pop','disable')]+['avs_apple_live368_open_hybrid','avs_apple_live367_open_direct','avs_apple_live366_open_direct','avs_next_abi_version','avs_next_open','avs_next_call','avs_next_free','avs_next_close','avs_next_pcm_open_repeat','avs_next_apple_midi','avs_next_apple_mp4_export']+['avs_apple_capture346_'+n for n in ['available','start','state','poll','stop']]+['avs_apple_live365_'+n for n in ['open','video','audio','finish','state','abort']]
   with patch('subprocess.check_output',return_value='\n'.join('_'+n for n in symbols)):self.assertEqual(a.verify_apple(ctx,'ios'),app)
   for omitted in [*symbols[:11],*symbols[-6:]]:
    with patch('subprocess.check_output',return_value='\n'.join('_'+n for n in symbols if n!=omitted)):
     with self.assertRaises(RuntimeError):a.verify_apple(ctx,'ios')
if __name__=='__main__':unittest.main(verbosity=2)
