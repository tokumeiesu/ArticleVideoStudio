//! Bounded DepthBone GPU skinning. Key authoring may read back compact XY
//! offsets for canonical CPU parity checks; PMDF playback dispatches into a
//! same-device storage buffer and consumes it directly in the mesh vertex stage.
const MAX_POINTS:usize=32768;
const MAX_SOURCES:usize=128;
fn bytes(values:&[f32])->Vec<u8>{values.iter().flat_map(|x|x.to_le_bytes()).collect()}
fn words(values:&[u32])->Vec<u8>{values.iter().flat_map(|x|x.to_le_bytes()).collect()}
fn capacity(current:u64,required:u64,limit:u64)->Result<u64,String>{
 if required==0{return Err("DepthBone GPU zero buffer".into())}
 let needed=required.max(4).checked_next_power_of_two().ok_or("DepthBone GPU buffer size overflow")?;
 let next=current.max(needed);
 if next>limit{return Err("DepthBone GPU buffer exceeds device limits".into())}
 Ok(next)
}
fn output_range_bytes(base:u32,count:usize,buffer_size:u64,storage_limit:u64)->Result<u64,String>{
 if base>16_777_216||count==0||count>u32::MAX as usize{return Err("DepthBone GPU output range".into())}
 let end=base.checked_add(count as u32).ok_or("DepthBone GPU output range overflow")?;
 let bytes=u64::from(end).checked_mul(8).ok_or("DepthBone GPU output size overflow")?;
 if bytes>storage_limit||bytes>buffer_size{return Err("DepthBone GPU output exceeds device limits".into())}
 Ok(bytes)
}
pub(crate) fn validate(points:&[f32],sources:&[f32],k:u32)->Result<(),String>{
 if points.is_empty()||points.len()%4!=0||points.len()/4>MAX_POINTS||sources.is_empty()||sources.len()%20!=0||sources.len()/20>MAX_SOURCES||!(1..=16).contains(&k){return Err("DepthBone GPU capacity".into())}
 if points.iter().chain(sources).any(|v|!v.is_finite()||v.abs()>1e6)||points.chunks_exact(4).any(|p|p[3]!=0.)||sources.chunks_exact(20).any(|s|s[3]!=0.||s[7]!=0.||s[16]<0.||s[17]<=0.||s[19]<1e-6){return Err("DepthBone GPU numeric bounds".into())}Ok(())
}
struct ReusableBuffer672 { buffer:Option<wgpu::Buffer>,capacity:u64,usage:wgpu::BufferUsages,label:&'static str }
impl ReusableBuffer672 {
 fn new(usage:wgpu::BufferUsages,label:&'static str)->Self{Self{buffer:None,capacity:0,usage,label}}
 fn ensure(&mut self,device:&wgpu::Device,required:u64,limit:u64)->Result<(),String>{
  let next=capacity(self.capacity,required,limit)?;
  if self.buffer.is_none()||next>self.capacity{
   self.buffer=Some(device.create_buffer(&wgpu::BufferDescriptor{label:Some(self.label),size:next,usage:self.usage,mapped_at_creation:false}));
   self.capacity=next;
  }
  Ok(())
 }
 fn get(&self)->&wgpu::Buffer{self.buffer.as_ref().expect("DepthBone buffer ensured")}
}
pub(crate) struct DepthSkinner672 {
 pipeline:wgpu::ComputePipeline,
 params:wgpu::Buffer,
 points:ReusableBuffer672,
 sources:ReusableBuffer672,
 readback:ReusableBuffer672,
}
impl DepthSkinner672 {
 pub(crate) fn new(device:&wgpu::Device)->Self{
  let shader=device.create_shader_module(wgpu::ShaderModuleDescriptor{label:Some("DepthBone 672 cached"),source:wgpu::ShaderSource::Wgsl(include_str!("gpu_skin672.wgsl").into())});
  let pipeline=device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor{label:Some("DepthBone GPU cached"),layout:None,module:&shader,entry_point:"skin"});
  let params=device.create_buffer(&wgpu::BufferDescriptor{label:Some("DepthBone reusable params"),size:48,usage:wgpu::BufferUsages::UNIFORM|wgpu::BufferUsages::COPY_DST,mapped_at_creation:false});
  Self{pipeline,params,points:ReusableBuffer672::new(wgpu::BufferUsages::STORAGE|wgpu::BufferUsages::COPY_DST,"DepthBone points"),sources:ReusableBuffer672::new(wgpu::BufferUsages::STORAGE|wgpu::BufferUsages::COPY_DST,"DepthBone sources"),readback:ReusableBuffer672::new(wgpu::BufferUsages::MAP_READ|wgpu::BufferUsages::COPY_DST,"DepthBone readback")}
 }
 pub(crate) fn dispatch_gpu_into_buffer(&mut self,device:&wgpu::Device,queue:&wgpu::Queue,points:&[f32],sources:&[f32],k:u32,linear:bool,clip_from_rig:[f32;4],output:&wgpu::Buffer)->Result<(),String>{
  self.dispatch_gpu_into_buffer_at(device,queue,points,sources,k,linear,clip_from_rig,0,output)
 }
 pub(crate) fn dispatch_gpu_into_buffer_at(&mut self,device:&wgpu::Device,queue:&wgpu::Queue,points:&[f32],sources:&[f32],k:u32,linear:bool,clip_from_rig:[f32;4],output_base_points:u32,output:&wgpu::Buffer)->Result<(),String>{
  validate(points,sources,k)?;
  if clip_from_rig.iter().any(|v|!v.is_finite()||v.abs()>1e6){return Err("DepthBone GPU output transform".into())}
  let n=points.len()/4;let point_bytes=(points.len()*4) as u64;let source_bytes=(sources.len()*4) as u64;
  let limits=device.limits();let storage_limit=u64::from(limits.max_storage_buffer_binding_size).min(limits.max_buffer_size);
  let _output_bytes=output_range_bytes(output_base_points,n,output.size(),storage_limit)?;
  self.points.ensure(device,point_bytes,storage_limit)?;
  self.sources.ensure(device,source_bytes,storage_limit)?;
  let point_data=bytes(points);let source_data=bytes(sources);
  let mut meta=words(&[n as u32,(sources.len()/20) as u32,k,linear as u32]);
  for v in [clip_from_rig[0],clip_from_rig[1],output_base_points as f32,0.0,clip_from_rig[2],clip_from_rig[3],0.0,0.0]{meta.extend_from_slice(&v.to_le_bytes());}
  queue.write_buffer(self.points.get(),0,&point_data);queue.write_buffer(self.sources.get(),0,&source_data);queue.write_buffer(&self.params,0,&meta);
  let group=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("DepthBone GPU-only bind group"),layout:&self.pipeline.get_bind_group_layout(0),entries:&[
   wgpu::BindGroupEntry{binding:0,resource:self.points.get().as_entire_binding()},
   wgpu::BindGroupEntry{binding:1,resource:self.sources.get().as_entire_binding()},
   wgpu::BindGroupEntry{binding:2,resource:output.as_entire_binding()},
   wgpu::BindGroupEntry{binding:3,resource:self.params.as_entire_binding()},
  ]});
  let mut encoder=device.create_command_encoder(&wgpu::CommandEncoderDescriptor{label:Some("DepthBone GPU-only dispatch")});
  {let mut pass=encoder.begin_compute_pass(&wgpu::ComputePassDescriptor{label:Some("DepthBone GPU-only skin"),timestamp_writes:None});pass.set_pipeline(&self.pipeline);pass.set_bind_group(0,&group,&[]);pass.dispatch_workgroups((n as u32+63)/64,1,1);}
  queue.submit(Some(encoder.finish()));Ok(())
 }
 pub(crate) fn dispatch_gpu_buffer(&mut self,device:&wgpu::Device,queue:&wgpu::Queue,points:&[f32],sources:&[f32],k:u32,linear:bool,clip_from_rig:[f32;4])->Result<wgpu::Buffer,String>{
  validate(points,sources,k)?;let output_bytes=(points.len()/4*8) as u64;
  let output=device.create_buffer(&wgpu::BufferDescriptor{label:Some("DepthBone GPU-only offsets"),size:output_bytes,usage:wgpu::BufferUsages::STORAGE|wgpu::BufferUsages::COPY_SRC,mapped_at_creation:false});
  self.dispatch_gpu_into_buffer(device,queue,points,sources,k,linear,clip_from_rig,&output)?;Ok(output)
 }
 pub(crate) fn dispatch(&mut self,device:&wgpu::Device,queue:&wgpu::Queue,points:&[f32],sources:&[f32],k:u32,linear:bool)->Result<Vec<f32>,String>{
  let n=points.len()/4;let output_bytes=(n*8) as u64;
  let output=self.dispatch_gpu_buffer(device,queue,points,sources,k,linear,[1.0,0.0,0.0,1.0])?;
  self.readback.ensure(device,output_bytes,device.limits().max_buffer_size)?;
  let mut encoder=device.create_command_encoder(&wgpu::CommandEncoderDescriptor{label:Some("DepthBone authoring readback")});
  encoder.copy_buffer_to_buffer(&output,0,self.readback.get(),0,output_bytes);queue.submit(Some(encoder.finish()));
  let slice=self.readback.get().slice(..output_bytes);let(tx,rx)=std::sync::mpsc::channel();slice.map_async(wgpu::MapMode::Read,move|r|{let _=tx.send(r);});device.poll(wgpu::Maintain::Wait);rx.recv().map_err(|e|e.to_string())?.map_err(|e|e.to_string())?;
  let result={let view=slice.get_mapped_range();view.chunks_exact(4).map(|b|f32::from_le_bytes(b.try_into().unwrap())).collect::<Vec<_>>()};self.readback.get().unmap();
  if result.len()!=n*2||result.iter().any(|x|!x.is_finite()){return Err("DepthBone GPU output".into())}Ok(result)
 }

}
#[cfg(test)]mod tests{use super::*;
 #[test]fn rejects_bad_packets(){assert!(validate(&[0.;4],&[0.;20],1).is_err());assert!(validate(&[0.;3],&[0.;20],1).is_err());}
 #[test]fn shared_output_ranges_are_bounded_and_non_overflowing(){assert_eq!(output_range_bytes(0,4,32,32).unwrap(),32);assert_eq!(output_range_bytes(4,4,64,64).unwrap(),64);assert!(output_range_bytes(u32::MAX,4,64,64).is_err());assert!(output_range_bytes(0,4,31,64).is_err());assert!(output_range_bytes(0,4,64,31).is_err());assert!(output_range_bytes(16_777_217,1,64,64).is_err());}
 #[test]fn reusable_capacity_grows_geometrically_and_never_shrinks(){assert_eq!(capacity(0,16,1024).unwrap(),16);assert_eq!(capacity(16,17,1024).unwrap(),32);assert_eq!(capacity(32,20,1024).unwrap(),32);assert!(capacity(32,1025,1024).is_err());assert!(capacity(0,0,1024).is_err());}
 #[test]fn authoring_limits_match_buffer_layout(){assert_eq!(MAX_POINTS*16,524288);assert_eq!(MAX_SOURCES*80,10240);assert_eq!(MAX_POINTS*8,262144);}
 #[test]#[ignore="requires a real GPU adapter"]fn gpu_translation(){let p=[2.,3.,0.,0.];let mut s=[0.;20];s[5]=10.;s[11]=4.;s[15]=-2.;s[16]=1.;s[17]=1.;s[19]=10.;let result=crate::gpu::skin672(&p,&s,1,false).unwrap();assert!((result[0]-4.).abs()<1e-5);assert!((result[1]+2.).abs()<1e-5);}
}
