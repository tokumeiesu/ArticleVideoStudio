"""Independent binary stencil/alpha references and source wiring, not GPU execution."""
import random,unittest,math
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def coverage(masks):
 c=0 if any(mode==0 for mode,_ in masks) else 1
 for mode,hit in masks:
  c=hit+c*(1-hit) if mode==0 else c*(1-hit)
 return c
class Tests(unittest.TestCase):
 def test_order_and_dodge_only(self):
  self.assertEqual(coverage([(1,1)]),0);self.assertEqual(coverage([(1,0)]),1)
  self.assertEqual(coverage([(0,1),(1,1)]),0);self.assertEqual(coverage([(1,1),(0,1)]),1)
  rng=random.Random(654)
  for _ in range(3000):
   masks=[(rng.randrange(2),rng.randrange(2)) for _ in range(rng.randrange(1,33))]
   expected=not any(m==0 for m,_ in masks)
   for m,h in masks:
    if h:expected=(m==0)
   self.assertEqual(coverage(masks),int(expected))
 def test_alpha_cutoff(self):
  for n in range(256):
   for a in (0,max(0,n-1),n,min(255,n+1),255):
    t=n/255
    self.assertEqual(a>math.floor(t*255),min(255,max(0,255*(a-math.floor(t*255))))==255)
 def test_isolate_body(self):
  rng=random.Random(655)
  for _ in range(2000):
   a,b,c=[rng.random() for _ in range(3)];d=rng.random()
   body=a+b*(1-a);src=body*c;combined=src+d*(1-src)
   self.assertGreaterEqual(combined,d);self.assertLessEqual(combined,1+1e-12)
   self.assertAlmostEqual(body*0,0);self.assertAlmostEqual(body*1,body)
  self.assertNotAlmostEqual((.5+.5*(1-.5))*.5,.5*.5+.5*.5*(1-.5*.5))
 def test_wiring(self):
  c=ROOT/'Core/avs_core/src';g=(c/'gpu_puppet653.rs').read_text();s=(c/'gpu_puppet653.wgsl').read_text();r=(c/'puppet_mesh653.rs').read_text();f=(ROOT/'Flutter/lib/puppet_frame647.dart').read_text();d=(ROOT/'Flutter/lib/puppet_mesh653.dart').read_text()
  for x in ['buildMasked654','PuppetComposite615.maskMode','PuppetComposite615.threshold','seen.add','solid?null']:self.assertIn(x,d)
  for x in ['mask_add','mask_sub','OneMinusSrcAlpha','puppet isolated part','puppet apply mask','frame.textures()']:self.assertIn(x,g)
  for x in ['fs_mask654','discard','textureLoad(coverage654','fullscreen654']:self.assertIn(x,s)
  for x in ['mask_count>256','p.masks.len()>32','m.texture.map','#[serde(default)]masks']:self.assertIn(x,r)
  self.assertIn("'masks':coverage",f);self.assertIn('picture.toImage(width,height)',f);self.assertNotIn('map_async',g)
if __name__=='__main__':unittest.main(verbosity=2)
