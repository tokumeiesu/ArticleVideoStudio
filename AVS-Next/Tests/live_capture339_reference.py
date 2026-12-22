"""Host references only: pipe framing, virtual X11 acquisition, source wiring.
The native Rust/Flutter tests are separate; this does not execute the AVS GUI."""
import os,random,subprocess,unittest,shutil,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Capture(unittest.TestCase):
 def test_chunk_boundaries(self):
  rng=random.Random(339);data=rng.randbytes(100000);size=137;out=[];buf=bytearray();i=0
  while i<len(data):
   n=rng.randint(1,1000);buf.extend(data[i:i+n]);i+=n
   while len(buf)>=size:out.append(bytes(buf[:size]));del buf[:size]
  self.assertEqual(b''.join(out)+buf,data);self.assertTrue(all(len(x)==size for x in out));self.assertLess(len(buf),size)
 def test_session_reference(self):
  # Model session-generation, monotonic timestamps, one frame and bounded count.
  tokens={};next_token=0;frames={};rng=random.Random(339)
  for _ in range(10000):
   key=rng.randrange(8);op=rng.randrange(3)
   if op==0 and key not in tokens and len(tokens)<4:next_token+=1;tokens[key]=next_token
   elif op==1 and key in tokens:
    token=tokens[key] if rng.random()<.8 else tokens[key]-1;pts=rng.randrange(500)
    old=frames.get(key)
    if token==tokens[key] and (old is None or pts>old[1]):frames[key]=(token,pts)
   elif op==2:tokens.pop(key,None);frames.pop(key,None)
   self.assertLessEqual(len(tokens),4);self.assertTrue(all(tokens[k]==v[0] for k,v in frames.items()))
 def test_wiring(self):
  def read(p):return (ROOT/p).read_text()
  core=read('Core/avs_core/src/live_capture.rs');gpu=read('Core/avs_core/src/gpu.rs');ffi=read('Core/avs_ffi/src/lib.rs');ui=read('Flutter/lib/live_capture.dart');main=read('Flutter/lib/main.dart');dock=read('Flutter/lib/media_source_dock.dart')
  for t in ['MAX_SESSIONS:usize=4','rgba.len()!=BYTES','pts_us<=f.pts_us','elapsed()<=STALE','s.token==token']:self.assertIn(t,core)
  self.assertIn('crate::live_capture::snapshot_many(',gpu);self.assertIn('self.live_inputs.source(&layer.path)',gpu);self.assertIn('contents:&[0u8;4]',gpu)
  for t in ['avs_next_capture_open','avs_next_capture_push','avs_next_capture_close']:self.assertIn(t,ffi);self.assertIn(t,ui)
  self.assertIn('capture.stopAll(notify:false)',main);self.assertIn('capture.retainOnly',main);self.assertIn('add_capture_source',main);self.assertIn('onCaptureStart',dock)
  self.assertIn('liveUpdating',read('Flutter/lib/gpu_frame.dart'));self.assertIn('record it first',read('Core/avs_core/src/frame_sequence.rs'))
  self.assertIn('place(p,asset,name,start,duration,true)',read('Core/avs_core/src/media_source.rs'))
 @unittest.skipUnless(all(shutil.which(x) for x in ['Xvfb','ffmpeg','xdpyinfo','xmessage']),'virtual X11 tools unavailable')
 def test_virtual_x11_rgba(self):
  # Only capture an isolated, synthetic display; never the host user's screen.
  r,w=os.pipe();server=subprocess.Popen(['Xvfb','-displayfd',str(w),'-screen','0','1024x768x24','-nolisten','tcp'],pass_fds=(w,),stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL);os.close(w)
  app=None
  try:
   import select
   self.assertTrue(select.select([r],[],[],5)[0]);display=':'+os.read(r,64).decode().strip();env={**os.environ,'DISPLAY':display}
   args=['ffmpeg','-hide_banner','-loglevel','error','-nostdin','-f','x11grab','-framerate','30','-draw_mouse','1','-i',display,'-an','-sn','-dn','-vf','scale=768:432:force_original_aspect_ratio=decrease,pad=768:432:(ow-iw)/2:(oh-ih)/2','-pix_fmt','rgba','-c:v','rawvideo','-threads:v','1','-frames:v','3','-f','rawvideo','pipe:1']
   before=subprocess.check_output(args,env=env,timeout=10);app=subprocess.Popen(['xmessage','-geometry','500x300+50+50','AVS virtual capture test'],env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL);time.sleep(.35)
   after=subprocess.check_output(args,env=env,timeout=10);size=768*432*4
   self.assertEqual(len(before),size*3);self.assertEqual(len(after),size*3);self.assertNotEqual(before[:size],after[:size]);self.assertTrue(all(v==255 for v in after[3:size:4]));print('[PASS] virtual X11: 6 complete 768x432 RGBA frames, changed screen detected')
  finally:
   os.close(r)
   if app:app.terminate();app.wait(timeout=5)
   server.terminate();server.wait(timeout=5)
if __name__=='__main__':unittest.main()
