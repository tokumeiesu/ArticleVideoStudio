//! Apple adapter for a receiver-owned IOSurface-backed MTLTexture.
//! No CPU pixel access and no export of wgpu's private allocation.
use super::{with_leased_output_texture,GpuTextureLease,TextureFrameInfo};
use metal::foreign_types::ForeignTypeRef;
use objc::{msg_send,sel,sel_impl};

/// Retain the actual Metal device of the current lease so a trusted receiver
/// can allocate a compatible destination. No renderer texture is exposed.
/// A reset may invalidate the lease; every copy rechecks generation and device.
pub fn metal_device_for_lease(lease:&GpuTextureLease)->Result<metal::Device,String>{
 with_leased_output_texture(lease,|device,_,_,_|{
  Ok(unsafe{device.as_hal::<wgpu::hal::api::Metal,_,_>(|hal|{
   hal.map(|h|{let raw=h.raw_device().lock();(*raw).clone()})
  })}.flatten().ok_or_else(||"renderer is not using Metal".to_owned()))
 })?
}

/// Copy a completed lease to an already initialized IOSurface-backed texture.
/// The caller retains the IOSurface and texture. This is a synchronous GPU copy,
/// not an external fence or zero-copy export. Available on Metal only.
///
/// # Safety
/// `target` must be an initialized, receiver-owned texture with no aliases to
/// renderer resources. All GPU/CPU users of its IOSurface must be finished before
/// this call; none may access it until this call returns successfully (or fails
/// and the caller has established that the device is idle). Do not call from
/// inside a renderer callback. Only the caller may decide when to recycle it.
pub unsafe fn copy_lease_to_iosurface(lease:&GpuTextureLease,target:&metal::TextureRef)->Result<TextureFrameInfo,String>{
 let info=lease.info();
 if target.width()!=u64::from(info.width)||target.height()!=u64::from(info.height)||
    target.pixel_format()!=metal::MTLPixelFormat::RGBA8Unorm||target.texture_type()!=metal::MTLTextureType::D2||
    target.mipmap_level_count()!=1||target.array_length()!=1||target.sample_count()!=1||target.depth()!=1||
    target.framebuffer_only()||target.parent_texture().is_some()||target.storage_mode()!=metal::MTLStorageMode::Shared{
  return Err("IOSurface destination requires matching shared RGBA8 2D texture (no views or framebuffer-only textures)".into())
 }
 let object=target.as_ptr() as *mut objc::runtime::Object;
 let surface:*mut std::ffi::c_void=unsafe{msg_send![object, iosurface]};
 let plane:usize=unsafe{msg_send![object, iosurfacePlane]};
 if surface.is_null()||plane!=0{return Err("destination is not IOSurface-backed plane zero".into())}
 // Return ordinary destination/unsupported errors as a nested result so a
 // rejected consumer does not destroy the renderer or revoke other leases.
 with_leased_output_texture(lease,|device,queue,source,info|{
  Ok(unsafe{copy_native(device,queue,source,info,target)})
 })?
}

unsafe fn copy_native(device:&wgpu::Device,queue:&wgpu::Queue,source:&wgpu::Texture,info:TextureFrameInfo,target:&metal::TextureRef)->Result<TextureFrameInfo,String>{
 // Do not call wgpu operations from inside as_hal: the device is locked there.
 let same_device=unsafe{device.as_hal::<wgpu::hal::api::Metal,_,_>(|hal|{
  hal.map(|h|h.raw_device().lock().as_ptr()==target.device().as_ptr()).unwrap_or(false)
 })}.unwrap_or(false);
 if !same_device{return Err("IOSurface destination must use the renderer's Metal device".into())}
 // Take an independent Objective-C reference; wgpu owns this reference only.
 // The caller's original texture/IOSurface ownership is unchanged.
 let retained=target.to_owned();
 let size=wgpu::Extent3d{width:info.width,height:info.height,depth_or_array_layers:1};
 let desc=wgpu::TextureDescriptor{label:Some("AVS receiver IOSurface"),size,mip_level_count:1,sample_count:1,dimension:wgpu::TextureDimension::D2,format:wgpu::TextureFormat::Rgba8Unorm,usage:wgpu::TextureUsages::COPY_DST,view_formats:&[]};
 let hal=unsafe{wgpu::hal::metal::Device::texture_from_raw(retained,desc.format,metal::MTLTextureType::D2,1,1,wgpu::hal::CopyExtent{width:info.width,height:info.height,depth:1})};
 // Caller guarantees initialization before importing; full subresource copy.
 let destination=unsafe{device.create_texture_from_hal::<wgpu::hal::api::Metal>(hal,&desc)};
 let mut encoder=device.create_command_encoder(&wgpu::CommandEncoderDescriptor{label:Some("AVS GPU to IOSurface")});
 encoder.copy_texture_to_texture(
  wgpu::ImageCopyTexture{texture:source,mip_level:0,origin:wgpu::Origin3d::ZERO,aspect:wgpu::TextureAspect::All},
  wgpu::ImageCopyTexture{texture:&destination,mip_level:0,origin:wgpu::Origin3d::ZERO,aspect:wgpu::TextureAspect::All},size);
 queue.submit(Some(encoder.finish()));
 // Keep the imported reference alive until GPU work completes. The enclosing
 // lease callback also checks validation before reporting success.
 device.poll(wgpu::Maintain::Wait);
 drop(destination);
 Ok(info)
}

#[cfg(test)]
mod tests {
 use super::*;
 use crate::gpu::{FrameRequest,Layer,lease_output_texture,release,render};
 use crate::visual::Transform;
 use metal::foreign_types::ForeignType;
 use objc::{class,rc::autoreleasepool};
 use std::ffi::c_void;
 #[link(name="IOSurface",kind="framework")]
 extern "C" {
  static kIOSurfaceWidth:*const c_void;
  static kIOSurfaceHeight:*const c_void;
  static kIOSurfaceBytesPerElement:*const c_void;
  static kIOSurfacePixelFormat:*const c_void;
  fn IOSurfaceCreate(properties:*const c_void)->*mut c_void;
 }
 #[link(name="CoreFoundation",kind="framework")]
 extern "C" {fn CFRelease(value:*const c_void);}
 struct Surface(*mut c_void);
 impl Drop for Surface{fn drop(&mut self){unsafe{CFRelease(self.0)}}}
 #[test]#[ignore="requires Apple Metal device and IOSurface"]
 fn iosurface_copy_pixels_and_reject_non_surface(){
  release();
  let path=std::env::temp_dir().join(format!("avs-iosurface379-{}.png",std::process::id()));
  image::RgbaImage::from_fn(64,32,|x,y|image::Rgba([(x*3)as u8,(y*7)as u8,(x*y)as u8,255])).save(&path).unwrap();
  let req=FrameRequest{preview_decode:false,width:64,height:32,scene:None,layers:vec![Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Transform::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]}]};
  let mut expected=vec![0;req.bytes().unwrap()];render(&req,&mut expected).unwrap();
  let lease=lease_output_texture(&req).unwrap();let dev=metal_device_for_lease(&lease).unwrap();
  autoreleasepool(||unsafe{
   let dict:*mut objc::runtime::Object=msg_send![class!(NSMutableDictionary), dictionary];
   for (key,value) in [(kIOSurfaceWidth,64u64),(kIOSurfaceHeight,32),(kIOSurfaceBytesPerElement,4),(kIOSurfacePixelFormat,u32::from_be_bytes(*b"RGBA") as u64)]{
    let number:*mut objc::runtime::Object=msg_send![class!(NSNumber), numberWithUnsignedLongLong:value];
    let _:()=msg_send![dict,setObject:number forKey:key];
   }
   let p=IOSurfaceCreate(dict.cast());assert!(!p.is_null());let surface=Surface(p);
   let desc=metal::TextureDescriptor::new();desc.set_texture_type(metal::MTLTextureType::D2);desc.set_pixel_format(metal::MTLPixelFormat::RGBA8Unorm);desc.set_width(64);desc.set_height(32);desc.set_storage_mode(metal::MTLStorageMode::Shared);desc.set_usage(metal::MTLTextureUsage::ShaderRead);
   let raw:*mut metal::MTLTexture=msg_send![dev.as_ptr(),newTextureWithDescriptor:desc.as_ptr() iosurface:surface.0 plane:0u64];assert!(!raw.is_null());let native=metal::Texture::from_ptr(raw);
   let region=metal::MTLRegion{origin:metal::MTLOrigin{x:0,y:0,z:0},size:metal::MTLSize{width:64,height:32,depth:1}};
   // Initialization/readback are test-only. Production never touches pixels on CPU.
   let mut pixels=vec![0u8;64*32*4];native.replace_region(region,0,pixels.as_ptr().cast(),64*4);
   let unrelated=dev.new_texture(&desc);assert!(copy_lease_to_iosurface(&lease,&unrelated).is_err());
   copy_lease_to_iosurface(&lease,&native).unwrap();native.get_bytes(pixels.as_mut_ptr().cast(),64*4,region,0);assert_eq!(pixels,expected);
   release();assert!(copy_lease_to_iosurface(&lease,&native).is_err());
  });
  std::fs::remove_file(path).unwrap();
 }
}
