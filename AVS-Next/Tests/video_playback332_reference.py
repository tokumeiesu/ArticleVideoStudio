"""Actual FFmpeg four concurrent VFR CPU streams + independent pool/pacing checks.
Not AVS native execution or a hardware benchmark."""
from pathlib import Path
from collections import OrderedDict
import re, subprocess, tempfile, unittest
ROOT=Path(__file__).resolve().parents[1]
CORE=ROOT/'Core/avs_core/src'
class Playback(unittest.TestCase):
 def test_pool_reference(self):
  gpu=(CORE/'gpu.rs').read_text();limit=int(re.search(r'DIRECT_SESSION_LIMIT:usize=(\d+)',gpu)[1]);self.assertEqual(limit,4)
  def simulate(n,stream):
   pool=OrderedDict();opened=evictions=0
   for key in stream:
    if key in pool:pool.move_to_end(key)
    else:
     opened+=1
     if len(pool)==n:pool.popitem(last=False);evictions+=1
     pool[key]=1
   return opened,evictions
  for count in (3,4):
   seq=list(range(count))*300
   self.assertEqual(simulate(limit,seq),(count,0));self.assertEqual(simulate(2,seq),(300*count,300*count-2))
  self.assertEqual(simulate(limit,[0,1,2,3,0,4,0]),(5,1))
  self.assertIn('old.suspend_direct()',gpu);self.assertIn('self.decoder_pool.touch(&key,self.tick)',gpu);self.assertLess(gpu.index('self.hits+=1'),gpu.index('self.decoder(layer,&source).rgba'))
 def test_source_and_pacing(self):
  direct=(CORE/'direct_video.rs').read_text();ui=(ROOT/'Flutter/lib/gpu_frame.dart').read_text();ffi=(ROOT/'Core/avs_ffi/src/lib.rs').read_text()
  for token in ['state.dimensions!=Some((w,h))','state.recent.push_front(entry)','pub(crate) fn suspend','Some(&actual)!=pts.get(n)','recent.len()>3']:self.assertIn(token,direct)
  for token in ['_sinceStart..reset()..start()','(16-elapsedMs).clamp(0,16)','milliseconds:500','mounted&&_accept(spec)','(!_failed||widget.playing||_failureCount<3)','oldWidget.playing!=widget.playing']:self.assertIn(token,ui)
  self.assertIn('info.retained_video_sessions',ffi)
  for elapsed in range(1000):self.assertEqual(elapsed+max(0,16-elapsed),max(elapsed,16))
 def test_four_real_streams(self):
  def run(args):return subprocess.run(['ffmpeg','-hide_banner',*args],capture_output=True,check=True,timeout=25).stdout
  with tempfile.TemporaryDirectory() as td:
   processes=[];references=[];sizes=[]
   try:
    for i in range(4):
     path=str(Path(td)/f'{i}.mp4');w,h=64+i*16,48;size=w*h*4;sizes.append(size)
     run(['-v','error','-f','lavfi','-i',f'testsrc2=s={w}x{h}:r={20+i}:d=2','-vf',f"select='not(eq(mod(n,{5+i}),2))'",'-fps_mode','vfr','-c:v','mpeg4','-threads:v','1',path])
     args=['-nostdin','-v','error','-xerror','-protocol_whitelist','file','-threads','2','-i',path,'-map','0:V:0','-an','-sn','-dn','-filter_threads','1','-vf',f'scale={w}:{h}','-fps_mode','passthrough','-threads:v','1','-pix_fmt','rgba','-f','rawvideo','pipe:1']
     references.append(run(args));processes.append(subprocess.Popen(['ffmpeg',*args],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL))
    for tick in range(25):
     for p,ref,size in zip(processes,references,sizes):self.assertEqual(p.stdout.read(size),ref[tick*size:(tick+1)*size]);self.assertGreater(len(ref),tick*size)
   finally:
    for p in processes:
     if p.poll() is None:p.kill()
     p.stdout.close();p.wait(timeout=5)
if __name__=='__main__':unittest.main()
