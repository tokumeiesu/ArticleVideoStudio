//! Linux opaque-FD / Android AHardwareBuffer native sharing. One-shot GPU copy,
//! no CPU mapping. External receivers must acquire queue-family ownership.
use ash::vk;
use std::ffi::CStr;
#[cfg(target_os="android")]use std::ptr;
use super::{with_leased_output_texture,GpuTextureLease,TextureFrameInfo};
#[cfg(target_os="linux")]
use std::os::fd::{FromRawFd,OwnedFd};
#[cfg(target_os="linux")]
const HANDLE:vk::ExternalMemoryHandleTypeFlags=vk::ExternalMemoryHandleTypeFlags::OPAQUE_FD;
#[cfg(target_os="android")]
const HANDLE:vk::ExternalMemoryHandleTypeFlags=vk::ExternalMemoryHandleTypeFlags::ANDROID_HARDWARE_BUFFER_ANDROID;
#[cfg(target_os="linux")]
const EXTERNAL_FAMILY:u32=vk::QUEUE_FAMILY_EXTERNAL;
#[cfg(target_os="android")]
const EXTERNAL_FAMILY:u32=vk::QUEUE_FAMILY_FOREIGN_EXT;
const FORMAT:vk::Format=vk::Format::R8G8B8A8_UNORM;
fn usage()->vk::ImageUsageFlags{vk::ImageUsageFlags::TRANSFER_DST|vk::ImageUsageFlags::SAMPLED|vk::ImageUsageFlags::COLOR_ATTACHMENT}
#[cfg(target_os="linux")]
fn extensions()->Vec<&'static CStr>{vec![vk::KhrExternalMemoryFdFn::name()]}
#[cfg(target_os="android")]
fn extensions()->Vec<&'static CStr>{vec![vk::AndroidExternalMemoryAndroidHardwareBufferFn::name(),vk::ExtQueueFamilyForeignFn::name()]}

/// Try a normal wgpu-compatible logical device plus optional sharing extensions.
/// Requires Vulkan 1.1+ (Android AHB also needs sampler-ycbcr extension or 1.1 core).
/// Failure is deliberately nonfatal; renderer uses its original request_device.
pub(super) fn request_device(adapter:&wgpu::Adapter,desc:&wgpu::DeviceDescriptor<'_>)->Option<(wgpu::Device,wgpu::Queue)>{
 let open=unsafe{adapter.as_hal::<wgpu::hal::api::Vulkan,_,_>(|hal|{
  let hal=hal?;let shared=hal.shared_instance();let instance=shared.raw_instance();let physical=hal.raw_physical_device();
  if shared.instance_api_version()<vk::API_VERSION_1_1||instance.get_physical_device_properties(physical).api_version<vk::API_VERSION_1_1{return None}
  let available=instance.enumerate_device_extension_properties(physical).ok()?;
  let mut enabled=hal.required_device_extensions(desc.required_features);
  for name in extensions(){if !available.iter().any(|e|CStr::from_ptr(e.extension_name.as_ptr())==name){return None}if !enabled.contains(&name){enabled.push(name)}}
  let mut features=hal.physical_device_features(&enabled,desc.required_features);
  // Same queue selection as wgpu-hal 0.19.4; refuse rather than guess on an unusual adapter.
  let families=instance.get_physical_device_queue_family_properties(physical);
  if !families.first().is_some_and(|f|f.queue_count>0&&f.queue_flags.contains(vk::QueueFlags::GRAPHICS|vk::QueueFlags::COMPUTE)){return None}
  let priorities=[1.0];let queues=[vk::DeviceQueueCreateInfo::builder().queue_family_index(0).queue_priorities(&priorities).build()];
  let names:Vec<_>=enabled.iter().map(|n|n.as_ptr()).collect();
  let create=features.add_to_device_create_builder(vk::DeviceCreateInfo::builder().queue_create_infos(&queues).enabled_extension_names(&names));
  let raw=instance.create_device(physical,&create,None).ok()?;
  hal.device_from_raw(raw,true,&enabled,desc.required_features,0,0).ok()
 })}?;
 unsafe{adapter.create_device_from_hal::<wgpu::hal::api::Vulkan>(open,desc,None)}.ok()
}

#[cfg(target_os="android")]
mod ahb{
 use super::*;
 #[repr(C)]struct Desc{width:u32,height:u32,layers:u32,format:u32,usage:u64,stride:u32,rfu0:u32,rfu1:u64}
 // Android API 24 remains supported for all existing CPU/GPU routes. AHB
 // symbols (API 26+) are resolved lazily; never add an ELF relocation to them.
 type Allocate=unsafe extern "C" fn(*const Desc,*mut *mut vk::AHardwareBuffer)->i32;
 type Release=unsafe extern "C" fn(*mut vk::AHardwareBuffer);
 struct Api{_library:libloading::Library,allocate:Allocate,release:Release}
 static API:std::sync::OnceLock<Option<Api>>=std::sync::OnceLock::new();
 fn api()->Option<&'static Api>{API.get_or_init(||unsafe{let library=libloading::Library::new("libandroid.so").ok()?;let allocate=*library.get::<Allocate>(b"AHardwareBuffer_allocate\0").ok()?;let release=*library.get::<Release>(b"AHardwareBuffer_release\0").ok()?;Some(Api{_library:library,allocate,release})}).as_ref()}
 pub struct Buffer{ptr:*mut vk::AHardwareBuffer,release:Release}
 impl Buffer{
  pub(super) fn new(w:u32,h:u32)->Result<Self,String>{let api=api().ok_or("AHardwareBuffer requires Android API 26+")?;let d=Desc{width:w,height:h,layers:1,format:1,usage:(1<<8)|(1<<9),stride:0,rfu0:0,rfu1:0};let mut p=ptr::null_mut();let r=unsafe{(api.allocate)(&d,&mut p)};if r!=0||p.is_null(){Err(format!("AHardwareBuffer_allocate: {r}"))}else{Ok(Self{ptr:p,release:api.release})}}
  pub fn as_ptr(&self)->*mut vk::AHardwareBuffer{self.ptr}
 }
 impl Drop for Buffer{fn drop(&mut self){unsafe{(self.release)(self.ptr)}}}
}
#[cfg(target_os="android")]pub use ahb::Buffer as HardwareBuffer;
#[cfg(target_os="linux")]
pub struct SharedVulkanFrame{pub fd:OwnedFd,pub info:TextureFrameInfo,pub allocation_size:u64,pub memory_type_index:u32,pub device_uuid:[u8;16],pub driver_uuid:[u8;16]}
#[cfg(target_os="android")]
pub struct SharedVulkanFrame{pub buffer:HardwareBuffer,pub info:TextureFrameInfo}

/// New external allocation for each call. Consumer owns the handle, must acquire
/// external/foreign ownership in GENERAL layout and finish use before release.
/// Linux OPAQUE_FD is not DMA-BUF: same Vulkan driver/device UUID and identical
/// image creation parameters are required. Android buffer has its own retained ref.
pub fn export(lease:&GpuTextureLease)->Result<SharedVulkanFrame,String>{
 with_leased_output_texture(lease,|device,queue,source,info|{
  let result=copy(device,queue,source,info);
  if let Err(e)=&result{if e.contains("ERROR_DEVICE_LOST")||e.contains("scratch validation"){return Err(e.clone())}}Ok(result)
 })?
}
fn copy(device:&wgpu::Device,queue:&wgpu::Queue,source:&wgpu::Texture,info:TextureFrameInfo)->Result<SharedVulkanFrame,String>{
 let supported=unsafe{device.as_hal::<wgpu::hal::api::Vulkan,_,_>(|h|h.is_some_and(|h|extensions().iter().all(|n|h.enabled_device_extensions().contains(n))))}.unwrap_or(false);
 if !supported{return Err("Vulkan external memory extensions not enabled".into())}
 // A private scratch copy makes the tracked Vulkan layout deterministic even
 // if other lease consumers previously used the source in a different layout.
 let size=wgpu::Extent3d{width:info.width,height:info.height,depth_or_array_layers:1};
 device.push_error_scope(wgpu::ErrorFilter::Validation);
 let scratch=device.create_texture(&wgpu::TextureDescriptor{label:Some("AVS external staging GPU-only"),size,mip_level_count:1,sample_count:1,dimension:wgpu::TextureDimension::D2,format:wgpu::TextureFormat::Rgba8Unorm,usage:wgpu::TextureUsages::COPY_SRC|wgpu::TextureUsages::COPY_DST,view_formats:&[]});
 let mut encoder=device.create_command_encoder(&Default::default());encoder.copy_texture_to_texture(source.as_image_copy(),scratch.as_image_copy(),size);queue.submit(Some(encoder.finish()));device.poll(wgpu::Maintain::Wait);
 if let Some(e)=pollster::block_on(device.pop_error_scope()){return Err(format!("Vulkan scratch validation: {e}"))}
 let mut image=vk::Image::null();unsafe{scratch.as_hal::<wgpu::hal::api::Vulkan,_>(|h|{if let Some(h)=h{image=h.raw_handle()}})};
 if image==vk::Image::null(){return Err("missing Vulkan scratch image".into())}
 unsafe{device.as_hal::<wgpu::hal::api::Vulkan,_,_>(|hal|match hal{Some(h)=>native_copy(h,image,info),None=>Err("not Vulkan".into())})}.ok_or("missing Vulkan device")?
}

// All resources below are scoped to the renderer callback, which serializes its
// queue; no Vulkan device pointer can escape or survive renderer reset.
struct Native<'a>{dev:&'a ash::Device,image:vk::Image,memory:vk::DeviceMemory,pool:vk::CommandPool,fence:vk::Fence}
impl Drop for Native<'_>{fn drop(&mut self){unsafe{if self.fence!=vk::Fence::null(){self.dev.destroy_fence(self.fence,None)}if self.pool!=vk::CommandPool::null(){self.dev.destroy_command_pool(self.pool,None)}if self.image!=vk::Image::null(){self.dev.destroy_image(self.image,None)}if self.memory!=vk::DeviceMemory::null(){self.dev.free_memory(self.memory,None)}}}}
fn err(e:vk::Result)->String{format!("Vulkan external frame: {e:?}")}
unsafe fn native_copy(hal:&wgpu::hal::vulkan::Device,source:vk::Image,info:TextureFrameInfo)->Result<SharedVulkanFrame,String>{
 let dev=hal.raw_device();let instance=hal.shared_instance().raw_instance();let physical=hal.raw_physical_device();let family=hal.queue_family_index();let queue=hal.raw_queue();
 let extent=vk::Extent3D{width:info.width,height:info.height,depth:1};
 let mut external=vk::PhysicalDeviceExternalImageFormatInfo::builder().handle_type(HANDLE);
 let query=vk::PhysicalDeviceImageFormatInfo2::builder().format(FORMAT).ty(vk::ImageType::TYPE_2D).tiling(vk::ImageTiling::OPTIMAL).usage(usage()).push_next(&mut external);
 let mut ext_props=vk::ExternalImageFormatProperties::default();let mut props=vk::ImageFormatProperties2::builder().push_next(&mut ext_props);
 instance.get_physical_device_image_format_properties2(physical,&query,&mut props).map_err(err)?;
 let max=props.image_format_properties.max_extent;
 #[cfg(target_os="linux")]let required=vk::ExternalMemoryFeatureFlags::EXPORTABLE|vk::ExternalMemoryFeatureFlags::IMPORTABLE;
 #[cfg(target_os="android")]let required=vk::ExternalMemoryFeatureFlags::IMPORTABLE;
 if !ext_props.external_memory_properties.external_memory_features.contains(required)||!ext_props.external_memory_properties.compatible_handle_types.contains(HANDLE)||extent.width>max.width||extent.height>max.height{return Err("external RGBA8 image unsupported".into())}
 let mut n=Native{dev,image:vk::Image::null(),memory:vk::DeviceMemory::null(),pool:vk::CommandPool::null(),fence:vk::Fence::null()};
 let mut external=vk::ExternalMemoryImageCreateInfo::builder().handle_types(HANDLE);
 let create=vk::ImageCreateInfo::builder().image_type(vk::ImageType::TYPE_2D).format(FORMAT).extent(extent).mip_levels(1).array_layers(1).samples(vk::SampleCountFlags::TYPE_1).tiling(vk::ImageTiling::OPTIMAL).usage(usage()).sharing_mode(vk::SharingMode::EXCLUSIVE).initial_layout(vk::ImageLayout::UNDEFINED).push_next(&mut external);
 n.image=dev.create_image(&create,None).map_err(err)?;
 #[cfg(target_os="linux")]let (allocation_size,bits)={let r=dev.get_image_memory_requirements(n.image);(r.size,r.memory_type_bits)};
 #[cfg(target_os="android")]let buffer=HardwareBuffer::new(info.width,info.height)?;
 #[cfg(target_os="android")]let (allocation_size,bits)={
  let f=vk::AndroidExternalMemoryAndroidHardwareBufferFn::load(|name|std::mem::transmute(instance.get_device_proc_addr(dev.handle(),name.as_ptr())));
  let mut format=vk::AndroidHardwareBufferFormatPropertiesANDROID::default();let mut p=vk::AndroidHardwareBufferPropertiesANDROID::builder().push_next(&mut format).build();
  let r=(f.get_android_hardware_buffer_properties_android)(dev.handle(),buffer.as_ptr(),&mut p);if r!=vk::Result::SUCCESS{return Err(err(r))}if format.format!=FORMAT{return Err("AHardwareBuffer format mismatch".into())}(p.allocation_size,p.memory_type_bits)
 };
 let memory_props=instance.get_physical_device_memory_properties(physical);
 let memory_type_index=(0..memory_props.memory_type_count).find(|&i|bits&(1u32<<i)!=0&&memory_props.memory_types[i as usize].property_flags.contains(vk::MemoryPropertyFlags::DEVICE_LOCAL)).ok_or("no compatible device-local external memory")?;
 let mut dedicated=vk::MemoryDedicatedAllocateInfo::builder().image(n.image);
 #[cfg(target_os="linux")]let mut handle_info=vk::ExportMemoryAllocateInfo::builder().handle_types(HANDLE);
 #[cfg(target_os="android")]let mut handle_info=vk::ImportAndroidHardwareBufferInfoANDROID::builder().buffer(buffer.as_ptr());
 let allocate=vk::MemoryAllocateInfo::builder().allocation_size(allocation_size).memory_type_index(memory_type_index).push_next(&mut dedicated).push_next(&mut handle_info);
 n.memory=dev.allocate_memory(&allocate,None).map_err(err)?;dev.bind_image_memory(n.image,n.memory,0).map_err(err)?;
 n.pool=dev.create_command_pool(&vk::CommandPoolCreateInfo::builder().queue_family_index(family).flags(vk::CommandPoolCreateFlags::TRANSIENT),None).map_err(err)?;
 let cmd=dev.allocate_command_buffers(&vk::CommandBufferAllocateInfo::builder().command_pool(n.pool).level(vk::CommandBufferLevel::PRIMARY).command_buffer_count(1)).map_err(err)?[0];
 n.fence=dev.create_fence(&vk::FenceCreateInfo::default(),None).map_err(err)?;
 dev.begin_command_buffer(cmd,&vk::CommandBufferBeginInfo::builder().flags(vk::CommandBufferUsageFlags::ONE_TIME_SUBMIT)).map_err(err)?;
 let range=vk::ImageSubresourceRange{aspect_mask:vk::ImageAspectFlags::COLOR,base_mip_level:0,level_count:1,base_array_layer:0,layer_count:1};
 let barrier=|image,old,new,src,dst,sf,df|vk::ImageMemoryBarrier::builder().image(image).subresource_range(range).old_layout(old).new_layout(new).src_access_mask(src).dst_access_mask(dst).src_queue_family_index(sf).dst_queue_family_index(df).build();
 let ignored=vk::QUEUE_FAMILY_IGNORED;let write=vk::AccessFlags::TRANSFER_WRITE;let read=vk::AccessFlags::TRANSFER_READ;let none=vk::AccessFlags::empty();let transfer=vk::PipelineStageFlags::TRANSFER;
 let dst=vk::ImageLayout::TRANSFER_DST_OPTIMAL;let src=vk::ImageLayout::TRANSFER_SRC_OPTIMAL;
 #[cfg(target_os="linux")]let (initial_family,local_family)=(ignored,ignored);
 #[cfg(target_os="android")]let (initial_family,local_family)=(EXTERNAL_FAMILY,family);
 dev.cmd_pipeline_barrier(cmd,transfer|vk::PipelineStageFlags::TOP_OF_PIPE,transfer,vk::DependencyFlags::empty(),&[],&[],&[barrier(source,dst,src,write,read,ignored,ignored),barrier(n.image,vk::ImageLayout::UNDEFINED,dst,none,write,initial_family,local_family)]);
 let layers=vk::ImageSubresourceLayers{aspect_mask:vk::ImageAspectFlags::COLOR,mip_level:0,base_array_layer:0,layer_count:1};
 dev.cmd_copy_image(cmd,source,src,n.image,dst,&[vk::ImageCopy{src_subresource:layers,dst_subresource:layers,extent,..Default::default()}]);
 // Restore the scratch image to wgpu's tracked layout; publish the external
 // allocation in GENERAL with explicit release ownership, never while in use.
 dev.cmd_pipeline_barrier(cmd,transfer,transfer|vk::PipelineStageFlags::BOTTOM_OF_PIPE,vk::DependencyFlags::empty(),&[],&[],&[barrier(source,src,dst,read,write,ignored,ignored),barrier(n.image,dst,vk::ImageLayout::GENERAL,write,none,family,EXTERNAL_FAMILY)]);
 dev.end_command_buffer(cmd).map_err(err)?;
 let cmds=[cmd];dev.queue_submit(queue,&[vk::SubmitInfo::builder().command_buffers(&cmds).build()],n.fence).map_err(err)?;
 // Infinite fence wait: only device loss should fail; never publish on failure.
 dev.wait_for_fences(&[n.fence],true,u64::MAX).map_err(err)?;
 #[cfg(target_os="linux")]{
  let fd=ash::extensions::khr::ExternalMemoryFd::new(instance,dev).get_memory_fd(&vk::MemoryGetFdInfoKHR::builder().memory(n.memory).handle_type(HANDLE)).map_err(err)?;
  if fd<0{return Err("invalid exported fd".into())}let fd=OwnedFd::from_raw_fd(fd);
  let mut ids=vk::PhysicalDeviceIDProperties::default();let mut props=vk::PhysicalDeviceProperties2::builder().push_next(&mut ids);instance.get_physical_device_properties2(physical,&mut props);
  Ok(SharedVulkanFrame{fd,info,allocation_size,memory_type_index,device_uuid:ids.device_uuid,driver_uuid:ids.driver_uuid})
 }
 #[cfg(target_os="android")]{Ok(SharedVulkanFrame{buffer,info})}
}
