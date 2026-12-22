"""Independent separable blending reference, plus source wiring; not WGSL execution."""
import math, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
MODES=[1,2,3,4,5,6,9,10,11,12,13]
def blend(b,s,m):
 if m==1:return b*s
 if m==2:return b+s-b*s
 if m==3:return 2*b*s if b<=.5 else 1-2*(1-b)*(1-s)
 if m==4:return min(b,s)
 if m==5:return max(b,s)
 if m==6:return 0 if b==0 else 1 if s==1 else min(1,b/(1-s))
 if m==9:return 1 if b==1 else 0 if s==0 else 1-min(1,(1-b)/s)
 if m==10:return blend(s,b,3)
 if m==11:return b-(1-2*s)*b*(1-b) if s<=.5 else b+(2*s-1)*((((16*b-12)*b+4)*b if b<=.25 else math.sqrt(b))-b)
 if m==12:return abs(b-s)
 if m==13:return b+s-2*b*s
 return s
def premul(b,s,ab,as_,m,mask=1):
 as_*=mask
 return s*as_*(1-ab)+b*ab*(1-as_)+as_*ab*blend(b,s,m),as_+ab*(1-as_)
class Tests(unittest.TestCase):
 def test_modes_boundaries(self):
  for m in MODES:
   for b in [0,.01,.25,.5,.75,.99,1]:
    for s in [0,.01,.25,.5,.75,.99,1]:
     self.assertTrue(-1e-12<=blend(b,s,m)<=1+1e-12)
  self.assertEqual(blend(0,1,6),0);self.assertEqual(blend(1,0,9),1)
  self.assertAlmostEqual(blend(.25,.75,1),.1875);self.assertAlmostEqual(blend(.25,.75,2),.8125)
  self.assertAlmostEqual(blend(.25,.75,3),.375);self.assertAlmostEqual(blend(.25,.75,10),.625)
 def test_alpha_and_mask(self):
  rng=random.Random(655)
  for _ in range(3000):
   b,s,ab,a,mask=[rng.random() for _ in range(5)];m=rng.choice(MODES)
   c,alpha=premul(b,s,ab,a,m,mask)
   self.assertTrue(0<=c<=alpha+1e-12)
   self.assertEqual(premul(b,s,ab,a,m,0),(b*ab,ab))
   self.assertEqual(premul(b,s,0,a,m),(s*a,a))
   self.assertAlmostEqual(premul(b,s,1,1,m)[0],blend(b,s,m))
   # Independent expansion as three disjoint coverage regions.
   coverage=a*mask
   self.assertAlmostEqual(c, (1-coverage)*ab*b+(1-ab)*coverage*s+ab*coverage*blend(b,s,m))
 def test_normal_unchanged_and_duality(self):
  rng=random.Random(656)
  for _ in range(2000):
   b,s,ab,a=[rng.random() for _ in range(4)]
   self.assertAlmostEqual(premul(b,s,ab,a,0)[0],a*s+ab*b*(1-a))
   self.assertAlmostEqual(blend(b,s,2),1-blend(1-b,1-s,1))
   self.assertAlmostEqual(blend(b,s,3),blend(s,b,10))
 def test_wiring(self):
  c=ROOT/'Core/avs_core/src';d=(ROOT/'Flutter/lib/puppet_mesh653.dart').read_text();f=(ROOT/'Flutter/lib/puppet_frame647.dart').read_text();g=(c/'gpu_puppet653.rs').read_text();s=(c/'gpu_puppet653.wgsl').read_text();r=(c/'puppet_mesh653.rs').read_text()
  for m in MODES:self.assertIn(f'case {m}u:',s)
  for x in ['buildBlend655','PuppetComposite615.blendId','p.$4!=0']:self.assertIn(x,d)
  self.assertIn('buildBlend655(posed,source.doc)',f);self.assertIn("'blend':blend",f)
  for x in ['copy_texture_to_texture','COPY_SRC','COPY_DST','p.blend!=0','BlendState::REPLACE','backdrop_view','puppet ordered mask coverage']:self.assertIn(x,g)
  for x in ['#[serde(default)]blend:u8','!valid_blend(p.blend)','0..=6|9..=13']:self.assertIn(x,r)
  self.assertIn('textureLoad(coverage654,pixel,0).a',s);self.assertNotIn('map_async',g)
if __name__=='__main__':unittest.main(verbosity=2)
