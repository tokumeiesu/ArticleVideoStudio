"""Reference model and wiring only. Native hardware test lives in live_gpu376_smoke.py."""
import random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
BYTES=768*432*4
class Slots:
 def __init__(self):self.slots={};self.allocations=self.uploads=self.reuses=0
 def prepare(self,requested,registry):
  frames={p:registry[p] for p in set(requested) if p in registry}
  self.slots={p:v for p,v in self.slots.items() if p in frames}
  for p,stamp in frames.items():
   if p not in self.slots:self.allocations+=1
   if self.slots.get(p)!=stamp:self.uploads+=1;self.slots[p]=stamp
   else:self.reuses+=1
  return [self.slots.get(p) for p in requested]
class LiveGpu(unittest.TestCase):
 def test_duplicate_placements_and_preview_repeat(self):
  s=Slots()
  for pts in range(30):
   for _ in range(2):self.assertEqual(s.prepare(['a','a'],{'a':(1,pts)}),[(1,pts)]*2)
  self.assertEqual((s.allocations,s.uploads,s.reuses),(1,30,30))
  self.assertEqual(s.prepare(['a'],{'a':(2,29)}),[(2,29)]) # same PTS, new session
  self.assertEqual(s.uploads,31)
  self.assertEqual(s.prepare(['a'],{}),[None]);self.assertEqual(s.slots,{})
 def test_bounded_churn(self):
  rng=random.Random(376);s=Slots()
  for _ in range(10000):
   reg={p:(rng.randrange(1,200),rng.randrange(100)) for p in rng.sample(range(12),rng.randrange(5))}
   req=rng.choices(range(12),k=rng.randrange(33));before=s.slots.copy();a,u,r=s.allocations,s.uploads,s.reuses
   self.assertEqual(s.prepare(req,reg),[reg.get(p) for p in req]);self.assertLessEqual(len(s.slots)*BYTES,4*BYTES)
   self.assertEqual(s.allocations-a,len(s.slots.keys()-before.keys()));self.assertEqual(s.uploads-u,sum(before.get(p)!=v for p,v in s.slots.items()));self.assertEqual(s.reuses-r,sum(before.get(p)==v for p,v in s.slots.items()))
 def test_wiring(self):
  gpu=(ROOT/'Core/avs_core/src/gpu.rs').read_text();cap=(ROOT/'Core/avs_core/src/live_capture.rs').read_text();ffi=(ROOT/'Core/avs_ffi/src/lib.rs').read_text();dart=(ROOT/'Flutter/lib/gpu_frame.dart').read_text()
  for t in ('snapshot_many(req.layers.iter()', 'self.slots.retain(|path,_|frames.contains_key(path))','(slot.token,slot.pts_us)!=(frame.token,frame.pts_us)','queue.write_buffer(&slot.buffer,0,frame.rgba.as_ref())','self.live_inputs.prepare(&self.device,&self.queue,req)?','self.live_inputs.source(&layer.path)','contents:&[0u8;4]'):self.assertIn(t,gpu)
  self.assertIn('Frame{token,pts_us,rgba:',cap);self.assertIn('frames.contains_key(path)',cap);self.assertIn('reg.snapshot(id)',cap);self.assertNotIn('label:Some("live capture RGBA")',gpu)
  for t in ('live_gpu_uploads','live_gpu_reuses','live_gpu_bytes'):self.assertIn(t,ffi);self.assertIn(t,dart)
if __name__=='__main__':unittest.main()
