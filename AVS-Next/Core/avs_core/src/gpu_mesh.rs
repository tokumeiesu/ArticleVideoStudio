//! GPU triangle coverage/depth. Same device as compositor; cache buffer stays on GPU.
use crate::mesh::{WIDTH,HEIGHT,gpu_geometry,MeshPayload,INSTANCE_BYTES,MESH_UNIFORM_BYTES,EXTRA_LIGHT_BYTES};
use wgpu::util::DeviceExt;
const FORMAT:wgpu::TextureFormat=wgpu::TextureFormat::Rgba8Unorm;
const DEPTH:wgpu::TextureFormat=wgpu::TextureFormat::Depth32Float;
const ATTRS:[wgpu::VertexAttribute;13]=wgpu::vertex_attr_array![0=>Float32x3,1=>Float32x3,2=>Float32x3,3=>Float32x3,4=>Float32x4,5=>Float32x3,6=>Float32x3,7=>Float32x3,8=>Float32x2,9=>Float32x2,10=>Float32x2,11=>Float32x3,12=>Float32x3];
pub(crate) struct MeshRaster {
 pipeline:wgpu::RenderPipeline,
 background:wgpu::RenderPipeline,
 shadow_pipeline:wgpu::RenderPipeline,
 shadow_view:wgpu::TextureView,
 shadow_layers:Vec<wgpu::TextureView>,
 _shadow:wgpu::Texture,
 transparent:wgpu::RenderPipeline,
 straight:wgpu::ComputePipeline,
 color:wgpu::Texture,
 color_view:wgpu::TextureView,
 depth_view:wgpu::TextureView,
 // Explicitly retain the depth resource along with its view.
 _depth:wgpu::Texture,
}
impl MeshRaster {
 pub(crate) fn new(device:&wgpu::Device)->Self{
  let shader=device.create_shader_module(wgpu::ShaderModuleDescriptor{label:Some("AVS mesh"),source:wgpu::ShaderSource::Wgsl(include_str!("gpu_mesh.wgsl").into())});
  let mut entries=vec![wgpu::BindGroupLayoutEntry{binding:0,visibility:wgpu::ShaderStages::VERTEX_FRAGMENT,ty:wgpu::BindingType::Buffer{ty:wgpu::BufferBindingType::Uniform,has_dynamic_offset:false,min_binding_size:wgpu::BufferSize::new(MESH_UNIFORM_BYTES as u64)},count:None}];
  for binding in 1..=4 {entries.push(wgpu::BindGroupLayoutEntry{binding,visibility:wgpu::ShaderStages::FRAGMENT,ty:wgpu::BindingType::Texture{sample_type:wgpu::TextureSampleType::Float{filterable:false},view_dimension:wgpu::TextureViewDimension::D2,multisampled:false},count:None});}
  entries.push(wgpu::BindGroupLayoutEntry{binding:5,visibility:wgpu::ShaderStages::FRAGMENT,ty:wgpu::BindingType::Buffer{ty:wgpu::BufferBindingType::Uniform,has_dynamic_offset:false,min_binding_size:wgpu::BufferSize::new(crate::mesh_shader_graph::PROGRAM_BYTES as u64)},count:None});
  entries.push(wgpu::BindGroupLayoutEntry{binding:6,visibility:wgpu::ShaderStages::FRAGMENT,ty:wgpu::BindingType::Texture{sample_type:wgpu::TextureSampleType::Float{filterable:false},view_dimension:wgpu::TextureViewDimension::D2,multisampled:false},count:None});
  entries.push(wgpu::BindGroupLayoutEntry{binding:7,visibility:wgpu::ShaderStages::FRAGMENT,ty:wgpu::BindingType::Texture{sample_type:wgpu::TextureSampleType::Depth,view_dimension:wgpu::TextureViewDimension::D2Array,multisampled:false},count:None});
  entries.push(wgpu::BindGroupLayoutEntry{binding:8,visibility:wgpu::ShaderStages::FRAGMENT,ty:wgpu::BindingType::Buffer{ty:wgpu::BufferBindingType::Uniform,has_dynamic_offset:false,min_binding_size:wgpu::BufferSize::new(16)},count:None});
  let bindings=device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor{label:Some("AVS shared material bindings"),entries:&entries});
  let layout=device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor{label:Some("AVS mesh layout"),bind_group_layouts:&[&bindings],push_constant_ranges:&[]});
  let pipeline=device.create_render_pipeline(&wgpu::RenderPipelineDescriptor{
   label:Some("AVS mesh raster"),layout:Some(&layout),
   vertex:wgpu::VertexState{module:&shader,entry_point:"vs",buffers:&[wgpu::VertexBufferLayout{array_stride:INSTANCE_BYTES as u64,step_mode:wgpu::VertexStepMode::Instance,attributes:&ATTRS}]},
   primitive:wgpu::PrimitiveState{topology:wgpu::PrimitiveTopology::TriangleList,cull_mode:None,..Default::default()},
   depth_stencil:Some(wgpu::DepthStencilState{format:DEPTH,depth_write_enabled:true,depth_compare:wgpu::CompareFunction::Greater,stencil:Default::default(),bias:Default::default()}),
   multisample:wgpu::MultisampleState::default(),
   fragment:Some(wgpu::FragmentState{module:&shader,entry_point:"fs",targets:&[Some(wgpu::ColorTargetState{format:FORMAT,blend:None,write_mask:wgpu::ColorWrites::ALL})]}),multiview:None,
  });
  let background=device.create_render_pipeline(&wgpu::RenderPipelineDescriptor{label:Some("AVS HDR background"),layout:None,vertex:wgpu::VertexState{module:&shader,entry_point:"background_vs",buffers:&[]},primitive:Default::default(),depth_stencil:Some(wgpu::DepthStencilState{format:DEPTH,depth_write_enabled:false,depth_compare:wgpu::CompareFunction::Always,stencil:Default::default(),bias:Default::default()}),multisample:Default::default(),fragment:Some(wgpu::FragmentState{module:&shader,entry_point:"background_fs",targets:&[Some(wgpu::ColorTargetState{format:FORMAT,blend:None,write_mask:wgpu::ColorWrites::ALL})]}),multiview:None});
  let transparent=device.create_render_pipeline(&wgpu::RenderPipelineDescriptor{
   label:Some("AVS transparent mesh"),layout:Some(&layout),
   vertex:wgpu::VertexState{module:&shader,entry_point:"vs",buffers:&[wgpu::VertexBufferLayout{array_stride:INSTANCE_BYTES as u64,step_mode:wgpu::VertexStepMode::Instance,attributes:&ATTRS}]},
   primitive:wgpu::PrimitiveState{topology:wgpu::PrimitiveTopology::TriangleList,cull_mode:None,..Default::default()},
   depth_stencil:Some(wgpu::DepthStencilState{format:DEPTH,depth_write_enabled:false,depth_compare:wgpu::CompareFunction::Greater,stencil:Default::default(),bias:Default::default()}),
   multisample:wgpu::MultisampleState::default(),
   fragment:Some(wgpu::FragmentState{module:&shader,entry_point:"fs",targets:&[Some(wgpu::ColorTargetState{format:FORMAT,blend:Some(wgpu::BlendState::ALPHA_BLENDING),write_mask:wgpu::ColorWrites::ALL})]}),multiview:None,
  });
  // Separate layout: never bind the sampled shadow texture while writing it.
  let shadow_pipeline=device.create_render_pipeline(&wgpu::RenderPipelineDescriptor{label:Some("AVS directional shadow depth"),layout:None,vertex:wgpu::VertexState{module:&shader,entry_point:"shadow_vs",buffers:&[wgpu::VertexBufferLayout{array_stride:INSTANCE_BYTES as u64,step_mode:wgpu::VertexStepMode::Instance,attributes:&ATTRS[..3]}]},primitive:wgpu::PrimitiveState{topology:wgpu::PrimitiveTopology::TriangleList,cull_mode:None,..Default::default()},depth_stencil:Some(wgpu::DepthStencilState{format:DEPTH,depth_write_enabled:true,depth_compare:wgpu::CompareFunction::Greater,stencil:Default::default(),bias:Default::default()}),multisample:Default::default(),fragment:None,multiview:None});
  let shadow=device.create_texture(&wgpu::TextureDescriptor{label:Some("AVS shadow map"),size:wgpu::Extent3d{width:crate::mesh::SHADOW_SIZE,height:crate::mesh::SHADOW_SIZE,depth_or_array_layers:1+crate::scene_pose::EXTRA_LIGHTS as u32},mip_level_count:1,sample_count:1,dimension:wgpu::TextureDimension::D2,format:DEPTH,usage:wgpu::TextureUsages::RENDER_ATTACHMENT|wgpu::TextureUsages::TEXTURE_BINDING,view_formats:&[]});
  let shadow_view=shadow.create_view(&wgpu::TextureViewDescriptor{dimension:Some(wgpu::TextureViewDimension::D2Array),..Default::default()});
  let shadow_layers=(0..=crate::scene_pose::EXTRA_LIGHTS as u32).map(|i|shadow.create_view(&wgpu::TextureViewDescriptor{dimension:Some(wgpu::TextureViewDimension::D2),base_array_layer:i,array_layer_count:Some(1),..Default::default()})).collect();
  let straight_shader=device.create_shader_module(wgpu::ShaderModuleDescriptor{label:Some("AVS straight RGBA"),source:wgpu::ShaderSource::Wgsl(include_str!("gpu_mesh_straight.wgsl").into())});
  let straight=device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor{label:Some("AVS straight RGBA"),layout:None,module:&straight_shader,entry_point:"main"});
  let texture=|format,usage|device.create_texture(&wgpu::TextureDescriptor{label:Some("AVS mesh target"),size:extent(),mip_level_count:1,sample_count:1,dimension:wgpu::TextureDimension::D2,format,usage,view_formats:&[]});
  let color=texture(FORMAT,wgpu::TextureUsages::RENDER_ATTACHMENT|wgpu::TextureUsages::COPY_SRC);
  let depth=texture(DEPTH,wgpu::TextureUsages::RENDER_ATTACHMENT);
  let color_view=color.create_view(&Default::default());let depth_view=depth.create_view(&Default::default());
  Self{pipeline,background,shadow_pipeline,shadow_view,shadow_layers,_shadow:shadow,transparent,straight,color,color_view,depth_view,_depth:depth}
 }
 pub(crate) fn raster(&self,device:&wgpu::Device,queue:&wgpu::Queue,path:&str)->Result<wgpu::Buffer,String>{
  let payload=gpu_geometry(path)?;Ok(self.raster_bytes(device,queue,&payload))
 }
 pub(crate) fn raster_bytes(&self,device:&wgpu::Device,queue:&wgpu::Queue,payload:&MeshPayload)->wgpu::Buffer{self.raster_bytes_at(device,queue,payload,WIDTH,HEIGHT)}
 pub(crate) fn raster_bytes_at(&self,device:&wgpu::Device,queue:&wgpu::Queue,payload:&MeshPayload,width:u32,height:u32)->wgpu::Buffer{
  let size=wgpu::Extent3d{width,height,depth_or_array_layers:1};
  let alternate=(width,height)!=(WIDTH,HEIGHT);
  let texture=|format,usage|device.create_texture(&wgpu::TextureDescriptor{label:Some("AVS sized camera target"),size,mip_level_count:1,sample_count:1,dimension:wgpu::TextureDimension::D2,format,usage,view_formats:&[]});
  let color=alternate.then(||texture(FORMAT,wgpu::TextureUsages::RENDER_ATTACHMENT|wgpu::TextureUsages::COPY_SRC));
  let depth=alternate.then(||texture(DEPTH,wgpu::TextureUsages::RENDER_ATTACHMENT));
  let cv=color.as_ref().map(|t|t.create_view(&Default::default()));let dv=depth.as_ref().map(|t|t.create_view(&Default::default()));
  let color_view=cv.as_ref().unwrap_or(&self.color_view);let depth_view=dv.as_ref().unwrap_or(&self.depth_view);
  let color_texture=color.as_ref().unwrap_or(&self.color);
  let row=width*4;let pitch=(row+255)/256*256;

  let count=(payload.triangles.len()/INSTANCE_BYTES) as u32;
  let dummy=[0u8;INSTANCE_BYTES];let vertex=device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("AVS mesh vertices"),contents:if count==0{&dummy}else{&payload.triangles},usage:wgpu::BufferUsages::VERTEX});
  
  let shadow_bytes:Vec<u8>=payload.shadow.iter().flat_map(|x|x.to_le_bytes()).collect();
  let shadow_settings=device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("AVS shadow settings"),contents:&shadow_bytes,usage:wgpu::BufferUsages::UNIFORM});
  let shadow_transform=device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("AVS shadow transform"),contents:&payload.uniforms,usage:wgpu::BufferUsages::UNIFORM});
  let shadow_bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("AVS shadow transform only"),layout:&self.shadow_pipeline.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:shadow_transform.as_entire_binding()}]});
  let white=[255u8;4];let neutral=[128u8,128,255,255];
  let upload=|label:&str,pixels:&[u8],width:u32,height:u32|{
   let size=wgpu::Extent3d{width,height,depth_or_array_layers:1};
   let tex=device.create_texture(&wgpu::TextureDescriptor{label:Some(label),size,mip_level_count:1,sample_count:1,dimension:wgpu::TextureDimension::D2,format:FORMAT,usage:wgpu::TextureUsages::TEXTURE_BINDING|wgpu::TextureUsages::COPY_DST,view_formats:&[]});
   queue.write_texture(wgpu::ImageCopyTexture{texture:&tex,mip_level:0,origin:wgpu::Origin3d::ZERO,aspect:wgpu::TextureAspect::All},pixels,wgpu::ImageDataLayout{offset:0,bytes_per_row:Some(width*4),rows_per_image:Some(height)},size);
   let view=tex.create_view(&Default::default());(tex,view)
  };
  let (np,[nw,nh])=payload.normal_map.as_ref().map(|(p,s)|(p.as_slice(),*s)).unwrap_or((&neutral[..],[1,1]));
  let (_global_normal,global_normal_view)=upload("AVS global normal",np,nw,nh);
  let (bp,[bw,bh])=payload.textures[0].as_ref().map(|(p,s)|(p.as_slice(),*s)).unwrap_or((&white[..],[1,1]));
  let (_global_base,global_base_view)=upload("AVS global base",bp,bw,bh);
  let (_white_orm,white_orm_view)=upload("AVS neutral ORM",&white,1,1);
  let black=[0u8;4];let (env,w,h)=payload.environment.as_ref().map(|a|(a.as_slice(),crate::mesh_environment::W as u32,crate::mesh_environment::ATLAS_H as u32)).unwrap_or((&black[..],1,1));
  let (_environment,environment_view)=upload("AVS HDR environment atlas",env,w,h);
  let background_bind=if payload.shadow[3]>=4.&&payload.environment.is_some(){Some(device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("AVS HDR background bindings"),layout:&self.background.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:shadow_transform.as_entire_binding()},wgpu::BindGroupEntry{binding:4,resource:wgpu::BindingResource::TextureView(&environment_view)},wgpu::BindGroupEntry{binding:8,resource:shadow_settings.as_entire_binding()}]}))}else{None};
  let mut used_slots=vec![false;payload.textures.len()];for (_,slot) in payload.draws.iter().chain(&payload.transparent_draws){used_slots[*slot]=true;}
  let mut binds=Vec::with_capacity(payload.textures.len());
  for (slot,entry) in payload.textures.iter().enumerate(){
   if !used_slots[slot]{binds.push(None);continue}
   let base=if slot==0{None}else{entry.as_ref().map(|(p,[w,h])|upload("AVS material base",p,*w,*h))};
   let normal=payload.normal_overrides[slot].as_ref().map(|(p,[w,h])|upload("AVS material normal",p,*w,*h));
   let orm=payload.orm_maps[slot].as_ref().map(|(p,[w,h])|upload("AVS material ORM",p,*w,*h));
   let mut words=payload.uniforms;if normal.is_some(){words[80..84].copy_from_slice(&payload.normal_strengths[slot].to_le_bytes());}
   let uniforms=device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("AVS mesh material uniform"),contents:&words,usage:wgpu::BufferUsages::UNIFORM});
   let graph=device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("AVS procedural graph"),contents:&payload.graphs[slot].bytes(),usage:wgpu::BufferUsages::UNIFORM});
   let graph_image=payload.graphs[slot].image_atlas().map(|(p,[w,h])|upload("AVS graph image atlas",p,w,h));
   let bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("AVS material settings"),layout:&self.pipeline.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:uniforms.as_entire_binding()},wgpu::BindGroupEntry{binding:1,resource:wgpu::BindingResource::TextureView(base.as_ref().map(|(_,v)|v).unwrap_or(&global_base_view))},wgpu::BindGroupEntry{binding:2,resource:wgpu::BindingResource::TextureView(normal.as_ref().map(|(_,v)|v).unwrap_or(&global_normal_view))},wgpu::BindGroupEntry{binding:3,resource:wgpu::BindingResource::TextureView(orm.as_ref().map(|(_,v)|v).unwrap_or(&white_orm_view))},wgpu::BindGroupEntry{binding:4,resource:wgpu::BindingResource::TextureView(&environment_view)},wgpu::BindGroupEntry{binding:5,resource:graph.as_entire_binding()},wgpu::BindGroupEntry{binding:6,resource:wgpu::BindingResource::TextureView(graph_image.as_ref().map(|(_,v)|v).unwrap_or(&white_orm_view))},wgpu::BindGroupEntry{binding:7,resource:wgpu::BindingResource::TextureView(&self.shadow_view)},wgpu::BindGroupEntry{binding:8,resource:shadow_settings.as_entire_binding()}]});
   binds.push(Some((base,normal,orm,uniforms,graph,graph_image,bind)));
  }
  let output=device.create_buffer(&wgpu::BufferDescriptor{label:Some("cached GPU mesh RGBA"),size:width as u64*height as u64*4,usage:wgpu::BufferUsages::STORAGE|wgpu::BufferUsages::COPY_DST|wgpu::BufferUsages::COPY_SRC,mapped_at_creation:false});
  let mut encoder=device.create_command_encoder(&wgpu::CommandEncoderDescriptor{label:Some("AVS mesh raster and GPU copy")});
  // Clear each evaluation, cast only opaque geometry (dynamic/transparent excluded).
  if payload.shadow[0]>0.{let mut pass=encoder.begin_render_pass(&wgpu::RenderPassDescriptor{label:Some("AVS shadow depth pass"),color_attachments:&[],depth_stencil_attachment:Some(wgpu::RenderPassDepthStencilAttachment{view:&self.shadow_layers[0],depth_ops:Some(wgpu::Operations{load:wgpu::LoadOp::Clear(0.),store:wgpu::StoreOp::Store}),stencil_ops:None}),timestamp_writes:None,occlusion_query_set:None});pass.set_pipeline(&self.shadow_pipeline);pass.set_bind_group(0,&shadow_bind,&[]);pass.set_vertex_buffer(0,vertex.slice(..));for (range,_) in &payload.draws{pass.draw(0..3,range.clone());}}
  if payload.shadow[0]>0.{for i in 0..crate::scene_pose::EXTRA_LIGHTS{let offset=96+i*EXTRA_LIGHT_BYTES;let strength=f32::from_le_bytes(payload.uniforms[offset+12..offset+16].try_into().unwrap());let kind=f32::from_le_bytes(payload.uniforms[offset+28..offset+32].try_into().unwrap());if strength<=0.||kind!=0.{continue}let mut words=payload.uniforms;words[48..64].copy_from_slice(&payload.uniforms[offset..offset+16]);
   let transform=device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("AVS extra light shadow transform"),contents:&words,usage:wgpu::BufferUsages::UNIFORM});
   let bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("AVS extra light shadow"),layout:&self.shadow_pipeline.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:transform.as_entire_binding()}]});
   let mut pass=encoder.begin_render_pass(&wgpu::RenderPassDescriptor{label:Some("AVS extra light depth"),color_attachments:&[],depth_stencil_attachment:Some(wgpu::RenderPassDepthStencilAttachment{view:&self.shadow_layers[i+1],depth_ops:Some(wgpu::Operations{load:wgpu::LoadOp::Clear(0.),store:wgpu::StoreOp::Store}),stencil_ops:None}),timestamp_writes:None,occlusion_query_set:None});pass.set_pipeline(&self.shadow_pipeline);pass.set_bind_group(0,&bind,&[]);pass.set_vertex_buffer(0,vertex.slice(..));for(range,_)in &payload.draws{pass.draw(0..3,range.clone());}
  }}
  {
   let mut pass=encoder.begin_render_pass(&wgpu::RenderPassDescriptor{label:Some("AVS triangle depth"),color_attachments:&[Some(wgpu::RenderPassColorAttachment{view:color_view,resolve_target:None,ops:wgpu::Operations{load:wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),store:wgpu::StoreOp::Store}})],depth_stencil_attachment:Some(wgpu::RenderPassDepthStencilAttachment{view:depth_view,depth_ops:Some(wgpu::Operations{load:wgpu::LoadOp::Clear(0.),store:wgpu::StoreOp::Discard}),stencil_ops:None}),timestamp_writes:None,occlusion_query_set:None});
   if let Some(bind)=&background_bind{pass.set_pipeline(&self.background);pass.set_bind_group(0,bind,&[]);pass.draw(0..3,0..1);}
   pass.set_pipeline(&self.pipeline);pass.set_vertex_buffer(0,vertex.slice(..));for (range,slot) in &payload.draws{let (_,_,_,_,_,_,bind)=binds[*slot].as_ref().expect("validated material binding");pass.set_bind_group(0,bind,&[]);pass.draw(0..3,range.clone());}
   if !payload.transparent_draws.is_empty(){pass.set_pipeline(&self.transparent);for (range,slot) in &payload.transparent_draws{let (_,_,_,_,_,_,bind)=binds[*slot].as_ref().expect("validated transparent material binding");pass.set_bind_group(0,bind,&[]);pass.draw(0..3,range.clone());}}
  }
  // WebGPU row-pitch alignment is internal, never part of the exported PNG.
  let padded=(pitch!=row).then(||device.create_buffer(&wgpu::BufferDescriptor{label:Some("AVS padded camera rows"),size:pitch as u64*height as u64,usage:wgpu::BufferUsages::COPY_DST|wgpu::BufferUsages::COPY_SRC,mapped_at_creation:false}));
  encoder.copy_texture_to_buffer(wgpu::ImageCopyTexture{texture:color_texture,mip_level:0,origin:wgpu::Origin3d::ZERO,aspect:wgpu::TextureAspect::All},wgpu::ImageCopyBuffer{buffer:padded.as_ref().unwrap_or(&output),layout:wgpu::ImageDataLayout{offset:0,bytes_per_row:Some(pitch),rows_per_image:Some(height)}},size);
  if let Some(padded)=&padded{for y in 0..height as u64{encoder.copy_buffer_to_buffer(padded,y*pitch as u64,&output,y*row as u64,row as u64);}}
  if !payload.transparent_draws.is_empty(){let bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("AVS mesh straight output"),layout:&self.straight.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:output.as_entire_binding()}]});let mut pass=encoder.begin_compute_pass(&wgpu::ComputePassDescriptor{label:Some("AVS mesh straight output"),timestamp_writes:None});pass.set_pipeline(&self.straight);pass.set_bind_group(0,&bind,&[]);pass.dispatch_workgroups((width*height+63)/64,1,1);}
  queue.submit(Some(encoder.finish()));
  output
 }
}
fn extent()->wgpu::Extent3d{wgpu::Extent3d{width:WIDTH,height:HEIGHT,depth_or_array_layers:1}}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn copy_pitch(){assert_eq!((WIDTH*4)%wgpu::COPY_BYTES_PER_ROW_ALIGNMENT,0);}
 #[test]#[ignore="requires working wgpu adapter"]fn hardware_hdr_environment(){
  let instance=wgpu::Instance::default();let adapter=pollster::block_on(instance.request_adapter(&Default::default())).expect("wgpu adapter");
  let(device,queue)=pollster::block_on(adapter.request_device(&wgpu::DeviceDescriptor{label:None,required_features:wgpu::Features::empty(),required_limits:wgpu::Limits::default()},None)).unwrap();
  device.push_error_scope(wgpu::ErrorFilter::Validation);let raster=MeshRaster::new(&device);
  let mut triangles=Vec::new();for x in [-1.0f32,-1.,0.,1.,-1.,0.,0.,1.,0.,128.,128.,128.,0.,0.,0.,0.,0.,0.,1.,0.,0.,1.,0.,0.,1.,0.,0.,1.,0.,0.5,1.,1.,1.,1.,1.,1.5,0.]{triangles.extend(x.to_le_bytes());}assert_eq!(triangles.len(),INSTANCE_BYTES);
  let words=[1.0f32,1.,1.,0.,0.,0.,0.,0.,0.,0.,1.,0.,0.,0.,1.,0.,128.,128.,128.,0.,0.,1.,0.,1.];let mut uniforms=[0u8;MESH_UNIFORM_BYTES];for (dst,x) in uniforms.chunks_exact_mut(4).zip(words){dst.copy_from_slice(&x.to_le_bytes());}
  let env=crate::mesh_environment::Environment{rgbe_hex:"80402084".repeat(crate::mesh_environment::W*crate::mesh_environment::H)};
  let mut payload=MeshPayload{shadow:[0.,0.08,0.,0.],triangles,uniforms,normal_map:None,textures:vec![None],draws:vec![(0..1,0)],orm_maps:vec![None],normal_overrides:vec![None],normal_strengths:vec![0.],environment:Some(env.atlas()),transparent_draws:vec![],graphs:vec![crate::mesh_shader_graph::GraphProgram::disabled()]};
  let sample=|payload:&MeshPayload|{let out=raster.raster_bytes(&device,&queue,payload);let size=WIDTH as u64*HEIGHT as u64*4;let read=device.create_buffer(&wgpu::BufferDescriptor{label:None,size,usage:wgpu::BufferUsages::MAP_READ|wgpu::BufferUsages::COPY_DST,mapped_at_creation:false});let mut encoder=device.create_command_encoder(&Default::default());encoder.copy_buffer_to_buffer(&out,0,&read,0,size);queue.submit(Some(encoder.finish()));let slice=read.slice(..);let(tx,rx)=std::sync::mpsc::channel();slice.map_async(wgpu::MapMode::Read,move|r|{let _=tx.send(r);});device.poll(wgpu::Maintain::Wait);rx.recv().unwrap().unwrap();let center=((HEIGHT/2*WIDTH+WIDTH/2)*4) as usize;let rgb:[u8;4]={let v=slice.get_mapped_range();v[center..center+4].try_into().unwrap()};read.unmap();rgb};
  // Empty draw list still renders the enabled HDR background through its independent pass.
  payload.draws.clear();payload.shadow=[0.,0.08,-2.,5.];let sky=sample(&payload);assert_eq!(sky[3],255);assert!(sky[0]>sky[1]&&sky[1]>sky[2]&&sky[2]>0);
  payload.shadow=[0.,0.08,0.,0.];assert_eq!(sample(&payload),[0;4]);payload.draws=vec![(0..1,0)];
  let reflected=sample(&payload);assert_eq!(reflected[3],255);assert!(reflected[0]>reflected[1]&&reflected[1]>reflected[2]&&reflected[2]>0);
  payload.uniforms[84..88].copy_from_slice(&0f32.to_le_bytes());assert_eq!(sample(&payload),[0,0,0,255]);
  // Additional colored light uses the same material and independent shadow layer.
  payload.uniforms[40..44].copy_from_slice(&0f32.to_le_bytes());payload.shadow[0]=1.;
  for(dst,x)in payload.uniforms[96..128].chunks_exact_mut(4).zip([0f32,0.,1.,1.,1.,0.,0.,0.]){dst.copy_from_slice(&x.to_le_bytes());}
  // Primary direction still illuminates white; extra red must increase the red channel.
  let red=sample(&payload);assert_eq!(red[3],255);assert!(red[0]>red[1]&&red[1]==red[2]);
  payload.uniforms[96..128].fill(0);payload.uniforms[40..44].copy_from_slice(&1f32.to_le_bytes());payload.shadow[0]=0.;
  // Single transparent surface: the compositor must receive straight RGB, not RGB multiplied twice.
  payload.triangles[60..64].copy_from_slice(&1f32.to_le_bytes());
  payload.triangles[136..140].copy_from_slice(&0.5f32.to_le_bytes());
  payload.draws.clear();payload.transparent_draws=vec![(0..1,0)];
  let pixel=sample(&payload);assert_eq!(pixel[3],128);for c in &pixel[..3]{assert!((*c as i16-128).abs()<=2);}
  // Live shader program: set constant UV across triangle, no HDR, ambient-only PBR.
  let node=|kind:&str,rgb:[u8;3],inputs:Vec<usize>|serde_json::json!({"kind":kind,"rgb":rgb,"value":0.5,"inputs":inputs,"x":0,"y":0});
  let graph:crate::mesh_shader_graph::Graph=serde_json::from_value(serde_json::json!({"version":4,"nodes":[node("rgb",[0;3],vec![]),node("rgb",[255;3],vec![]),node("uv_u",[255;3],vec![]),node("mix_rgb",[255;3],vec![0,1,2]),node("value",[255;3],vec![])],"outputs":[3,4,4,4,4]})).unwrap();
  payload.graphs[0]=graph.program();payload.uniforms[92..96].copy_from_slice(&0f32.to_le_bytes());payload.triangles[60..64].copy_from_slice(&0f32.to_le_bytes());payload.triangles[124..128].copy_from_slice(&0f32.to_le_bytes());payload.triangles[136..140].copy_from_slice(&1f32.to_le_bytes());payload.draws=vec![(0..1,0)];payload.transparent_draws.clear();
  for (u,expected) in [(0.25f32,137i16),(0.75f32,225i16)]{for offset in [100,108,116]{payload.triangles[offset..offset+4].copy_from_slice(&u.to_le_bytes());}let rgba=sample(&payload);assert_eq!(rgba[3],255);for c in &rgba[..3]{assert!((*c as i16-expected).abs()<=2);}}
  // Clamp node: UV wire drives Value. Reversed bounds distinguish its two
  // Blender modes. Sample exact 0.0/0.5/1.0 UV with the native mesh renderer.
  let mut clamp=serde_json::json!({"kind":"clamp","rgb":[0,0,0],"value":0,"inputs":[2,-1,-1],"x":0,"y":0,"clamp_defaults872":[1.,0.75,0.25]});
  for mode in 0..=1{
    clamp["value"]=serde_json::json!(mode);
    let graph:crate::mesh_shader_graph::Graph=serde_json::from_value(serde_json::json!({"version":4,"nodes":[node("rgb",[0;3],vec![]),node("rgb",[255;3],vec![]),node("uv_u",[255;3],vec![]),clamp.clone(),node("mix_rgb",[255;3],vec![0,1,3]),node("value",[255;3],vec![])],"outputs":[4,5,5,5,5]})).unwrap();
    payload.graphs[0]=graph.program();
    for (u,range) in [(0.0f32,137i16),(0.5,188),(1.0,225)]{
      for offset in [100,108,116]{payload.triangles[offset..offset+4].copy_from_slice(&u.to_le_bytes());}
      let rgba=sample(&payload);assert_eq!(rgba[3],255);
      let expected=if mode==0{137}else{range};
      for c in &rgba[..3]{assert!((*c as i16-expected).abs()<=2,"Clamp mode {mode} UV {u}: {rgba:?}");}
    }
  }
  // Live image input: two texels, no baked base image. Data map is independent.
  let mut image=node("image_texture",[255;3],vec![]);image["image"]=serde_json::json!({"width":2,"height":1,"rgb_hex":"ff000000ff00"});
  let mut data=node("image_value",[255;3],vec![]);data["image"]=serde_json::json!({"width":1,"height":1,"rgb_hex":"000000"});
  let graph:crate::mesh_shader_graph::Graph=serde_json::from_value(serde_json::json!({"version":5,"nodes":[image,data,node("value",[255;3],vec![])],"outputs":[0,1,2,2,2]})).unwrap();
  payload.graphs[0]=graph.program();
  for (u,channel) in [(0.25f32,0usize),(0.75,1)]{for offset in [100,108,116]{payload.triangles[offset..offset+4].copy_from_slice(&u.to_le_bytes());}let pixel=sample(&payload);assert_eq!(pixel[3],255);assert!(pixel[channel]>=253);assert!(pixel[1-channel]<=2&&pixel[2]<=2);}
  // Optical V6: scalar UV U drives alpha/emission, V drives AO. No center scalar culling.
  let graph:crate::mesh_shader_graph::Graph=serde_json::from_value(serde_json::json!({"version":6,"nodes":[node("rgb",[255;3],vec![]),node("value",[255;3],vec![]),node("uv_u",[255;3],vec![]),node("uv_v",[255;3],vec![])],"outputs":[0,1,1,2,2,3]})).unwrap();
  payload.graphs[0]=graph.program();payload.draws.clear();payload.transparent_draws=vec![(0..1,0)];
  for (u,v,alpha) in [(0.0f32,0.0f32,0i16),(0.25,0.0,64),(0.75,1.0,191),(1.0,1.0,255)]{
   for offset in [100,108,116]{payload.triangles[offset..offset+4].copy_from_slice(&u.to_le_bytes());payload.triangles[offset+4..offset+8].copy_from_slice(&v.to_le_bytes());}
   let pixel=sample(&payload);assert!((pixel[3] as i16-alpha).abs()<=1);if alpha==0{assert_eq!(pixel,[0;4]);}
  }
  assert!(pollster::block_on(device.pop_error_scope()).is_none());
 }

 #[test]#[ignore="requires working wgpu adapter"]fn hardware_directional_shadow(){
  let instance=wgpu::Instance::default();let adapter=pollster::block_on(instance.request_adapter(&Default::default())).expect("wgpu adapter");
  let(device,queue)=pollster::block_on(adapter.request_device(&wgpu::DeviceDescriptor{label:None,required_features:wgpu::Features::empty(),required_limits:wgpu::Limits::default()},None)).unwrap();
  device.push_error_scope(wgpu::ErrorFilter::Validation);let raster=MeshRaster::new(&device);
  let path=std::env::temp_dir().join(format!("avs-shadow-test-{}.avsm",std::process::id()));
  let document=serde_json::json!({"schema":2,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[200,100,50],"vertices":[[-2.,-2.,0.],[2.,-2.,0.],[0.,2.,0.],[0.4,-0.6,1.],[1.6,-0.6,1.],[1.,0.6,1.]],"faces":[[0,1,2],[3,4,5]],"render":{"perspective":false,"pitch":0,"yaw":0,"lightYaw":45,"lightPitch":0,"ambient":0.25,"shadowStrength":1}});
  std::fs::write(&path,document.to_string()).unwrap();let mut payload=gpu_geometry(path.to_str().unwrap()).unwrap();std::fs::remove_file(path).unwrap();
  let sample=|payload:&MeshPayload|{let out=raster.raster_bytes(&device,&queue,payload);let size=WIDTH as u64*HEIGHT as u64*4;let read=device.create_buffer(&wgpu::BufferDescriptor{label:None,size,usage:wgpu::BufferUsages::MAP_READ|wgpu::BufferUsages::COPY_DST,mapped_at_creation:false});let mut encoder=device.create_command_encoder(&Default::default());encoder.copy_buffer_to_buffer(&out,0,&read,0,size);queue.submit(Some(encoder.finish()));let slice=read.slice(..);let(tx,rx)=std::sync::mpsc::channel();slice.map_async(wgpu::MapMode::Read,move|r|{let _=tx.send(r);});device.poll(wgpu::Maintain::Wait);rx.recv().unwrap().unwrap();let center=((HEIGHT/2*WIDTH+WIDTH/2)*4) as usize;let rgb:[u8;4]={let v=slice.get_mapped_range();v[center..center+4].try_into().unwrap()};read.unmap();rgb};
  for perspective in [0f32,1.]{payload.uniforms[44..48].copy_from_slice(&perspective.to_le_bytes());payload.shadow[0]=1.;let dark=sample(&payload);assert_eq!(dark[3],255);assert!((dark[0] as i16-50).abs()<=1);payload.shadow[0]=0.;assert!(sample(&payload)[0]>150);}
  assert!(pollster::block_on(device.pop_error_scope()).is_none());
 }

 // Run explicitly on a machine with an available native adapter.
 #[test]#[ignore="requires working wgpu adapter"]fn hardware_depth_and_transparency(){
  let instance=wgpu::Instance::default();let adapter=pollster::block_on(instance.request_adapter(&Default::default())).expect("wgpu adapter");
  let(device,queue)=pollster::block_on(adapter.request_device(&wgpu::DeviceDescriptor{label:None,required_features:wgpu::Features::empty(),required_limits:wgpu::Limits::default()},None)).unwrap();
  device.push_error_scope(wgpu::ErrorFilter::Validation);
  let raster=MeshRaster::new(&device);let mut data=Vec::new();
  // Near, +Z normal first; far, -Z normal second. With ambient 0,
  // the near triangle is red and the far one black. Both cover center.
  for points in [[[-1.0f32,-1.,1.],[1.,-1.,1.],[0.,1.,1.]],[[-1.,-1.,-1.],[0.,1.,-1.],[1.,-1.,-1.]]]{for p in points{for f in p{data.extend(f.to_le_bytes());}}}
  for mapped in [false,true]{for perspective in [0.0f32,1.0]{for angle in [0.0f32,std::f32::consts::FRAC_PI_6]{for (specular,emission,unlit,pbr) in [(0.0f32,0.0f32,0.0f32,0.0f32),(0.25,0.1,0.0,0.0),(0.0,0.0,1.0,0.0),(0.0,0.0,0.0,1.0)]{
  let words=[1.2f32,0.9,1.1,specular,angle,0.,0.,0.5,0.,0.,pbr,perspective,0.,0.,1.,unlit,200.,50.,0.,emission,if mapped{1.}else{0.},0.,0.,0.];
  let mut uniforms=[0u8;MESH_UNIFORM_BYTES];for (dst,x) in uniforms.chunks_exact_mut(4).zip(words){dst.copy_from_slice(&x.to_le_bytes());}
  let mut triangles=Vec::new();for (i,t) in data.chunks_exact(36).enumerate(){triangles.extend_from_slice(t);let color=if i==0{[200.0f32,50.,0.]}else{[0.,200.,0.]};for x in [color[0],color[1],color[2],specular,0.5,emission,unlit]{triangles.extend_from_slice(&x.to_le_bytes());}for _ in 0..3{for x in [0.0f32,0.,if i==0{1.}else{-1.}]{triangles.extend_from_slice(&x.to_le_bytes());}}for x in [0.0f32,0.,1.,0.,0.5,1.,0.5,0.5,pbr,1.,1.5,0.]{triangles.extend_from_slice(&x.to_le_bytes());}}let payload=MeshPayload{shadow:[0.,0.08,0.,0.],triangles,uniforms,normal_map:if mapped{Some((vec![255,128,128,255],[1,1]))}else{None},textures:vec![None],draws:vec![(0..2,0)],orm_maps:vec![None],normal_overrides:vec![None],normal_strengths:vec![0.],environment:None,transparent_draws:vec![],graphs:vec![crate::mesh_shader_graph::GraphProgram::disabled()]};
  let mut payload=payload;for orm_dark in [false,true]{if orm_dark&&pbr<0.5{continue}payload.orm_maps[0]=if orm_dark{Some((vec![0,128,255,255],[1,1]))}else{None};
  let output=raster.raster_bytes(&device,&queue,&payload);let size=WIDTH as u64*HEIGHT as u64*4;
  let read=device.create_buffer(&wgpu::BufferDescriptor{label:None,size,usage:wgpu::BufferUsages::MAP_READ|wgpu::BufferUsages::COPY_DST,mapped_at_creation:false});
  let mut encoder=device.create_command_encoder(&Default::default());encoder.copy_buffer_to_buffer(&output,0,&read,0,size);queue.submit(Some(encoder.finish()));
  let slice=read.slice(..);let(tx,rx)=std::sync::mpsc::channel();slice.map_async(wgpu::MapMode::Read,move|r|{let _=tx.send(r);});device.poll(wgpu::Maintain::Wait);rx.recv().unwrap().unwrap();
  {let v=slice.get_mapped_range();let center=((HEIGHT/2*WIDTH+WIDTH/2)*4) as usize;let factor=angle.cos()+emission;let shine=255.*specular*angle.cos().powf(66.);let expected=if orm_dark{[0,0,0,255]}else if pbr>0.5{[106,22,0,255]}else if unlit>0.5{[200,50,0,255]}else if mapped{[(200.*emission).round() as u8,(50.*emission).round() as u8,0,255]}else{[(200.*factor+shine).clamp(0.,255.).round() as u8,(50.*factor+shine).clamp(0.,255.).round() as u8,shine.round() as u8,255]};for (a,b) in v[center..center+4].iter().zip(expected){assert!((*a as i16-b as i16).abs()<=1); }assert_eq!(&v[..4],&[0;4]);}read.unmap();
  }}}}}
  assert!(pollster::block_on(device.pop_error_scope()).is_none());
 }
}
