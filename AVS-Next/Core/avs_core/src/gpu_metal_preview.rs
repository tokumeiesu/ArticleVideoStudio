//! Apple Flutter surface output and native decoded BGRA input. GPU conversion
//! preserves logical RGBA, independently of the physical byte order of BGRA.
use super::{GpuTextureLease,with_apple_preview_output,metal_shared};
use metal::foreign_types::{ForeignType,ForeignTypeRef};
use objc::{msg_send,sel,sel_impl};
use std::ffi::c_void;

unsafe fn surface_texture(device:&metal::DeviceRef,surface:*mut c_void,w:u32,h:u32,usage:metal::MTLTextureUsage)->Result<metal::Texture,String>{
 if surface.is_null()||w==0||h==0{return Err("invalid BGRA IOSurface".into())}
 let desc=metal::TextureDescriptor::new();desc.set_texture_type(metal::MTLTextureType::D2);desc.set_pixel_format(metal::MTLPixelFormat::BGRA8Unorm);desc.set_width(w as u64);desc.set_height(h as u64);desc.set_storage_mode(metal::MTLStorageMode::Shared);desc.set_usage(usage);
 let raw:*mut metal::MTLTexture=msg_send![device.as_ptr(),newTextureWithDescriptor:desc.as_ptr() iosurface:surface plane:0u64];
 if raw.is_null(){return Err("Metal BGRA IOSurface import failed".into())}Ok(metal::Texture::from_ptr(raw))
}
unsafe fn import(device:&wgpu::Device,raw:metal::Texture,w:u32,h:u32,usage:wgpu::TextureUsages)->wgpu::Texture{
 let format=wgpu::TextureFormat::Bgra8Unorm;
 let hal=wgpu::hal::metal::Device::texture_from_raw(raw,format,metal::MTLTextureType::D2,1,1,wgpu::hal::CopyExtent{width:w,height:h,depth:1});
 device.create_texture_from_hal::<wgpu::hal::api::Metal>(hal,&wgpu::TextureDescriptor{label:Some("AVS BGRA IOSurface"),size:wgpu::Extent3d{width:w,height:h,depth_or_array_layers:1},mip_level_count:1,sample_count:1,dimension:wgpu::TextureDimension::D2,format,usage,view_formats:&[]})
}
/// Trusted caller supplies a fresh, retained BGRA IOSurface of exact dimensions.
/// GPU completion is guaranteed before returning; no pixel mapping.
pub unsafe fn present(lease:&GpuTextureLease,surface:*mut c_void)->Result<(),String>{
 let dev=metal_shared::metal_device_for_lease(lease)?;let info=lease.info();
 let native=surface_texture(&dev,surface,info.width,info.height,metal::MTLTextureUsage::RenderTarget)?;
 with_apple_preview_output(lease,|device,queue,pipeline_slot,source,i|{
  let target=unsafe{import(device,native,i.width,i.height,wgpu::TextureUsages::RENDER_ATTACHMENT)};
  if pipeline_slot.is_none() {
   device.push_error_scope(wgpu::ErrorFilter::Validation);
   let candidate={
  let shader=device.create_shader_module(wgpu::ShaderModuleDescriptor{label:Some("AVS preview BGRA"),source:wgpu::ShaderSource::Wgsl(include_str!("gpu_metal_preview.wgsl").into())});
  device.create_render_pipeline(&wgpu::RenderPipelineDescriptor{label:Some("AVS BGRA presentation"),layout:None,vertex:wgpu::VertexState{module:&shader,entry_point:"vs",buffers:&[]},fragment:Some(wgpu::FragmentState{module:&shader,entry_point:"fs",targets:&[Some(wgpu::ColorTargetState{format:wgpu::TextureFormat::Bgra8Unorm,blend:None,write_mask:wgpu::ColorWrites::ALL})]}),primitive:Default::default(),depth_stencil:None,multisample:Default::default(),multiview:None})
   };
   if let Some(error)=pollster::block_on(device.pop_error_scope()){return Err(format!("Metal preview pipeline: {error}"))}
   *pipeline_slot=Some(candidate);
  }
  let pipeline=pipeline_slot.as_ref().unwrap();
  let src=source.create_view(&Default::default());let dst=target.create_view(&Default::default());
  let bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:None,layout:&pipeline.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:wgpu::BindingResource::TextureView(&src)}]});
  let mut encoder=device.create_command_encoder(&Default::default());
  {let mut pass=encoder.begin_render_pass(&wgpu::RenderPassDescriptor{label:Some("AVS present"),color_attachments:&[Some(wgpu::RenderPassColorAttachment{view:&dst,resolve_target:None,ops:wgpu::Operations{load:wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),store:wgpu::StoreOp::Store}})],depth_stencil_attachment:None,occlusion_query_set:None,timestamp_writes:None});pass.set_pipeline(pipeline);pass.set_bind_group(0,&bind,&[]);pass.draw(0..3,0..1);}
  queue.submit(Some(encoder.finish()));Ok(())
 })
}
/// Import an immutable, retained decoder IOSurface. The caller holds the pixel
/// buffer until the submitted conversion has completed, then may release it.
pub(crate) fn decoder_buffer(device:&wgpu::Device,queue:&wgpu::Queue,pixel:&crate::direct_video::ApplePixel,w:u32,h:u32,pipeline_slot:&mut Option<wgpu::ComputePipeline>)->Result<wgpu::Buffer,String>{
 let native=unsafe{device.as_hal::<wgpu::hal::api::Metal,_,_>(|hal|hal.map(|h|(*h.raw_device().lock()).clone()))}.flatten().ok_or("native input needs Metal")?;
 let raw=unsafe{surface_texture(&native,pixel.surface(),w,h,metal::MTLTextureUsage::ShaderRead)?};
 let tex=unsafe{import(device,raw,w,h,wgpu::TextureUsages::TEXTURE_BINDING)};
 let view=tex.create_view(&Default::default());let buffer=device.create_buffer(&wgpu::BufferDescriptor{label:Some("AVS native decoded RGBA"),size:u64::from(w)*u64::from(h)*4,usage:wgpu::BufferUsages::STORAGE,mapped_at_creation:false});
 let pipeline=pipeline_slot.get_or_insert_with(||{let shader=device.create_shader_module(wgpu::ShaderModuleDescriptor{label:Some("AVS native decode"),source:wgpu::ShaderSource::Wgsl(include_str!("gpu_metal_decode.wgsl").into())});device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor{label:None,layout:None,module:&shader,entry_point:"main"})});
 let bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:None,layout:&pipeline.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:wgpu::BindingResource::TextureView(&view)},wgpu::BindGroupEntry{binding:1,resource:buffer.as_entire_binding()}]});
 let mut encoder=device.create_command_encoder(&Default::default());{let mut pass=encoder.begin_compute_pass(&wgpu::ComputePassDescriptor{label:None,timestamp_writes:None});pass.set_pipeline(pipeline);pass.set_bind_group(0,&bind,&[]);pass.dispatch_workgroups((w+7)/8,(h+7)/8,1);}
 queue.submit(Some(encoder.finish()));device.poll(wgpu::Maintain::Wait);Ok(buffer)
}
