"""Reference lifecycle tests and source wiring; does not execute Rust or wgpu."""
import random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
GPU=(ROOT/'Core/avs_core/src/gpu.rs').read_text()
POOL=(ROOT/'Core/avs_core/src/gpu_texture_lease.rs').read_text()
MAX_BYTES=128*1024**2
class Model:
 def __init__(self): self.slots=[];self.seq=0;self.generation=1
 def reserve(self,wh):
  size=wh[0]*wh[1]*4
  if not 0<size<=MAX_BYTES:return None
  entry=next((s for s in self.slots if not s['refs'] and s['wh']==wh),None)
  if entry is None:
   live=[s for s in self.slots if s['refs']]
   if len(live)>=3 or sum(s['size'] for s in live)+size>MAX_BYTES:return None
   self.slots=live;entry=dict(wh=wh,size=size);self.slots.append(entry)
  self.seq+=1;token=(self.generation,self.seq);entry.update(token=token,refs=1,pixels=self.seq);return token
 def find(self,t):return next((s for s in self.slots if s['refs'] and s['token']==t),None)
 def trim(self):self.slots=[s for s in self.slots if s['refs']]
 def reset(self):self.slots=[];self.generation+=1
class Tests(unittest.TestCase):
 def test_pool_lifecycle_random(self):
  r=random.Random(378);m=Model();owners=[];old=[]
  for _ in range(20000):
   action=r.randrange(8);pinned={s['token']:s['pixels'] for s in m.slots if s['refs']}
   if action<4:
    t=m.reserve(r.choice([(1,1),(65,33),(1920,1080),(3840,2160),(4096,4096)]))
    if t:owners.append(t)
   elif action==4 and owners:
    t=r.choice(owners);s=m.find(t)
    if s:s['refs']+=1;owners.append(t)
   elif action==5 and owners:
    t=owners.pop(r.randrange(len(owners)));s=m.find(t)
    if s:s['refs']-=1
   elif action==6:m.trim()
   elif action==7 and r.randrange(10)==0:
    old.extend(owners);owners=[];m.reset();pinned={}
   self.assertLessEqual(len(m.slots),3);self.assertLessEqual(sum(s['size'] for s in m.slots),MAX_BYTES)
   for t,pixels in pinned.items():
    if t in owners:self.assertEqual(m.find(t)['pixels'],pixels)
   if old:self.assertIsNone(m.find(old[-1]))
   for s in m.slots:self.assertEqual(s['refs'],owners.count(s['token']))
 def test_budget_and_backpressure(self):
  m=Model();a=m.reserve((4096,4096));b=m.reserve((4096,4096));self.assertIsNone(m.reserve((1,1)));self.assertEqual(m.find(a)['pixels'],1);m.find(a)['refs']=0;c=m.reserve((128,128));self.assertIsNotNone(c);self.assertIsNotNone(m.find(b));self.assertIsNone(m.find(a));self.assertEqual(len(m.slots),2)
 def test_source_wiring(self):
  for token in ('MAX_SLOTS: usize = 3','MAX_BYTES: u64 = 128 * 1024 * 1024','s.owner.strong_count()==0','s.owner.ptr_eq(&weak)','MAX_BYTES-cost','self.trim_idle()'):self.assertIn(token,POOL)
  producer=GPU[GPU.index(' fn texture_lease_frame('):GPU.index('impl Drop for Renderer')]
  api=GPU[GPU.index('pub fn lease_output_texture('):GPU.index('fn render_impl(')]
  self.assertLess(producer.index('leased_outputs.reserve'),producer.index('compose_batched'));self.assertIn('ok_or(TextureLeaseError::Busy)',producer)
  self.assertIn('if matches!(&result,Err(TextureLeaseError::Failed(_))){*slot=None;}',api)
  self.assertIn('renderer.device.poll(wgpu::Maintain::Wait)',api);self.assertIn('renderer.generation!=lease.info.generation',api);self.assertIn('leased_outputs.find(&lease.owner)',api)
  self.assertIn('self.texture_output=None;self.leased_outputs.trim_idle();',GPU)
  self.assertIn('lease_pins_pixels_across_frames_resize_cpu_and_reset',GPU)
  for s in (producer,api):
   for forbidden in ('map_async','get_mapped_range','copy_texture_to_buffer'):self.assertNotIn(forbidden,s)
if __name__=='__main__':unittest.main()
