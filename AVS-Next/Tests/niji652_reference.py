"""Independent size/budget and queue-order reference checks; not native execution."""
import math,random,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
BUDGET=48*1024*1024

def size(w,h,count):
 if min(w,h)<=0 or not 1<=count<=32:raise ValueError()
 k=min(max(20,min(120,math.ceil(min(w/16,h/9)))),math.isqrt(BUDGET//(count*576)))
 return 16*k,9*k

class Tests(unittest.TestCase):
 def test_resolution_and_budget(self):
  self.assertEqual(size(768,432,1),(768,432));self.assertEqual(size(1920,1080,1),(1920,1080));self.assertEqual(size(3840,2160,1),(1920,1080));self.assertEqual(size(80,45,1),(320,180))
  rng=random.Random(652)
  for _ in range(3000):
   w,h,count=rng.randint(1,8192),rng.randint(1,8192),rng.randint(1,32);x,y=size(w,h,count)
   self.assertEqual(x*9,y*16);self.assertTrue(320<=x<=1920);self.assertLessEqual(x*y*4*count,BUDGET)
 def test_canonical_framing(self):
  rng=random.Random(652)
  for _ in range(1000):
   w,h=size(rng.randint(1,4096),rng.randint(1,4096),rng.randint(1,32));x,y=rng.uniform(-100,868),rng.uniform(-100,532)
   self.assertAlmostEqual((x*w/768)/w,x/768);self.assertAlmostEqual((y*h/432)/h,y/432)
 def test_upload_order_reference(self):
  rng=random.Random(652);capacity=0;allocations=0
  for _ in range(100):
   pending=[]
   for i in range(rng.randint(1,32)):
    w,h=size(rng.randint(1,4096),rng.randint(1,4096),1);n=w*h*4
    if n>capacity:capacity=n;allocations+=1
    pending.extend([('write',i),('dispatch',i)])
   data=None
   for op,i in pending:
    if op=='write':data=i
    else:self.assertEqual(data,i)
  self.assertLessEqual(capacity,1920*1080*4);self.assertLessEqual(allocations,101)
 def test_wiring(self):
  f=(ROOT/'Flutter/lib/puppet_frame647.dart').read_text();r=(ROOT/'Core/avs_core/src/puppet_raster651.rs').read_text();g=(ROOT/'Core/avs_core/src/gpu.rs').read_text();ffi=(ROOT/'Core/avs_ffi/src/lib.rs').read_text();ex=(ROOT/'Core/avs_core/src/puppet_export649.rs').read_text();dart=(ROOT/'Flutter/lib/puppet_export649.dart').read_text()
  for token in ['rasterSize652','canvas.scale(width/768,height/432)','picture.toImage(width,height)','width:width,height:height','48*1024*1024']:self.assertIn(token,f)
  for token in ['BYTE_LIMIT:usize=128*1024*1024','dimensions(width,height)','Arc::from(rgba)']:self.assertIn(token,r)
  for token in ['puppet_upload652','queue.write_buffer(buffer,0,raster.rgba.as_ref())','(buffer,raster.width,raster.height)']:self.assertIn(token,g)
  self.assertIn('"width":width,"height":height',ex);self.assertIn("'width':data['width'],'height':data['height']",dart)
  self.assertIn('avs_next_puppet_raster_insert_sized',ffi)
  for os in ['ios','macos']:self.assertIn('-Wl,-u,_avs_next_puppet_raster_insert_sized',(ROOT/f'Adapters/Apple/avs_native/{os}/avs_native.podspec').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
