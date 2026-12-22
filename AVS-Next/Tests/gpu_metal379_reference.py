"""Host reference admission model and source wiring; not a Metal execution test."""
import random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
SRC=(ROOT/'Core/avs_core/src/gpu_metal_shared.rs').read_text()
GPU=(ROOT/'Core/avs_core/src/gpu.rs').read_text()
CARGO=(ROOT/'Core/avs_core/Cargo.toml').read_text()
def accept(frame,d):
 return d['wh']==frame and d['rgba'] and d['d2'] and d['mips']==d['layers']==d['samples']==d['depth']==1 and not d['fb'] and not d['view'] and d['shared'] and d['surface'] and d['plane']==0 and d['device']
class Tests(unittest.TestCase):
 def test_admission_reference(self):
  r=random.Random(379)
  for _ in range(10000):
   wh=(r.randint(1,4096),r.randint(1,4096))
   d=dict(wh=wh,rgba=True,d2=True,mips=1,layers=1,samples=1,depth=1,fb=False,view=False,shared=True,surface=True,plane=0,device=True)
   self.assertTrue(accept(wh,d))
   key=r.choice(list(d));d[key]=((wh[0]+1,wh[1]) if key=='wh' else not d[key] if isinstance(d[key],bool) else d[key]+1)
   self.assertFalse(accept(wh,d))
 def test_source_contract(self):
  self.assertIn('#[cfg(any(target_os="macos",target_os="ios"))]\n#[path="gpu_metal_shared.rs"] pub mod metal_shared;',GPU)
  self.assertIn('metal = "=0.27.0"',CARGO)
  self.assertIn('pub unsafe fn copy_lease_to_iosurface',SRC)
  self.assertIn('h.raw_device().lock().as_ptr()==target.device().as_ptr()',SRC)
  self.assertIn('target.to_owned()',SRC)
  self.assertIn('surface.is_null()||plane!=0',SRC)
  for field in ('width()','height()','pixel_format()','texture_type()','mipmap_level_count()','array_length()','sample_count()','depth()','framebuffer_only()','parent_texture()','storage_mode()'):
   self.assertIn('target.'+field,SRC)
  prod=SRC.split('#[cfg(test)]')[0]
  for word in ('map_async','get_mapped_range','copy_texture_to_buffer','get_bytes(','replace_region('):self.assertNotIn(word,prod)
  self.assertLess(prod.index('device.as_hal',prod.index('unsafe fn copy_native')),prod.index('device.create_texture_from_hal'))
  self.assertLess(prod.index('queue.submit'),prod.index('device.poll'));self.assertLess(prod.index('device.poll'),prod.index('drop(destination)'))
  self.assertIn('Ok(unsafe{copy_native',prod)
  self.assertIn('iosurface_copy_pixels_and_reject_non_surface',SRC)
if __name__=='__main__':unittest.main()
