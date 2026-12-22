"""Host reference lifecycle and source wiring checks; not native GPU execution."""
from pathlib import Path
import random, unittest, ast
ROOT=Path(__file__).resolve().parents[1]
def read(p): return (ROOT/p).read_text()
class Slot:
 def __init__(self):self.current=self.pending=None;self.closed=False
 def stage(self,v):
  if self.closed or self.pending is not None:return False
  self.pending=v;return True
 def commit(self,epoch):
  if self.closed or self.pending is None:return False
  if self.pending[0]!=epoch:self.pending=None;return False
  self.current,self.pending=self.pending,None;return True
 def discard(self):self.pending=None
 def close(self):self.closed=True;self.current=self.pending=None
class Tests(unittest.TestCase):
 def test_epoch_and_ownership(self):
  r=random.Random(381)
  for _ in range(1000):
   s=Slot();epoch=0
   for i in range(40):
    op=r.randrange(5)
    if op==0:s.stage((epoch,i))
    elif op==1:epoch+=1
    elif op==2:
     old=s.current
     if s.commit(epoch):self.assertEqual(s.current[0],epoch)
     else:self.assertEqual(s.current,old)
    elif op==3:s.discard()
    else:s.close();self.assertFalse(s.stage((epoch,i)));self.assertFalse(s.commit(epoch));self.assertIsNone(s.current)
 def test_common_preview(self):
  dart=read('Flutter/lib/gpu_frame.dart');bridge=read('Flutter/lib/native_gpu_preview.dart')
  for x in ('_native.stage','epoch!=_transportEpoch','_native.discard','_native.commit','Texture(textureId:','_renderDecoded','_gpuJob(_native.close)'):self.assertIn(x,dart)
  self.assertLess(dart.index('_native.discard'),dart.index('_native.commit'))
  self.assertIn('nativeGpuPreviewSupported',bridge);self.assertIn('AVS_NEXT_WINDOWS_GPU_TEXTURE',read('Adapters/Windows/native_library.dart'));self.assertNotIn('Platform.isLinux',bridge)
 def test_apple_native(self):
  gpu=read('Core/avs_core/src/gpu_metal_preview.rs');plugin=read('Adapters/Apple/avs_native/ios/Classes/AvsPreview381Plugin.m')
  for x in ('BGRA8Unorm','create_texture_from_hal','dispatch_workgroups','device.poll(wgpu::Maintain::Wait)'):self.assertIn(x,gpu)
  for x in ('map_async','get_mapped_range','copy_texture_to_buffer'):self.assertNotIn(x,gpu)
  for x in ('CVPixelBufferRetain(current)','kCVPixelBufferPoolAllocationThresholdKey','CVPixelBufferGetIOSurface','textureFrameAvailable'):self.assertIn(x,plugin)
  self.assertIn('native_surface(index)',read('Core/avs_core/src/gpu.rs'))
 def test_android_windows_and_packaging(self):
  for p in ('Adapters/Android/build_adapter.py','Adapters/Windows/build_adapter.py','Tools/adapter_support.py'):ast.parse(read(p))
  for x in ('attach_gpu_preview381','libavs_gpu_preview381.so'):self.assertIn(x,read('Adapters/Android/build_adapter.py'))
  for x in ('createSurfaceProducer','entry.pending','worker.shutdown()'):self.assertIn(x,read('Adapters/Android/AvsGpuPreview381.kt'))
  for x in ('OpenSharedResource1','GpuSurfaceTexture','UnregisterTexture','release_callback'):self.assertIn(x,read('Adapters/Windows/AvsGpuPreview381.cpp'))
 def test_prediction_jobs(self):
  gpu=read('Core/avs_core/src/gpu.rs');start=gpu[gpu.index('fn start_lookahead'):gpu.index('fn frame(&mut self')]
  for x in ('std::thread::scope','scope.spawn','cancelled.load','h.join()'):self.assertIn(x,start)
  self.assertIn('LOOKAHEAD_JOBS:usize=2',gpu);self.assertIn('LOOKAHEAD_BYTES:u64=16*1024*1024',gpu)
if __name__=='__main__':unittest.main(verbosity=2)
