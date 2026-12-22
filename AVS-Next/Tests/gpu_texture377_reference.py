"""Host reference for texture conversion and scoped ownership; not WGSL/GPU execution."""
from pathlib import Path
import random,struct,unittest
ROOT=Path(__file__).resolve().parents[1]
GPU=(ROOT/'Core/avs_core/src/gpu.rs').read_text()
SHADER=(ROOT/'Core/avs_core/src/gpu_output_texture.wgsl').read_text()
class Texture(unittest.TestCase):
 def test_unorm_reference(self):
  rng=random.Random(377)
  for _ in range(10000):
   word=rng.getrandbits(32);expected=struct.pack('<I',word)
   self.assertEqual(bytes(round(struct.unpack('f',struct.pack('f',((word>>(i*8))&255)/255))[0]*255) for i in range(4)),expected)
 def test_dispatch_and_resize_reference(self):
  rng=random.Random(377);active=None;alloc=0;transfers=0
  for _ in range(10000):
   if rng.randrange(8)==0:active=None;alloc=transfers=0;continue
   w,h=rng.choice([(65,33),(129,71),(768,432),(1920,1080),(4096,4096),(1,1)])
   if active!=(w,h):active=(w,h);alloc+=1
   transfers+=1;self.assertLessEqual(alloc,transfers);self.assertLessEqual(w*h*4,64*1024*1024)
   for d in (w,h):self.assertLessEqual(d,((d+7)//8)*8);self.assertLess(((d+7)//8)*8-d,8)
  for w,h in [(1,1),(7,9),(65,33),(129,71)]:
   indices=[y*w+x for y in range((h+7)//8*8) for x in range((w+7)//8*8) if x<w and y<h];self.assertEqual(indices,list(range(w*h)))
 def test_actual_source_contract(self):
  producer=GPU[GPU.index(' fn texture_frame('):GPU.index('impl Drop for Renderer')];api=GPU[GPU.index('pub fn with_output_texture'):GPU.index('fn render_impl(')];transfer=GPU[GPU.index(' fn transfer(&mut self,device:'):GPU.index('struct Renderer {')]
  for token in ('compose_batched(req,VIDEO_BATCH_LAYERS)?','self.device.limits().max_texture_dimension_2d','output.transfer(device,queue,buffer'):self.assertIn(token,producer)
  for token in ('Rgba8Unorm','STORAGE_BINDING|wgpu::TextureUsages::TEXTURE_BINDING|wgpu::TextureUsages::COPY_SRC','self.active=None','self.allocations+=1','self.transfers+=1'):self.assertIn(token,transfer)
  for block in (producer,transfer,api):
   for forbidden in ('map_async','get_mapped_range','copy_texture_to_buffer','copy_buffer_to_buffer','write_buffer'):self.assertNotIn(forbidden,block)
  self.assertIn('staging:None',GPU);self.assertIn('canvas.staging.get_or_insert_with',GPU);self.assertIn('self.texture_output=None;',GPU)
  self.assertLess(api.index('let validation='),api.index('let result=consume('));self.assertIn('renderer.device.poll(wgpu::Maintain::Wait)',api);self.assertIn('if result.is_err(){*slot=None;}',api)
  self.assertIn('textureDimensions(output_tex)',SHADER);self.assertIn('unpack4x8unorm(source[gid.y * size.x + gid.x])',SHADER);self.assertIn('gid.x >= size.x || gid.y >= size.y',SHADER)
  self.assertIn('output_texture_pixels_reuse_resize_and_errors',GPU);self.assertIn('output_texture_scene_pixels',GPU)
if __name__=='__main__':unittest.main()
