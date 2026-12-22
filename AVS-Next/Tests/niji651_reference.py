"""Independent RGBA lease/reference and integration checks, not Flutter/Rust execution."""
import unittest,random,json,copy
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Registry:
 def __init__(self):self.serial=0;self.frames={}
 def insert(self,rgba):
  if len(rgba)!=768*432*4 or len(self.frames)>=32:raise ValueError('limit')
  self.serial+=1;self.frames[self.serial]=bytes(rgba);return self.serial
 def release(self,id):self.frames.pop(id,None)
class Tests(unittest.TestCase):
 def test_bound_unique_immutable(self):
  r=Registry();p=bytearray(768*432*4);a=r.insert(p);p[0]=8;b=r.insert(p);self.assertEqual(r.frames[a][0],0);self.assertEqual(r.frames[b][0],8)
  for _ in range(30):r.insert(p)
  with self.assertRaises(ValueError):r.insert(p)
  old=r.frames[a];r.release(a);self.assertGreater(r.insert(p),b);self.assertEqual(old[0],0)
  with self.assertRaises(ValueError):r.insert(b'bad')
 def test_release_on_partial_failure(self):
  r=Registry();leases=[];p=bytes(768*432*4)
  for limit in range(1,33):
   try:
    for _ in range(limit):leases.append(r.insert(p))
    raise ValueError('render cancelled or failed')
   except ValueError:pass
   finally:
    for t in reversed(leases):r.release(t)
    leases.clear()
   self.assertEqual(r.frames,{})
 def test_straight_alpha_reference(self):
  rng=random.Random(651)
  for _ in range(2000):
   rgb=[rng.randrange(256) for _ in range(3)];a=rng.randrange(256);bg=[rng.randrange(256) for _ in range(3)]
   out=[round((s*a+b*(255-a))/255) for s,b in zip(rgb,bg)]
   self.assertTrue(all(0<=x<=255 for x in out))
   if a==0:self.assertEqual(out,bg)
   if a==255:self.assertEqual(out,rgb)
  self.assertEqual([round(x*128/255) for x in [200,100,50]],[100,50,25])
 def test_wiring(self):
  f=(ROOT/'Flutter/lib/puppet_frame647.dart').read_text();r=(ROOT/'Flutter/lib/puppet_raster651.dart').read_text();e=(ROOT/'Flutter/lib/puppet_export649.dart').read_text();c=ROOT/'Core/avs_core/src';g=(c/'gpu.rs').read_text();n=(c/'puppet_raster651.rs').read_text();ex=(c/'puppet_export649.rs').read_text();ffi=(ROOT/'Core/avs_ffi/src/lib.rs').read_text()
  self.assertIn('rawStraightRgba',f);self.assertNotIn('ImageByteFormat.png',f);self.assertNotIn('createTemp',f);self.assertIn('finally{for(final token in leases.reversed)',f)
  self.assertIn('calloc.free(ptr)',r);self.assertIn('await waitConsumed()',e);self.assertIn('await worker',e)
  for name in ['avs_next_puppet_raster_insert','avs_next_puppet_raster_release']:
   self.assertIn(name,r);self.assertIn(name,ffi)
   for os in ['ios','macos']:self.assertIn('-Wl,-u,_'+name,(ROOT/f'Adapters/Apple/avs_native/{os}/avs_native.podspec').read_text())
  self.assertIn('Arc::from(rgba)',n);self.assertIn('LIMIT:usize=32',n);self.assertIn('puppet_raster651::snapshot(&layer.path)?',g);self.assertIn('transient puppet RGBA',g);self.assertIn('duplicate 2D raster token',ex);self.assertNotIn('canonicalize()',ex)
if __name__=='__main__':unittest.main(verbosity=2)
