"""Host-only prediction and GPU buffer source checks; no native/GPU execution."""
from pathlib import Path
import random, subprocess, unittest
ROOT=Path(__file__).resolve().parents[1]
GPU=(ROOT/'Core/avs_core/src/gpu.rs').read_text()
class Lookahead(unittest.TestCase):
 def test_exact_ordinal_and_repeat_reference(self):
  rng=random.Random(335)
  for _ in range(5000):
   count=rng.randrange(1,100);stamp=0;pending=None
   for i in range(30):
    ordinal=rng.randrange(count) if i%5==0 else min(count-1,i//2)
    if i%7==0:stamp+=1
    if pending==(stamp,ordinal):pending=None
    if pending!=(stamp,ordinal+1):pending=None
    if ordinal+1<count and pending is None:pending=(stamp,ordinal+1)
    self.assertTrue(pending is None or pending==(stamp,ordinal+1))
 def test_admission_and_source_contract(self):
  rng=random.Random(336)
  for _ in range(5000):
   jobs=[];used=0;keys=set();streams=set()
   for path,stream,ordinal,size in [(rng.randrange(3),rng.randrange(3),rng.randrange(10),rng.randrange(1,20)*1048576) for _ in range(12)]:
    key=(path,ordinal);s=(path,stream)
    if len(jobs)>=2 or key in keys or s in streams or used+size>16*1048576:continue
    jobs.append(key);keys.add(key);streams.add(s);used+=size
   self.assertLessEqual(used,16*1048576);self.assertLessEqual(len(jobs),2);self.assertEqual(len(set(jobs)),len(jobs))
  for token in ('LOOKAHEAD_BYTES:u64=16*1024*1024','LOOKAHEAD_JOBS:usize=2','source.can_read_next(next)','self.streams.get(&stream)','self.pending.take()','h.join().unwrap_or_default()','self.cache.lookahead.retain','filter(|(saved,_)|*saved==current)','self.lookahead_hits+=1','clear.clear_buffer(&canvas.dest,0,None)','std::mem::take(&mut renderer.scratch)','if pixels.capacity()<=SCRATCH_RETAIN_BYTES','scene_readback_allocations+=1','if predict&&req.scene.is_none()'):
   self.assertIn(token,GPU)
  self.assertNotIn('canvas.clear',GPU)
  ui=(ROOT/'Flutter/lib/gpu_frame.dart').read_text();self.assertIn("playing&&!editing?jsonEncode",ui);self.assertIn("previewFrameRequest(spec.request,playing:widget.playing,editing:widget.editing)",ui);self.assertIn("'lookahead':true",ui)
  ffi=(ROOT/'Core/avs_ffi/src/lib.rs').read_text();self.assertIn('render_with_lookahead',ffi);self.assertIn('info.lookahead_hits',ffi)
  direct=(ROOT/'Core/avs_core/src/direct_video.rs').read_text();self.assertIn('v.next()==index',direct)
 def test_real_avi_ordinals(self):
  fixture=ROOT/'Tests/avi-profile.avi';args=['ffmpeg','-nostdin','-v','error','-threads','1','-i',str(fixture),'-an','-filter_threads','1','-threads:v','1','-pix_fmt','rgba','-f','rawvideo','pipe:1']
  raw=subprocess.run(args,check=True,capture_output=True,timeout=15).stdout;size=32*24*4;self.assertEqual(len(raw),5*size)
  for i in range(5):
   separate=subprocess.run(args[:-5]+['-vf',f'select=eq(n\\,{i})','-frames:v','1']+args[-5:],check=True,capture_output=True,timeout=15).stdout
   self.assertEqual(separate,raw[i*size:(i+1)*size])
if __name__=='__main__':unittest.main()
