"""Reference and static wiring only; native Rust/GPU execution is a separate gate."""
import random, unittest, subprocess, shutil, tomllib
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
GPU=(ROOT/'Core/avs_core/src/gpu.rs').read_text()
V=(ROOT/'Core/avs_core/src/gpu_vulkan_shared.rs').read_text()
D=(ROOT/'Core/avs_core/src/gpu_dx12_shared.rs').read_text()
FFI=(ROOT/'Core/avs_ffi/src/gpu_shared.rs').read_text()
HEADER=ROOT/'Core/avs_ffi/include/avs_shared_frame.h'
class Budget:
 def __init__(self):self.live={};self.next=0
 def reserve(self,n):
  if n<=0 or len(self.live)>=3 or sum(self.live.values())+n>128*1024**2:return None
  self.next+=1;self.live[self.next]=n;return self.next
 def close(self,t):self.live.pop(t)
class Tests(unittest.TestCase):
 def test_budget_and_lifetime(self):
  r=random.Random(380);b=Budget()
  for _ in range(20000):
   if b.live and r.randrange(2):b.close(r.choice(list(b.live)))
   else:
    n=r.randint(1,8192)**2*4;old=dict(b.live);t=b.reserve(n)
    if t is None:self.assertEqual(b.live,old)
    else:self.assertEqual(b.live[t],n)
   self.assertLessEqual(len(b.live),3);self.assertLessEqual(sum(b.live.values()),128*1024**2)
 def test_vulkan_native_contract(self):
  for x in ('required_device_extensions','physical_device_features','device_from_raw','create_device_from_hal','get_physical_device_image_format_properties2','MemoryDedicatedAllocateInfo','get_memory_fd','ImportAndroidHardwareBufferInfoANDROID','get_android_hardware_buffer_properties_android','cmd_copy_image','QUEUE_FAMILY_EXTERNAL','QUEUE_FAMILY_FOREIGN_EXT','wait_for_fences','OwnedFd::from_raw_fd','libloading::Library::new','AHardwareBuffer_release'):
   self.assertIn(x,V)
  self.assertLess(V.index('queue.submit'),V.index('scratch.as_hal'))
  self.assertLess(V.index('dev.queue_submit'),V.index('dev.wait_for_fences'))
  self.assertLess(V.index('dev.wait_for_fences'),V.index('.get_memory_fd'))
  self.assertIn('barrier(source,src,dst',V)
  self.assertNotIn('#[link(name="android")]',V)
  self.assertIn('None=>pollster::block_on(adapter.request_device',GPU)
 def test_dx12_contract(self):
  for x in ('CreateCommittedResource','D3D12_HEAP_FLAG_SHARED','D3D12_RESOURCE_FLAG_ALLOW_SIMULTANEOUS_ACCESS','CreateSharedHandle','OwnedHandle::from_raw_handle','texture_from_raw','create_texture_from_hal','GetDeviceRemovedReason','D3D12_RESOURCE_STATE_COMMON'):
   self.assertIn(x,D)
  self.assertLess(D.index('queue.submit'),D.index('device.poll'))
  self.assertLess(D.index('device.poll'),D.index('Ok(SharedDx12Frame'))
  self.assertIn('r.leased_outputs.stats().1!=0',GPU)
  self.assertIn('Renderer::new_for(wgpu::Backends::DX12)',GPU)
 def test_ffi_contract(self):
  for x in ('open','info','native_handle','close'):
   s='avs_next_gpu_shared_'+x;self.assertIn(s,FFI);self.assertIn(s,HEADER.read_text())
  self.assertIn('lease_shared_output_texture',FFI);self.assertIn('Reservation::new(req.bytes()?)',FFI)
  self.assertIn('"cpu_readback":false,"zero_copy":false',FFI)
  self.assertIn('usize::MAX',FFI)
  for s in (V,D,FFI):
   for x in ('map_async','get_mapped_range','copy_texture_to_buffer'):self.assertNotIn(x,s)
  self.assertIn('native_shared_handle_and_expired_lease',GPU)
  c=tomllib.loads((ROOT/'Core/avs_core/Cargo.toml').read_text());self.assertIn('target',c)
  if shutil.which('cc'):subprocess.run(['cc','-x','c','-fsyntax-only',str(HEADER)],check=True)
if __name__=='__main__':unittest.main(verbosity=2)
