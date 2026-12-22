//! One-shot, GPU-only export of a shared D3D12 committed RGBA texture.
//! No CPU pixel readback. The receiver owns the returned NT handle.
use super::{with_leased_output_texture,GpuTextureLease,TextureFrameInfo};
use std::{os::windows::io::{FromRawHandle,OwnedHandle},ptr};
use winapi::{Interface,shared::{dxgiformat::DXGI_FORMAT_R8G8B8A8_UNORM,dxgitype::DXGI_SAMPLE_DESC},um::{d3d12::*,winnt::GENERIC_ALL}};

pub(super) fn adapter_luid(adapter:&wgpu::Adapter)->Option<[u32;2]>{
 unsafe{adapter.as_hal::<wgpu::hal::api::Dx12,_,_>(|hal|{
  let hal=hal?;let mut desc=std::mem::zeroed();
  if hal.raw_adapter().unwrap_adapter2().GetDesc2(&mut desc)<0{return None}
  Some([desc.AdapterLuid.LowPart,desc.AdapterLuid.HighPart as u32])
 })}
}
pub struct SharedDx12Frame { pub handle:OwnedHandle, pub info:TextureFrameInfo, pub adapter_luid:[u32;2] }
/// New allocation per call. Receiver must open on the same adapter, and retain
/// its own resource through its last GPU operation. No implicit cross-adapter support.
pub fn export(lease:&GpuTextureLease)->Result<SharedDx12Frame,String>{
 with_leased_output_texture(lease,|device,queue,source,info|{
  let result=copy(device,queue,source,info);
  if let Err(e)=&result{if e.contains("device removed"){return Err(e.clone())}}Ok(result)
 })?
}
fn copy(device:&wgpu::Device,queue:&wgpu::Queue,source:&wgpu::Texture,info:TextureFrameInfo)->Result<SharedDx12Frame,String>{
 let native=unsafe{device.as_hal::<wgpu::hal::api::Dx12,_,_>(|hal|hal.map(|h|h.raw_device().clone()))}.flatten().ok_or("renderer is not D3D12")?;
 let size=wgpu::Extent3d{width:info.width,height:info.height,depth_or_array_layers:1};
 let mut resource=d3d12::Resource::null();
 let heap=D3D12_HEAP_PROPERTIES{Type:D3D12_HEAP_TYPE_DEFAULT,CPUPageProperty:D3D12_CPU_PAGE_PROPERTY_UNKNOWN,MemoryPoolPreference:D3D12_MEMORY_POOL_UNKNOWN,CreationNodeMask:1,VisibleNodeMask:1};
 let raw_desc=D3D12_RESOURCE_DESC{Dimension:D3D12_RESOURCE_DIMENSION_TEXTURE2D,Alignment:0,Width:info.width as u64,Height:info.height,DepthOrArraySize:1,MipLevels:1,Format:DXGI_FORMAT_R8G8B8A8_UNORM,SampleDesc:DXGI_SAMPLE_DESC{Count:1,Quality:0},Layout:D3D12_TEXTURE_LAYOUT_UNKNOWN,Flags:D3D12_RESOURCE_FLAG_ALLOW_SIMULTANEOUS_ACCESS|D3D12_RESOURCE_FLAG_ALLOW_RENDER_TARGET};
 // Render-target-capable shared texture is required by the D3D11 consumer.
 // The committed allocation is zero-initialized, in COMMON, and shareable.
 let hr=unsafe{native.CreateCommittedResource(&heap,D3D12_HEAP_FLAG_SHARED,&raw_desc,D3D12_RESOURCE_STATE_COMMON,ptr::null(),&ID3D12Resource::uuidof(),resource.mut_void())};
 if hr<0||resource.is_null(){return Err(format!("CreateCommittedResource shared: {hr:#x}"))}
 let mut handle=ptr::null_mut();
 let hr=unsafe{native.CreateSharedHandle(resource.as_ptr() as *mut ID3D12DeviceChild,ptr::null(),GENERIC_ALL,ptr::null(),&mut handle)};
 if hr<0||handle.is_null(){return Err(format!("CreateSharedHandle: {hr:#x}"))}
 let handle=unsafe{OwnedHandle::from_raw_handle(handle.cast())};
 let desc=wgpu::TextureDescriptor{label:Some("AVS shared D3D12 RGBA"),size,mip_level_count:1,sample_count:1,dimension:wgpu::TextureDimension::D2,format:wgpu::TextureFormat::Rgba8Unorm,usage:wgpu::TextureUsages::COPY_DST,view_formats:&[]};
 let hal=unsafe{wgpu::hal::dx12::Device::texture_from_raw(resource.clone(),desc.format,desc.dimension,size,1,1)};
 let target=unsafe{device.create_texture_from_hal::<wgpu::hal::api::Dx12>(hal,&desc)};
 let mut encoder=device.create_command_encoder(&Default::default());
 encoder.copy_texture_to_texture(source.as_image_copy(),target.as_image_copy(),size);
 queue.submit(Some(encoder.finish()));device.poll(wgpu::Maintain::Wait);
 // ALLOW_SIMULTANEOUS_ACCESS decays to COMMON after completed ExecuteCommandLists.
 drop(target);
 let removed=unsafe{native.GetDeviceRemovedReason()};if removed<0{return Err(format!("D3D12 device removed: {removed:#x}"))}
 let luid=unsafe{native.GetAdapterLuid()};
 Ok(SharedDx12Frame{handle,info,adapter_luid:[luid.LowPart,luid.HighPart as u32]})
}
