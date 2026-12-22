"""Host-only tests. Apple fragment writing/defragmenting requires an iOS device."""
import ctypes as C, pathlib, subprocess, tempfile, unittest
R=pathlib.Path(__file__).resolve().parents[1]; CL=R/'Adapters/Apple/avs_native/ios/Classes'
class HybridIos(unittest.TestCase):
 def test_interruption_policy(self):
  with tempfile.TemporaryDirectory() as t:
   t=pathlib.Path(t);src=t/'policy.c';lib=t/'policy.so'
   src.write_text('#include "AvsHybrid368Policy.h"\nint policy(int w,int u,int f){return avs368_stop_action(w,u,f);}\n')
   subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror','-shared','-fPIC','-I',str(CL),str(src),'-o',str(lib)],check=True)
   d=C.CDLL(str(lib));d.policy.argtypes=[C.c_int,C.c_int,C.c_int];d.policy.restype=C.c_int
   # terminal=release; unknown=cancel before start; writing=finish or wait.
   for w,u,f,expected in [(0,0,0,0),(0,0,1,0),(0,1,0,1),(0,1,1,1),(1,0,0,2),(1,0,1,3)]:self.assertEqual(d.policy(w,u,f),expected)
 def test_native_routing_and_cleanup(self):
  n=(CL/'AvsLiveRecord365.m').read_text();d=(R/'Flutter/lib/platform/ios_live_recording.dart').read_text();r=(R/'Flutter/lib/live_recording.dart').read_text();m=(R/'Flutter/lib/main.dart').read_text();pod=(CL.parent/'avs_native.podspec').read_text();b=(R/'Tools/adapter_support.py').read_text()
  symbol='avs_apple_live368_open_hybrid'
  for s in [n,d,pod,b]:self.assertIn(symbol,s)
  self.assertLess(n.index('writer.movieFragmentInterval=CMTimeMake(2,1)'),n.index('[writer startWriting]'))
  self.assertIn('writer.initialMovieFragmentInterval=CMTimeMake(1,1)',n)
  self.assertIn('if(mode<0||mode>2)return 0',n);self.assertIn('mode!=0,mode==2,YES',n)
  for token in ['bitrate,NO,NO,NO','bitrate,YES,NO,NO','bitrate,YES,YES,NO','if(!s.hybrid){[s.writer finishWritingWithCompletionHandler:^{}];return;}','if(q.hybrid){interrupt368(q);return;}','if(s.hybrid){interrupt368(s);return;}','if(action==AVS368_WAIT)return','if(s.interrupted)release365(s)','if(action==AVS368_CANCEL)[s.writer cancelWriting]']:self.assertIn(token,n)
  interruption=n[n.index('static void interrupt368'):n.index('#define API365')];finish=interruption[interruption.index('if(action==AVS368_FINISH)'):interruption.index('if(action==AVS368_CANCEL)')]
  self.assertIn('complete365(s);return;',finish);self.assertNotIn('cancelWriting',finish);self.assertNotIn('endSessionAtSourceTime',finish)
  self.assertIn("hybrid?_hybrid(p,width,height,fps,bitrate,mode=='hardware'?(directAudio?2:1):0)",d)
  self.assertIn('hybrid:(android&&androidHybrid)||(ios&&iosHybrid&&destination!=null)',r);self.assertIn('await verifyFinalHybrid(destination)',r);self.assertIn('iosHybrid=false',m);self.assertIn('iosHybrid:iosHybrid',m);self.assertIn('保存・再生は未確認',m)
  self.assertNotIn('removeItemAtPath',n)
if __name__=='__main__':unittest.main(verbosity=2)
