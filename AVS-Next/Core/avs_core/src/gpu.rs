//! Native GPU compositor with scoped GPU texture leases and OS-specific sharing adapters.
use crate::visual::Transform;
use serde::Deserialize;
use std::{collections::HashMap,fs::File,io::BufReader,path::Path,sync::{Mutex,OnceLock,atomic::{AtomicBool,AtomicU64,Ordering},Arc},time::SystemTime};
use wgpu::util::DeviceExt;
#[path="gpu_texture_lease.rs"] mod texture_lease;
use texture_lease::LeasePool;
#[cfg(any(target_os="macos",target_os="ios"))]
#[path="gpu_metal_shared.rs"] pub mod metal_shared;
#[cfg(any(target_os="macos",target_os="ios"))]
#[path="gpu_metal_preview.rs"] pub mod metal_preview;
#[cfg(any(target_os="linux",target_os="android"))]
#[path="gpu_vulkan_shared.rs"] pub mod vulkan_shared;
#[cfg(target_os="windows")]
#[path="gpu_dx12_shared.rs"] pub mod dx12_shared;
const MAX_SIDE:u32=8192;
// UHD 8K is 126.56 MiB of packed RGBA, below the default 128 MiB
// storage-binding limit. Do not admit arbitrary 8192-square canvases.
pub fn valid_output_dimensions(w:u32,h:u32)->bool{w>0&&h>0&&w<=MAX_SIDE&&h<=MAX_SIDE&&u64::from(w)*u64::from(h)<=7680*4320}
const MAX_SOURCE:u32=4096;
const MAX_LAYERS:usize=32;
#[derive(Deserialize)]
pub struct FrameRequest { #[serde(default)] pub preview_decode:bool, pub width:u32,pub height:u32,pub layers:Vec<Layer>, #[serde(default)] pub scene:Option<crate::scene_pose::SceneRequest> }
#[derive(Clone,PartialEq,Deserialize)]
pub struct Layer { #[serde(default)] pub route578:Option<crate::deck_route578::Route>, #[serde(default)] pub group_scopes:Vec<crate::photo_group::Scope>, pub path:String,pub transform:Transform,#[serde(default)] pub source_time:Option<[u64;2]>,#[serde(default)] pub stream_id:Option<String>,#[serde(default)] pub scene:Option<crate::scene_pose::SceneRequest>, #[serde(default)] pub paint_path:Option<String> }
impl FrameRequest {
 pub fn bytes(&self)->Result<usize,String>{
  if let Some(scene)=&self.scene{
   if !self.layers.is_empty()||self.width==0||self.height==0||self.width>1920||self.height>1920||(scene.camera.is_none()&&(self.width!=crate::mesh::WIDTH||self.height!=crate::mesh::HEIGHT))||!scene.valid(){return Err("invalid scene frame".into())}
   return Ok(self.width as usize*self.height as usize*4)
  }
  if !valid_output_dimensions(self.width,self.height)||self.layers.is_empty()||self.layers.len()>MAX_LAYERS{return Err("GPU frame exceeds 8K UHD pixel budget or 1..32 layers".into())}
  if self.layers.iter().any(|l|l.path.is_empty()||!crate::photo_adjustment::source_length_valid(&l.path)||l.stream_id.as_ref().is_some_and(|id|id.len()>1024||id.contains('\0'))||l.paint_path.as_ref().is_some_and(|p|p.is_empty()||p.len()>32768||l.source_time.is_none())||!l.transform.valid_evaluated()||l.source_time.is_some_and(|t|t[1]==0)||l.scene.as_ref().is_some_and(|s|!s.valid()||l.source_time.is_some())){return Err("invalid GPU layer".into())}
  for l in &self.layers{if l.route578.as_ref().is_some_and(|r|!r.valid()||!crate::vector::is_native(&l.path)||l.source_time.is_some()||l.scene.is_some()||l.paint_path.is_some()){return Err("invalid routed connector layer".into())}if crate::photo_adjustment::is_source(&l.path){crate::photo_adjustment::Recipe::parse(&l.path)?;if l.group_scopes.is_empty()||l.source_time.is_some()||l.scene.is_some()||l.paint_path.is_some(){return Err("adjustment requires isolated group and no media source".into())}}}
  for l in &self.layers{if (crate::puppet_raster651::is_raster(&l.path)||crate::puppet_mesh653::is_mesh(&l.path))&&(l.source_time.is_some()||l.scene.is_some()||l.paint_path.is_some()||l.route578.is_some()){return Err("invalid puppet raster layer".into())}}
  let mut prev:&[crate::photo_group::Scope]=&[];
  for l in &self.layers{let path=&l.group_scopes;if path.last().is_some_and(|s|s.clipping){let first=crate::photo_group::prefix(prev,path)!=path.len();if (l.source_time.is_some()&&!crate::mesh::is_native(&l.path))||l.scene.is_some()||l.paint_path.is_some()||l.transform.blend!=crate::visual::Blend::Normal||(first&&crate::photo_adjustment::is_source(&l.path)){return Err("invalid clipping raster chain".into())}}prev=path;}
  let bytes=self.width as usize*self.height as usize*4;
  crate::photo_group::validate_plan(self.layers.iter().map(|l|l.group_scopes.as_slice()),bytes)?;
  Ok(bytes)
 }
}
fn preview_decode_side440(req:&FrameRequest)->u32{
 if !req.preview_decode||req.layers.iter().any(|l|l.paint_path.is_some()){return 0}
 // Two fixed buckets prevent reinitialization for each viewport pixel. The
 // lowest adaptive tier transfers at most one quarter of the 960px frame.
 if req.width.max(req.height)<=480{480}else{960}
}
fn decode(path:&str)->Result<image::RgbaImage,String>{
 if crate::vector::is_native(path){return crate::vector::decode(path)}
 let f=File::open(Path::new(path)).map_err(|e|e.to_string())?;
 if !f.metadata().map_err(|e|e.to_string())?.is_file()||f.metadata().map_err(|e|e.to_string())?.len()>64*1024*1024{return Err("GPU image file exceeds 64 MiB or is not a file".into())}
 let mut reader=image::ImageReader::new(BufReader::new(f)).with_guessed_format().map_err(|e|e.to_string())?;
 let mut limits=image::Limits::default();limits.max_image_width=Some(MAX_SOURCE);limits.max_image_height=Some(MAX_SOURCE);limits.max_alloc=Some(128*1024*1024);reader.limits(limits);
 let img=reader.decode().map_err(|e|e.to_string())?;
 if img.width()==0||img.height()==0||img.width()>MAX_SOURCE||img.height()>MAX_SOURCE{return Err("GPU source size outside 1..4096".into())}
 Ok(img.to_rgba8())
}
fn params(w:u32,h:u32,sw:u32,sh:u32,t:Transform,last:bool)->[u8;64]{
 let angle=t.rotation.to_radians();let fit=(w as f32/sw as f32).min(h as f32/sh as f32);
 let words=[w,h,sw,sh,t.x.to_bits(),t.y.to_bits(),t.scale_x.unwrap_or(t.scale).to_bits(),t.scale_y.unwrap_or(t.scale).to_bits(),angle.cos().to_bits(),angle.sin().to_bits(),fit.to_bits(),t.opacity.to_bits(),t.blend as u32,if last {1} else {0},0,0];
 let mut b=[0;64];for (i,v) in words.iter().enumerate(){b[i*4..i*4+4].copy_from_slice(&v.to_le_bytes());}b
}
const CACHE_BYTES:usize=128*1024*1024;
const CACHE_ENTRIES:usize=32;
// Four independently retained compressed streams. Index cache remains separate
// from decoder lifetime; a GPU cache hit does not need to launch a decoder.
const DIRECT_SESSION_LIMIT:usize=4;
// At most four layers in flight; decoded staging is limited independently of
// the existing GPU cache. Same stream or oversized jobs use the exact serial path.
const VIDEO_BATCH_LAYERS:usize=4;
const VIDEO_PREFETCH_BYTES:u64=64*1024*1024;
const LOOKAHEAD_BYTES:u64=16*1024*1024;
const LOOKAHEAD_JOBS:usize=2;
const SCRATCH_RETAIN_BYTES:usize=16*1024*1024;
struct VideoJob {path:String,stamp:Stamp,index:usize,source:crate::video::AviSource}
enum DecodedVideo{Cpu(image::RgbaImage),#[cfg(any(target_os="ios",target_os="macos"))] Apple(crate::direct_video::ApplePixel)}
fn decode_video(source:&crate::video::AviSource,path:&str,index:usize)->Result<DecodedVideo,String>{
 #[cfg(any(target_os="ios",target_os="macos"))]
 if let Some(surface)=source.native_surface(index){return Ok(DecodedVideo::Apple(surface))}
 source.rgba(path,index).map(DecodedVideo::Cpu)
}
type PreparedVideo=HashMap<(String,usize),(Stamp,DecodedVideo)>;
struct PredictionTicket { key:(String,usize),stamp:Stamp,cancelled:Arc<AtomicBool> }
struct PendingPrediction { tickets:Vec<PredictionTicket>,worker:std::thread::JoinHandle<PreparedVideo> }
impl PendingPrediction {
 fn cancel_unwanted(&self,wanted:&HashMap<(String,usize),Stamp>)->u64{
  self.tickets.iter().filter(|t|wanted.get(&t.key)!=Some(&t.stamp)&&!t.cancelled.swap(true,Ordering::AcqRel)).count() as u64
 }
}
impl VideoJob{
 fn decode(self)->Result<((String,usize),(Stamp,DecodedVideo)),String>{
  let pixels=decode_video(&self.source,&self.path,self.index)?;
  self.source.verify_original()?;
  if stamp(&self.path)?!=self.stamp{return Err("GPU source changed during parallel decode".to_owned())}
  Ok(((self.path,self.index),(self.stamp,pixels)))
 }
}
// A path identifies the immutable index/pixels; a placement identifies its decoder.
// Requests without a placement ID retain the original single-stream behaviour.
fn stream_key(layer:&Layer)->String{format!("{}\0{}",layer.path,layer.stream_id.as_deref().unwrap_or(""))}
fn admit_video_job(paths:&mut std::collections::HashSet<String>,bytes:&mut u64,path:&str,size:u64)->bool{
 if paths.len()>=VIDEO_BATCH_LAYERS||size==0||size>VIDEO_PREFETCH_BYTES.saturating_sub(*bytes)||paths.contains(path){return false}
 paths.insert(path.to_owned());*bytes+=size;true
}

#[derive(Default)]
struct DecoderPool { touched:HashMap<String,u64> }
impl DecoderPool {
 fn forget(&mut self,path:&str){self.touched.remove(path);}
 fn touch(&mut self,path:&str,tick:u64)->Option<String>{
  if let Some(last)=self.touched.get_mut(path){*last=tick;return None}
  let victim=if self.touched.len()>=DIRECT_SESSION_LIMIT{
   self.touched.iter().min_by_key(|(_,last)|**last).map(|(p,_)|p.clone())
  }else{None};
  if let Some(v)=&victim{self.forget(v);}
  self.touched.insert(path.to_owned(),tick);victim
 }
}
#[derive(Clone,Copy,PartialEq,Eq)]
struct Stamp { len:u64, modified:SystemTime }
fn stamp(path:&str)->Result<Stamp,String>{
 let m=std::fs::metadata(path).map_err(|e|e.to_string())?;
 if !m.is_file()||!crate::video::is_indexed(path)&&m.len()>64*1024*1024{return Err("GPU input file invalid or too large".into())}
 Ok(Stamp{len:m.len(),modified:m.modified().map_err(|e|e.to_string())?})
}
struct Source { stamp:Stamp, w:u32,h:u32, bytes:usize, last:u64, buffer:Arc<wgpu::Buffer> }
#[derive(Default)]
struct Cache { preview_side:u32, images:HashMap<String,Source>, videos:HashMap<String,(Stamp,crate::video::AviSource,u64)>, decoder_pool:DecoderPool, streams:HashMap<String,crate::video::AviSource>, bytes:usize, tick:u64, hits:u64, uploads:u64,mesh_rasters:u64, prefetched_video_frames:u64, parallel_video_batches:u64, lookahead:PreparedVideo, lookahead_hits:u64, #[cfg(any(target_os="ios",target_os="macos"))] native_decode_pipeline:Option<wgpu::ComputePipeline> }
impl Cache {
 fn remove(&mut self,path:&str){if let Some(old)=self.images.remove(path){self.bytes-=old.bytes;}}
 fn set_preview_side(&mut self,side:u32){
  if self.preview_side==side{return}
  self.preview_side=side;
  // Do not allow preview buffers or predictions to satisfy full-resolution output.
  self.lookahead.clear();
  let keys:Vec<_>=self.images.keys().filter(|k|k.contains('\0')).cloned().collect();
  for key in keys{self.remove(&key);}
 }
 fn remove_video(&mut self,path:&str){
  let keys:Vec<_>=self.streams.keys().filter(|k|k.split_once('\0').is_some_and(|(p,_)|p==path)).cloned().collect();
  for key in keys{self.decoder_pool.forget(&key);if let Some(old)=self.streams.remove(&key){old.suspend_direct();}}
  self.videos.remove(path);
 }
 fn decoder(&mut self,layer:&Layer,source:&crate::video::AviSource)->crate::video::AviSource{
  if !source.is_direct(){return source.clone()}
  let key=stream_key(layer);
  if let Some(oldest)=self.decoder_pool.touch(&key,self.tick){if let Some(old)=self.streams.remove(&oldest){old.suspend_direct();}}
  self.streams.entry(key).or_insert_with(||source.independent_decoder()).preview_scaled(self.preview_side)
 }
 fn make_room(&mut self,bytes:usize)->Result<(),String>{
  while self.bytes+bytes>CACHE_BYTES||self.images.len()>=CACHE_ENTRIES{
   let oldest=self.images.iter().min_by_key(|(_,x)|x.last).map(|(k,_)|k.clone()).ok_or("GPU source cache budget exceeded")?;self.remove(&oldest);
  }Ok(())
 }
 fn get(&mut self,device:&wgpu::Device,queue:&wgpu::Queue,mesh:&mut Option<crate::gpu_mesh::MeshRaster>,layer:&Layer,prepared:&mut PreparedVideo)->Result<&Source,String>{
  let path=layer.path.as_str();let current=stamp(path)?;self.tick=self.tick.saturating_add(1);
  let video=self.resolve_video(layer,current)?;
  let key=if let Some(us)=crate::mesh::is_native(path).then(||crate::mesh::shape_time853(layer.source_time)).flatten(){format!("{path}\0shape853:{us}")}else if let Some(route)=&layer.route578{format!("{path}\0route578:{}",serde_json::to_string(route).map_err(|e|e.to_string())?)}else if let Some((_,index))=&video{format!("{path}\0{index}")}else{path.to_owned()};
  if self.images.get(&key).map(|x|x.stamp)==Some(current){
   self.hits+=1;let item=self.images.get_mut(&key).unwrap();item.last=self.tick;return Ok(item)
  }
  self.remove(&key);
  let is_mesh=video.is_none()&&crate::mesh::is_native(path);
  let (buffer,w,h)=if is_mesh{
   let raster=mesh.get_or_insert_with(||crate::gpu_mesh::MeshRaster::new(device));let buffer=if layer.source_time.is_some(){let payload=crate::mesh::gpu_geometry_at853(path,layer.source_time)?;raster.raster_bytes(device,queue,&payload)}else{raster.raster(device,queue,path)?};self.mesh_rasters+=1;(buffer,crate::mesh::WIDTH,crate::mesh::HEIGHT)
  }else{
   let decoded=if let Some((source,index))=video{
    let scaled=source.preview_scaled(self.preview_side);let decoded=u64::from(scaled.width)*u64::from(scaled.height)*4;if decoded>device.limits().max_storage_buffer_binding_size as u64||decoded>CACHE_BYTES as u64{return Err("video frame exceeds device GPU buffer budget".into())}
    let predicted=self.lookahead.remove(&(path.to_owned(),index)).filter(|(saved,_)|*saved==current);
    if predicted.is_some(){self.lookahead_hits+=1;}
    let frame=if let Some((saved,pixels))=prepared.remove(&(path.to_owned(),index)).or(predicted){
     if saved==current{pixels}else{decode_video(&self.decoder(layer,&source),path,index)?}
    }else{decode_video(&self.decoder(layer,&source),path,index)?};
    match frame{
     DecodedVideo::Cpu(image)=>Some(image),
     #[cfg(any(target_os="ios",target_os="macos"))]
     DecodedVideo::Apple(pixel)=>{
      match metal_preview::decoder_buffer(device,queue,&pixel,source.width,source.height,&mut self.native_decode_pipeline){
       Ok(buffer)=>{source.verify_original()?;if stamp(path)?!=current{return Err("GPU source changed during native decode".into())}let(w,h)=(source.width,source.height);let bytes=w as usize*h as usize*4;self.make_room(bytes)?;self.images.insert(key.clone(),Source{stamp:current,w,h,bytes,last:self.tick,buffer:Arc::new(buffer)});self.bytes+=bytes;return Ok(self.images.get(&key).unwrap())},
       Err(_)=>{drop(pixel);Some(self.decoder(layer,&source).rgba(path,index)?)}
      }
     }
    }
   }else if let Some(route)=&layer.route578{Some(crate::vector::decode_route578(path,route)?)}else{Some(decode(path)?)};
   let image=decoded.expect("decoded CPU image");let(w,h)=image.dimensions();let bytes=w as usize*h as usize*4;self.make_room(bytes)?;
   self.uploads+=1;(device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("cached raster"),contents:image.as_raw(),usage:wgpu::BufferUsages::STORAGE}),w,h)
  };let bytes=w as usize*h as usize*4;self.make_room(bytes)?;
  if stamp(path)?!=current{return Err("GPU source changed during decode".into())}
  self.images.insert(key.clone(),Source{stamp:current,w,h,bytes,last:self.tick,buffer:Arc::new(buffer)});self.bytes+=bytes;
  Ok(self.images.get(&key).unwrap())
 }
 // Index ownership and LRU mutations stay on the renderer thread. Workers only
 // own cloned sources; different placements have distinct decoder state.
 fn resolve_video(&mut self,layer:&Layer,current:Stamp)->Result<Option<(crate::video::AviSource,usize)>,String>{
  let path=layer.path.as_str();
  if crate::mesh::is_native(path){return Ok(None)}
  Ok(if let Some(time)=layer.source_time{
   if !crate::video::is_indexed(path){return Err("video requires supported AVI/AVV/AVD".into())}
   if self.videos.get(path).map(|v|v.0)!=Some(current){
    self.remove_video(path);let source=crate::video::AviSource::open(path)?;
    if self.videos.len()>=32{if let Some(oldest)=self.videos.iter().min_by_key(|(_,v)|v.2).map(|(k,_)|k.clone()){self.remove_video(&oldest);}}
    self.videos.insert(path.to_owned(),(current,source,self.tick));
   }
   let entry=self.videos.get_mut(path).unwrap();entry.2=self.tick;let v=&entry.1;v.verify_original()?;Some((v.clone(),v.frame_index(time)?))
  }else{None})
 }
 // Only an already indexed source and an existing, sequential decoder may
 // be used. A predictive job may not evict an active decoder or open an index.
 fn lookahead_jobs(&self,layers:&[Layer],max_buffer:u64)->Vec<VideoJob>{
  let mut jobs=Vec::new();let mut keys=std::collections::HashSet::new();let mut streams=std::collections::HashSet::new();let mut bytes=0u64;
  for layer in layers{
   if jobs.len()>=LOOKAHEAD_JOBS{break}
   let Some(time)=layer.source_time else{continue};
   let Some((saved,indexed,_))=self.videos.get(&layer.path) else{continue};
   if stamp(&layer.path).ok()!=Some(*saved)||indexed.verify_original().is_err(){continue}
   let Ok(index)=indexed.frame_index(time) else{continue};let Some(next)=index.checked_add(1) else{continue};
   let key=(layer.path.clone(),next);let stream=stream_key(layer);
   if keys.contains(&key)||streams.contains(&stream)||self.images.get(&format!("{}\0{}",layer.path,next)).is_some_and(|s|s.stamp==*saved){continue}
   let source=if indexed.is_direct(){let Some(s)=self.streams.get(&stream) else{continue};s}else{indexed};let source=source.preview_scaled(self.preview_side);
   let size=u64::from(source.width)*u64::from(source.height)*4;
   if size==0||size>max_buffer||size>LOOKAHEAD_BYTES.saturating_sub(bytes)||!source.can_read_next(next){continue}
   bytes+=size;keys.insert(key);streams.insert(stream);
   jobs.push(VideoJob{path:layer.path.clone(),stamp:*saved,index:next,source:source.clone()});
  }jobs
 }
 fn prepare_videos(&mut self,layers:&[Layer],max_buffer:u64)->Result<PreparedVideo,String>{
  let mut jobs=Vec::new();let mut paths=std::collections::HashSet::new();let mut frames=std::collections::HashSet::new();let mut bytes=0u64;
  for layer in layers{
   if layer.source_time.is_none()||layer.scene.is_some()||crate::mesh::is_native(&layer.path){continue}
   let path=layer.path.as_str();let current=stamp(path)?;
   self.tick=self.tick.saturating_add(1);
   let Some((source,index))=self.resolve_video(layer,current)? else{continue};
   let key=format!("{path}\0{index}");
   if self.images.get(&key).map(|x|x.stamp)==Some(current)||self.lookahead.get(&(path.to_owned(),index)).is_some_and(|(s,_)|*s==current){continue}
   let scaled=source.preview_scaled(self.preview_side);let size=u64::from(scaled.width)*u64::from(scaled.height)*4;
   if size>max_buffer||size>CACHE_BYTES as u64{continue}
   if frames.contains(&key)||!admit_video_job(&mut paths,&mut bytes,&stream_key(layer),size){continue}
   frames.insert(key);
   let source=self.decoder(layer,&source);
   jobs.push(VideoJob{path:path.to_owned(),stamp:current,index,source});
  }
  // All reservations are made before spawning, so LRU eviction cannot suspend
  // a decoder during a job. Join all workers even on failure.
  if jobs.is_empty(){return Ok(PreparedVideo::new())}
  if jobs.len()==1{
   let (key,value)=jobs.pop().unwrap().decode()?;
   self.prefetched_video_frames+=1;
   return Ok(PreparedVideo::from([(key,value)]))
  }
  let ready=std::thread::scope(|scope|{
   let handles:Vec<_>=jobs.into_iter().map(|job|scope.spawn(move||job.decode())).collect();
   let mut ready=PreparedVideo::new();let mut error=None;
   for handle in handles{match handle.join(){
    Ok(Ok((key,value)))=>{ready.insert(key,value);},
    Ok(Err(e))=>{if error.is_none(){error=Some(e);}},
    Err(_)=>{if error.is_none(){error=Some("parallel video decoder panicked".to_owned());}},
   }}
   if let Some(e)=error{Err(e)}else{Ok(ready)}
  })?;
  self.prefetched_video_frames+=ready.len() as u64;
  self.parallel_video_batches+=1;
  Ok(ready)
 }
}
const IDLE_CANVAS_BYTES:u64=16*1024*1024;
const IDLE_CANVAS_COUNT:usize=2;
struct Canvas { w:u32,h:u32,dest:wgpu::Buffer,staging:Option<wgpu::Buffer> }
impl Canvas {
 // Conservative reservation for both canvas and potential lazy readback.
 fn retained_bytes(&self)->u64{self.w as u64*self.h as u64*8}
 fn new(device:&wgpu::Device,w:u32,h:u32)->Self{
  let size=w as u64*h as u64*4;
  let dest=device.create_buffer(&wgpu::BufferDescriptor{label:Some("reusable canvas"),size,usage:wgpu::BufferUsages::STORAGE|wgpu::BufferUsages::COPY_SRC|wgpu::BufferUsages::COPY_DST,mapped_at_creation:false});
  Self{w,h,dest,staging:None}
 }
}
// GPU-resident input slots (not external texture handles). One slot per
// active source, at most four; the registry supplies generation + timestamp.
struct LiveGpuSlot { token:u64,pts_us:u64,buffer:wgpu::Buffer }
#[derive(Default)]
struct LiveGpuInputs { slots:HashMap<String,LiveGpuSlot>,transparent:Option<wgpu::Buffer>,allocations:u64,uploads:u64,reuses:u64 }
impl LiveGpuInputs {
 fn prepare(&mut self,device:&wgpu::Device,queue:&wgpu::Queue,req:&FrameRequest)->Result<(),String>{
  let frames=crate::live_capture::snapshot_many(req.layers.iter().map(|l|l.path.as_str()));
  self.slots.retain(|path,_|frames.contains_key(path));
  if frames.len()>4{return Err("live GPU source limit exceeded".into())}
  if !frames.is_empty()&&(crate::live_capture::BYTES as u64>device.limits().max_storage_buffer_binding_size as u64||crate::live_capture::BYTES as u64>device.limits().max_buffer_size){return Err("live GPU source exceeds device limits".into())}
  for (path,frame) in frames{
   let allocations=&mut self.allocations;
   let slot=self.slots.entry(path).or_insert_with(||{
    *allocations+=1;
    LiveGpuSlot{token:0,pts_us:0,buffer:device.create_buffer(&wgpu::BufferDescriptor{label:Some("retained live RGBA"),size:crate::live_capture::BYTES as u64,usage:wgpu::BufferUsages::STORAGE|wgpu::BufferUsages::COPY_DST,mapped_at_creation:false})}
   });
   if (slot.token,slot.pts_us)!=(frame.token,frame.pts_us){
    queue.write_buffer(&slot.buffer,0,frame.rgba.as_ref());slot.token=frame.token;slot.pts_us=frame.pts_us;self.uploads+=1;
   }else{self.reuses+=1;}
  }
  if req.layers.iter().any(|l|crate::live_capture::is_live(&l.path)&&!self.slots.contains_key(&l.path)){
   if self.transparent.is_none(){self.transparent=Some(device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("transparent live source"),contents:&[0u8;4],usage:wgpu::BufferUsages::STORAGE}));}
  }else{self.transparent=None;}
  Ok(())
 }
 fn source(&self,path:&str)->(&wgpu::Buffer,u32,u32){
  match self.slots.get(path){Some(slot)=>(&slot.buffer,crate::live_capture::WIDTH,crate::live_capture::HEIGHT),None=>(self.transparent.as_ref().expect("prepared transparent live source"),1,1)}
 }
 fn bytes(&self)->usize{self.slots.len()*crate::live_capture::BYTES+if self.transparent.is_some(){4}else{0}}
}
#[derive(serde::Serialize)]
pub struct FrameInfo {pub adapter:String,pub generation:u64,pub cache_hits:u64,pub uploads:u64,pub cache_bytes:usize,pub canvas_allocations:u64,pub mesh_rasters:u64,pub retained_video_sessions:usize,pub indexed_video_sources:usize,pub prefetched_video_frames:u64,pub parallel_video_batches:u64,pub lookahead_hits:u64,pub lookahead_scheduled:u64,pub lookahead_cancelled:u64,pub scene_readback_allocations:u64,pub canvas_reuses:u64,pub idle_canvas_bytes:u64,pub private_readback:bool,pub live_gpu_allocations:u64,pub live_gpu_uploads:u64,pub live_gpu_reuses:u64,pub live_gpu_bytes:usize}
/// Frame metadata for a scoped, same-device GPU consumer. RGBA8 is encoded RGB,
/// not sRGB-converted; alpha follows the existing compositor's output contract.
#[derive(Clone,Copy,Debug)]
pub struct TextureFrameInfo { pub width:u32,pub height:u32,pub generation:u64,pub allocations:u64,pub transfers:u64,pub bytes:u64 }
/// A revocable, reference-counted same-device lease. Dropping the last clone
/// permits reuse. Renderer release invalidates every token of its generation.
#[derive(Clone,Debug)]
pub struct GpuTextureLease { owner:Arc<()>, info:TextureFrameInfo }
impl GpuTextureLease {pub fn info(&self)->TextureFrameInfo{self.info}}
#[derive(Debug)]
pub enum TextureLeaseError { Busy, Failed(String) }
impl std::fmt::Display for TextureLeaseError {fn fmt(&self,f:&mut std::fmt::Formatter<'_>)->std::fmt::Result{match self{Self::Busy=>f.write_str("GPU texture lease pool busy"),Self::Failed(s)=>f.write_str(s)}}}
impl std::error::Error for TextureLeaseError {}
struct OutputTexture { width:u32,height:u32,texture:wgpu::Texture }
struct TextureOutput { pipeline:wgpu::ComputePipeline,active:Option<OutputTexture>,allocations:u64,transfers:u64 }
impl TextureOutput {
 fn new(device:&wgpu::Device)->Self{
  let shader=device.create_shader_module(wgpu::ShaderModuleDescriptor{label:Some("AVS output texture"),source:wgpu::ShaderSource::Wgsl(include_str!("gpu_output_texture.wgsl").into())});
  let pipeline=device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor{label:Some("AVS output texture"),layout:None,module:&shader,entry_point:"main"});
  Self{pipeline,active:None,allocations:0,transfers:0}
 }
 fn transfer(&mut self,device:&wgpu::Device,queue:&wgpu::Queue,buffer:&wgpu::Buffer,width:u32,height:u32){
  if self.active.as_ref().map(|t|(t.width,t.height))!=Some((width,height)){
   self.active=None; // never retain an idle texture of the old dimensions
   let texture=device.create_texture(&wgpu::TextureDescriptor{label:Some("AVS resident output RGBA8"),size:wgpu::Extent3d{width,height,depth_or_array_layers:1},mip_level_count:1,sample_count:1,dimension:wgpu::TextureDimension::D2,format:wgpu::TextureFormat::Rgba8Unorm,usage:wgpu::TextureUsages::STORAGE_BINDING|wgpu::TextureUsages::TEXTURE_BINDING|wgpu::TextureUsages::COPY_SRC,view_formats:&[]});
   self.active=Some(OutputTexture{width,height,texture});self.allocations+=1;
  }
  let view=self.active.as_ref().unwrap().texture.create_view(&Default::default());
  let bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("AVS buffer to texture"),layout:&self.pipeline.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:buffer.as_entire_binding()},wgpu::BindGroupEntry{binding:1,resource:wgpu::BindingResource::TextureView(&view)}]});
  let mut encoder=device.create_command_encoder(&Default::default());
  {let mut pass=encoder.begin_compute_pass(&wgpu::ComputePassDescriptor{label:Some("AVS output texture"),timestamp_writes:None});pass.set_pipeline(&self.pipeline);pass.set_bind_group(0,&bind,&[]);pass.dispatch_workgroups((width+7)/8,(height+7)/8,1);}
  queue.submit(Some(encoder.finish()));self.transfers+=1;
 }
}
struct Renderer {
 #[cfg(target_os="windows")] backend:wgpu::Backend,
 #[cfg(target_os="windows")] dx12_luid:Option<[u32;2]>,
 device:wgpu::Device,queue:wgpu::Queue,pipeline:wgpu::ComputePipeline,
 uniform:wgpu::Buffer,group_scratch:Vec<wgpu::Buffer>,group_scratch_size:usize,canvas:Option<Canvas>,idle_canvases:Vec<Canvas>,canvas_reuses:u64,mesh:Option<crate::gpu_mesh::MeshRaster>,cache:Cache,adapter:String,generation:u64,canvas_allocations:u64,
 scene_readback:Option<(usize,wgpu::Buffer)>,scene_readback_allocations:u64,texture_output:Option<TextureOutput>,
 #[cfg(any(target_os="ios",target_os="macos"))]
 metal_preview_pipeline:Option<wgpu::RenderPipeline>,
 leased_outputs:LeasePool<TextureOutput>,
 live_inputs:LiveGpuInputs,puppet_upload652:Option<(usize,wgpu::Buffer)>,puppet_gpu653:Option<crate::gpu_puppet653::PuppetGpu653>,depth_skinner672:Option<crate::gpu_skin672::DepthSkinner672>,physics_solver639:Option<crate::gpu_physics639::PhysicsSolver639>,physics_solver742:Option<crate::gpu_physics742::PhysicsSolver742>,physics_state_slots743:crate::gpu_physics_state743::PersistentPhysicsState743,path_physics_solver740:Option<crate::gpu_path_physics740::PathPhysicsSolver740>,path_physics_solver741:Option<crate::gpu_path_physics741::PathPhysicsSolver741>,scratch:Vec<u8>,pending:Option<PendingPrediction>,lookahead_scheduled:u64,lookahead_cancelled:u64,
}
static GENERATION:AtomicU64=AtomicU64::new(0);
static RENDERER:OnceLock<Mutex<Option<Renderer>>>=OnceLock::new();
fn renderer_lock()->std::sync::MutexGuard<'static,Option<Renderer>>{
 let lock=RENDERER.get_or_init(||Mutex::new(None));
 match lock.lock(){Ok(g)=>g,Err(e)=>{let mut g=e.into_inner();*g=None;lock.clear_poison();g}}
}
/// Serialized with render. Only call outside the GUI/audio real-time thread.
pub fn release(){let mut slot=renderer_lock();*slot=None;}
/// Authoring readback on the existing GPU device; called off the GUI thread.
pub fn skin672(points:&[f32],sources:&[f32],k:u32,linear:bool)->Result<Vec<f32>,String>{
 crate::gpu_skin672::validate(points,sources,k)?;
 let mut slot=renderer_lock();if slot.is_none(){*slot=Some(Renderer::new()?)}
 let r=slot.as_mut().unwrap();r.device.push_error_scope(wgpu::ErrorFilter::Validation);
 let (device,queue,skinner)=(&r.device,&r.queue,&mut r.depth_skinner672);
 let result=skinner.get_or_insert_with(||crate::gpu_skin672::DepthSkinner672::new(device)).dispatch(device,queue,points,sources,k,linear);
 let validation=pollster::block_on(device.pop_error_scope());
 if let Some(e)=validation{return Err(format!("DepthBone GPU validation: {e}"))}result
}
/// Batch independent SimplePhysics drivers on the shared wgpu device. The
/// topological dependency graph and anchor pose remain canonical on CPU; one
/// readback per dependency layer supplies values to the next layer.
pub fn physics_batch639(inputs:&[f32],flags:&[u32])->Result<Vec<f32>,String>{
 crate::gpu_physics639::validate(inputs,flags)?;
 let mut slot=renderer_lock();if slot.is_none(){*slot=Some(Renderer::new()?)}
 let r=slot.as_mut().unwrap();r.device.push_error_scope(wgpu::ErrorFilter::Validation);
 let (device,queue,solver)=(&r.device,&r.queue,&mut r.physics_solver639);
 let result=solver.get_or_insert_with(||crate::gpu_physics639::PhysicsSolver639::new(device)).dispatch(device,queue,inputs,flags);
 let validation=pollster::block_on(device.pop_error_scope());
 if let Some(e)=validation{return Err(format!("Physics GPU validation: {e}"))}result
}
/// Persistent Connected Physics state. Integrator state remains in same-device
/// storage slots across frames; only the 4-float deformation result is read back.
pub fn physics_batch742(inputs:&[f32],flags:&[u32])->Result<Vec<f32>,String>{
 crate::gpu_physics742::validate(inputs,flags)?;
 let mut slot=renderer_lock();if slot.is_none(){*slot=Some(Renderer::new()?)}
 let r=slot.as_mut().unwrap();r.device.push_error_scope(wgpu::ErrorFilter::Validation);
 let (device,queue,solver,state_slots)=(&r.device,&r.queue,&mut r.physics_solver742,&mut r.physics_state_slots743);
 let result=solver.get_or_insert_with(||crate::gpu_physics742::PhysicsSolver742::new(device)).dispatch(device,queue,inputs,flags,state_slots);
 let validation=pollster::block_on(device.pop_error_scope());
 if let Some(e)=validation{
   state_slots.invalidate_all(crate::gpu_physics_state743::PhysicsStateDomain743::Connected);
   return Err(format!("Persistent Connected Physics GPU validation: {e}"));
  }
  result
}
/// Batch independent PathDeformer physics drivers on the same renderer device.
/// Each invocation preserves the authored sequential control-point update order.
pub fn path_physics_batch740(inputs:&[f32])->Result<Vec<f32>,String>{
 crate::gpu_path_physics740::validate(inputs)?;
 let mut slot=renderer_lock();if slot.is_none(){*slot=Some(Renderer::new()?)}
 let r=slot.as_mut().unwrap();r.device.push_error_scope(wgpu::ErrorFilter::Validation);
 let (device,queue,solver)=(&r.device,&r.queue,&mut r.path_physics_solver740);
 let result=solver.get_or_insert_with(||crate::gpu_path_physics740::PathPhysicsSolver740::new(device)).dispatch(device,queue,inputs);
 let validation=pollster::block_on(device.pop_error_scope());
 if let Some(e)=validation{return Err(format!("Path Physics GPU validation: {e}"))}result
}
/// Persistent PathDeformer physics. Integrator state remains in a same-device
/// storage buffer across frames; only compact deformation offsets are read back.
pub fn path_physics_batch741(inputs:&[f32])->Result<Vec<f32>,String>{
 crate::gpu_path_physics741::validate(inputs)?;
 let mut slot=renderer_lock();if slot.is_none(){*slot=Some(Renderer::new()?)}
 let r=slot.as_mut().unwrap();r.device.push_error_scope(wgpu::ErrorFilter::Validation);
 let (device,queue,solver,state_slots)=(&r.device,&r.queue,&mut r.path_physics_solver741,&mut r.physics_state_slots743);
 let result=solver.get_or_insert_with(||crate::gpu_path_physics741::PathPhysicsSolver741::new(device)).dispatch(device,queue,inputs,state_slots);
 let validation=pollster::block_on(device.pop_error_scope());
 if let Some(e)=validation{
   state_slots.invalidate_all(crate::gpu_physics_state743::PhysicsStateDomain743::Path);
   return Err(format!("Persistent Path Physics GPU validation: {e}"));
  }
  result
}

/// Initialize the same compositor device and report whether its validated
/// mesh pipeline can consume PMDF no-readback DepthBone storage buffers.
pub fn puppet_skin737_capability()->u32{
 let mut slot=renderer_lock();
 if slot.is_none(){match Renderer::new(){Ok(r)=>*slot=Some(r),Err(_)=>return 0}}
 let r=slot.as_mut().unwrap();
 if r.puppet_gpu653.is_none(){let raster=crate::gpu_puppet653::PuppetGpu653::new(&r.device);r.puppet_gpu653=Some(raster);}
 if r.puppet_gpu653.as_ref().map(|p|p.supports_skin737()).unwrap_or(false){1}else{2}
}

impl Renderer {
 fn new()->Result<Self,String>{Self::new_for(wgpu::Backends::VULKAN|wgpu::Backends::METAL|wgpu::Backends::DX12)}
 fn new_for(backends:wgpu::Backends)->Result<Self,String>{
  let instance=wgpu::Instance::new(wgpu::InstanceDescriptor{backends,..Default::default()});
  let adapter=pollster::block_on(instance.request_adapter(&wgpu::RequestAdapterOptions{power_preference:wgpu::PowerPreference::HighPerformance,compatible_surface:None,force_fallback_adapter:false})).ok_or("No native GPU adapter (Vulkan/Metal/DX12)")?;
  Self::from_adapter(adapter)
 }
 #[cfg(target_os="windows")]
 fn new_for_dx12_luid(luid:[u32;2])->Result<Self,String>{
  let instance=wgpu::Instance::new(wgpu::InstanceDescriptor{backends:wgpu::Backends::DX12,..Default::default()});
  let adapter=instance.enumerate_adapters(wgpu::Backends::DX12).into_iter().find(|a|
   a.get_info().device_type!=wgpu::DeviceType::Cpu&&dx12_shared::adapter_luid(a)==Some(luid))
   .ok_or("No hardware D3D12 adapter matches the preview consumer")?;
  Self::from_adapter(adapter)
 }
 fn from_adapter(adapter:wgpu::Adapter)->Result<Self,String>{
  #[cfg(target_os="windows")]let dx12_luid=dx12_shared::adapter_luid(&adapter);
  let info=adapter.get_info();if matches!(info.device_type,wgpu::DeviceType::Cpu){return Err("CPU adapter rejected for GPU preview".into())}
  let desc=wgpu::DeviceDescriptor{label:Some("AVS GPU raster"),required_features:wgpu::Features::empty(),required_limits:wgpu::Limits::default()};
  #[cfg(any(target_os="linux",target_os="android"))]
  let shared=vulkan_shared::request_device(&adapter,&desc);
  #[cfg(not(any(target_os="linux",target_os="android")))]
  let shared:Option<(wgpu::Device,wgpu::Queue)>=None;
  let (device,queue)=match shared{Some(pair)=>pair,None=>pollster::block_on(adapter.request_device(&desc,None)).map_err(|e|e.to_string())?};
  device.push_error_scope(wgpu::ErrorFilter::Validation);
  let shader=device.create_shader_module(wgpu::ShaderModuleDescriptor{label:Some("AVS raster"),source:wgpu::ShaderSource::Wgsl(include_str!("gpu_composite.wgsl").into())});
  let pipeline=device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor{label:Some("AVS composite"),layout:None,module:&shader,entry_point:"main"});
  let uniform=device.create_buffer(&wgpu::BufferDescriptor{label:Some("reusable transform"),size:64,usage:wgpu::BufferUsages::UNIFORM|wgpu::BufferUsages::COPY_DST,mapped_at_creation:false});
  if let Some(e)=pollster::block_on(device.pop_error_scope()){return Err(format!("GPU initialization validation: {e}"))}
  Ok(Self{#[cfg(target_os="windows")] backend:info.backend,#[cfg(target_os="windows")] dx12_luid,device,queue,pipeline,uniform,group_scratch:Vec::new(),group_scratch_size:0,canvas:None,idle_canvases:Vec::new(),canvas_reuses:0,mesh:None,cache:Cache::default(),adapter:format!("{} / {:?} / {:?}",info.name,info.backend,info.device_type),generation:GENERATION.fetch_add(1,Ordering::Relaxed)+1,canvas_allocations:0,scene_readback:None,scene_readback_allocations:0,texture_output:None,#[cfg(any(target_os="ios",target_os="macos"))] metal_preview_pipeline:None,leased_outputs:LeasePool::default(),live_inputs:LiveGpuInputs::default(),puppet_upload652:None,puppet_gpu653:None,depth_skinner672:None,physics_solver639:None,physics_solver742:None,physics_state_slots743:crate::gpu_physics_state743::PersistentPhysicsState743::default(),path_physics_solver740:None,path_physics_solver741:None,scratch:Vec::new(),pending:None,lookahead_scheduled:0,lookahead_cancelled:0})
 }
 // A seek/stop cancels unneeded predictions before joining. Native reads already
 // running are not interrupted; decoder eviction still cannot race those reads.
 fn collect_lookahead(&mut self,req:&FrameRequest,predict:bool){
  if let Some(pending)=self.pending.take(){
   let mut wanted=HashMap::new();
   if predict&&req.scene.is_none()&&self.cache.preview_side==preview_decode_side440(req){for layer in &req.layers{
    if let (Some(time),Some((saved,source,_)))=(layer.source_time,self.cache.videos.get(&layer.path)){
     if stamp(&layer.path).ok()!=Some(*saved)||source.verify_original().is_err(){continue}
     if let Ok(index)=source.frame_index(time){wanted.insert((layer.path.clone(),index),*saved);if let Some(next)=index.checked_add(1){wanted.insert((layer.path.clone(),next),*saved);}}
    }
   }}
   self.lookahead_cancelled+=pending.cancel_unwanted(&wanted);
   let h=pending.worker;self.cache.lookahead=h.join().unwrap_or_default();
   self.cache.lookahead.retain(|key,(saved,_)|wanted.get(key)==Some(&*saved));
  }
 }
 fn retain_lookahead(&mut self,req:&FrameRequest){
  // Display ticks may repeat a VFR ordinal. Preserve the exact next ordinal
  // across repeats, but discard unrelated predictions on a seek/scene change.
  let mut wanted=HashMap::new();
  for layer in &req.layers{if let (Some(time),Some((saved,source,_)))=(layer.source_time,self.cache.videos.get(&layer.path)){
   if stamp(&layer.path).ok()!=Some(*saved)||source.verify_original().is_err(){continue}
   if let Ok(index)=source.frame_index(time){if let Some(next)=index.checked_add(1){wanted.insert((layer.path.clone(),next),*saved);}}
  }}
  self.cache.lookahead.retain(|key,(saved,_)|wanted.get(key)==Some(&*saved));
 }
 fn start_lookahead(&mut self,req:&FrameRequest){
  let jobs=self.cache.lookahead_jobs(&req.layers,self.device.limits().max_storage_buffer_binding_size as u64);
  if jobs.is_empty(){return}let count=jobs.len() as u64;
  let tickets:Vec<_>=jobs.iter().map(|job|PredictionTicket{key:(job.path.clone(),job.index),stamp:job.stamp,cancelled:Arc::new(AtomicBool::new(false))}).collect();
  let flags:Vec<_>=tickets.iter().map(|t|Arc::clone(&t.cancelled)).collect();
  if let Ok(handle)=std::thread::Builder::new().name("avs-video-lookahead".into()).spawn(move||{
   std::thread::scope(|scope|{
    let handles:Vec<_>=jobs.into_iter().zip(flags).map(|(job,cancelled)|scope.spawn(move||{
     if cancelled.load(Ordering::Acquire){return None}
     let result=job.decode().ok();if cancelled.load(Ordering::Acquire){None}else{result}
    })).collect();
    handles.into_iter().filter_map(|h|h.join().ok().flatten()).collect::<PreparedVideo>()
   })
  }){self.pending=Some(PendingPrediction{tickets,worker:handle});self.lookahead_scheduled+=count;}
 }
 fn frame(&mut self,req:&FrameRequest,out:&mut[u8])->Result<(),String>{self.frame_batched(req,out,VIDEO_BATCH_LAYERS)}
 fn merge_group(device:&wgpu::Device,queue:&wgpu::Queue,pipeline:&wgpu::ComputePipeline,uniform:&wgpu::Buffer,src:&wgpu::Buffer,dst:&wgpu::Buffer,w:u32,h:u32,scope:&crate::photo_group::Scope,last:bool){
  let mut transform=Transform::default();transform.opacity=scope.opacity;let mut bytes=params(w,h,w,h,transform,last);bytes[60..64].copy_from_slice(&1u32.to_le_bytes());
  if let Some([direction,progress])=scope.wipe569{bytes[56..60].copy_from_slice(&((progress<<8)|direction).to_le_bytes());}
  queue.write_buffer(uniform,0,&bytes);
  let bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("isolated group merge"),layout:&pipeline.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:src.as_entire_binding()},wgpu::BindGroupEntry{binding:1,resource:dst.as_entire_binding()},wgpu::BindGroupEntry{binding:2,resource:uniform.as_entire_binding()},wgpu::BindGroupEntry{binding:3,resource:src.as_entire_binding()}]});
  let mut encoder=device.create_command_encoder(&wgpu::CommandEncoderDescriptor{label:Some("isolated group merge")});{let mut pass=encoder.begin_compute_pass(&wgpu::ComputePassDescriptor{label:Some("group over parent"),timestamp_writes:None});pass.set_pipeline(pipeline);pass.set_bind_group(0,&bind,&[]);pass.dispatch_workgroups((w+7)/8,(h+7)/8,1);}queue.submit(Some(encoder.finish()));
 }
 fn compose_batched(&mut self,req:&FrameRequest,batch_layers:usize)->Result<Option<wgpu::Buffer>,String>{
  let n=req.bytes()?;
  // Stable decode buckets independent of wheel zoom; low output sizes use 480px.
  // Painting requires the exact source pixel geometry; exports never opt in.
  self.cache.set_preview_side(preview_decode_side440(req));
  self.live_inputs.prepare(&self.device,&self.queue,req)?;
  // Don't retain puppet-specific VRAM when switching to a non-puppet scene.
  if !req.layers.iter().any(|layer|crate::puppet_raster651::is_raster(&layer.path)){self.puppet_upload652=None;}
  if !req.layers.iter().any(|layer|crate::puppet_mesh653::is_mesh(&layer.path)){self.puppet_gpu653=None;}
  if let Some(scene)=&req.scene{
   self.group_scratch.clear();self.group_scratch_size=0;
   if n as u64>self.device.limits().max_storage_buffer_binding_size as u64||n as u64>self.device.limits().max_buffer_size||req.width>self.device.limits().max_texture_dimension_2d||req.height>self.device.limits().max_texture_dimension_2d{return Err("GPU camera output exceeds device limits".into())}
   let payload=crate::mesh::scene_geometry_aspect(scene,req.width as f64/req.height as f64)?;
   let raster=self.mesh.get_or_insert_with(||crate::gpu_mesh::MeshRaster::new(&self.device));
   let buffer=raster.raster_bytes_at(&self.device,&self.queue,&payload,req.width,req.height);self.cache.mesh_rasters+=1;
   return Ok(Some(buffer));
  }
  if n as u64>self.device.limits().max_storage_buffer_binding_size as u64||n as u64>self.device.limits().max_buffer_size||req.width>self.device.limits().max_texture_dimension_2d||req.height>self.device.limits().max_texture_dimension_2d{return Err("GPU output exceeds device buffer/texture budget".into())}
  if self.canvas.as_ref().map(|c|(c.w,c.h))!=Some((req.width,req.height)){
   let next=if let Some(index)=self.idle_canvases.iter().position(|c|(c.w,c.h)==(req.width,req.height)){
    self.canvas_reuses+=1;self.idle_canvases.remove(index)
   }else{self.canvas_allocations+=1;Canvas::new(&self.device,req.width,req.height)};
   if let Some(old)=self.canvas.replace(next){if old.retained_bytes()<=IDLE_CANVAS_BYTES{self.idle_canvases.push(old);}}
   // Oldest inactive canvas first. Active canvas is accounted separately.
   while self.idle_canvases.len()>IDLE_CANVAS_COUNT||self.idle_canvases.iter().map(Canvas::retained_bytes).sum::<u64>()>IDLE_CANVAS_BYTES{self.idle_canvases.remove(0);}
  }
  let canvas=self.canvas.as_ref().unwrap();let device=&self.device;let queue=&self.queue;let pipeline=&self.pipeline;
  // GPU-native zeroing avoids allocating and uploading a full CPU zero frame.
  let mut clear=device.create_command_encoder(&wgpu::CommandEncoderDescriptor{label:Some("canvas clear")});clear.clear_buffer(&canvas.dest,0,None);queue.submit(Some(clear.finish()));
  // One scratch canvas per active depth, reused for sibling folders in this frame.
  let depth=crate::photo_group::validate_plan(req.layers.iter().map(|l|l.group_scopes.as_slice()),n)?;
  if self.group_scratch_size!=n{self.group_scratch.clear();self.group_scratch_size=n;}
  self.group_scratch.truncate(depth);
  while self.group_scratch.len()<depth{self.group_scratch.push(device.create_buffer(&wgpu::BufferDescriptor{label:Some("isolated folder canvas"),size:n as u64,usage:wgpu::BufferUsages::STORAGE|wgpu::BufferUsages::COPY_DST,mapped_at_creation:false}));}
  let groups=&self.group_scratch;
  let mut previous:&[crate::photo_group::Scope]=&[];
  for (batch_index,layers) in req.layers.chunks(batch_layers).enumerate(){
   // Previous batch's GPU commands may execute while this batch decodes.
   let mut prepared=self.cache.prepare_videos(layers,device.limits().max_storage_buffer_binding_size as u64)?;
   // Bound queued resources to one batch before submitting the next one.
   if batch_index>0{device.poll(wgpu::Maintain::Wait);}
   for (offset,layer) in layers.iter().enumerate(){
   let index=batch_index*batch_layers+offset;
   let scopes=layer.group_scopes.as_slice();let common=crate::photo_group::prefix(previous,scopes);
   for d in (common..previous.len()).rev(){let dest=if d==0{&canvas.dest}else{&groups[d-1]};Self::merge_group(device,queue,pipeline,&self.uniform,&groups[d],dest,req.width,req.height,&previous[d],false);}
   for d in common..scopes.len(){let mut encoder=device.create_command_encoder(&wgpu::CommandEncoderDescriptor{label:Some("isolated folder clear")});encoder.clear_buffer(&groups[d],0,None);queue.submit(Some(encoder.finish()));}
   let clipped=scopes.last().is_some_and(|s|s.clipping)&&common==scopes.len();
   previous=scopes;let dest=if scopes.is_empty(){&canvas.dest}else{&groups[scopes.len()-1]};
   if crate::photo_adjustment::is_source(&layer.path){
    let (recipe,mask)=crate::photo_adjustment::parse_masked(&layer.path)?;let opacity=crate::photo_group::local_opacity(layer.transform.opacity,scopes);
    // Keep the mask in document-local 16:9 coordinates and transform it with the folder.
    let active_mask=mask.as_ref().filter(|m|m.enabled&&m.density>0);
    let mask_buffer=if let Some(m)=active_mask{let gray=m.bytes()?;let packed:Vec<u8>=gray.iter().flat_map(|&v|u32::from(v).to_le_bytes()).collect();Some(device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("adjustment grayscale mask"),contents:&packed,usage:wgpu::BufferUsages::STORAGE}))}else{None};
    let mut bytes=if let Some(m)=active_mask{let (mw,mh)=m.dimensions();params(req.width,req.height,mw,mh,layer.transform,false)}else{params(req.width,req.height,req.width,req.height,Transform::default(),false)};
    for (offset,value) in [(16,recipe.a as f32),(20,recipe.b as f32),(44,opacity)]{bytes[offset..offset+4].copy_from_slice(&value.to_le_bytes());}
    bytes[48..52].copy_from_slice(&recipe.shader_mode().to_le_bytes());bytes[60..64].copy_from_slice(&2u32.to_le_bytes());
    if let Some(m)=active_mask{bytes[52..56].copy_from_slice(&layer.transform.x.to_le_bytes());bytes[56..60].copy_from_slice(&layer.transform.y.to_le_bytes());bytes[60..64].copy_from_slice(&(3+m.density).to_le_bytes());}
    queue.write_buffer(&self.uniform,0,&bytes);
    // Channel parameters occupy the otherwise unused read-only source binding.
    let curve_buffer=recipe.curve_lut().map(|lut|{let packed:Vec<u8>=lut.iter().flatten().flat_map(|&v|u32::from(v).to_le_bytes()).collect();device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("curve LUT 411"),contents:&packed,usage:wgpu::BufferUsages::STORAGE})});
    let channel_buffer=recipe.channels.map(|channels|{let packed:Vec<u8>=channels.iter().flatten().flat_map(|&v|(v as u32).to_le_bytes()).collect();device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("RGB adjustment parameters"),contents:&packed,usage:wgpu::BufferUsages::STORAGE})});
    // Adjustment is strictly inside a group; root is a distinct read-only dummy binding.
    let lookup_buffer=recipe.lookup_words().map(|words|{let packed:Vec<u8>=words.iter().flat_map(|v|v.to_le_bytes()).collect();device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("RGB cube 415"),contents:&packed,usage:wgpu::BufferUsages::STORAGE})});
    let channel_buffer=curve_buffer.or(channel_buffer).or(lookup_buffer);
    let bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("document adjustment"),layout:&pipeline.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:channel_buffer.as_ref().unwrap_or(&canvas.dest).as_entire_binding()},wgpu::BindGroupEntry{binding:1,resource:dest.as_entire_binding()},wgpu::BindGroupEntry{binding:2,resource:self.uniform.as_entire_binding()},wgpu::BindGroupEntry{binding:3,resource:mask_buffer.as_ref().unwrap_or(&canvas.dest).as_entire_binding()}]});
    let mut encoder=device.create_command_encoder(&wgpu::CommandEncoderDescriptor{label:Some("adjust lower document composite")});{let mut pass=encoder.begin_compute_pass(&wgpu::ComputePassDescriptor{label:Some("adjustment"),timestamp_writes:None});pass.set_pipeline(pipeline);pass.set_bind_group(0,&bind,&[]);pass.dispatch_workgroups((req.width+7)/8,(req.height+7)/8,1);}queue.submit(Some(encoder.finish()));continue;
   }
   let paint=if let Some(path)=&layer.paint_path{
    let overlay=Layer{route578:None,path:path.clone(),transform:Transform::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]};
    let src=self.cache.get(device,queue,&mut self.mesh,&overlay,&mut prepared)?;
    Some((Arc::clone(&src.buffer),src.w,src.h))
   }else{None};
   let scene_buffer;
   let (buffer,w,h)=if let Some(scene)=&layer.scene{
    let payload=crate::mesh::scene_geometry(scene)?;let raster=self.mesh.get_or_insert_with(||crate::gpu_mesh::MeshRaster::new(device));scene_buffer=raster.raster_bytes(device,queue,&payload);self.cache.mesh_rasters+=1;(&scene_buffer,crate::mesh::WIDTH,crate::mesh::HEIGHT)
   }else if crate::puppet_mesh653::is_mesh(&layer.path){
    let frame=crate::puppet_mesh653::snapshot(&layer.path)?;
    let raster=self.puppet_gpu653.get_or_insert_with(||crate::gpu_puppet653::PuppetGpu653::new(device));
    scene_buffer=raster.raster(device,queue,&frame)?;(&scene_buffer,frame.width,frame.height)
   }else if crate::puppet_raster651::is_raster(&layer.path){
    let raster=crate::puppet_raster651::snapshot(&layer.path)?;
    let n=raster.rgba.len();
    if n as u64>device.limits().max_storage_buffer_binding_size as u64||n as u64>device.limits().max_buffer_size{return Err("puppet raster exceeds GPU limits".into())}
    // One grow-only upload buffer; each layer's submit precedes the next write.
    // Queue ordering guarantees the earlier dispatch sees its own RGBA bytes.
    if self.puppet_upload652.as_ref().map_or(true,|(capacity,_)|*capacity<n){self.puppet_upload652=Some((n,device.create_buffer(&wgpu::BufferDescriptor{label:Some("transient puppet RGBA reusable upload"),size:n as u64,usage:wgpu::BufferUsages::STORAGE|wgpu::BufferUsages::COPY_DST,mapped_at_creation:false})));}
    let buffer=&self.puppet_upload652.as_ref().unwrap().1;
    queue.write_buffer(buffer,0,raster.rgba.as_ref());
    (buffer,raster.width,raster.height)
   }else if crate::live_capture::is_live(&layer.path){
    // All placements of a source share the same frame-boundary snapshot.
    self.live_inputs.source(&layer.path)
   }else{let src=self.cache.get(device,queue,&mut self.mesh,layer,&mut prepared)?;(src.buffer.as_ref(),src.w,src.h)};
   if paint.as_ref().is_some_and(|(_,pw,ph)|(*pw,*ph)!=(w,h)){return Err("video paint source size changed".into())}
   let mut transform=layer.transform;transform.opacity=crate::photo_group::local_opacity(transform.opacity,scopes);
   let mut uniform=params(req.width,req.height,w,h,transform,index+1==req.layers.len()&&scopes.is_empty());
   if paint.is_some(){uniform[56..60].copy_from_slice(&1u32.to_le_bytes());}
   if clipped{uniform[56..60].copy_from_slice(&2u32.to_le_bytes());}
   queue.write_buffer(&self.uniform,0,&uniform);
   let bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("layer"),layout:&pipeline.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:buffer.as_entire_binding()},wgpu::BindGroupEntry{binding:1,resource:dest.as_entire_binding()},wgpu::BindGroupEntry{binding:2,resource:self.uniform.as_entire_binding()},wgpu::BindGroupEntry{binding:3,resource:paint.as_ref().map_or(buffer,|(b,_,_)|b.as_ref()).as_entire_binding()}]});
   let mut encoder=device.create_command_encoder(&wgpu::CommandEncoderDescriptor{label:Some("layer pass")});
   {let mut pass=encoder.begin_compute_pass(&wgpu::ComputePassDescriptor{label:Some("compose"),timestamp_writes:None});pass.set_pipeline(pipeline);pass.set_bind_group(0,&bind,&[]);pass.dispatch_workgroups((req.width+7)/8,(req.height+7)/8,1);}
   // Separate submits preserve per-layer uniform uploads and blend order.
   // No per-layer CPU wait: the queue owns referenced resources until completion.
   queue.submit(Some(encoder.finish()));
   if layer.scene.is_some()||crate::mesh::is_native(&layer.path){device.poll(wgpu::Maintain::Wait);}
   }
  }
  for d in (0..previous.len()).rev(){let dest=if d==0{&canvas.dest}else{&groups[d-1]};Self::merge_group(device,queue,pipeline,&self.uniform,&groups[d],dest,req.width,req.height,&previous[d],d==0);}
  Ok(None)
 }
 fn frame_batched(&mut self,req:&FrameRequest,out:&mut[u8],batch_layers:usize)->Result<(),String>{
  let n=req.bytes()?;if out.len()!=n{return Err("GPU output length mismatch".into())}
  // The ordinary CPU route never allocates or converts an output texture.
  self.texture_output=None;self.leased_outputs.trim_idle();
  if let Some(buffer)=self.compose_batched(req,batch_layers)?{
   if self.scene_readback.as_ref().map(|(size,_)|*size)!=Some(n){
    self.scene_readback=Some((n,self.device.create_buffer(&wgpu::BufferDescriptor{label:Some("solid scene readback"),size:n as u64,usage:wgpu::BufferUsages::COPY_DST|wgpu::BufferUsages::MAP_READ,mapped_at_creation:false})));self.scene_readback_allocations+=1;
   }
   let staging=&self.scene_readback.as_ref().unwrap().1;
   let mut encoder=self.device.create_command_encoder(&Default::default());encoder.copy_buffer_to_buffer(&buffer,0,staging,0,n as u64);self.queue.submit(Some(encoder.finish()));
   let slice=staging.slice(..);let(tx,rx)=std::sync::mpsc::channel();slice.map_async(wgpu::MapMode::Read,move|r|{let _=tx.send(r);});self.device.poll(wgpu::Maintain::Wait);rx.recv().map_err(|e|e.to_string())?.map_err(|e|e.to_string())?;
   {let view=slice.get_mapped_range();out.copy_from_slice(&view);}staging.unmap();return Ok(())
  }
  let canvas=self.canvas.as_mut().unwrap();let device=&self.device;let queue=&self.queue;
  let staging=canvas.staging.get_or_insert_with(||device.create_buffer(&wgpu::BufferDescriptor{label:Some("reusable readback"),size:n as u64,usage:wgpu::BufferUsages::COPY_DST|wgpu::BufferUsages::MAP_READ,mapped_at_creation:false}));
  let mut encoder=device.create_command_encoder(&wgpu::CommandEncoderDescriptor{label:Some("readback")});encoder.copy_buffer_to_buffer(&canvas.dest,0,staging,0,n as u64);queue.submit(Some(encoder.finish()));
  let slice=staging.slice(..);let(tx,rx)=std::sync::mpsc::channel();slice.map_async(wgpu::MapMode::Read,move|r|{let _=tx.send(r);});device.poll(wgpu::Maintain::Wait);
  rx.recv().map_err(|e|e.to_string())?.map_err(|e|e.to_string())?;
  {let view=slice.get_mapped_range();out.copy_from_slice(&view);}staging.unmap();Ok(())
 }
 fn texture_frame(&mut self,req:&FrameRequest)->Result<TextureFrameInfo,String>{
  req.bytes()?;
  if req.width>self.device.limits().max_texture_dimension_2d||req.height>self.device.limits().max_texture_dimension_2d{return Err("GPU output texture exceeds device limits".into())}
  let scene=self.compose_batched(req,VIDEO_BATCH_LAYERS)?;
  let buffer=match scene.as_ref(){Some(b)=>b,None=>&self.canvas.as_ref().unwrap().dest};
  let device=&self.device;let queue=&self.queue;
  let output=self.texture_output.get_or_insert_with(||TextureOutput::new(device));
  output.transfer(device,queue,buffer,req.width,req.height);
  Ok(TextureFrameInfo{width:req.width,height:req.height,generation:self.generation,allocations:output.allocations,transfers:output.transfers,bytes:req.width as u64*req.height as u64*4})
 }
 fn texture_lease_frame(&mut self,req:&FrameRequest)->Result<GpuTextureLease,TextureLeaseError>{
  req.bytes().map_err(TextureLeaseError::Failed)?;
  if req.width>self.device.limits().max_texture_dimension_2d||req.height>self.device.limits().max_texture_dimension_2d{return Err(TextureLeaseError::Failed("GPU leased output exceeds device limits".into()))}
  let device=&self.device;
  // Admission precedes composition. Busy is nonfatal and does not revoke existing leases.
  let (index,owner)=self.leased_outputs.reserve((req.width,req.height),||TextureOutput::new(device)).ok_or(TextureLeaseError::Busy)?;
  let scene=self.compose_batched(req,VIDEO_BATCH_LAYERS).map_err(TextureLeaseError::Failed)?;
  let buffer=match scene.as_ref(){Some(b)=>b,None=>&self.canvas.as_ref().unwrap().dest};
  let output=self.leased_outputs.value_mut(index);
  output.transfer(&self.device,&self.queue,buffer,req.width,req.height);
  let info=TextureFrameInfo{width:req.width,height:req.height,generation:self.generation,allocations:output.allocations,transfers:output.transfers,bytes:req.width as u64*req.height as u64*4};
  Ok(GpuTextureLease{owner,info})
 }
}
impl Drop for Renderer{fn drop(&mut self){if let Some(pending)=self.pending.take(){pending.cancel_unwanted(&HashMap::new());let _=pending.worker.join();}}}
pub fn render(req:&FrameRequest,out:&mut[u8])->Result<FrameInfo,String>{render_with_lookahead(req,out,false)}
pub fn render_with_lookahead(req:&FrameRequest,out:&mut[u8],predict:bool)->Result<FrameInfo,String>{render_impl(req,out,predict,false)}
/// Private, unpublished output only. On any error the caller MUST discard the entire buffer.
/// The ordinary API continues to guarantee output is unchanged on failure.
pub fn render_private_with_lookahead(req:&FrameRequest,out:&mut[u8],predict:bool)->Result<FrameInfo,String>{render_impl(req,out,predict,true)}
/// Submit same-device consumer commands while the output is borrowed. No CPU
/// readback or external OS texture handle. Consumer must use the supplied queue,
/// submit before returning, not retain views/bindings/commands of this texture,
/// and never call render/release recursively (the renderer lock is held).
/// A failed producer never calls the consumer. Validation errors discard renderer.
pub fn with_output_texture<T>(req:&FrameRequest,consume:impl FnOnce(&wgpu::Device,&wgpu::Queue,&wgpu::Texture,TextureFrameInfo)->Result<T,String>)->Result<T,String>{
 req.bytes()?;
 let mut slot=renderer_lock();if slot.is_none(){*slot=Some(Renderer::new()?)}
 let renderer=slot.as_mut().unwrap();
 renderer.collect_lookahead(req,false);renderer.cache.lookahead.clear();
 renderer.device.push_error_scope(wgpu::ErrorFilter::Validation);
 let result=renderer.texture_frame(req);
 if result.is_err(){renderer.device.poll(wgpu::Maintain::Wait);}
 let validation=pollster::block_on(renderer.device.pop_error_scope());
 if let Some(e)=validation{*slot=None;return Err(format!("GPU texture validation: {e}"))}
 let info=match result{Ok(info)=>info,Err(e)=>{*slot=None;return Err(e)}};
 renderer.device.push_error_scope(wgpu::ErrorFilter::Validation);
 let result=consume(&renderer.device,&renderer.queue,&renderer.texture_output.as_ref().unwrap().active.as_ref().unwrap().texture,info);
 // Bound in-flight frames and guarantee consumer commands complete before reuse.
 renderer.device.poll(wgpu::Maintain::Wait);
 let validation=pollster::block_on(renderer.device.pop_error_scope());
 if let Some(e)=validation{*slot=None;return Err(format!("GPU consumer validation: {e}"))}
 if result.is_err(){*slot=None;}
 result
}
/// Produce a GPU frame whose contents cannot be overwritten by a later leased
/// frame until the final lease clone is dropped. No CPU readback. Busy is a
/// recoverable backpressure result, not a renderer failure. No external handles.
pub fn lease_output_texture(req:&FrameRequest)->Result<GpuTextureLease,TextureLeaseError>{lease_output_texture_for(req,false,false,None)}
/// Explicit external consumer admission. On Windows choose DX12 only for a
/// shared request; ordinary preview preserves its existing default backend.
/// Never replace a renderer while any of its texture leases remain pinned.
pub fn lease_shared_output_texture(req:&FrameRequest)->Result<GpuTextureLease,TextureLeaseError>{lease_output_texture_for(req,true,false,None)}
pub fn lease_output_texture_with_lookahead(req:&FrameRequest,predict:bool)->Result<GpuTextureLease,TextureLeaseError>{lease_output_texture_for(req,false,predict,None)}
pub fn lease_shared_output_texture_with_lookahead(req:&FrameRequest,predict:bool)->Result<GpuTextureLease,TextureLeaseError>{lease_output_texture_for(req,true,predict,None)}
#[cfg(target_os="windows")]
pub fn lease_shared_output_texture_for_adapter764(req:&FrameRequest,predict:bool,luid:[u32;2])->Result<GpuTextureLease,TextureLeaseError>{
 lease_output_texture_for(req,true,predict,Some(luid))
}
fn lease_output_texture_for(req:&FrameRequest,_sharing:bool,predict:bool,_adapter_luid:Option<[u32;2]>)->Result<GpuTextureLease,TextureLeaseError>{
 req.bytes().map_err(TextureLeaseError::Failed)?;
 let mut slot=renderer_lock();
 #[cfg(target_os="windows")]
 if _sharing&&slot.as_ref().map_or(true,|r|r.backend!=wgpu::Backend::Dx12||_adapter_luid.is_some_and(|luid|r.dx12_luid!=Some(luid))){
  if slot.as_ref().is_some_and(|r|r.leased_outputs.stats().1!=0){return Err(TextureLeaseError::Busy)}
  // Only commit after creating the new backend successfully. A failed request
  // leaves the existing Vulkan preview device intact.
  let candidate=match _adapter_luid{Some(luid)=>Renderer::new_for_dx12_luid(luid),None=>Renderer::new_for(wgpu::Backends::DX12)}.map_err(TextureLeaseError::Failed)?;*slot=Some(candidate);
 }
 if slot.is_none(){*slot=Some(Renderer::new().map_err(TextureLeaseError::Failed)?)}
 let renderer=slot.as_mut().unwrap();
 renderer.collect_lookahead(req,predict);if !predict{renderer.cache.lookahead.clear();}
 renderer.device.push_error_scope(wgpu::ErrorFilter::Validation);
 let result=renderer.texture_lease_frame(req);
 // Producer completion before publishing the token. No map or CPU pixel copy.
 if !matches!(&result,Err(TextureLeaseError::Busy)){renderer.device.poll(wgpu::Maintain::Wait);}
 let validation=pollster::block_on(renderer.device.pop_error_scope());
 if let Some(e)=validation{*slot=None;return Err(TextureLeaseError::Failed(format!("GPU lease validation: {e}")))}
 if matches!(&result,Ok(_))&&predict&&req.scene.is_none(){renderer.retain_lookahead(req);if renderer.cache.lookahead.is_empty(){renderer.start_lookahead(req);}}
 if matches!(&result,Err(TextureLeaseError::Failed(_))){*slot=None;}
 result
}
/// Borrow a leased texture on its original device. Like with_output_texture,
/// commands must be submitted before returning; do not retain GPU resources,
/// write the texture, or call the renderer recursively. GPU work is complete
/// before returning. Native external synchronization is not provided here.
pub fn with_leased_output_texture<T>(lease:&GpuTextureLease,consume:impl FnOnce(&wgpu::Device,&wgpu::Queue,&wgpu::Texture,TextureFrameInfo)->Result<T,String>)->Result<T,String>{
 let mut slot=renderer_lock();let renderer=slot.as_mut().ok_or("GPU texture lease expired")?;
 if renderer.generation!=lease.info.generation{return Err("GPU texture lease generation expired".into())}
 let output=renderer.leased_outputs.find(&lease.owner).ok_or("GPU texture lease expired")?;
 let texture=&output.active.as_ref().ok_or("GPU leased output unavailable")?.texture;
 renderer.device.push_error_scope(wgpu::ErrorFilter::Validation);
 let result=consume(&renderer.device,&renderer.queue,texture,lease.info);
 renderer.device.poll(wgpu::Maintain::Wait);
 let validation=pollster::block_on(renderer.device.pop_error_scope());
 if let Some(e)=validation{*slot=None;return Err(format!("GPU leased consumer validation: {e}"))}
 if result.is_err(){*slot=None;}
 result
}
#[cfg(any(target_os="ios",target_os="macos"))]
fn with_apple_preview_output<T>(lease:&GpuTextureLease,consume:impl FnOnce(&wgpu::Device,&wgpu::Queue,&mut Option<wgpu::RenderPipeline>,&wgpu::Texture,TextureFrameInfo)->Result<T,String>)->Result<T,String>{
 let mut slot=renderer_lock();let renderer=slot.as_mut().ok_or("GPU texture lease expired")?;
 if renderer.generation!=lease.info.generation{return Err("GPU texture lease generation expired".into())}
 let output=renderer.leased_outputs.find(&lease.owner).ok_or("GPU texture lease expired")?;
 let texture=&output.active.as_ref().ok_or("GPU leased output unavailable")?.texture;
 renderer.device.push_error_scope(wgpu::ErrorFilter::Validation);
 let result=consume(&renderer.device,&renderer.queue,&mut renderer.metal_preview_pipeline,texture,lease.info);
 renderer.device.poll(wgpu::Maintain::Wait);
 let validation=pollster::block_on(renderer.device.pop_error_scope());
 if let Some(e)=validation{*slot=None;return Err(format!("GPU leased consumer validation: {e}"))}
 if result.is_err(){*slot=None;}
 result
}
/// Release unpinned pool textures, without revoking outstanding leases.
pub fn trim_output_texture_leases(){if let Some(r)=renderer_lock().as_mut(){r.leased_outputs.trim_idle();}}
/// Allocated slots, pinned slots, nominal RGBA bytes; excludes other GPU allocations.
pub fn output_texture_lease_stats()->(usize,usize,u64){renderer_lock().as_ref().map(|r|r.leased_outputs.stats()).unwrap_or_default()}
fn render_impl(req:&FrameRequest,out:&mut[u8],predict:bool,private:bool)->Result<FrameInfo,String>{
 let n=req.bytes()?;if out.len()!=n{return Err("GPU output length mismatch".into())}
 let mut slot=renderer_lock();if slot.is_none(){*slot=Some(Renderer::new()?)}
 let renderer=slot.as_mut().unwrap();
 // Do not publish partial readback on failure. Preserve the API's output-on-success contract.
 renderer.collect_lookahead(req,predict);
 let mut pixels=if private{Vec::new()}else{std::mem::take(&mut renderer.scratch)};
 if !private{pixels.resize(n,0);}
 renderer.device.push_error_scope(wgpu::ErrorFilter::Validation);
 let result=if private{renderer.frame(req,out)}else{renderer.frame(req,&mut pixels)};
 if result.is_err(){renderer.device.poll(wgpu::Maintain::Wait);}
 let validation=pollster::block_on(renderer.device.pop_error_scope());
 if let Some(e)=validation{*slot=None;return Err(format!("GPU validation: {e}"))}
 if let Err(e)=result{*slot=None;return Err(e)}
 if predict&&req.scene.is_none(){renderer.retain_lookahead(req);if renderer.cache.lookahead.is_empty(){renderer.start_lookahead(req);}}
 else{renderer.cache.lookahead.clear();}
 let info=FrameInfo{adapter:renderer.adapter.clone(),generation:renderer.generation,cache_hits:renderer.cache.hits,uploads:renderer.cache.uploads,cache_bytes:renderer.cache.bytes,canvas_allocations:renderer.canvas_allocations,mesh_rasters:renderer.cache.mesh_rasters,retained_video_sessions:renderer.cache.decoder_pool.touched.len(),indexed_video_sources:renderer.cache.videos.len(),prefetched_video_frames:renderer.cache.prefetched_video_frames,parallel_video_batches:renderer.cache.parallel_video_batches,lookahead_hits:renderer.cache.lookahead_hits,lookahead_scheduled:renderer.lookahead_scheduled,lookahead_cancelled:renderer.lookahead_cancelled,scene_readback_allocations:renderer.scene_readback_allocations,canvas_reuses:renderer.canvas_reuses,idle_canvas_bytes:renderer.idle_canvases.iter().map(Canvas::retained_bytes).sum(),private_readback:private,live_gpu_allocations:renderer.live_inputs.allocations,live_gpu_uploads:renderer.live_inputs.uploads,live_gpu_reuses:renderer.live_inputs.reuses,live_gpu_bytes:renderer.live_inputs.bytes()};
 if !private{out.copy_from_slice(&pixels);if pixels.capacity()<=SCRATCH_RETAIN_BYTES{renderer.scratch=pixels;}}Ok(info)
}
#[cfg(test)]mod tests{use super::*;#[test]fn bounds_and_uniform(){let t=Transform::default();let mut r=FrameRequest{preview_decode:false,width:960,height:540,scene:None,layers:vec![Layer{route578:None,path:"a.png".into(),transform:t,source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]}]};assert_eq!(r.bytes().unwrap(),2073600);assert_eq!(&params(960,540,1920,1080,t,true)[40..44],&0.5f32.to_le_bytes());let mut blend=t;blend.blend=crate::visual::Blend::Overlay;let packed=params(960,540,1920,1080,blend,true);assert_eq!(&packed[48..52],&3u32.to_le_bytes());assert_eq!(&packed[52..56],&1u32.to_le_bytes());assert_eq!(&params(960,540,1920,1080,blend,false)[52..56],&0u32.to_le_bytes());r.width=7680;r.height=4320;assert_eq!(r.bytes().unwrap(),132710400);r.width=8192;r.height=8192;assert!(r.bytes().is_err());}}

#[cfg(test)]mod scene_gpu_tests{
 use super::*;use crate::scene_pose::{Pose,RenderObject,SceneRequest};
 #[test]#[ignore="requires native GPU adapter"]fn shared_scene_occlusion_is_order_independent(){
  let path=std::env::temp_dir().join(format!("avs-next-scene-depth-{}.avsm",std::process::id()));std::fs::write(&path,br#"{"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[50,120,180]}"#).unwrap();let path_str=path.to_string_lossy().into_owned();
  let mut req=FrameRequest{preview_decode:false,width:960,height:540,layers:vec![],scene:Some(SceneRequest{view_fit:None,objects:vec![RenderObject{path:path_str.clone(),pose:Pose{location:[0.,-3.,0.],..Pose::default()},selected:true,shape_time853:None},RenderObject{path:path_str,pose:Pose{location:[0.,3.,0.],..Pose::default()},selected:false,shape_time853:None}],yaw:0.,pitch:0.,zoom:1.,material:false,lighting:None,camera:None})};
  let mut a=vec![0;req.bytes().unwrap()];let mut b=a.clone();render(&req,&mut a).unwrap();req.scene.as_mut().unwrap().objects.reverse();render(&req,&mut b).unwrap();let center=(270*960+480)*4;assert_eq!(&a[center..center+4],&b[center..center+4]);assert_eq!(a[center+3],255);assert!(a[center]>a[center+2]);std::fs::remove_file(path).unwrap();
 }
}

#[cfg(test)]mod camera_gpu_tests{
 use super::*;use crate::scene_pose::{Pose,RenderObject,SceneRequest,SceneRender};
 #[test]#[ignore="requires native GPU adapter"]fn saved_camera_projection_clip_and_light(){
  let path=std::env::temp_dir().join(format!("avs-camera-{}.avsm",std::process::id()));std::fs::write(&path,br#"{"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[180,180,180]}"#).unwrap();
  let mut req=FrameRequest{preview_decode:false,width:960,height:540,layers:vec![],scene:Some(SceneRequest{view_fit:None,objects:vec![RenderObject{path:path.to_string_lossy().into_owned(),pose:Pose::default(),selected:false,shape_time853:None}],yaw:0.,pitch:0.,zoom:1.,material:true,lighting:None,camera:Some(SceneRender::default())})};
  let mut a=vec![0;req.bytes().unwrap()];let mut b=a.clone();let center=(270*960+480)*4;
  render(&req,&mut a).unwrap();assert_eq!(a[center+3],255);
  req.scene.as_mut().unwrap().camera.as_mut().unwrap().perspective=false;render(&req,&mut b).unwrap();assert_eq!(b[center+3],255);assert_ne!(a,b);
  let c=req.scene.as_mut().unwrap().camera.as_mut().unwrap();c.light_strength=0.;c.ambient=0.;render(&req,&mut b).unwrap();assert_eq!(&b[center..center+4],&[0,0,0,255]);
  let c=req.scene.as_mut().unwrap().camera.as_mut().unwrap();c.perspective=true;c.rotation=[0.;3];c.location=[0.,0.,-5.];render(&req,&mut b).unwrap();assert!(b.chunks_exact(4).all(|pixel|pixel[3]==0));
  std::fs::remove_file(path).unwrap();
 }
}

#[cfg(test)] mod camera_output331_tests {
 use super::*;use crate::scene_pose::{Pose,RenderObject,SceneRequest,SceneRender};
 fn request(path:String)->FrameRequest{FrameRequest{preview_decode:false,width:1080,height:1080,layers:vec![],scene:Some(SceneRequest{view_fit:None,objects:vec![RenderObject{path,pose:Pose::default(),selected:false,shape_time853:None}],yaw:0.,pitch:0.,zoom:1.,material:true,lighting:None,camera:Some(SceneRender::default())})}}
 #[test] fn size_admission(){let mut r=request("a.avsm".into());assert_eq!(r.bytes().unwrap(),1080*1080*4);r.width=1920;r.height=1920;assert_eq!(r.bytes().unwrap(),1920*1920*4);r.width=1921;assert!(r.bytes().is_err());r.width=0;assert!(r.bytes().is_err());r.width=1080;r.scene.as_mut().unwrap().camera=None;assert!(r.bytes().is_err());r.width=960;r.height=540;assert!(r.bytes().is_ok());}
 #[test] #[ignore="requires native GPU adapter"] fn actual_camera_pixels_with_unaligned_rows(){
  let path=std::env::temp_dir().join(format!("avs-camera-output331-{}.avsm",std::process::id()));std::fs::write(&path,br#"{"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[180,180,180]}"#).unwrap();
  let mut r=request(path.to_string_lossy().into_owned());
  for (w,h) in [(1080,1080),(1920,1080),(1080,1920),(960,540),(101,101)]{r.width=w;r.height=h;let mut out=vec![0;r.bytes().unwrap()];render(&r,&mut out).unwrap();let center=((h/2*w+w/2)*4)as usize;assert_eq!(out[center+3],255);assert_eq!(out[3],0);}
  std::fs::remove_file(path).unwrap();
 }
}

#[cfg(test)]mod decoder_pool332_tests{
 use super::*;
 #[test]fn four_streams_do_not_thrash(){let mut p=DecoderPool::default();for tick in 0..1000{assert_eq!(p.touch(&format!("video{}",tick%4),tick),None);}assert_eq!(p.touched.len(),4);assert_eq!(p.touch("fifth",1000),Some("video0".into()));assert_eq!(p.touched.len(),4);p.forget("video1");assert_eq!(p.touch("sixth",1001),None);}
 #[test]fn revisited_session_is_not_evicted(){let mut p=DecoderPool::default();for i in 0..4{p.touch(&format!("{i}"),i);}p.touch("0",4);assert_eq!(p.touch("new",5),Some("1".into()));}
}

#[cfg(test)]mod video_batch333_tests{
 use super::*;
 #[test]fn admission_is_bounded_and_unique(){
  let mut paths=std::collections::HashSet::new();let mut bytes=0;
  assert!(admit_video_job(&mut paths,&mut bytes,"a",32*1024*1024));
  assert!(!admit_video_job(&mut paths,&mut bytes,"a",1));
  assert!(!admit_video_job(&mut paths,&mut bytes,"b",33*1024*1024));
  assert!(admit_video_job(&mut paths,&mut bytes,"b",32*1024*1024-2));
  assert!(admit_video_job(&mut paths,&mut bytes,"c",1));
  assert!(!admit_video_job(&mut paths,&mut bytes,"d",0));
  assert!(admit_video_job(&mut paths,&mut bytes,"d",1));
  assert!(!admit_video_job(&mut paths,&mut bytes,"e",1));
  assert_eq!(bytes,VIDEO_PREFETCH_BYTES);
 }
 fn layers(dir:&Path)->Vec<Layer>{
  let fixture=Path::new(concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi"));
  (0..4).map(|i|{let path=dir.join(format!("{i}.avi"));std::fs::copy(fixture,&path).unwrap();Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Transform::default(),source_time:Some([i,30]),stream_id:None,scene:None,paint_path:None,group_scopes:vec![]}}).collect()
 }
 #[test]fn exact_parallel_avi_frames_and_duplicate_fallback(){
  let dir=std::env::temp_dir().join(format!("avs-batch333-cpu-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let mut layers=layers(&dir);let mut duplicate=layers[0].clone();duplicate.source_time=Some([4,30]);layers.push(duplicate);
  let mut cache=Cache::default();let ready=cache.prepare_videos(&layers[..4],u64::MAX).unwrap();assert_eq!(ready.len(),4);assert_eq!(cache.parallel_video_batches,1);
  for l in &layers[..4]{let src=crate::video::AviSource::open(&l.path).unwrap();let i=src.frame_index(l.source_time.unwrap()).unwrap();assert!(matches!(&ready[&(l.path.clone(),i)].1,DecodedVideo::Cpu(p) if *p==src.rgba(&l.path,i).unwrap()));}
  let duplicate=cache.prepare_videos(&[layers[0].clone(),layers[4].clone()],u64::MAX).unwrap();assert_eq!(duplicate.len(),1);
  let mut independent=layers[4].clone();independent.stream_id=Some("second-clip".into());
  let ready=cache.prepare_videos(&[layers[0].clone(),independent.clone()],u64::MAX).unwrap();assert_eq!(ready.len(),2);
  independent.source_time=layers[0].source_time;
  let shared=cache.prepare_videos(&[layers[0].clone(),independent],u64::MAX).unwrap();assert_eq!(shared.len(),1);
  std::fs::remove_dir_all(dir).unwrap();
 }
 #[test]#[ignore="requires native GPU adapter"]fn serial_and_batched_pixels_match(){
  let dir=std::env::temp_dir().join(format!("avs-batch333-gpu-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let mut layers=layers(&dir);for (i,l) in layers.iter_mut().enumerate(){l.transform.x=i as f32*0.08;l.transform.opacity=0.5+i as f32*0.1;}
  let mut repeated=layers[0].clone();repeated.source_time=Some([4,30]);layers.push(repeated);
  let req=FrameRequest{preview_decode:false,width:320,height:180,layers,scene:None};let mut a=vec![0;req.bytes().unwrap()];let mut b=a.clone();
  let mut gpu=Renderer::new().unwrap();gpu.frame_batched(&req,&mut a,1).unwrap();gpu.cache=Cache::default();gpu.frame(&req,&mut b).unwrap();assert_eq!(a,b);assert_eq!(gpu.cache.parallel_video_batches,1);
  std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod lookahead335_tests{
 use super::*;
 fn fixture()->String{concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi").to_owned()}
 fn layer(i:u64)->Layer{Layer{route578:None,path:fixture(),transform:Transform::default(),source_time:Some([i,30]),stream_id:Some("a".into()),scene:None,paint_path:None,group_scopes:vec![]}}
 #[test]fn next_ordinal_budget_and_exact_pixels(){
  let mut cache=Cache::default();let a=layer(0);let saved=stamp(&a.path).unwrap();
  assert!(cache.lookahead_jobs(&[a.clone()],u64::MAX).is_empty());
  let (source,_)=cache.resolve_video(&a,saved).unwrap().unwrap();
  assert!(cache.lookahead_jobs(&[a.clone()],1).is_empty());
  let jobs=cache.lookahead_jobs(&[a.clone(),a],u64::MAX);assert_eq!(jobs.len(),1);assert_eq!(jobs[0].index,1);
  let (key,value)=jobs.into_iter().next().unwrap().decode().unwrap();assert!(matches!(&value.1,DecodedVideo::Cpu(p) if *p==source.rgba(&key.0,1).unwrap()));
  cache.lookahead.insert(key,value);assert!(cache.prepare_videos(&[layer(1)],u64::MAX).unwrap().is_empty());
  assert_eq!(cache.prepare_videos(&[layer(3)],u64::MAX).unwrap().len(),1);
  assert!(cache.lookahead_jobs(&[layer((source.frame_count()-1) as u64)],u64::MAX).is_empty());
 }
 #[test]#[ignore="requires native GPU adapter"]fn prediction_repeat_seek_and_canvas_clear(){
  let mut req=FrameRequest{preview_decode:false,width:32,height:24,layers:vec![layer(0)],scene:None};let mut a=vec![0;req.bytes().unwrap()];let mut b=a.clone();
  release();let first=render_with_lookahead(&req,&mut a,true).unwrap();assert_eq!(first.lookahead_scheduled,1);
  render_with_lookahead(&req,&mut b,true).unwrap();assert_eq!(a,b);
  req.layers[0].source_time=Some([1,30]);let second=render_with_lookahead(&req,&mut a,true).unwrap();assert_eq!(second.lookahead_hits,1);assert_eq!(first.canvas_allocations,second.canvas_allocations);
  req.layers[0].source_time=Some([4,30]);req.layers[0].transform.scale=0.5;render_with_lookahead(&req,&mut a,false).unwrap();
  release();render(&req,&mut b).unwrap();assert_eq!(a,b);assert_eq!(&a[..4],&[0,0,0,255]);release();
 }
}

#[cfg(test)]mod prediction336_tests{
 use super::*;
 #[test]fn cancel_only_unwanted_predictions(){
  let stamp=Stamp{len:1,modified:std::time::UNIX_EPOCH};
  let different=Stamp{len:2,..stamp};
  let keep=Arc::new(AtomicBool::new(false));let seek=Arc::new(AtomicBool::new(false));let changed=Arc::new(AtomicBool::new(false));
  let pending=PendingPrediction{tickets:vec![PredictionTicket{key:("a".into(),2),stamp,cancelled:keep.clone()},PredictionTicket{key:("b".into(),5),stamp,cancelled:seek.clone()},PredictionTicket{key:("c".into(),1),stamp,cancelled:changed.clone()}],worker:std::thread::spawn(PreparedVideo::new)};
  let wanted=HashMap::from([(("a".into(),2),stamp),(("b".into(),20),stamp),(("c".into(),1),different)]);
  assert_eq!(pending.cancel_unwanted(&wanted),2);assert!(!keep.load(Ordering::Acquire));assert!(seek.load(Ordering::Acquire));assert!(changed.load(Ordering::Acquire));
  assert_eq!(pending.cancel_unwanted(&wanted),0);assert_eq!(pending.cancel_unwanted(&HashMap::new()),1);assert!(keep.load(Ordering::Acquire));pending.worker.join().unwrap();
 }
}

#[cfg(test)]mod live_capture_gpu_tests{
 use super::*;
 #[test]#[ignore="requires native GPU adapter"]fn live_frame_visible_and_stop_clears(){
  let id="fe0123456789abcdfe0123456789abcd";let token=crate::live_capture::open(id).unwrap();
  let frame=[12u8,48,96,255].repeat(crate::live_capture::BYTES/4);crate::live_capture::push(id,token,1,&frame).unwrap();
  let req=FrameRequest{preview_decode:false,width:64,height:36,scene:None,layers:vec![Layer{route578:None,path:format!("avs-live://{id}"),transform:Transform::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]}]};
  let mut out=vec![0;req.bytes().unwrap()];let first=render(&req,&mut out);crate::live_capture::close(id,token);first.unwrap();assert!(out.chunks_exact(4).all(|p|p==[12,48,96,255]));
  render(&req,&mut out).unwrap();assert!(out.chunks_exact(4).all(|p|p==[0,0,0,255]));
 }
}

#[cfg(test)] mod output_texture377_tests {
 use super::*;
 // Readback is test-only; the public texture route does not map GPU memory.
 pub(super) fn read_texture(device:&wgpu::Device,queue:&wgpu::Queue,texture:&wgpu::Texture,info:TextureFrameInfo)->Result<(TextureFrameInfo,Vec<u8>),String>{
  let row=info.width*4;let pitch=(row+255)/256*256;
  let buffer=device.create_buffer(&wgpu::BufferDescriptor{label:Some("texture test readback"),size:pitch as u64*info.height as u64,usage:wgpu::BufferUsages::COPY_DST|wgpu::BufferUsages::MAP_READ,mapped_at_creation:false});
  let mut encoder=device.create_command_encoder(&Default::default());
  encoder.copy_texture_to_buffer(wgpu::ImageCopyTexture{texture,mip_level:0,origin:wgpu::Origin3d::ZERO,aspect:wgpu::TextureAspect::All},wgpu::ImageCopyBuffer{buffer:&buffer,layout:wgpu::ImageDataLayout{offset:0,bytes_per_row:Some(pitch),rows_per_image:Some(info.height)}},wgpu::Extent3d{width:info.width,height:info.height,depth_or_array_layers:1});queue.submit(Some(encoder.finish()));
  let slice=buffer.slice(..);let(tx,rx)=std::sync::mpsc::channel();slice.map_async(wgpu::MapMode::Read,move|r|{let _=tx.send(r);});device.poll(wgpu::Maintain::Wait);rx.recv().map_err(|e|e.to_string())?.map_err(|e|e.to_string())?;
  let mut pixels=Vec::new();{let view=slice.get_mapped_range();for line in view.chunks_exact(pitch as usize){pixels.extend_from_slice(&line[..row as usize]);}}buffer.unmap();Ok((info,pixels))
 }
 #[test]#[ignore="requires native GPU adapter"]fn output_texture_pixels_reuse_resize_and_errors(){
  release();let path=std::env::temp_dir().join(format!("avs-texture377-{}.png",std::process::id()));
  image::RgbaImage::from_fn(65,33,|x,y|image::Rgba([(x*17)as u8,(y*31)as u8,(x*y)as u8,((x+y)*13)as u8])).save(&path).unwrap();
  let mut req=FrameRequest{preview_decode:false,width:65,height:33,scene:None,layers:vec![Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Transform::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]}]};
  let mut expected=vec![0;req.bytes().unwrap()];render(&req,&mut expected).unwrap();
  let (a,first)=with_output_texture(&req,read_texture).unwrap();assert_eq!(first,expected);assert_eq!((a.allocations,a.transfers,a.bytes),(1,1,65*33*4));
  let (b,repeat)=with_output_texture(&req,read_texture).unwrap();assert_eq!(repeat,expected);assert_eq!((b.allocations,b.transfers,b.generation),(1,2,a.generation));
  req.width=129;req.height=71;let(c,changed)=with_output_texture(&req,read_texture).unwrap();assert_eq!((c.allocations,c.transfers),(2,3));
  let mut resized=vec![0;req.bytes().unwrap()];render(&req,&mut resized).unwrap();assert_eq!(changed,resized);
  let(d,_)=with_output_texture(&req,read_texture).unwrap();assert_eq!((d.allocations,d.transfers),(1,1)); // CPU route releases texture
  req.width=0;assert!(with_output_texture(&req,|_,_,_,_|->Result<(),String>{panic!("invalid request published")}).is_err());
  req.width=129;req.layers[0].path.push_str(".missing");assert!(with_output_texture(&req,|_,_,_,_|->Result<(),String>{panic!("failed frame published")}).is_err());
  release();std::fs::remove_file(path).unwrap();
 }
 #[test]#[ignore="requires native GPU adapter"]fn output_texture_scene_pixels(){
  use crate::scene_pose::{Pose,RenderObject,SceneRequest,SceneRender};
  release();let path=std::env::temp_dir().join(format!("avs-texture377-scene-{}.avsm",std::process::id()));std::fs::write(&path,br#"{"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[50,120,180]}"#).unwrap();
  let req=FrameRequest{preview_decode:false,width:319,height:181,layers:vec![],scene:Some(SceneRequest{view_fit:None,objects:vec![RenderObject{path:path.to_string_lossy().into_owned(),pose:Pose::default(),selected:false,shape_time853:None}],yaw:0.,pitch:0.,zoom:1.,material:true,lighting:None,camera:Some(SceneRender::default())})};
  let mut expected=vec![0;req.bytes().unwrap()];render(&req,&mut expected).unwrap();let(_,actual)=with_output_texture(&req,read_texture).unwrap();assert_eq!(actual,expected);release();std::fs::remove_file(path).unwrap();
 }
}

#[cfg(test)] mod output_texture378_tests {
 use super::*;
 use super::output_texture377_tests::read_texture;
 #[test]#[ignore="requires native GPU adapter"]fn lease_pins_pixels_across_frames_resize_cpu_and_reset(){
  release();let path=std::env::temp_dir().join(format!("avs-lease378-{}.png",std::process::id()));
  image::RgbaImage::from_pixel(65,33,image::Rgba([52,96,180,255])).save(&path).unwrap();
  let mut req=FrameRequest{preview_decode:false,width:65,height:33,scene:None,layers:vec![Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Transform::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]}]};
  let a=lease_output_texture(&req).unwrap();let held=a.clone();let (_,first)=with_leased_output_texture(&a,read_texture).unwrap();
  req.layers[0].transform.opacity=0.0;let b=lease_output_texture(&req).unwrap();let (_,second)=with_leased_output_texture(&b,read_texture).unwrap();assert_ne!(first,second);
  req.width=129;req.height=71;let c=lease_output_texture(&req).unwrap();assert!(matches!(lease_output_texture(&req),Err(TextureLeaseError::Busy)));
  assert_eq!(with_leased_output_texture(&a,read_texture).unwrap().1,first);drop(a);assert!(matches!(lease_output_texture(&req),Err(TextureLeaseError::Busy)));
  let mut cpu=vec![0;req.bytes().unwrap()];render(&req,&mut cpu).unwrap();assert_eq!(with_leased_output_texture(&held,read_texture).unwrap().1,first);assert_eq!(with_leased_output_texture(&c,read_texture).unwrap().1,cpu);
  drop(held);let d=lease_output_texture(&req).unwrap();assert_eq!(output_texture_lease_stats().1,3);drop(b);drop(c);trim_output_texture_leases();assert_eq!(output_texture_lease_stats().0,1);
  release();assert!(with_leased_output_texture(&d,|_,_,_,_|->Result<(),String>{panic!("expired lease published")}).is_err());
  let e=lease_output_texture(&req).unwrap();assert_ne!(d.info().generation,e.info().generation);assert!(with_leased_output_texture(&d,|_,_,_,_|Ok(())).is_err());release();std::fs::remove_file(path).unwrap();
 }
}

#[cfg(all(test,any(target_os="linux",target_os="android",target_os="windows")))]
mod shared380_tests {
 use super::*;
 #[cfg(target_os="windows")]use super::dx12_shared::export;
 #[cfg(any(target_os="linux",target_os="android"))]use super::vulkan_shared::export;
 #[test]#[ignore="requires supported native GPU and external-memory driver"]
 fn native_shared_handle_and_expired_lease(){
  release();let path=std::env::temp_dir().join(format!("avs-shared380-{}.png",std::process::id()));
  image::RgbaImage::from_pixel(65,33,image::Rgba([52,96,180,255])).save(&path).unwrap();
  let req=FrameRequest{preview_decode:false,width:65,height:33,scene:None,layers:vec![Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Transform::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]}]};
  let lease=lease_shared_output_texture(&req).unwrap();let a=export(&lease).unwrap();let b=export(&lease).unwrap();
  assert_eq!((a.info.width,a.info.height,a.info.bytes),(65,33,65*33*4));
  #[cfg(target_os="linux")]{use std::os::fd::AsRawFd;assert_ne!(a.fd.as_raw_fd(),b.fd.as_raw_fd());assert!(a.fd.try_clone().is_ok());assert!(a.allocation_size>=a.info.bytes);}
  #[cfg(target_os="android")]{assert!(!a.buffer.as_ptr().is_null());assert_ne!(a.buffer.as_ptr(),b.buffer.as_ptr());}
  #[cfg(target_os="windows")]{use std::os::windows::io::AsRawHandle;assert_ne!(a.handle.as_raw_handle(),b.handle.as_raw_handle());assert!(a.handle.try_clone().is_ok());
   with_leased_output_texture(&lease,|device,_,_,_|{use winapi::{Interface,um::d3d12::ID3D12Resource};let native=unsafe{device.as_hal::<wgpu::hal::api::Dx12,_,_>(|h|h.map(|h|h.raw_device().clone()))}.flatten().unwrap();let mut resource=d3d12::Resource::null();let hr=unsafe{native.OpenSharedHandle(a.handle.as_raw_handle().cast(),&ID3D12Resource::uuidof(),resource.mut_void())};assert!(hr>=0&&!resource.is_null());Ok(())}).unwrap();}
  release();assert!(export(&lease).is_err());drop((a,b));std::fs::remove_file(path).unwrap();
 }
}

#[cfg(test)]mod isolated_group_tests{
 use super::*;
 #[test]#[ignore="requires native GPU"]fn isolated_group_does_not_blend_with_outside_and_applies_opacity_once(){
  use crate::{photo_group::Scope,visual::Blend};
  let dir=std::env::temp_dir().join(format!("avs-group400-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let make=|name:&str,color:[u8;4],blend:Blend,opacity:f32,group_scopes:Vec<Scope>|{let path=dir.join(name);image::RgbaImage::from_pixel(2,2,image::Rgba(color)).save(&path).unwrap();let mut transform=Transform::default();transform.blend=blend;transform.opacity=opacity;Layer{route578:None,path:path.to_string_lossy().into_owned(),transform,source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes}};
  let bg=make("bg.png",[255,0,0,255],Blend::Normal,1.,vec![]);let group=vec![Scope{id:"g".into(),opacity:0.5,clipping:false,wipe569:None}];let green=make("green.png",[0,255,0,255],Blend::Multiply,0.5,group.clone());let blue=make("blue.png",[0,0,255,255],Blend::Normal,0.5,group);
  let mut req=FrameRequest{preview_decode:false,width:2,height:2,layers:vec![bg,green],scene:None};let mut out=vec![0;16];let mut r=Renderer::new().unwrap();r.frame_batched(&req,&mut out,1).unwrap();for px in out.chunks_exact(4){assert!((px[0] as i16-127).abs()<=2&&(px[1] as i16-128).abs()<=2&&px[2]==0&&px[3]==255,"{px:?}");}
  req.layers.push(blue);r.frame_batched(&req,&mut out,1).unwrap();for px in out.chunks_exact(4){assert!((px[0] as i16-127).abs()<=2&&px[1]<=1&&(px[2] as i16-128).abs()<=2&&px[3]==255,"{px:?}");}
  for l in &mut req.layers{l.group_scopes.clear();}r.frame_batched(&req,&mut out,2).unwrap();assert!(r.group_scratch.is_empty());std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod document_adjustment401_tests{
 use super::*;
 #[test]#[ignore="requires native GPU"]fn adjustment_changes_lower_group_not_outside_or_upper(){
  use crate::photo_group::Scope;
  let dir=std::env::temp_dir().join(format!("avs-adjust401-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let group=vec![Scope{id:"doc".into(),opacity:1.,clipping:false,wipe569:None}];let make=|name:&str,pixel:[u8;4],scopes:Vec<Scope>|{let path=dir.join(name);image::RgbaImage::from_pixel(2,2,image::Rgba(pixel)).save(&path).unwrap();Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Default::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:scopes}};
  let outside=make("outside.png",[255,0,0,255],vec![]);let lower=make("lower.png",[0,255,0,128],group.clone());let upper=make("upper.png",[0,0,255,255],group.clone());
  let adj=Layer{route578:None,path:"avs-photo-adjustment://invert/0/0".into(),transform:Default::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:group};
  let mut req=FrameRequest{preview_decode:false,width:2,height:2,scene:None,layers:vec![outside,lower,adj]};let mut r=Renderer::new().unwrap();let mut out=vec![0;16];r.frame_batched(&req,&mut out,1).unwrap();for px in out.chunks_exact(4){assert!(px[0]>=253&&px[1]<=1&&(px[2] as i16-128).abs()<=2&&px[3]==255,"{px:?}");}
  req.layers.push(upper);r.frame_batched(&req,&mut out,2).unwrap();assert!(out.chunks_exact(4).all(|p|p==[0,0,255,255]));req.layers[2].group_scopes.clear();assert!(req.bytes().is_err());std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod photo_tone402_tests{
 use super::*;
 #[test]#[ignore="requires native GPU"]fn nonlinear_levels_curves_on_lower_group(){
  use crate::photo_group::Scope;
  let dir=std::env::temp_dir().join(format!("avs-tone402-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let path=dir.join("lower.png");image::RgbaImage::from_pixel(2,2,image::Rgba([64,128,192,255])).save(&path).unwrap();
  let group=vec![Scope{id:"doc".into(),opacity:1.,clipping:false,wipe569:None}];
  let mut lower=Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Default::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:group.clone()};
  let mut adj=lower.clone();adj.path=crate::photo_adjustment::Recipe::new("levels",64|(255<<16),192100).unwrap().path();
  let mut req=FrameRequest{preview_decode:false,width:2,height:2,scene:None,layers:vec![lower.clone(),adj.clone()]};let mut r=Renderer::new().unwrap();let mut out=vec![0;16];
  r.frame_batched(&req,&mut out,1).unwrap();for p in out.chunks_exact(4){assert!(p[0]<=2&&(p[1] as i16-128).abs()<=2&&p[2]>=253&&p[3]==255,"{p:?}");}
  let path2=dir.join("curve.png");image::RgbaImage::from_pixel(2,2,image::Rgba([85,170,255,255])).save(&path2).unwrap();lower.path=path2.to_string_lossy().into_owned();adj.path=crate::photo_adjustment::Recipe::new("curves",85*256+120,170*256+220).unwrap().path();req.layers=vec![lower,adj];
  r.frame_batched(&req,&mut out,1).unwrap();for p in out.chunks_exact(4){assert!((p[0] as i16-120).abs()<=2&&(p[1] as i16-220).abs()<=2&&p[2]>=253&&p[3]==255,"{p:?}");}std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod photo_color403_tests{
 use super::*;
 #[test]#[ignore="requires native GPU"]fn expanded_adjustments403_pixels(){
  use crate::photo_group::Scope;
  let dir=std::env::temp_dir().join(format!("avs-color403-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let path=dir.join("lower.png");let group=vec![Scope{id:"doc".into(),opacity:1.,clipping:false,wipe569:None}];
  let lower=Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Default::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:group};
  let mut r=Renderer::new().unwrap();let mut out=vec![0;16];
  let pack=|x:u32,y:u32,z:u32|(x|(y<<8)|(z<<16)) as i32;
  for (i,(mode,a,b,pixel,want)) in [
   ("hue_saturation",120,20200,[255,0,0,255],[0,255,0,255]),
   ("exposure",100,1000100,[51,51,51,255],[70,70,70,255]),
   ("black_white",pack(140,160,140),pack(160,120,180),[255,0,0,255],[102,102,102,255]),
   ("posterize",4,0,[63,64,128,255],[0,85,170,255]),
   ("threshold",128,0,[0,255,0,255],[255,255,255,255]),
  ].into_iter().enumerate(){
   let path=dir.join(format!("lower{i}.png"));image::RgbaImage::from_pixel(2,2,image::Rgba(pixel)).save(&path).unwrap();
   let mut l=lower.clone();l.path=path.to_string_lossy().into_owned();let mut adj=l.clone();adj.path=crate::photo_adjustment::Recipe::new(mode,a,b).unwrap().path();
   let req=FrameRequest{preview_decode:false,width:2,height:2,scene:None,layers:vec![l,adj]};r.frame_batched(&req,&mut out,1).unwrap();
   for px in out.chunks_exact(4){assert!(px.iter().zip(want).all(|(x,y)|(*x as i16-y as i16).abs()<=2),"{mode}: {px:?}");}
  }
  std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod adjustment_mask404_tests{
 use super::*;
 #[test]#[ignore="requires native GPU"]fn masked_adjustment_preserves_black_half_and_outside_scope(){
  use crate::photo_adjustment::{Mask,Recipe,MASK_W,MASK_H};use crate::photo_group::Scope;
  let dir=std::env::temp_dir().join(format!("avs-mask404-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let path=dir.join("red.png");image::RgbaImage::from_pixel(16,9,image::Rgba([255,0,0,255])).save(&path).unwrap();
  let group=vec![Scope{id:"doc".into(),opacity:1.,clipping:false,wipe569:None}];let lower=Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Default::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:group};let mut adj=lower.clone();let recipe=Recipe::new("invert",0,0).unwrap();let mut mask=Mask{enabled:true,density:100,pixels:format!("{}{}","00".repeat(MASK_W as usize/2),"ff".repeat(MASK_W as usize/2)).repeat(MASK_H as usize)};adj.path=format!("{}{}",recipe.path(),mask.suffix());
  let mut req=FrameRequest{preview_decode:false,width:128,height:72,scene:None,layers:vec![lower,adj]};let mut r=Renderer::new().unwrap();let mut out=vec![0;req.bytes().unwrap()];r.frame_batched(&req,&mut out,1).unwrap();let idx=|x:usize,y:usize|(y*128+x)*4;assert_eq!(&out[idx(20,36)..idx(20,36)+4],&[255,0,0,255]);assert_eq!(&out[idx(100,36)..idx(100,36)+4],&[0,255,255,255]);// Repeat the same half-mask check at 512x288; output stays 128x72.
  mask.pixels=format!("{}{}","00".repeat(256),"ff".repeat(256)).repeat(288);req.layers[1].path=format!("{}{}",recipe.path(),mask.suffix());assert!(req.bytes().is_ok());r.frame_batched(&req,&mut out,1).unwrap();assert_eq!(&out[idx(20,36)..idx(20,36)+4],&[255,0,0,255]);assert_eq!(&out[idx(100,36)..idx(100,36)+4],&[0,255,255,255]);
  mask.enabled=false;req.layers[1].path=format!("{}{}",recipe.path(),mask.suffix());r.frame_batched(&req,&mut out,1).unwrap();assert_eq!(&out[idx(20,36)..idx(20,36)+4],&[0,255,255,255]);std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod photo_clipping405_tests{
 use super::*;
 #[test]#[ignore="requires native GPU"]fn clipped_layers_preserve_base_alpha_and_outside(){
  use crate::photo_group::Scope;
  let dir=std::env::temp_dir().join(format!("avs-clip405-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let group=vec![Scope{id:"base".into(),opacity:1.,clipping:true,wipe569:None}];
  let make=|name:&str,rgba:image::RgbaImage,group_scopes:Vec<Scope>|{let path=dir.join(name);rgba.save(&path).unwrap();Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Default::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes}};
  let background=make("bg.png",image::RgbaImage::from_pixel(2,2,image::Rgba([255,0,0,255])),vec![]);
  let base=make("base.png",image::RgbaImage::from_fn(2,2,|x,_|image::Rgba([0,255,0,if x==0{128}else{0}])),group.clone());
  let blue=make("blue.png",image::RgbaImage::from_pixel(2,2,image::Rgba([0,0,255,255])),group);
  let req=FrameRequest{preview_decode:false,width:2,height:2,layers:vec![background,base,blue],scene:None};let mut r=Renderer::new().unwrap();let mut out=vec![0;16];r.frame_batched(&req,&mut out,1).unwrap();for (i,px) in out.chunks_exact(4).enumerate(){if i%2==0{assert!((px[0] as i16-127).abs()<=2&&px[1]<=1&&(px[2] as i16-128).abs()<=2&&px[3]==255,"{px:?}");}else{assert_eq!(px,[255,0,0,255]);}}
  std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod channel410_gpu_tests{
 use super::*;
 #[test]#[ignore="requires native GPU"]fn rgb_channels_before_master410(){
  use crate::photo_group::Scope;use crate::photo_adjustment::Recipe;
  let dir=std::env::temp_dir().join(format!("avs-channel410-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let path=dir.join("lower.png");image::RgbaImage::from_pixel(2,2,image::Rgba([128,128,128,255])).save(&path).unwrap();
  let lower=Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Default::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![Scope{id:"doc".into(),opacity:1.,clipping:false,wipe569:None}]};
  let i=[255<<16,255100];let r=[255<<16,128100];let master=Recipe::new("levels",64|(255<<16),255100).unwrap().with_channels([r,i,i]).unwrap();
  let mut adj=lower.clone();adj.path=master.path();let req=FrameRequest{preview_decode:false,width:2,height:2,scene:None,layers:vec![lower,adj]};let mut renderer=Renderer::new().unwrap();let mut out=vec![0;16];
  renderer.frame_batched(&req,&mut out,1).unwrap();for p in out.chunks_exact(4){assert!(p[0]>=253&&(p[1] as i16-85).abs()<=2&&(p[2] as i16-85).abs()<=2&&p[3]==255,"{p:?}");}std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod photo_balance412_gpu_tests{
 use super::*;
 #[test]#[ignore="requires native GPU"]fn balance_and_legacy_vibrance_pixels412(){
  use crate::photo_group::Scope;use crate::photo_adjustment::Recipe;
  let dir=std::env::temp_dir().join(format!("avs-balance412-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let mut r=Renderer::new().unwrap();let mut out=vec![0;16];
  let n=[0x646464,0];let h=[0x6464c8,0];
  let tests=[(Recipe::new("color_balance",0,0).unwrap().with_channels([n,n,h]).unwrap(),[155,100,50,255],[255,100,50,255]),(Recipe::new("vibrance",0,-100).unwrap(),[255,0,0,255],[146,146,146,255]),(Recipe::new("vibrance",100,0).unwrap(),[100,100,100,255],[100,100,100,255])];
  for (i,(recipe,pixel,want)) in tests.into_iter().enumerate(){let path=dir.join(format!("lower{i}.png"));image::RgbaImage::from_pixel(2,2,image::Rgba(pixel)).save(&path).unwrap();let l=Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Default::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![Scope{id:"doc".into(),opacity:1.,clipping:false,wipe569:None}]};let mut adj=l.clone();adj.path=recipe.path();let req=FrameRequest{preview_decode:false,width:2,height:2,scene:None,layers:vec![l,adj]};r.frame_batched(&req,&mut out,1).unwrap();for p in out.chunks_exact(4){assert!(p.iter().zip(want).all(|(x,y)|(*x as i16-y as i16).abs()<=2),"{p:?}");}}
  std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod photo_gradient_mixer413_gpu_tests{
 use super::*;
 #[test]#[ignore="requires native GPU"]fn gradient_map_and_channel_mixer_pixels413(){
  use crate::photo_group::Scope;use crate::photo_adjustment::Recipe;
  let dir=std::env::temp_dir().join(format!("avs-gradient-mixer413-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let mut r=Renderer::new().unwrap();let mut out=vec![0;16];
  let pack=|v:[i32;4]|[v[0]+200+401*(v[1]+200),v[2]+200+401*(v[3]+200)];
  let mixer=[pack([0,0,100,0]),pack([0,100,0,0]),pack([100,0,0,0])];
  let tests=[(Recipe::new("gradient_map",0,0xffffff).unwrap().with_channels([[0xff0000,128],[0,0],[0,0]]).unwrap(),[128,128,128,255],[255,0,0,255]),(Recipe::new("channel_mixer",0,0).unwrap().with_channels(mixer).unwrap(),[200,100,30,255],[30,100,200,255]),(Recipe::new("channel_mixer",1,0).unwrap().with_channels(mixer).unwrap(),[200,100,30,255],[30,30,30,255])];
  for (i,(recipe,pixel,want)) in tests.into_iter().enumerate(){let path=dir.join(format!("lower{i}.png"));image::RgbaImage::from_pixel(2,2,image::Rgba(pixel)).save(&path).unwrap();let l=Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Default::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![Scope{id:"doc".into(),opacity:1.,clipping:false,wipe569:None}]};let mut adj=l.clone();adj.path=recipe.path();let req=FrameRequest{preview_decode:false,width:2,height:2,scene:None,layers:vec![l,adj]};r.frame_batched(&req,&mut out,1).unwrap();for p in out.chunks_exact(4){assert!(p.iter().zip(want).all(|(x,y)|(*x as i16-y as i16).abs()<=2),"{p:?}");}}
  std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod photo_filter_selective414_gpu_tests{
 use super::*;
 #[test]#[ignore="requires native GPU"]fn filter_selective_pixels414(){
  use crate::photo_group::Scope;use crate::photo_adjustment::Recipe;
  let dir=std::env::temp_dir().join(format!("avs-filter-selective414-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let mut r=Renderer::new().unwrap();let mut out=vec![0;16];
  let mut rows=[[0;4];9];rows[0]=[50,0,0,0];
  let tests=[(Recipe::new("photo_filter",0xec8a00,101).unwrap(),[200,100,30,255],[200,100,30,255]),(Recipe::new("photo_filter",0,100).unwrap(),[200,100,30,255],[0,0,0,255]),(Recipe::new("selective_color",0,0).unwrap().with_selective(rows).unwrap(),[255,0,0,255],[128,0,0,255]),(Recipe::new("selective_color",1,0).unwrap().with_selective(rows).unwrap(),[255,0,0,255],[255,0,0,255])];
  for (i,(recipe,pixel,want)) in tests.into_iter().enumerate(){let path=dir.join(format!("lower{i}.png"));image::RgbaImage::from_pixel(2,2,image::Rgba(pixel)).save(&path).unwrap();let l=Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Default::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![Scope{id:"doc".into(),opacity:1.,clipping:false,wipe569:None}]};let mut adj=l.clone();adj.path=recipe.path();let req=FrameRequest{preview_decode:false,width:2,height:2,scene:None,layers:vec![l,adj]};r.frame_batched(&req,&mut out,1).unwrap();for p in out.chunks_exact(4){assert!(p.iter().zip(want).all(|(x,y)|(*x as i16-y as i16).abs()<=2),"{p:?}");}}
  std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod lookup415_gpu_tests{
 use super::*;
 #[test]#[ignore="requires native GPU"]fn cube_tetrahedral_trilinear415(){
  use crate::photo_group::Scope;use crate::photo_adjustment::Recipe;
  let dir=std::env::temp_dir().join(format!("avs-cube415-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let path=dir.join("rgb.png");image::RgbaImage::from_pixel(2,2,image::Rgba([200,50,50,255])).save(&path).unwrap();let mut r=Renderer::new().unwrap();let mut out=vec![0;16];
  let hex=(0..8).map(|i|format!("{:02x}{:02x}{:02x}",if i&3==3{255}else{0},if i&2!=0{255}else{0},if i&4!=0{255}else{0})).collect::<Vec<_>>().join("");
  for (mode,want) in [(0,50),(1,39)]{let recipe=Recipe::new("lookup",2,mode).unwrap().with_lookup(hex.clone()).unwrap();let l=Layer{route578:None,path:path.to_string_lossy().into_owned(),transform:Default::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![Scope{id:"doc".into(),opacity:1.,clipping:false,wipe569:None}]};let mut adj=l.clone();adj.path=recipe.path();let req=FrameRequest{preview_decode:false,width:2,height:2,scene:None,layers:vec![l,adj]};r.frame_batched(&req,&mut out,1).unwrap();for p in out.chunks_exact(4){assert!(p.iter().zip([want,50,50,255]).all(|(x,y)|(*x as i16-y as i16).abs()<=2),"{p:?}");}}
  std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod decode_budget440_tests{use super::*;
 #[test]fn preview_only_buckets(){let mut req=FrameRequest{preview_decode:true,width:480,height:270,layers:vec![],scene:None};assert_eq!(preview_decode_side440(&req),480);req.width=481;assert_eq!(preview_decode_side440(&req),960);req.preview_decode=false;assert_eq!(preview_decode_side440(&req),0);}
}

#[cfg(test)]mod puppet_raster_gpu651_tests{
 use super::*;
 #[test]#[ignore="requires native GPU adapter"]fn straight_alpha_and_release(){
  let pixels=[200u8,100,50,128].repeat(crate::puppet_raster651::BYTES/4);
  let id=crate::puppet_raster651::insert(&pixels).unwrap();
  let req=FrameRequest{preview_decode:false,width:64,height:36,scene:None,layers:vec![Layer{route578:None,path:format!("{}{id}",crate::puppet_raster651::PREFIX),transform:Transform::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]}]};
  let mut out=vec![0;req.bytes().unwrap()];let result=render(&req,&mut out);crate::puppet_raster651::release(id);result.unwrap();
  assert!(out.chunks_exact(4).all(|p|p==[100,50,25,255]));assert!(render(&req,&mut out).is_err());
 }
}

#[cfg(test)]mod puppet_upload652_tests{
 use super::*;
 #[test]#[ignore="requires native GPU adapter"]fn mixed_sizes_and_order(){
  let a=crate::puppet_raster651::insert_sized(1920,1080,&[255u8,0,0,255].repeat(1920*1080)).unwrap();
  let b=crate::puppet_raster651::insert_sized(320,180,&[0u8,0,255,128].repeat(320*180)).unwrap();
  let layer=|id|Layer{route578:None,path:format!("{}{id}",crate::puppet_raster651::PREFIX),transform:Transform::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]};
  let mut req=FrameRequest{preview_decode:false,width:64,height:36,scene:None,layers:vec![layer(a),layer(b)]};
  let mut out=vec![0;req.bytes().unwrap()];let result=render(&req,&mut out);
  let first=out.clone();req.layers.reverse();let result2=render(&req,&mut out);
  crate::puppet_raster651::release(a);crate::puppet_raster651::release(b);
  result.unwrap();result2.unwrap();
  assert!(first.chunks_exact(4).all(|p|p==[127,0,128,255]));
  assert!(out.chunks_exact(4).all(|p|p==[255,0,0,255]));
 }
}

#[cfg(test)]mod puppet_direct653_tests{
 use super::*;
 #[test]#[ignore="requires native GPU adapter"]fn textured_triangle_order_and_lease(){
  use crate::puppet_mesh653 as m;
  let a=m::insert_texture(1,1,&[255,0,0,255]).unwrap();let b=m::insert_texture(1,1,&[0,0,255,128]).unwrap();
  let v=vec![[-1.,1.,0.,0.,1.],[-1.,-1.,0.,1.,1.],[1.,1.,1.,0.,1.],[1.,1.,1.,0.,1.],[-1.,-1.,0.,1.,1.],[1.,-1.,1.,1.,1.]];
  let f=m::insert_frame(&serde_json::to_vec(&serde_json::json!({"width":320,"height":180,"parts":[{"texture":a,"vertices":v},{"texture":b,"vertices":v}]})).unwrap()).unwrap();
  m::release(a);m::release(b); // in-flight frame still holds texture references
  let req=FrameRequest{preview_decode:false,width:64,height:36,scene:None,layers:vec![Layer{route578:None,path:format!("{}{f}",m::PREFIX),transform:Transform::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]}]};
  let mut out=vec![0;req.bytes().unwrap()];let result=render(&req,&mut out);m::release(f);result.unwrap();
  assert!(out.chunks_exact(4).all(|p|p.iter().zip([127i16,0,128,255]).all(|(a,b)|(*a as i16-b).abs()<=1)));
  assert!(render(&req,&mut out).is_err());
 }
}

#[cfg(test)]mod puppet_mask654_tests{
 use super::*;
 #[test]#[ignore="requires native GPU adapter"]fn mask_and_dodge_cutoff(){
  use crate::puppet_mesh653 as m;
  let t=m::insert_texture(1,1,&[255,0,0,255]).unwrap();
  let v=vec![[-1.,1.,0.,0.,1.],[-1.,-1.,0.,1.,1.],[1.,1.,1.,0.,1.],[1.,1.,1.,0.,1.],[-1.,-1.,0.,1.,1.],[1.,-1.,1.,1.,1.]];
  for (alpha,mode,visible) in [(127u8,0,false),(128,0,true),(127,1,true),(128,1,false)]{
   let s=m::insert_texture(1,1,&[255,255,255,alpha]).unwrap();
   let f=m::insert_frame(&serde_json::to_vec(&serde_json::json!({"width":320,"height":180,"parts":[{"texture":t,"vertices":v,"masks":[{"texture":s,"mode":mode,"threshold":0.5,"vertices":v}]}]})).unwrap()).unwrap();m::release(s);
   let req=FrameRequest{preview_decode:false,width:64,height:36,scene:None,layers:vec![Layer{route578:None,path:format!("{}{f}",m::PREFIX),transform:Transform::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]}]};
   let mut out=vec![0;req.bytes().unwrap()];let result=render(&req,&mut out);m::release(f);result.unwrap();assert!(out.chunks_exact(4).all(|p|p[0]==if visible{255}else{0}));
  }m::release(t);
 }
}

#[cfg(test)]mod puppet_blend655_tests{
 use super::*;
 #[test]#[ignore="requires native GPU adapter"]fn special_blend_pixels_and_mask(){
  use crate::puppet_mesh653 as m;
  let a=m::insert_texture(1,1,&[128,128,128,255]).unwrap();let b=m::insert_texture(1,1,&[64,192,128,128]).unwrap();
  let v=vec![[-1.,1.,0.,0.,1.],[-1.,-1.,0.,1.,1.],[1.,1.,1.,0.,1.],[1.,1.,1.,0.,1.],[-1.,-1.,0.,1.,1.],[1.,-1.,1.,1.,1.]];
  for (blend,masked,expected) in [(1,false,[80i16,112,96,255]),(2,false,[144,176,160,255]),(3,false,[96,160,128,255]),(1,true,[128,128,128,255])]{
   let masks=if masked{serde_json::json!([{"texture":null,"mode":1,"threshold":0.0,"vertices":v}])}else{serde_json::json!([])};
   let f=m::insert_frame(&serde_json::to_vec(&serde_json::json!({"width":320,"height":180,"parts":[{"texture":a,"vertices":v},{"texture":b,"vertices":v,"blend":blend,"masks":masks}]})).unwrap()).unwrap();
   let req=FrameRequest{preview_decode:false,width:64,height:36,scene:None,layers:vec![Layer{route578:None,path:format!("{}{f}",m::PREFIX),transform:Transform::default(),source_time:None,stream_id:None,scene:None,paint_path:None,group_scopes:vec![]}]};
   let mut out=vec![0;req.bytes().unwrap()];let result=render(&req,&mut out);m::release(f);result.unwrap();assert!(out.chunks_exact(4).all(|p|p.iter().zip(expected).all(|(a,b)|(*a as i16-b).abs()<=3)),"blend {blend}, masked {masked}");
  }m::release(a);m::release(b);
 }
}
