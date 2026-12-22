"""Host reference: bounded inactive canvas model and source wiring; not native GPU execution."""
import random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
CAP=16*1024*1024
def size(wh):return wh[0]*wh[1]*8
class Pool:
 def __init__(self):self.active=None;self.idle=[];self.alloc=0;self.reuse=0
 def use(self,wh):
  if wh==self.active:return
  if wh in self.idle:self.idle.remove(wh);self.reuse+=1
  else:self.alloc+=1
  if self.active and size(self.active)<=CAP:self.idle.append(self.active)
  self.active=wh
  while len(self.idle)>2 or sum(map(size,self.idle))>CAP:self.idle.pop(0)
class Transfer(unittest.TestCase):
 def test_adaptive_reuse(self):
  p=Pool();dims=[(768,432),(576,324),(384,216)]
  for _ in range(100):
   for d in dims:p.use(d)
  self.assertEqual((p.alloc,p.reuse),(3,297))
 def test_budget(self):
  p=Pool();rng=random.Random(338)
  for _ in range(10000):
   d=(rng.randrange(1,4097),rng.randrange(1,4097));p.use(d)
   self.assertEqual(p.active,d);self.assertNotIn(d,p.idle);self.assertLessEqual(len(p.idle),2);self.assertLessEqual(sum(map(size,p.idle)),CAP);self.assertEqual(len(set(p.idle)),len(p.idle))
  p.use((4096,4096));p.use((768,432));self.assertNotIn((4096,4096),p.idle)
 def test_wiring(self):
  gpu=(ROOT/'Core/avs_core/src/gpu.rs').read_text();ffi=(ROOT/'Core/avs_ffi/src/lib.rs').read_text();dart=(ROOT/'Flutter/lib/core.dart').read_text()
  for token in ('render_impl(req,out,predict,false)','render_impl(req,out,predict,true)','renderer.frame(req,out)','if !private{out.copy_from_slice(&pixels)','IDLE_CANVAS_BYTES:u64=16*1024*1024','IDLE_CANVAS_COUNT:usize=2','self.idle_canvases.remove(0)','self.canvas_reuses+=1','renderer.device.pop_error_scope()'):self.assertIn(token,gpu)
  self.assertIn('gpu_frame_impl(request,out,capacity,false)',ffi);self.assertIn('gpu_frame_impl(request,out,capacity,true)',ffi);self.assertIn('if r.bytes()?!=capacity as usize',ffi)
  self.assertIn("('avs_next_gpu_frame_private')",dart);self.assertIn('calloc<Uint8>(count)',dart);self.assertLess(dart.index("if(result['ok']!=true)throw StateError",dart.index('Json renderGpuFrame')),dart.index('Uint8List.fromList(buffer.asTypedList(count))'));self.assertIn('calloc.free(buffer)',dart)
  for f in ('include/avs_ffi.h','ios/avs_native.podspec','macos/avs_native.podspec'):self.assertIn('avs_next_gpu_frame_private',(ROOT/'Adapters/Apple/avs_native'/f).read_text())
if __name__=='__main__':unittest.main()
