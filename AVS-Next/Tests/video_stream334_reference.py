"""Host reference checks; FFmpeg CPU execution, not AVS native/GPU testing."""
from pathlib import Path
from collections import OrderedDict
from concurrent.futures import ThreadPoolExecutor
import random, subprocess, tempfile, unittest
ROOT=Path(__file__).resolve().parents[1]
CORE=ROOT/'Core/avs_core/src'
class Streams(unittest.TestCase):
 def test_shared_index_independent_sessions(self):
  rng=random.Random(334)
  for _ in range(5000):
   pool=OrderedDict();index=set();frames=set()
   for t in range(32):
    path,placement,ordinal=rng.randrange(3),rng.randrange(5),rng.randrange(20)
    index.add(path);pixel=(path,ordinal);key=(path,placement)
    if pixel in frames:continue
    frames.add(pixel);pool[key]=t;pool.move_to_end(key)
    if len(pool)>4:pool.popitem(last=False)
    self.assertLessEqual(len(pool),4);self.assertTrue(all(k[0] in index for k in pool))
   victim=rng.randrange(3);pool=OrderedDict((k,v) for k,v in pool.items() if k[0]!=victim)
   self.assertTrue(all(k[0]!=victim for k in pool))
  gpu=(CORE/'gpu.rs').read_text();direct=(CORE/'direct_video.rs').read_text();video=(CORE/'video.rs').read_text()
  for token in ('fn stream_key(layer:&Layer)','self.streams.entry(key)','source.independent_decoder()','frames.contains(&key)','self.decoder_pool.touch(&key,self.tick)','self.streams.remove(&oldest)','self.decoder_pool.forget(&key)','prepared.remove(&(path.to_owned(),index))'):self.assertIn(token,gpu)
  self.assertIn('state:Arc::new(Mutex::new(State::default())),..self.clone()',direct);self.assertIn('self.direct.as_ref().map(|d|d.independent())',video)
  self.assertIn('stream_id:source_time.map(|_|v.id.to_owned())',(CORE/'frame_sequence.rs').read_text())
 def test_audio_and_preview_contract(self):
  ui=(ROOT/'Flutter/lib/gpu_frame.dart').read_text();transport=(ROOT/'Flutter/lib/project_transport.dart').read_text();audio=(ROOT/'Flutter/lib/audio_preview.dart').read_text()
  self.assertIn("'stream_id':layer['id']",ui);self.assertIn('epoch!=_transportEpoch',ui);self.assertIn('epoch==_transportEpoch',ui)
  self.assertEqual(transport.count('Timer.periodic(const Duration(milliseconds:16)'),2)
  self.assertIn('polling)return;polling=true',transport);self.assertIn('if(current()&&pos!=null)',transport)
  self.assertIn('_budget.observe(_engine.getStreamTimeConsumed(source))',audio)
  # An audio underrun must not produce new timestamps, even with 16ms polling.
  submitted=48000;consumed=0
  for sample in (0,768,1536,1536,1536,2000,1500,48001):
   old=consumed;consumed=max(consumed,min(sample,submitted));self.assertGreaterEqual(consumed,old);self.assertLessEqual(consumed,submitted)
  self.assertEqual(consumed,48000)
 def test_real_same_file_two_offsets(self):
  with tempfile.TemporaryDirectory() as td:
   path=str(Path(td)/'same.mp4');w,h=96,64;size=w*h*4
   subprocess.run(['ffmpeg','-nostdin','-v','error','-f','lavfi','-i',f'testsrc2=s={w}x{h}:r=25:d=4','-vf',"select='not(eq(mod(n,7),2))'",'-fps_mode','vfr','-c:v','mpeg4','-threads:v','1',path],check=True,timeout=25)
   args=['ffmpeg','-nostdin','-v','error','-threads','1','-i',path,'-map','0:v:0','-an','-filter_threads','1','-fps_mode','passthrough','-threads:v','1','-pix_fmt','rgba','-f','rawvideo','pipe:1']
   reference=subprocess.run(args,check=True,capture_output=True,timeout=25).stdout
   def decode(offset):
    with subprocess.Popen(args,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL) as p:
     data=[]
     try:
      for i in range(offset+25):
       frame=p.stdout.read(size);assert len(frame)==size
       if i>=offset:data.append(frame)
     finally:
      if p.poll() is None:p.kill()
     return data
   with ThreadPoolExecutor(max_workers=2) as pool:result=list(pool.map(decode,[0,40]))
   for offset,frames in zip([0,40],result):
    for i,frame in enumerate(frames):self.assertEqual(frame,reference[(offset+i)*size:(offset+i+1)*size])
   self.assertNotEqual(result[0][0],result[1][0])
if __name__=='__main__':unittest.main()
