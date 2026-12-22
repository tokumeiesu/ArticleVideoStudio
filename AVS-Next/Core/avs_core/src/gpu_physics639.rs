//! Batched GPU RK4 solver for independent SimplePhysics drivers.
//! Dependency anchors are sampled by the canonical pose graph on CPU; each
//! topological layer is dispatched in parallel and read back once for the next layer.
const MAX_DRIVERS:usize=32;
const INPUT_FLOATS:usize=16;
const FLAG_WORDS:usize=4;
const OUTPUT_FLOATS:usize=12;
const DRIVER_BYTES:u64=96;

pub(crate) fn validate(inputs:&[f32],flags:&[u32])->Result<usize,String>{
 if inputs.is_empty()||inputs.len()%INPUT_FLOATS!=0{return Err("Physics GPU input layout".into())}
 let count=inputs.len()/INPUT_FLOATS;
 if count==0||count>MAX_DRIVERS||flags.len()!=count*FLAG_WORDS{return Err("Physics GPU driver count".into())}
 for i in 0..count{
  let s=&inputs[i*INPUT_FLOATS..(i+1)*INPUT_FLOATS];let f=&flags[i*FLAG_WORDS..(i+1)*FLAG_WORDS];
  if s.iter().any(|v|!v.is_finite()||v.abs()>1e9)||f[0]>1||f[1]>1||f[2]!=0||f[3]!=0{return Err("Physics GPU non-finite state or flags".into())}
  if s[8].abs()>1e6||s[9].abs()>1e6||!(0.0..=0.05).contains(&s[10])||!(0.0..=1e6).contains(&s[11])||!(1.0..=100000.0).contains(&s[12])||!(0.01..=30.0).contains(&s[13])||!(0.0..=5.0).contains(&s[14])||!(0.0..=5.0).contains(&s[15]){return Err("Physics GPU parameter bounds".into())}
 }
 Ok(count)
}

pub(crate) struct PhysicsSolver639{pipeline:wgpu::ComputePipeline,drivers:wgpu::Buffer,readback:wgpu::Buffer,params:wgpu::Buffer}
impl PhysicsSolver639{
 pub(crate) fn new(device:&wgpu::Device)->Self{
  let shader=device.create_shader_module(wgpu::ShaderModuleDescriptor{label:Some("AVS Connected Physics RK4 639"),source:wgpu::ShaderSource::Wgsl(include_str!("gpu_physics639.wgsl").into())});
  let pipeline=device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor{label:Some("AVS batched physics RK4"),layout:None,module:&shader,entry_point:"step"});
  let size=DRIVER_BYTES*MAX_DRIVERS as u64;
  let drivers=device.create_buffer(&wgpu::BufferDescriptor{label:Some("AVS physics driver batch"),size,usage:wgpu::BufferUsages::STORAGE|wgpu::BufferUsages::COPY_DST|wgpu::BufferUsages::COPY_SRC,mapped_at_creation:false});
  let readback=device.create_buffer(&wgpu::BufferDescriptor{label:Some("AVS physics layer readback"),size,usage:wgpu::BufferUsages::MAP_READ|wgpu::BufferUsages::COPY_DST,mapped_at_creation:false});
  let params=device.create_buffer(&wgpu::BufferDescriptor{label:Some("AVS physics batch count"),size:16,usage:wgpu::BufferUsages::UNIFORM|wgpu::BufferUsages::COPY_DST,mapped_at_creation:false});
  Self{pipeline,drivers,readback,params}
 }
 pub(crate) fn dispatch(&mut self,device:&wgpu::Device,queue:&wgpu::Queue,inputs:&[f32],flags:&[u32])->Result<Vec<f32>,String>{
  let count=validate(inputs,flags)?;let mut packed=Vec::with_capacity(count*DRIVER_BYTES as usize);
  for i in 0..count{
   let s=&inputs[i*INPUT_FLOATS..(i+1)*INPUT_FLOATS];let f=&flags[i*FLAG_WORDS..(i+1)*FLAG_WORDS];
   for v in s{packed.extend_from_slice(&v.to_le_bytes());}for v in f{packed.extend_from_slice(&v.to_le_bytes());}for _ in 0..4{packed.extend_from_slice(&0f32.to_le_bytes());}
  }
  queue.write_buffer(&self.drivers,0,&packed);
  let mut p=Vec::with_capacity(16);p.extend_from_slice(&(count as u32).to_le_bytes());for _ in 0..3{p.extend_from_slice(&0u32.to_le_bytes());}queue.write_buffer(&self.params,0,&p);
  let bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("AVS physics batch bindings"),layout:&self.pipeline.get_bind_group_layout(0),entries:&[
   wgpu::BindGroupEntry{binding:0,resource:self.drivers.as_entire_binding()},wgpu::BindGroupEntry{binding:1,resource:self.params.as_entire_binding()},
  ]});
  let mut encoder=device.create_command_encoder(&wgpu::CommandEncoderDescriptor{label:Some("AVS physics layer dispatch")});
  {let mut pass=encoder.begin_compute_pass(&wgpu::ComputePassDescriptor{label:Some("AVS parallel physics drivers"),timestamp_writes:None});pass.set_pipeline(&self.pipeline);pass.set_bind_group(0,&bind,&[]);pass.dispatch_workgroups((count as u32+31)/32,1,1);}
  encoder.copy_buffer_to_buffer(&self.drivers,0,&self.readback,0,count as u64*DRIVER_BYTES);queue.submit(Some(encoder.finish()));
  let slice=self.readback.slice(0..count as u64*DRIVER_BYTES);let(tx,rx)=std::sync::mpsc::channel();slice.map_async(wgpu::MapMode::Read,move|r|{let _=tx.send(r);});device.poll(wgpu::Maintain::Wait);rx.recv().map_err(|e|e.to_string())?.map_err(|e|e.to_string())?;
  let result={let view=slice.get_mapped_range();let mut out=Vec::with_capacity(count*OUTPUT_FLOATS);for i in 0..count{let base=i*DRIVER_BYTES as usize;for j in 0..8{let o=base+j*4;out.push(f32::from_le_bytes(view[o..o+4].try_into().unwrap()));}for j in 0..4{let o=base+80+j*4;out.push(f32::from_le_bytes(view[o..o+4].try_into().unwrap()));}}out};self.readback.unmap();
  if result.len()!=count*OUTPUT_FLOATS||result.iter().any(|v|!v.is_finite()||v.abs()>1e9){return Err("Physics GPU output invalid".into())}Ok(result)
 }
}

#[cfg(test)]mod tests{use super::*;
 fn valid()->(Vec<f32>,Vec<u32>){(vec![0.0,0.0,0.0,100.0,0.0,0.0,0.0,0.0,10.0,20.0,1.0/60.0,9.8,100.0,1.0,0.5,0.5],vec![0,0,0,0])}
 #[test]fn accepts_bounded_single_driver(){let(i,f)=valid();assert_eq!(validate(&i,&f).unwrap(),1);}
 #[test]fn rejects_invalid_dt_frequency_and_flags(){let(mut i,f)=valid();i[10]=0.1;assert!(validate(&i,&f).is_err());let(mut i,f)=valid();i[13]=0.0;assert!(validate(&i,&f).is_err());let(i,mut f)=valid();f[0]=2;assert!(validate(&i,&f).is_err());}
 #[test]fn caps_driver_batch(){let(i,f)=valid();assert!(validate(&i.repeat(33),&f.repeat(33)).is_err());}
}
