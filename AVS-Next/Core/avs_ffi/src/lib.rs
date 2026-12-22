//! V1 C ABI. Caller owns handle and must serialize access. Rust owns reply strings.
mod photo_brush934;
use avs_core::{Command,Engine};
use std::{ffi::{c_char,CString,CStr},panic::{catch_unwind,AssertUnwindSafe}};
fn reply(v:serde_json::Value)->*mut c_char{CString::new(v.to_string()).expect("JSON escapes NUL").into_raw()}
#[no_mangle]pub extern "C" fn avs_next_abi_version()->u32{1}

/// Decode a BC7 DX10 DDS payload to caller-owned straight RGBA8.
#[no_mangle]pub unsafe extern "C" fn avs_next_inp2_bc7_decode(data:*const u8,len:u32,width:u32,height:u32,out:*mut u8,capacity:u32)->i32{
 if data.is_null()||out.is_null()||len==0||len as usize>avs_core::inp2_bc7::MAX_RGBA_BYTES||width==0||height==0{return -1}
 match catch_unwind(AssertUnwindSafe(||avs_core::inp2_bc7::decode_dds739(std::slice::from_raw_parts(data,len as usize),width,height))){
  Ok(Ok(rgba))=>{if rgba.len()!=capacity as usize{return -3}std::ptr::copy_nonoverlapping(rgba.as_ptr(),out,rgba.len());0},_=>-2
 }
}
#[no_mangle]pub extern "C" fn avs_next_open()->*mut Engine{Box::into_raw(Box::new(Engine::default()))}
#[no_mangle]pub unsafe extern "C" fn avs_next_close(p:*mut Engine){if !p.is_null(){drop(Box::from_raw(p));}}
#[no_mangle]pub unsafe extern "C" fn avs_next_free(p:*mut c_char){if !p.is_null(){drop(CString::from_raw(p));}}
#[no_mangle]pub unsafe extern "C" fn avs_next_call(p:*mut Engine,request:*const c_char)->*mut c_char{
    let res=catch_unwind(AssertUnwindSafe(||->Result<serde_json::Value,String>{if p.is_null()||request.is_null(){return Err("null argument".into())}let bytes=CStr::from_ptr(request).to_bytes();if bytes.len()>64*1024*1024{return Err("request exceeds 64 MiB".into())}let c:Command=serde_json::from_slice(bytes).map_err(|e|e.to_string())?;(&mut *p).run(c)}));
    match res{Ok(Ok(v))=>reply(serde_json::json!({"ok":true,"state":v})),Ok(Err(e))=>reply(serde_json::json!({"ok":false,"error":e})),Err(_)=>reply(serde_json::json!({"ok":false,"error":"native panic; restart engine"}))}
}

// Additive live input ABI: token protects against late callbacks after stop/restart.
#[no_mangle]pub unsafe extern "C" fn avs_next_capture_open(id:*const c_char)->u64{
 if id.is_null(){return 0}match catch_unwind(AssertUnwindSafe(||CStr::from_ptr(id).to_str().ok().and_then(|id|avs_core::live_capture::open(id).ok()))){Ok(Some(v))=>v,_=>0}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_capture_push(id:*const c_char,token:u64,pts_us:u64,rgba:*const u8,len:u32)->i32{
 if id.is_null()||rgba.is_null()||len as usize!=avs_core::live_capture::BYTES{return -1}
 match catch_unwind(AssertUnwindSafe(||{let id=CStr::from_ptr(id).to_str().map_err(|e|e.to_string())?;avs_core::live_capture::push(id,token,pts_us,std::slice::from_raw_parts(rgba,len as usize))})){Ok(Ok(()))=>0,_=>-2}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_capture_close(id:*const c_char,token:u64){if !id.is_null(){let _=catch_unwind(AssertUnwindSafe(||{if let Ok(id)=CStr::from_ptr(id).to_str(){avs_core::live_capture::close(id,token)}}));}}

#[no_mangle]pub unsafe extern "C" fn avs_next_capture_push_pcm(id:*const c_char,token:u64,pts_us:u64,pcm:*const u8,len:u32)->i32{
 if id.is_null()||pcm.is_null()||len==0||len as usize>avs_core::live_capture::PCM_MAX_BYTES||len%4!=0{return -1}
 match catch_unwind(AssertUnwindSafe(||{let id=CStr::from_ptr(id).to_str().map_err(|e|e.to_string())?;avs_core::live_capture::push_pcm(id,token,pts_us,std::slice::from_raw_parts(pcm,len as usize))})){Ok(Ok(()))=>0,_=>-2}
}

// Additive PCM ABI v1 extension. Session owns snapshot and must be accessed serially.
use avs_core::wave::{PcmStream,MAX_PULL_FRAMES};
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_open(p:*const Engine,start:i64,duration:i64,error:*mut *mut c_char)->*mut PcmStream{
 if !error.is_null(){*error=std::ptr::null_mut();}
 let res=catch_unwind(AssertUnwindSafe(||{if p.is_null(){return Err("null engine".to_owned())}PcmStream::open(&(*p).project,start,duration)}));
 match res{Ok(Ok(s))=>Box::into_raw(Box::new(s)),other=>{if !error.is_null(){let message=match other{Ok(Err(e))=>e,_=>"native PCM open panic".to_owned()};*error=reply(serde_json::json!({"ok":false,"error":message}));}std::ptr::null_mut()}}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_open_repeat(p:*const Engine,start:i64,end:i64,error:*mut *mut c_char)->*mut PcmStream{
 if !error.is_null(){*error=std::ptr::null_mut();}
 let res=catch_unwind(AssertUnwindSafe(||{if p.is_null(){return Err("null engine".to_owned())}PcmStream::open_repeat(&(*p).project,start,end)}));
 match res{Ok(Ok(s))=>Box::into_raw(Box::new(s)),other=>{if !error.is_null(){let message=match other{Ok(Err(e))=>e,_=>"native PCM open panic".to_owned()};*error=reply(serde_json::json!({"ok":false,"error":message}));}std::ptr::null_mut()}}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_open_range_repeat848(p:*const Engine,start:i64,floor:i64,end:i64,error:*mut *mut c_char)->*mut PcmStream{
 if !error.is_null(){*error=std::ptr::null_mut();}
 let res=catch_unwind(AssertUnwindSafe(||{if p.is_null(){return Err("null engine".to_owned())}PcmStream::open_range_repeat_848(&(*p).project,start,floor,end)}));
 match res{Ok(Ok(s))=>Box::into_raw(Box::new(s)),other=>{if !error.is_null(){let message=match other{Ok(Err(e))=>e,_=>"native PCM open panic".to_owned()};*error=reply(serde_json::json!({"ok":false,"error":message}));}std::ptr::null_mut()}}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_pull(p:*mut PcmStream,out:*mut f32,frames:u32)->i32{
 if p.is_null()||out.is_null()||frames==0||frames as usize>MAX_PULL_FRAMES{return -1;}
 match catch_unwind(AssertUnwindSafe(||(*p).pull(std::slice::from_raw_parts_mut(out,frames as usize*2)))){Ok(Ok(n))=>n as i32,_=>-2}
}
// Two-phase external insert: one lane, one outstanding block, no callback across FFI.
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_prepare_lane(p:*mut PcmStream,id:*const c_char,out:*mut f32,frames:u32)->i32{
 if p.is_null()||id.is_null()||out.is_null()||frames==0||frames as usize>MAX_PULL_FRAMES{return -1;}
 match catch_unwind(AssertUnwindSafe(||->Result<usize,String>{let id=CStr::from_ptr(id).to_str().map_err(|e|e.to_string())?;if id.len()>256{return Err("lane id limit".into())}(*p).prepare_lane(id,std::slice::from_raw_parts_mut(out,frames as usize*2))})){Ok(Ok(n))=>n as i32,_=>-2}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_finish_lane(p:*mut PcmStream,io:*mut f32,frames:u32)->i32{
 if p.is_null()||io.is_null()||frames==0||frames as usize>MAX_PULL_FRAMES{return -1;}
 match catch_unwind(AssertUnwindSafe(||{let out=std::slice::from_raw_parts_mut(io,frames as usize*2);let mut wet=[0f32;MAX_PULL_FRAMES*2];wet[..out.len()].copy_from_slice(out);(*p).finish_lane(&wet[..out.len()],out)})){Ok(Ok(n))=>n as i32,_=>-2}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_stage_lane(p:*mut PcmStream,wet:*const f32,frames:u32)->i32{
 if p.is_null()||wet.is_null()||frames==0||frames as usize>MAX_PULL_FRAMES{return -1;}
 match catch_unwind(AssertUnwindSafe(||(*p).stage_lane(std::slice::from_raw_parts(wet,frames as usize*2)))){Ok(Ok(n))=>n as i32,_=>-2}
}
// Explicit staged BUS/RETURN processing. Caller must finish every stage in order.
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_begin_bus(p:*mut PcmStream,frames:u32)->i32{
 if p.is_null()||frames==0||frames as usize>MAX_PULL_FRAMES{return -1;}
 match catch_unwind(AssertUnwindSafe(||(*p).begin_bus_block(frames as usize))){Ok(Ok(n))=>n as i32,_=>-2}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_prepare_bus(p:*mut PcmStream,out:*mut f32,frames:u32)->i32{
 if p.is_null()||out.is_null()||frames==0||frames as usize>MAX_PULL_FRAMES{return -1;}
 match catch_unwind(AssertUnwindSafe(||(*p).prepare_bus_stage(std::slice::from_raw_parts_mut(out,frames as usize*2)))){Ok(Ok(id))=>id as i32,_=>-2}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_commit_bus(p:*mut PcmStream,id:u32,wet:*const f32,frames:u32)->i32{
 if p.is_null()||wet.is_null()||id==0||id>64||frames==0||frames as usize>MAX_PULL_FRAMES{return -1;}
 match catch_unwind(AssertUnwindSafe(||(*p).commit_bus_stage(id as usize,std::slice::from_raw_parts(wet,frames as usize*2)))){Ok(Ok(n))=>n as i32,_=>-2}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_finish_bus(p:*mut PcmStream,out:*mut f32,frames:u32)->i32{
 if p.is_null()||out.is_null()||frames==0||frames as usize>MAX_PULL_FRAMES{return -1;}
 match catch_unwind(AssertUnwindSafe(||(*p).finish_bus_block(std::slice::from_raw_parts_mut(out,frames as usize*2)))){Ok(Ok(n))=>n as i32,_=>-2}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_close(p:*mut PcmStream){if !p.is_null(){drop(Box::from_raw(p));}}

// Mixer controls and metering are worker-thread calls, never device callbacks.
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_mix(p:*mut PcmStream,request:*const c_char)->*mut c_char{
 let res=catch_unwind(AssertUnwindSafe(||->Result<(),String>{if p.is_null()||request.is_null(){return Err("null PCM argument".into())}let bytes=CStr::from_ptr(request).to_bytes();if bytes.len()>1024*1024{return Err("PCM mix request too large".into())}let settings=serde_json::from_slice(bytes).map_err(|e|e.to_string())?;(*p).update_mix(settings)}));
 match res{Ok(Ok(()))=>reply(serde_json::json!({"ok":true})),Ok(Err(e))=>reply(serde_json::json!({"ok":false,"error":e})),Err(_)=>reply(serde_json::json!({"ok":false,"error":"PCM mixer panic"}))}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_pcm_meters(p:*const PcmStream)->*mut c_char{
 if p.is_null(){return reply(serde_json::json!({"ok":false,"error":"null PCM session"}))}
 match catch_unwind(AssertUnwindSafe(||(*p).meters())){Ok(v)=>reply(serde_json::json!({"ok":true,"meters":v})),Err(_)=>reply(serde_json::json!({"ok":false,"error":"PCM meters panic"}))}
}

// Process-local straight RGBA lease; caller owns token until render completes.
#[no_mangle]pub unsafe extern "C" fn avs_next_puppet_raster_insert(rgba:*const u8,len:u32)->u64{
 if rgba.is_null()||len as usize!=avs_core::puppet_raster651::BYTES{return 0}
 match catch_unwind(AssertUnwindSafe(||avs_core::puppet_raster651::insert(std::slice::from_raw_parts(rgba,len as usize)))){Ok(Ok(id))=>id,_=>0}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_puppet_raster_insert_sized(rgba:*const u8,len:u32,width:u32,height:u32)->u64{
 if rgba.is_null()||avs_core::puppet_raster651::dimensions(width,height)!=Some(len as usize){return 0}
 match catch_unwind(AssertUnwindSafe(||avs_core::puppet_raster651::insert_sized(width,height,std::slice::from_raw_parts(rgba,len as usize)))){Ok(Ok(id))=>id,_=>0}
}
#[no_mangle]pub extern "C" fn avs_next_puppet_raster_release(id:u64){let _=catch_unwind(AssertUnwindSafe(||avs_core::puppet_raster651::release(id)));}

#[no_mangle]pub unsafe extern "C" fn avs_next_puppet_mesh_texture653(rgba:*const u8,len:u32,w:u32,h:u32)->u64{
 if rgba.is_null()||w==0||h==0||w>4096||h>4096||u64::from(len)!=u64::from(w)*u64::from(h)*4{return 0}
 match catch_unwind(AssertUnwindSafe(||avs_core::puppet_mesh653::insert_texture(w,h,std::slice::from_raw_parts(rgba,len as usize)))){Ok(Ok(id))=>id,_=>0}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_puppet_mesh_frame653(json:*const u8,len:u32)->u64{
 if json.is_null()||len==0||len as usize>avs_core::puppet_mesh653::MAX_JSON{return 0}
 match catch_unwind(AssertUnwindSafe(||avs_core::puppet_mesh653::insert_frame(std::slice::from_raw_parts(json,len as usize)))){Ok(Ok(id))=>id,_=>0}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_puppet_mesh_frame656(bytes:*const u8,len:u32)->u64{
 if bytes.is_null()||len<16||len as usize>avs_core::puppet_mesh653::MAX_BINARY656{return 0}
 match catch_unwind(AssertUnwindSafe(||avs_core::puppet_mesh653::insert_frame656(std::slice::from_raw_parts(bytes,len as usize)))){Ok(Ok(id))=>id,_=>0}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_puppet_mesh_frame657(bytes:*const u8,len:u32)->u64{
 if bytes.is_null()||len<16||len as usize>avs_core::puppet_mesh653::MAX_BINARY657{return 0}
 match catch_unwind(AssertUnwindSafe(||avs_core::puppet_mesh653::insert_frame657(std::slice::from_raw_parts(bytes,len as usize)))){Ok(Ok(id))=>id,_=>0}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_puppet_mesh_topology658(bytes:*const u8,len:u32)->u64{
 if bytes.is_null()||len<16||len as usize>avs_core::puppet_mesh653::MAX_BINARY657{return 0}
 match catch_unwind(AssertUnwindSafe(||avs_core::puppet_mesh653::insert_topology658(std::slice::from_raw_parts(bytes,len as usize)))){Ok(Ok(id))=>id,_=>0}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_puppet_mesh_dynamic658(bytes:*const u8,len:u32)->u64{
 if bytes.is_null()||len<20||len as usize>avs_core::puppet_mesh653::MAX_DYNAMIC658{return 0}
 match catch_unwind(AssertUnwindSafe(||avs_core::puppet_mesh653::insert_dynamic658(std::slice::from_raw_parts(bytes,len as usize)))){Ok(Ok(id))=>id,_=>0}
}
#[no_mangle]pub unsafe extern "C" fn avs_next_puppet_mesh_affine659(bytes:*const u8,len:u32)->u64{
 if bytes.is_null()||len<20||len as usize>avs_core::puppet_mesh653::MAX_AFFINE659{return 0}
 match catch_unwind(AssertUnwindSafe(||avs_core::puppet_mesh653::insert_affine659(std::slice::from_raw_parts(bytes,len as usize)))){Ok(Ok(id))=>id,_=>0}
}
// Batched Connected Physics GPU RK4. One dispatch per dependency layer;
// output is read back once because the next layer needs updated anchor values.
#[no_mangle]pub unsafe extern "C" fn avs_next_physics_batch639(input:*const f32,flags:*const u32,count:u32,out:*mut f32)->i32{
 if input.is_null()||flags.is_null()||out.is_null()||count==0||count>32{return -1}
 match catch_unwind(AssertUnwindSafe(||avs_core::gpu::physics_batch639(std::slice::from_raw_parts(input,count as usize*16),std::slice::from_raw_parts(flags,count as usize*4)))){
  Ok(Ok(values))=>{if values.len()!=count as usize*12{return -3}std::ptr::copy_nonoverlapping(values.as_ptr(),out,values.len());0},_=>-2
 }
}
// Persistent Connected Physics GPU state. Input remains 16 floats per driver;
// flags[2..4] carry a nonzero 32-bit state token as two u16 words. Output is
// four deformation floats per driver; integrator state remains GPU-resident.
#[no_mangle]pub unsafe extern "C" fn avs_next_physics_batch742(input:*const f32,flags:*const u32,count:u32,out:*mut f32)->i32{
 if input.is_null()||flags.is_null()||out.is_null()||count==0||count>32{return -1}
 match catch_unwind(AssertUnwindSafe(||avs_core::gpu::physics_batch742(std::slice::from_raw_parts(input,count as usize*16),std::slice::from_raw_parts(flags,count as usize*4)))){
  Ok(Ok(values))=>{if values.len()!=count as usize*4{return -3}std::ptr::copy_nonoverlapping(values.as_ptr(),out,values.len());0},_=>-2
 }
}
// Batched PathDeformer physics. One invocation owns one 2..8 point path;
// output contains the updated deform offsets and checkpointable integrator state.
#[no_mangle]pub unsafe extern "C" fn avs_next_path_physics_batch740(input:*const f32,count:u32,out:*mut f32)->i32{
 if input.is_null()||out.is_null()||count==0||count>32{return -1}
 match catch_unwind(AssertUnwindSafe(||avs_core::gpu::path_physics_batch740(std::slice::from_raw_parts(input,count as usize*128)))){
  Ok(Ok(values))=>{if values.len()!=count as usize*64{return -3}std::ptr::copy_nonoverlapping(values.as_ptr(),out,values.len());0},_=>-2
 }
}
// Persistent PathDeformer GPU state ABI. Output is 16 compact offset floats per row;
// dynamic integrator state remains resident in the renderer's GPU storage buffer.
#[no_mangle]pub unsafe extern "C" fn avs_next_path_physics_batch741(input:*const f32,count:u32,out:*mut f32)->i32{
 if input.is_null()||out.is_null()||count==0||count>32{return -1}
 match catch_unwind(AssertUnwindSafe(||avs_core::gpu::path_physics_batch741(std::slice::from_raw_parts(input,count as usize*128)))){
  Ok(Ok(values))=>{if values.len()!=count as usize*16{return -3}std::ptr::copy_nonoverlapping(values.as_ptr(),out,values.len());0},_=>-2
 }
}

// Cached capability probe for PMDF same-device no-readback playback.
#[no_mangle]pub extern "C" fn avs_next_puppet_gpu_skin737_capability()->u32{
 match catch_unwind(AssertUnwindSafe(||avs_core::gpu::puppet_skin737_capability())){Ok(v)=>v,_=>0}
}
// Output is written only after successful validation and complete readback.
#[no_mangle]pub unsafe extern "C" fn avs_next_depth_skin672(points:*const f32,n:u32,sources:*const f32,m:u32,k:u32,linear:u32,out:*mut f32)->i32{
 if points.is_null()||sources.is_null()||out.is_null()||n==0||n>32768||m==0||m>128||k==0||k>16||linear>1{return -1}
 match catch_unwind(AssertUnwindSafe(||avs_core::gpu::skin672(std::slice::from_raw_parts(points,n as usize*4),std::slice::from_raw_parts(sources,m as usize*20),k,linear==1))){Ok(Ok(v))=>{std::ptr::copy_nonoverlapping(v.as_ptr(),out,v.len());0},_=>-2}
}
#[no_mangle]pub extern "C" fn avs_next_puppet_mesh_release653(id:u64){let _=catch_unwind(AssertUnwindSafe(||avs_core::puppet_mesh653::release(id)));}

// Independent single-frame GPU proof. Output is caller-owned opaque RGBA8.
#[no_mangle]pub unsafe extern "C" fn avs_next_gpu_frame(request:*const c_char,out:*mut u8,capacity:u32)->*mut c_char{gpu_frame_impl(request,out,capacity,false)}
// The private output is never published until the reply has ok=true.
#[no_mangle]pub unsafe extern "C" fn avs_next_gpu_frame_private(request:*const c_char,out:*mut u8,capacity:u32)->*mut c_char{gpu_frame_impl(request,out,capacity,true)}
unsafe fn gpu_frame_impl(request:*const c_char,out:*mut u8,capacity:u32,private:bool)->*mut c_char{
 let res=catch_unwind(AssertUnwindSafe(||->Result<avs_core::gpu::FrameInfo,String>{
  if request.is_null()||out.is_null(){return Err("null GPU argument".into())}
  let bytes=CStr::from_ptr(request).to_bytes();if bytes.len()>2*1024*1024{return Err("GPU request exceeds 2 MiB".into())}
  let json:serde_json::Value=serde_json::from_slice(bytes).map_err(|e|e.to_string())?;
  let predict=json.get("lookahead").and_then(|v|v.as_bool()).unwrap_or(false);
  let r:avs_core::gpu::FrameRequest=serde_json::from_value(json).map_err(|e|e.to_string())?;
  if r.bytes()?!=capacity as usize{return Err("GPU output capacity mismatch".into())}
  let pixels=std::slice::from_raw_parts_mut(out,capacity as usize);
  if private{avs_core::gpu::render_private_with_lookahead(&r,pixels,predict)}else{avs_core::gpu::render_with_lookahead(&r,pixels,predict)}
 }));
 match res{Ok(Ok(info))=>reply(serde_json::json!({"ok":true,"adapter":info.adapter,"generation":info.generation,"cache_hits":info.cache_hits,"uploads":info.uploads,"cache_bytes":info.cache_bytes,"canvas_allocations":info.canvas_allocations,"mesh_rasters":info.mesh_rasters,"retained_video_sessions":info.retained_video_sessions,"indexed_video_sources":info.indexed_video_sources,"prefetched_video_frames":info.prefetched_video_frames,"parallel_video_batches":info.parallel_video_batches,"lookahead_hits":info.lookahead_hits,"lookahead_scheduled":info.lookahead_scheduled,"lookahead_cancelled":info.lookahead_cancelled,"scene_readback_allocations":info.scene_readback_allocations,"canvas_reuses":info.canvas_reuses,"idle_canvas_bytes":info.idle_canvas_bytes,"private_readback":info.private_readback,"live_gpu_allocations":info.live_gpu_allocations,"live_gpu_uploads":info.live_gpu_uploads,"live_gpu_reuses":info.live_gpu_reuses,"live_gpu_bytes":info.live_gpu_bytes})),Ok(Err(e))=>reply(serde_json::json!({"ok":false,"error":e})),Err(_)=>reply(serde_json::json!({"ok":false,"error":"GPU native panic; no result accepted"}))}
}

/// Release cached device and GPU resources, serialized with frame calls.
#[no_mangle]pub extern "C" fn avs_next_gpu_release(){let _=catch_unwind(AssertUnwindSafe(avs_core::gpu::release));}

#[cfg(any(target_os="macos",target_os="ios"))]
mod apple_midi;

#[cfg(any(target_os="windows",target_os="linux",target_os="android"))]
mod gpu_shared;

#[cfg(any(target_os="macos",target_os="ios"))]
mod gpu_apple_preview;

mod photo_advanced935;
