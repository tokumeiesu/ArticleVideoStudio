use std::{ffi::{c_char,c_void,CStr},panic::{catch_unwind,AssertUnwindSafe}};
use avs_core::gpu::{self,FrameRequest};
/// Native adapter only: fresh BGRA IOSurface, matching validated dimensions.
#[no_mangle]pub unsafe extern "C" fn avs_next_gpu_apple_present(request:*const c_char,surface:*mut c_void,w:u32,h:u32)->i32{
 let res=catch_unwind(AssertUnwindSafe(||->Result<(),String>{
  if request.is_null()||surface.is_null(){return Err("null preview argument".into())}
  let bytes=CStr::from_ptr(request).to_bytes();if bytes.len()>2*1024*1024{return Err("preview request too large".into())}
  let json:serde_json::Value=serde_json::from_slice(bytes).map_err(|e|e.to_string())?;let predict=json.get("lookahead").and_then(|v|v.as_bool()).unwrap_or(false);let req:FrameRequest=serde_json::from_value(json).map_err(|e|e.to_string())?;
  if (req.width,req.height)!=(w,h){return Err("preview dimensions mismatch".into())}
  let lease=gpu::lease_output_texture_with_lookahead(&req,predict).map_err(|e|e.to_string())?;
  gpu::metal_preview::present(&lease,surface)
 }));if matches!(res,Ok(Ok(()))){0}else{-1}
}
