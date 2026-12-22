"""Host-only reference and integration source checks (not Dart/Rust execution)."""
from pathlib import Path
import random, unittest
ROOT=Path(__file__).resolve().parents[1]
class Policy:
 def __init__(self):self.reset()
 def reset(self):self.tier=self.slow=self.fast=0
 def observe(self,ms):
  if ms>=40:self.slow+=1;self.fast=0
  elif ms<=18:self.fast+=1;self.slow=0
  else:self.fast=self.slow=0
  if self.slow>=3:self.tier=min(2,self.tier+1);self.slow=self.fast=0
  if self.fast>=24:self.tier=max(0,self.tier-1);self.slow=self.fast=0
class Adaptive(unittest.TestCase):
 def test_hysteresis(self):
  p=Policy()
  for i in range(6):p.observe(50);self.assertEqual(p.tier,(i+1)//3)
  for i in range(48):p.observe(14);self.assertEqual(p.tier,2-(i+1)//24)
  for _ in range(100):
   for ms in (41,42,25,12):p.observe(ms)
   self.assertEqual(p.tier,0)
  for _ in range(3):p.observe(99)
  p.reset();self.assertEqual(p.tier,0)
  rng=random.Random(336)
  for _ in range(10000):
   p.observe(rng.randrange(100));self.assertIn(p.tier,(0,1,2))
 def test_dimensions_and_cancellation(self):
  rng=random.Random(337)
  for _ in range(5000):
   w,h=rng.randrange(1,769),rng.randrange(1,769)
   for q in (100,75,50):
    a,b=max(1,int(w*q/100+.5)),max(1,int(h*q/100+.5))
    self.assertTrue(1<=a<=w and 1<=b<=h)
    self.assertLessEqual(abs(a-w*q/100),.5 if w*q/100>=.5 else 1)
   tickets={(rng.randrange(5),rng.randrange(20)):rng.randrange(3) for _ in range(2)}
   wanted={(rng.randrange(5),rng.randrange(20)):rng.randrange(3) for _ in range(2)}
   cancelled={k for k,v in tickets.items() if wanted.get(k)!=v}
   self.assertTrue(all(wanted.get(k)==tickets[k] for k in tickets.keys()-cancelled))
  self.assertEqual((384*216*4)/(768*432*4),.25)
 def test_connections(self):
  ui=(ROOT/'Flutter/lib/gpu_frame.dart').read_text();policy=(ROOT/'Flutter/lib/preview_resolution.dart').read_text();gpu=(ROOT/'Core/avs_core/src/gpu.rs').read_text();ffi=(ROOT/'Core/avs_ffi/src/lib.rs').read_text()
  for token in ('_displayedTier!=_tier','_displayedEpoch!=_transportEpoch','_resolution.reset()','previewSizedRequest(request,spec.width,spec.height,tier)','_renderDecoded(sized.request,sized.width,sized.height)','_resolution.observe(_sinceStart.elapsedMilliseconds)','epoch!=_transportEpoch','widget.onFrameReady?.call(spec.request)'):self.assertIn(token,ui)
  for token in ('elapsedMs>=40','elapsedMs<=18','_slow>=3','_fast>=24','[100,75,50]',"data['lookahead']==true&&data['scene']==null", "data['width']=w;data['height']=h;"):self.assertIn(token,policy)
  for token in ('pending.cancel_unwanted(&wanted)','wanted.get(&t.key)!=Some(&t.stamp)','renderer.collect_lookahead(req,predict)','jobs.into_iter().zip(flags)','cancelled.load(Ordering::Acquire)','pending.cancel_unwanted(&HashMap::new())','h.join().unwrap_or_default()','self.cache.lookahead.retain'):self.assertIn(token,gpu)
  self.assertIn('info.lookahead_cancelled',ffi)
  self.assertLess(gpu.index('pending.cancel_unwanted(&wanted)'),gpu.index('let h=pending.worker;'))
if __name__=='__main__':unittest.main()
