//! Direct textured triangles on the compositor device, no CPU raster readback.
use crate::puppet_mesh653::Frame;
use std::{collections::{HashMap,HashSet},sync::Arc};
use wgpu::util::DeviceExt;
#[path="gpu_buffer_cache712.rs"] mod buffer_cache712;
use self::buffer_cache712::ExactBufferCache712;
#[path="gpu_pose_stream716.rs"] mod pose_stream716;
use self::pose_stream716::{pose_words716,uniform_words716,weld_words733,trim_pose716};
#[path="gpu_resource_cache713.rs"] mod resource_cache713;
use self::resource_cache713::{ScratchKey713,SourceBinds713};
const SCRATCH_BUDGET713:u64=64*1024*1024;
const SOURCE_BINDS713:usize=256;
const POSED_BUDGET712:usize=8*1024*1024;
const UNIFORM_BUDGET712:usize=2*1024*1024;
const WELD_BUDGET733:usize=8*1024*1024;
fn upload_words712(device:&wgpu::Device,words:&[u32],label:&str,usage:wgpu::BufferUsages)->wgpu::Buffer{
 let raw:Vec<u8>=words.iter().flat_map(|v|v.to_le_bytes()).collect();
 device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some(label),contents:&raw,usage})
}
const FORMAT:wgpu::TextureFormat=wgpu::TextureFormat::Rgba8Unorm;
const ATTRS:[wgpu::VertexAttribute;2]=wgpu::vertex_attr_array![0=>Float32x2,2=>Float32];
const UV_ATTRS658:[wgpu::VertexAttribute;1]=wgpu::vertex_attr_array![1=>Float32x2];
const UV_BUDGET658:usize=16*1024*1024;
const BUDGET:usize=128*1024*1024;
const INDEX_BUDGET657:usize=16*1024*1024;
struct CachedIndex657{buffer:Arc<wgpu::Buffer>,last:u64}
struct Cached{_texture:wgpu::Texture,view:wgpu::TextureView,bytes:usize,last:u64}
struct MaskScratch713{_body:wgpu::Texture,_coverage:wgpu::Texture,body:wgpu::TextureView,coverage:wgpu::TextureView,masked_bind:wgpu::BindGroup}
struct Scratch713{key:ScratchKey713,target:wgpu::Texture,view:wgpu::TextureView,backdrop:Option<(wgpu::Texture,wgpu::TextureView)>,mask:Option<MaskScratch713>,special_binds:HashMap<u8,wgpu::BindGroup>}
impl Scratch713{
 fn new(device:&wgpu::Device,key:ScratchKey713,masked:&wgpu::RenderPipeline)->Self{
  let size=wgpu::Extent3d{width:key.width,height:key.height,depth_or_array_layers:1};
  let make=|label,usage|device.create_texture(&wgpu::TextureDescriptor{label:Some(label),size,mip_level_count:1,sample_count:1,dimension:wgpu::TextureDimension::D2,format:FORMAT,usage,view_formats:&[]});
  let target=make("puppet premul target",wgpu::TextureUsages::RENDER_ATTACHMENT|wgpu::TextureUsages::TEXTURE_BINDING|wgpu::TextureUsages::COPY_SRC);let view=target.create_view(&Default::default());
  let backdrop=key.backdrop.then(||{let t=make("puppet blend backdrop",wgpu::TextureUsages::TEXTURE_BINDING|wgpu::TextureUsages::COPY_DST);let v=t.create_view(&Default::default());(t,v)});
  let mask=key.mask.then(||{
   let body=make("puppet isolated part",wgpu::TextureUsages::RENDER_ATTACHMENT|wgpu::TextureUsages::TEXTURE_BINDING);let coverage=make("puppet mask coverage",wgpu::TextureUsages::RENDER_ATTACHMENT|wgpu::TextureUsages::TEXTURE_BINDING);
   let bv=body.create_view(&Default::default());let cv=coverage.create_view(&Default::default());
   let masked_bind=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("puppet body + mask"),layout:&masked.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:wgpu::BindingResource::TextureView(&bv)},wgpu::BindGroupEntry{binding:2,resource:wgpu::BindingResource::TextureView(&cv)}]});
   MaskScratch713{_body:body,_coverage:coverage,body:bv,coverage:cv,masked_bind}
  });
  Self{key,target,view,backdrop,mask,special_binds:HashMap::new()}
 }
}

pub(crate) struct PuppetGpu653{storage729:bool,storage733:bool,draw:wgpu::RenderPipeline,mask_add:wgpu::RenderPipeline,mask_sub:wgpu::RenderPipeline,masked:wgpu::RenderPipeline,special:wgpu::RenderPipeline,pack:wgpu::ComputePipeline,textures:HashMap<u64,Cached>,index_buffers657:HashMap<Vec<u32>,CachedIndex657>,uv_buffers658:HashMap<Vec<u32>,CachedIndex657>,pose_scratch716:Vec<u32>,weld_scratch733:Vec<u32>,posed712:ExactBufferCache712<wgpu::Buffer>,uniform712:ExactBufferCache712<wgpu::Buffer>,weld733:ExactBufferCache712<wgpu::Buffer>,scratch713:Option<Scratch713>,source_binds713:SourceBinds713<wgpu::Buffer,wgpu::Buffer,wgpu::BindGroup>,skin_zero737:wgpu::Buffer,skin_dispatch737:Option<crate::gpu_skin672::DepthSkinner672>,deform_stream745:crate::gpu_deform_stream745::GpuDeformStream745,serial:u64}
impl PuppetGpu653{
 pub(crate) fn new(device:&wgpu::Device)->Self{
  let limits=device.limits();
  let storage733=limits.max_storage_buffers_per_shader_stage>1&&limits.max_storage_buffer_binding_size>=16;
  if storage733 {
   // Runtime DepthBone offsets and PMDE terms each require a storage slot.
   // The affine plane uses a third slot only on adapters that expose it.
   let storage729=limits.max_storage_buffers_per_shader_stage>2&&limits.max_storage_buffer_binding_size>=848*4;
   device.push_error_scope(wgpu::ErrorFilter::Validation);
   let candidate=Self::new_layout733(device,storage729,true);
   if pollster::block_on(device.pop_error_scope()).is_none(){return candidate;}
   eprintln!("AVS Niji: dynamic weld storage layout unavailable; using compact legacy path");
  }
  Self::new_layout729(device,false)
 }
 fn new_layout729(device:&wgpu::Device,storage729:bool)->Self{Self::new_layout733(device,storage729,false)}
 fn new_layout733(device:&wgpu::Device,storage729:bool,storage733:bool)->Self{
  let source=include_str!("gpu_puppet653.wgsl");
  // Affine659 consists exclusively of vec4 and arrays of vec4. Uniform
  // and read-only storage therefore have exactly the same 3392-byte layout.
  let mut source=source.to_owned();
  if storage729{source=source.replace("var<uniform> affine659:","var<storage,read> affine659:");}
  if !storage733{source=source.replace("var<storage,read> weld_terms733:WeldTerms733;","var<uniform> weld_terms733:WeldTermsUniform733;");source=source.replace("@group(0) @binding(8) var<storage,read> skin_offsets737:array<vec2<f32>>;\nfn skin_point737(i:u32)->vec2<f32>{return skin_offsets737[i];}","struct SkinOffsetsUniform737{data:array<vec4<f32>,145>}; @group(0) @binding(8) var<uniform> skin_offsets737:SkinOffsetsUniform737;\nfn skin_point737(i:u32)->vec2<f32>{let a=skin_offsets737.data[i/2u];if i%2u==0u{return a.xy;}return a.zw;}");}
  let shader=device.create_shader_module(wgpu::ShaderModuleDescriptor{label:Some("puppet direct raster"),source:wgpu::ShaderSource::Wgsl(std::borrow::Cow::Owned(source))});
  let pipeline=|label:&str,vs:&str,fs:&str,blend:wgpu::BlendState,mesh:bool|{
   let vertex_layout=[wgpu::VertexBufferLayout{array_stride:12,step_mode:wgpu::VertexStepMode::Vertex,attributes:&ATTRS},wgpu::VertexBufferLayout{array_stride:8,step_mode:wgpu::VertexStepMode::Vertex,attributes:&UV_ATTRS658}];
   device.create_render_pipeline(&wgpu::RenderPipelineDescriptor{label:Some(label),layout:None,vertex:wgpu::VertexState{module:&shader,entry_point:vs,buffers:if mesh{&vertex_layout}else{&[]}},primitive:wgpu::PrimitiveState{topology:wgpu::PrimitiveTopology::TriangleList,cull_mode:None,..Default::default()},depth_stencil:None,multisample:wgpu::MultisampleState::default(),fragment:Some(wgpu::FragmentState{module:&shader,entry_point:fs,targets:&[Some(wgpu::ColorTargetState{format:FORMAT,blend:Some(blend),write_mask:wgpu::ColorWrites::ALL})]}),multiview:None})
  };
  let draw=pipeline("puppet textured triangles","vs","fs",wgpu::BlendState::PREMULTIPLIED_ALPHA_BLENDING,true);
  let mask_add=pipeline("puppet mask union","vs","fs_mask654",wgpu::BlendState::PREMULTIPLIED_ALPHA_BLENDING,true);
  let subtract=wgpu::BlendComponent{src_factor:wgpu::BlendFactor::Zero,dst_factor:wgpu::BlendFactor::OneMinusSrcAlpha,operation:wgpu::BlendOperation::Add};
  let mask_sub=pipeline("puppet dodge mask","vs","fs_mask654",wgpu::BlendState{color:subtract,alpha:subtract},true);
  let masked=pipeline("puppet masked part","fullscreen654","masked654",wgpu::BlendState::PREMULTIPLIED_ALPHA_BLENDING,false);
  let special=pipeline("puppet standard special blend","fullscreen654","blend655",wgpu::BlendState::REPLACE,false);
  let pack=device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor{label:Some("puppet straight packed RGBA"),layout:None,module:&shader,entry_point:"straight"});
  let skin_zero_size=if storage733{8}else{145*16};
  let skin_zero_bytes=vec![0u8;skin_zero_size];
  let skin_zero737=device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("Niji DepthBone zero offsets"),contents:&skin_zero_bytes,usage:if storage733{wgpu::BufferUsages::STORAGE}else{wgpu::BufferUsages::UNIFORM}});
  Self{storage729,storage733,draw,mask_add,mask_sub,masked,special,pack,textures:HashMap::new(),index_buffers657:HashMap::new(),uv_buffers658:HashMap::new(),pose_scratch716:Vec::new(),weld_scratch733:Vec::new(),posed712:ExactBufferCache712::new(POSED_BUDGET712,512),uniform712:ExactBufferCache712::new(UNIFORM_BUDGET712,512),weld733:ExactBufferCache712::new(WELD_BUDGET733,512),scratch713:None,source_binds713:SourceBinds713::new(SOURCE_BINDS713),skin_zero737,skin_dispatch737:if storage733{Some(crate::gpu_skin672::DepthSkinner672::new(device))}else{None},deform_stream745:crate::gpu_deform_stream745::GpuDeformStream745::new(),serial:0}
 }
 pub(crate) fn supports_skin737(&self)->bool{self.storage733&&self.skin_dispatch737.is_some()}
 pub(crate) fn raster(&mut self,device:&wgpu::Device,queue:&wgpu::Queue,frame:&Frame)->Result<wgpu::Buffer,String>{
  let limits=device.limits();let bytes=u64::from(frame.width)*u64::from(frame.height)*4;
  let max_weld_bytes=frame.parts.iter().flat_map(|p|std::iter::once(&p.weld733).chain(p.masks.iter().map(|m|&m.weld733))).map(|terms|terms.len()*16).max().unwrap_or(0) as u64;
  if max_weld_bytes>0&&!self.storage733{return Err("variable-length GPU Welding requires a vertex storage buffer".into())}
  if max_weld_bytes>u64::from(limits.max_storage_buffer_binding_size)||max_weld_bytes>limits.max_buffer_size{return Err("variable-length GPU Welding exceeds adapter buffer limits".into())}
  if bytes>u64::from(limits.max_storage_buffer_binding_size)||bytes>limits.max_buffer_size||frame.width>limits.max_texture_dimension_2d||frame.height>limits.max_texture_dimension_2d{return Err("puppet mesh GPU output limit".into())}
  let has_skin737=frame.parts.iter().any(|p|p.skin737.is_some()||p.masks.iter().any(|m|m.skin737.is_some()));
  if has_skin737&&!self.storage733{return Err("DepthBone no-readback skinning requires two storage bindings".into())}
  // All DepthBone-driven Grid (mode 14) and Path (mode 15) geometries
  // write into one per-frame GPU deformation stream. Each geometry receives
  // a disjoint vec2 range; the vertex stage selects it with grid_v.y.
  self.deform_stream745.begin_frame();
  let mut part_skin_ranges745=Vec::with_capacity(frame.parts.len());
  let mut mask_skin_ranges745=Vec::with_capacity(frame.parts.len());
  for part in &frame.parts{
   let part_range=if let Some(skin)=&part.skin737{Some(self.deform_stream745.reserve(skin.points.len())?)}else{None};
   part_skin_ranges745.push(part_range);
   let mut mask_ranges=Vec::with_capacity(part.masks.len());
   for mask in &part.masks{
    let range=if let Some(skin)=&mask.skin737{Some(self.deform_stream745.reserve(skin.points.len())?)}else{None};
    mask_ranges.push(range);
   }
   mask_skin_ranges745.push(mask_ranges);
  }
  self.deform_stream745.ensure(device)?;
  if self.deform_stream745.point_count()>0{
   let output=self.deform_stream745.get();
   let skinner=self.skin_dispatch737.as_mut().ok_or("DepthBone GPU compute unavailable")?;
   for (part_index,part) in frame.parts.iter().enumerate(){
    if let (Some(skin),Some(range))=(&part.skin737,part_skin_ranges745[part_index]){
     if range.count as usize!=skin.points.len(){return Err("DepthBone deformation range count mismatch".into())}
     let points:Vec<f32>=skin.points.iter().flat_map(|p|p.iter().copied()).collect();
     let sources:Vec<f32>=skin.sources.iter().flat_map(|p|p.iter().copied()).collect();
     skinner.dispatch_gpu_into_buffer_at(device,queue,&points,&sources,skin.influences,skin.linear,skin.clip_from_rig,range.base,output)?;
    }
    for (mask,range) in part.masks.iter().zip(mask_skin_ranges745[part_index].iter()){
     if let (Some(skin),Some(range))=(&mask.skin737,range){
      if range.count as usize!=skin.points.len(){return Err("DepthBone mask deformation range count mismatch".into())}
      let points:Vec<f32>=skin.points.iter().flat_map(|p|p.iter().copied()).collect();
      let sources:Vec<f32>=skin.sources.iter().flat_map(|p|p.iter().copied()).collect();
      skinner.dispatch_gpu_into_buffer_at(device,queue,&points,&sources,skin.influences,skin.linear,skin.clip_from_rig,range.base,output)?;
     }
    }
   }
  }
  let used:HashSet<_>=frame.textures().map(|t|t.id).collect();let mut needed=0;
  for id in &used{let t=frame.textures().find(|t|t.id==*id).unwrap();if t.width>limits.max_texture_dimension_2d||t.height>limits.max_texture_dimension_2d{return Err("puppet mesh GPU texture limit".into())}if !self.textures.contains_key(id){needed+=t.rgba.len();}}
  while self.textures.values().map(|c|c.bytes).sum::<usize>()+needed>BUDGET{let id=self.textures.iter().filter(|(id,_)|!used.contains(*id)).min_by_key(|(_,c)|c.last).map(|(id,_)|*id).ok_or("puppet mesh GPU cache budget")?;self.textures.remove(&id);}
  {let textures=&self.textures;self.source_binds713.prune(|id|textures.contains_key(&id));}
  self.serial=self.serial.saturating_add(1);
  for t in frame.textures(){let c=self.textures.entry(t.id).or_insert_with(||{
   let size=wgpu::Extent3d{width:t.width,height:t.height,depth_or_array_layers:1};let texture=device.create_texture(&wgpu::TextureDescriptor{label:Some("puppet cached source"),size,mip_level_count:1,sample_count:1,dimension:wgpu::TextureDimension::D2,format:FORMAT,usage:wgpu::TextureUsages::TEXTURE_BINDING|wgpu::TextureUsages::COPY_DST,view_formats:&[]});
   queue.write_texture(wgpu::ImageCopyTexture{texture:&texture,mip_level:0,origin:wgpu::Origin3d::ZERO,aspect:wgpu::TextureAspect::All},t.rgba.as_ref(),wgpu::ImageDataLayout{offset:0,bytes_per_row:Some(t.width*4),rows_per_image:Some(t.height)},size);let view=texture.create_view(&Default::default());Cached{_texture:texture,view,bytes:t.rgba.len(),last:0}
  });c.last=self.serial;}
  // Exact index sequence is the cache key. No model ID or hash-only aliasing.
  // Account for the CPU key and GPU buffer. Active sequences cannot be evicted.
  let used_indices:HashSet<&[u32]>=frame.parts.iter().flat_map(|p|p.indices.as_deref().into_iter().chain(p.masks.iter().filter_map(|m|m.indices.as_deref()))).filter(|i|!i.is_empty()).collect();
  let missing:Vec<_>=used_indices.iter().copied().filter(|i|!self.index_buffers657.contains_key(*i)).collect();
  let needed:usize=missing.iter().map(|i|i.len()*8).sum();
  while self.index_buffers657.keys().map(|i|i.len()*8).sum::<usize>()+needed>INDEX_BUDGET657||self.index_buffers657.len()+missing.len()>2048{
   let key=self.index_buffers657.iter().filter(|(k,_)|!used_indices.contains(&k.as_slice())).min_by_key(|(_,c)|c.last).map(|(k,_)|k.clone()).ok_or("puppet index cache budget")?;
   self.index_buffers657.remove(&key);
  }
  for indices in missing{
   if indices.len() as u64*4>limits.max_buffer_size{return Err("puppet index buffer limit".into())}
   let mut raw=Vec::with_capacity(indices.len()*4);for i in indices{raw.extend_from_slice(&i.to_le_bytes());}
   let buffer=device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("puppet cached indices"),contents:&raw,usage:wgpu::BufferUsages::INDEX});
   self.index_buffers657.insert(indices.to_vec(),CachedIndex657{buffer:Arc::new(buffer),last:self.serial});
  }
  for indices in used_indices{if let Some(c)=self.index_buffers657.get_mut(indices){c.last=self.serial;}}
  // UV buffer is independent of the posed XY/opacity stream. Exact Float32
  // bits are the key, including UV seams. Budget counts both key and GPU bytes.
  let used_uv:HashSet<&[u32]>=frame.parts.iter().flat_map(|p|std::iter::once(p.uv714.as_ref()).chain(p.masks.iter().map(|m|m.uv714.as_ref()))).filter(|v|!v.is_empty()).collect();
  let missing_uv:Vec<_>=used_uv.iter().copied().filter(|k|!self.uv_buffers658.contains_key(*k)).collect();
  let needed_uv:usize=missing_uv.iter().map(|k|k.len()*8).sum();
  while self.uv_buffers658.keys().map(|k|k.len()*8).sum::<usize>()+needed_uv>UV_BUDGET658||self.uv_buffers658.len()+missing_uv.len()>2048{
   let key=self.uv_buffers658.iter().filter(|(k,_)|!used_uv.contains(k.as_slice())).min_by_key(|(_,c)|c.last).map(|(k,_)|k.clone()).ok_or("puppet UV cache budget")?;
   self.uv_buffers658.remove(&key);
  }
  for key in missing_uv{
   if key.len() as u64*4>limits.max_buffer_size{return Err("puppet UV buffer limit".into())}
   let raw:Vec<u8>=key.iter().flat_map(|v|v.to_le_bytes()).collect();
   let buffer=device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("puppet cached UV"),contents:&raw,usage:wgpu::BufferUsages::VERTEX});
   self.uv_buffers658.insert(key.to_vec(),CachedIndex657{buffer:Arc::new(buffer),last:self.serial});
  }
  for key in used_uv{if let Some(c)=self.uv_buffers658.get_mut(key){c.last=self.serial;}}
  // Queue submissions are ordered. Internal attachments are cleared before
  // use and never escape raster(). The straight RGBA output still has unique
  // ownership per call, since downstream composition consumes it separately.
  let size=wgpu::Extent3d{width:frame.width,height:frame.height,depth_or_array_layers:1};
  let has_blend=frame.parts.iter().any(|p|p.blend!=0);
  let key=ScratchKey713{width:frame.width,height:frame.height,mask:has_blend||frame.parts.iter().any(|p|!p.masks.is_empty()),backdrop:has_blend};
  let mut scratch713=match self.scratch713.take(){Some(s) if s.key==key=>s,_=>Scratch713::new(device,key,&self.masked)};
  let target=&scratch713.target;let view=&scratch713.view;
  let backdrop_view=scratch713.backdrop.as_ref().map(|(_,v)|v);
  let textures=&self.textures;
  let deform_stream745=&self.deform_stream745;let skin_zero737=&self.skin_zero737;
  let source_binds713=&mut self.source_binds713;
  let out=device.create_buffer(&wgpu::BufferDescriptor{label:Some("puppet GPU-only straight RGBA"),size:bytes,usage:wgpu::BufferUsages::STORAGE,mapped_at_creation:false});
  let pose_scratch716=&mut self.pose_scratch716;let weld_scratch733=&mut self.weld_scratch733;let posed712=&mut self.posed712;let uniform712=&mut self.uniform712;let weld733=&mut self.weld733;let storage733=self.storage733;
  let uv_buffers=&self.uv_buffers658;let index_buffers=&self.index_buffers657;
  let transform_usage729=if self.storage729{wgpu::BufferUsages::STORAGE}else{wgpu::BufferUsages::UNIFORM};
  let mut make_draw=|vertices:&[[f32;5]],uv714:&[u32],indices:Option<&[u32]>,texture:u64,pipeline:&wgpu::RenderPipeline,role713:u8,threshold:Option<f32>,affine:[f32;6],grid:[f32;16],lattice:[f32;40],wide_lattice:[f32;144],large695:&[f32;640],weld_terms733:&[[f32;4]],skin_range745:Option<crate::gpu_deform_stream745::DeformRange745>|{
   let posed_key=pose_words716(pose_scratch716,vertices,grid[3],threshold);
   let uv=Arc::clone(&uv_buffers[uv714].buffer);
   let buffer=posed712.get_or_create(posed_key,|key|upload_words712(device,key,"puppet posed vertices",wgpu::BufferUsages::VERTEX));
   let mut grid=grid;if let Some(range)=skin_range745{grid[5]=range.base as f32;}
   let matrix_words=uniform_words716(affine,grid,&lattice,&wide_lattice,large695,threshold);
   let matrix=uniform712.get_or_create(&matrix_words,|key|upload_words712(device,key,"puppet affine rows",transform_usage729));
   let weld_words=weld_words733(weld_scratch733,weld_terms733,storage733);
   let weld_buffer=weld733.get_or_create(weld_words,|key|upload_words712(device,key,"puppet variable weld terms",if storage733{wgpu::BufferUsages::STORAGE}else{wgpu::BufferUsages::UNIFORM}));
   let skin_buffer=skin_range745.map(|_|deform_stream745.get()).unwrap_or(skin_zero737);
   let bind=if skin_range745.is_some(){Arc::new(device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("puppet source with DepthBone GPU offsets"),layout:&pipeline.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:wgpu::BindingResource::TextureView(&textures[&texture].view)},wgpu::BindGroupEntry{binding:5,resource:matrix.as_entire_binding()},wgpu::BindGroupEntry{binding:7,resource:weld_buffer.as_entire_binding()},wgpu::BindGroupEntry{binding:8,resource:skin_buffer.as_entire_binding()}]}))}else{source_binds713.get_or_create(texture,role713,&matrix,&weld_buffer,||device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("puppet source"),layout:&pipeline.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:wgpu::BindingResource::TextureView(&textures[&texture].view)},wgpu::BindGroupEntry{binding:5,resource:matrix.as_entire_binding()},wgpu::BindGroupEntry{binding:7,resource:weld_buffer.as_entire_binding()},wgpu::BindGroupEntry{binding:8,resource:skin_zero737.as_entire_binding()}]}))};let index=indices.map(|i|Arc::clone(&index_buffers[i].buffer));let n=indices.map_or(vertices.len(),|i|i.len()) as u32;(buffer,bind,n,index,uv)
  };
  let pack=device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("puppet pack"),layout:&self.pack.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:wgpu::BindingResource::TextureView(view)},wgpu::BindGroupEntry{binding:1,resource:out.as_entire_binding()}]});
  let mut encoder=device.create_command_encoder(&Default::default());
  if let Some(mask)=scratch713.mask.as_ref(){
   let body=&mask.body;let coverage=&mask.coverage;let masked_bind=&mask.masked_bind;
   let special_binds=&mut scratch713.special_binds;
   {let _clear=encoder.begin_render_pass(&wgpu::RenderPassDescriptor{label:Some("puppet clear"),color_attachments:&[Some(wgpu::RenderPassColorAttachment{view,resolve_target:None,ops:wgpu::Operations{load:wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),store:wgpu::StoreOp::Store}})],depth_stencil_attachment:None,timestamp_writes:None,occlusion_query_set:None});}
   for (part_index,p) in frame.parts.iter().enumerate(){
    let (buffer,bind,n,index,uv)=make_draw(&p.vertices,&p.uv714,p.indices.as_deref(),p.texture.id,&self.draw,0,None,p.affine659,p.grid661,p.lattice662,p.lattice663,&p.large695,&p.weld733,part_skin_ranges745[part_index]);
    let masked=!p.masks.is_empty()||p.blend!=0;
    {let mut pass=encoder.begin_render_pass(&wgpu::RenderPassDescriptor{label:Some("puppet part"),color_attachments:&[Some(wgpu::RenderPassColorAttachment{view:if masked{body}else{view},resolve_target:None,ops:wgpu::Operations{load:if masked{wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT)}else{wgpu::LoadOp::Load},store:wgpu::StoreOp::Store}})],depth_stencil_attachment:None,timestamp_writes:None,occlusion_query_set:None});pass.set_pipeline(&self.draw);pass.set_vertex_buffer(0,buffer.slice(..));pass.set_vertex_buffer(1,uv.slice(..));pass.set_bind_group(0,&bind,&[]);if let Some(index)=&index{pass.set_index_buffer(index.slice(..),wgpu::IndexFormat::Uint32);pass.draw_indexed(0..n,0,0..1);}else{pass.draw(0..n,0..1);}}
    if !masked{continue;}
    let masks:Vec<_>=p.masks.iter().enumerate().filter(|(_,m)|!m.vertices.is_empty()).map(|(mask_index,m)|{let pipeline=if m.mode==0{&self.mask_add}else{&self.mask_sub};let cutoff=if m.texture.is_some(){(m.threshold*255.0).floor() as f32}else{-1.0};(m.mode,make_draw(&m.vertices,&m.uv714,m.indices.as_deref(),m.texture.as_ref().map(|t|t.id).unwrap_or(p.texture.id),pipeline,if m.mode==0{1}else{2},Some(cutoff),m.affine659,m.grid661,m.lattice662,m.lattice663,&m.large695,&m.weld733,mask_skin_ranges745[part_index][mask_index]))}).collect();
    {let mut pass=encoder.begin_render_pass(&wgpu::RenderPassDescriptor{label:Some("puppet ordered mask coverage"),color_attachments:&[Some(wgpu::RenderPassColorAttachment{view:coverage,resolve_target:None,ops:wgpu::Operations{load:wgpu::LoadOp::Clear(if p.masks.iter().any(|m|m.mode==0){wgpu::Color::TRANSPARENT}else{wgpu::Color::WHITE}),store:wgpu::StoreOp::Store}})],depth_stencil_attachment:None,timestamp_writes:None,occlusion_query_set:None});
     for (mode,(buf,bind,n,index,uv)) in &masks{pass.set_pipeline(if *mode==0{&self.mask_add}else{&self.mask_sub});pass.set_vertex_buffer(0,buf.slice(..));pass.set_vertex_buffer(1,uv.slice(..));pass.set_bind_group(0,bind,&[]);if let Some(index)=index{pass.set_index_buffer(index.slice(..),wgpu::IndexFormat::Uint32);pass.draw_indexed(0..*n,0,0..1);}else{pass.draw(0..*n,0..1);}}}
    if p.blend!=0{
     // Read the accumulated destination from a different texture. Sampling
     // the current render attachment would violate WebGPU resource usage.
     encoder.copy_texture_to_texture(wgpu::ImageCopyTexture{texture:target,mip_level:0,origin:wgpu::Origin3d::ZERO,aspect:wgpu::TextureAspect::All},wgpu::ImageCopyTexture{texture:&scratch713.backdrop.as_ref().unwrap().0,mip_level:0,origin:wgpu::Origin3d::ZERO,aspect:wgpu::TextureAspect::All},size);
     // The valid blend IDs are bounded by the mesh decoder. Each group
     // refers only to this scratch set and its immutable mode uniform.
     let bind=special_binds.entry(p.blend).or_insert_with(||{
      let mut mode=[0u8;16];mode[..4].copy_from_slice(&u32::from(p.blend).to_le_bytes());
      let uniform=device.create_buffer_init(&wgpu::util::BufferInitDescriptor{label:Some("puppet blend mode"),contents:&mode,usage:wgpu::BufferUsages::UNIFORM});
      device.create_bind_group(&wgpu::BindGroupDescriptor{label:Some("puppet special blend inputs"),layout:&self.special.get_bind_group_layout(0),entries:&[wgpu::BindGroupEntry{binding:0,resource:wgpu::BindingResource::TextureView(body)},wgpu::BindGroupEntry{binding:2,resource:wgpu::BindingResource::TextureView(coverage)},wgpu::BindGroupEntry{binding:3,resource:wgpu::BindingResource::TextureView(backdrop_view.unwrap())},wgpu::BindGroupEntry{binding:4,resource:uniform.as_entire_binding()}]})
     });
     let mut pass=encoder.begin_render_pass(&wgpu::RenderPassDescriptor{label:Some("puppet special composite"),color_attachments:&[Some(wgpu::RenderPassColorAttachment{view,resolve_target:None,ops:wgpu::Operations{load:wgpu::LoadOp::Load,store:wgpu::StoreOp::Store}})],depth_stencil_attachment:None,timestamp_writes:None,occlusion_query_set:None});pass.set_pipeline(&self.special);pass.set_bind_group(0,bind,&[]);pass.draw(0..3,0..1);
     continue;
    }
    {let mut pass=encoder.begin_render_pass(&wgpu::RenderPassDescriptor{label:Some("puppet apply mask"),color_attachments:&[Some(wgpu::RenderPassColorAttachment{view,resolve_target:None,ops:wgpu::Operations{load:wgpu::LoadOp::Load,store:wgpu::StoreOp::Store}})],depth_stencil_attachment:None,timestamp_writes:None,occlusion_query_set:None});pass.set_pipeline(&self.masked);pass.set_bind_group(0,masked_bind,&[]);pass.draw(0..3,0..1);}
   }
  }else{
   let draws:Vec<_>=frame.parts.iter().enumerate().map(|(i,p)|make_draw(&p.vertices,&p.uv714,p.indices.as_deref(),p.texture.id,&self.draw,0,None,p.affine659,p.grid661,p.lattice662,p.lattice663,&p.large695,&p.weld733,part_skin_ranges745[i])).collect();
   let mut pass=encoder.begin_render_pass(&wgpu::RenderPassDescriptor{label:Some("puppet draw ordered parts"),color_attachments:&[Some(wgpu::RenderPassColorAttachment{view,resolve_target:None,ops:wgpu::Operations{load:wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),store:wgpu::StoreOp::Store}})],depth_stencil_attachment:None,timestamp_writes:None,occlusion_query_set:None});pass.set_pipeline(&self.draw);for (buf,bind,n,index,uv) in &draws{pass.set_vertex_buffer(0,buf.slice(..));pass.set_vertex_buffer(1,uv.slice(..));pass.set_bind_group(0,bind,&[]);if let Some(index)=index{pass.set_index_buffer(index.slice(..),wgpu::IndexFormat::Uint32);pass.draw_indexed(0..*n,0,0..1);}else{pass.draw(0..*n,0..1);}}
  }
  {let mut pass=encoder.begin_compute_pass(&wgpu::ComputePassDescriptor{label:Some("puppet pack to compositor"),timestamp_writes:None});pass.set_pipeline(&self.pack);pass.set_bind_group(0,&pack,&[]);pass.dispatch_workgroups((frame.width+7)/8,(frame.height+7)/8,1);}queue.submit(Some(encoder.finish()));
  // Retain only one matching configuration, within a nominal texture budget.
  // Queue-owned in-flight handles remain alive even when this cache is replaced.
  drop(make_draw);
  trim_pose716(pose_scratch716);
  self.source_binds713.prune(|id|textures.contains_key(&id));
  if key.bytes()<=SCRATCH_BUDGET713{self.scratch713=Some(scratch713);}
  Ok(out)
 }
}
