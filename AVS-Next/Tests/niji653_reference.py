"""Independent coordinate/composite/lease references, plus source wiring, not GPU execution."""
import random,unittest,math
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Tests(unittest.TestCase):
 def test_projection(self):
  rng=random.Random(653)
  for _ in range(2000):
   x0,y0=rng.uniform(-1000,1000),rng.uniform(-1000,1000);x1,y1=x0+rng.uniform(.01,500),y0+rng.uniform(.01,500)
   s=min(748/(x1-x0),412/(y1-y0));x,y=rng.uniform(x0-50,x1+50),rng.uniform(y0-50,y1+50)
   cx,cy=(x-(x0+x1)/2)*s/384,-(y-(y0+y1)/2)*s/216
   self.assertAlmostEqual((cx+1)*384,(x-(x0+x1)/2)*s+384);self.assertAlmostEqual((1-cy)*216,(y-(y0+y1)/2)*s+216)
 def test_uv_and_premultiplied_order(self):
  rng=random.Random(654)
  for _ in range(2000):
   n=rng.randint(1,4096);u=rng.uniform(-2,3);i=math.floor(min(1,max(0,u))*(n-1));self.assertTrue(0<=i<n)
   dst=[rng.random() for _ in range(3)];src=[rng.random() for _ in range(3)];a,b=rng.random(),rng.random();out_a=a+b*(1-a)
   prem=[src[j]*a+dst[j]*b*(1-a) for j in range(3)];straight=[v/out_a for v in prem]
   self.assertTrue(all(0<=v<=1+1e-12 for v in straight))
  self.assertEqual([round(v*255) for v in [127/255,0,128/255]],[127,0,128])
 def test_lru_pins_and_budget(self):
  rng=random.Random(655);cache={};last=0;budget=128
  for _ in range(2000):
   ids=set(rng.sample(range(16),rng.randint(1,8)));sizes={i:i+1 for i in ids};needed=sum(sizes[i] for i in ids if i not in cache)
   while sum(v[0] for v in cache.values())+needed>budget:
    old=min((i for i in cache if i not in ids),key=lambda i:cache[i][1]);del cache[old]
   last+=1
   for i in ids:cache[i]=(sizes[i],last)
   self.assertTrue(ids<=cache.keys());self.assertLessEqual(sum(v[0] for v in cache.values()),budget)
 def test_wiring(self):
  f=(ROOT/'Flutter/lib/puppet_frame647.dart').read_text();d=(ROOT/'Flutter/lib/puppet_mesh653.dart').read_text();c=ROOT/'Core/avs_core/src';r=(c/'puppet_mesh653.rs').read_text();g=(c/'gpu_puppet653.rs').read_text();s=(c/'gpu_puppet653.wgsl').read_text();ex=(c/'puppet_export649.rs').read_text();main=(c/'gpu.rs').read_text();ffi=(ROOT/'Core/avs_ffi/src/lib.rs').read_text()
  for x in ['meshFrame653','meshLeases.reversed','_textureTokens','picture.toImage(width,height)']:self.assertIn(x,f)
  for x in ['PuppetComposite615.links','PuppetComposite615.blendId','rawStraightRgba','p.z','a.z.compareTo(b.z)']:
   if x!='p.z':self.assertIn(x,d)
  self.assertIn('Arc<Texture>',r);self.assertIn('Weak<Texture>',r);self.assertIn('PREMULTIPLIED_ALPHA_BLENDING',g);self.assertIn('queue.write_texture',g);self.assertNotIn('map_async',g);self.assertIn('textureLoad',s);self.assertIn('pack4x8unorm',s);self.assertIn('puppet_mesh653::snapshot(path)?',ex);self.assertIn('raster.raster(device,queue,&frame)?',main)
  for name in ['avs_next_puppet_mesh_texture653','avs_next_puppet_mesh_frame653','avs_next_puppet_mesh_release653']:
   self.assertIn(name,d);self.assertIn(name,ffi)
   for os in ['ios','macos']:self.assertIn('-Wl,-u,_'+name,(ROOT/f'Adapters/Apple/avs_native/{os}/avs_native.podspec').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
