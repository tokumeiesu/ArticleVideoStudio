//! Additive ABI v1 shared-frame export. Worker-thread only. Native handles are
//! borrowed from an opaque owner; callers serialize access and release once.
use avs_core::gpu::{self,FrameRequest};
use std::{ffi::{c_char,CStr},panic::{catch_unwind,AssertUnwindSafe},sync::Mutex};
use serde_json::{json,Value};
use super::reply;
#[cfg(target_os="windows")]
use avs_core::gpu::dx12_shared::{export,SharedDx12Frame as NativeFrame};
#[cfg(any(target_os="linux",target_os="android"))]
use avs_core::gpu::vulkan_shared::{export,SharedVulkanFrame as NativeFrame};
#[cfg(target_os="windows")]use std::os::windows::io::AsRawHandle;
#[cfg(target_os="linux")]use std::os::fd::AsRawFd;
const MAX_FRAMES:usize=3;
const MAX_BYTES:usize=128*1024*1024;
static BUDGET:Mutex<(usize,usize)>=Mutex::new((0,0));
struct Reservation(usize);
impl Reservation{
 fn new(bytes:usize)->Result<Self,String>{let mut b=BUDGET.lock().map_err(|_|"shared frame budget poisoned")?;if bytes==0||bytes>MAX_BYTES||b.0>=MAX_FRAMES||b.1>MAX_BYTES-bytes{return Err("shared frame pool busy".into())}b.0+=1;b.1+=bytes;Ok(Self(bytes))}
}
impl Drop for Reservation{fn drop(&mut self){if let Ok(mut b)=BUDGET.lock(){b.0-=1;b.1-=self.0}}}
pub struct AvsSharedFrame{frame:NativeFrame,_reservation:Reservation}
#[no_mangle]pub unsafe extern "C" fn avs_next_gpu_shared_open(request:*const c_char,error:*mut *mut c_char)->*mut AvsSharedFrame{
 if !error.is_null(){*error=std::ptr::null_mut()}
 let result=catch_unwind(AssertUnwindSafe(||->Result<AvsSharedFrame,String>{
  if request.is_null(){return Err("null GPU request".into())}let bytes=CStr::from_ptr(request).to_bytes();if bytes.len()>2*1024*1024{return Err("GPU request exceeds 2 MiB".into())}
  let json:Value=serde_json::from_slice(bytes).map_err(|e|e.to_string())?;let predict=json.get("lookahead").and_then(Value::as_bool).unwrap_or(false);let adapter=json.get("adapter_luid764").cloned();let req:FrameRequest=serde_json::from_value(json).map_err(|e|e.to_string())?;
  let reservation=Reservation::new(req.bytes()?)?;
  #[cfg(target_os="windows")]
  let lease=if let Some(value)=adapter{
   let luid:[u32;2]=serde_json::from_value(value).map_err(|_|"Invalid Windows preview adapter LUID")?;
   gpu::lease_shared_output_texture_for_adapter764(&req,predict,luid)
  }else{gpu::lease_shared_output_texture_with_lookahead(&req,predict)};
  #[cfg(not(target_os="windows"))]
  let lease={
   if adapter.is_some(){return Err("Windows adapter LUID is invalid for this GPU transport".into())}
   gpu::lease_shared_output_texture_with_lookahead(&req,predict)
  };
  let lease=lease.map_err(|e|e.to_string())?;
  let frame=export(&lease)?;Ok(AvsSharedFrame{frame,_reservation:reservation})
 }));
 match result{Ok(Ok(frame))=>Box::into_raw(Box::new(frame)),other=>{if !error.is_null(){*error=reply(json!({"ok":false,"error":match other{Ok(Err(e))=>e,_=>"native shared frame panic".to_owned()}}))}std::ptr::null_mut()}}
}
fn details(frame:&NativeFrame)->Value{
 let i=frame.info;
 let mut v=json!({"ok":true,"width":i.width,"height":i.height,"generation":i.generation,"bytes":i.bytes,"format":"RGBA8Unorm","cpu_readback":false,"zero_copy":false,"synchronous":true});
 #[cfg(target_os="windows")]{v["kind"]=json!("d3d12_nt_handle");v["adapter_luid"]=json!(frame.adapter_luid);v["resource_state"]=json!("COMMON");v["gpu_copies"]=json!(1);}
 #[cfg(target_os="linux")]{v["kind"]=json!("vulkan_opaque_fd");v["allocation_size"]=json!(frame.allocation_size);v["memory_type_index"]=json!(frame.memory_type_index);v["device_uuid"]=json!(frame.device_uuid);v["driver_uuid"]=json!(frame.driver_uuid);v["image_layout"]=json!("GENERAL");v["queue_family"]=json!("EXTERNAL");v["image_usage"]=json!(["TRANSFER_DST","SAMPLED","COLOR_ATTACHMENT"]);v["gpu_copies"]=json!(2);}
 #[cfg(target_os="android")]{v["kind"]=json!("android_hardware_buffer");v["image_layout"]=json!("GENERAL");v["queue_family"]=json!("FOREIGN_EXT");v["gpu_copies"]=json!(2);}
 v
}
#[no_mangle]pub unsafe extern "C" fn avs_next_gpu_shared_info(p:*const AvsSharedFrame)->*mut c_char{
 if p.is_null(){return reply(json!({"ok":false,"error":"null shared frame"}))}match catch_unwind(AssertUnwindSafe(||details(&(*p).frame))){Ok(v)=>reply(v),Err(_)=>reply(json!({"ok":false,"error":"shared frame metadata panic"}))}
}
/// UINTPTR_MAX signals invalid input. A Linux fd of zero is valid. The receiver
/// must duplicate the fd before Vulkan import (Vulkan consumes the imported fd).
#[no_mangle]pub unsafe extern "C" fn avs_next_gpu_shared_native_handle(p:*const AvsSharedFrame)->usize{
 if p.is_null(){return usize::MAX}
 #[cfg(target_os="windows")]{(*p).frame.handle.as_raw_handle() as usize}
 #[cfg(target_os="linux")]{(*p).frame.fd.as_raw_fd() as usize}
 #[cfg(target_os="android")]{(*p).frame.buffer.as_ptr() as usize}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_gpu_shared_close(p:*mut AvsSharedFrame){if !p.is_null(){drop(Box::from_raw(p))}}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn budget_releases_and_rejects_overflow(){let a=Reservation::new(MAX_BYTES).unwrap();assert!(Reservation::new(1).is_err());drop(a);let a=Reservation::new(1).unwrap();let b=Reservation::new(1).unwrap();let c=Reservation::new(1).unwrap();assert!(Reservation::new(1).is_err());drop((a,b,c));assert!(Reservation::new(MAX_BYTES+1).is_err());assert!(Reservation::new(MAX_BYTES).is_ok());}
 #[test]fn malformed_request_does_not_create_handle(){unsafe{let mut e=std::ptr::null_mut();let p=avs_next_gpu_shared_open(std::ptr::null(),&mut e);assert!(p.is_null());assert!(!e.is_null());super::super::avs_next_free(e);assert_eq!(avs_next_gpu_shared_native_handle(std::ptr::null()),usize::MAX);avs_next_gpu_shared_close(std::ptr::null_mut());}}
}
