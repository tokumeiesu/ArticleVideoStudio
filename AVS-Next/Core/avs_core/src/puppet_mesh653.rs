//! Process-local immutable mesh/texture leases. CPU evaluates pose, GPU rasterizes.
use std::{collections::{HashMap,HashSet},sync::{Arc,Weak,Mutex,OnceLock}};
use serde::Deserialize;
pub const PREFIX:&str="avs-puppet-mesh://";
pub const MAX_JSON:usize=16*1024*1024;
const TEX_BUDGET:usize=256*1024*1024;
const GEOM_BUDGET:usize=48*1024*1024;
const TOPOLOGY_BUDGET658:usize=32*1024*1024;
#[derive(Debug)]pub struct Texture{pub id:u64,pub width:u32,pub height:u32,pub rgba:Arc<[u8]>}
#[derive(Clone,Deserialize)]struct Input{width:u32,height:u32,parts:Vec<InputPart>}
#[derive(Clone,Deserialize)]struct InputPart{texture:u64,vertices:Vec<[f32;5]>,#[serde(default)]masks:Vec<InputMask>,#[serde(default)]blend:u8}
#[derive(Clone,Deserialize)]struct InputMask{texture:Option<u64>,mode:u8,threshold:f64,vertices:Vec<[f32;5]>}
pub const IDENTITY659:[f32;6]=[1.,0.,0.,0.,1.,0.];
pub struct DepthSkin737{pub points:Vec<[f32;4]>,pub sources:Vec<[f32;20]>,pub influences:u32,pub linear:bool,pub clip_from_rig:[f32;4]}
pub struct Mask{pub affine659:[f32;6],pub grid661:[f32;16],pub lattice662:[f32;40],pub lattice663:[f32;144],pub large695:[f32;640],pub weld733:Vec<[f32;4]>,pub skin737:Option<DepthSkin737>,pub texture:Option<Arc<Texture>>,pub mode:u8,pub threshold:f64,pub vertices:Vec<[f32;5]>,pub indices:Option<Arc<[u32]>>,pub(crate) uv714:Arc<[u32]>}
pub struct Part{pub affine659:[f32;6],pub grid661:[f32;16],pub lattice662:[f32;40],pub lattice663:[f32;144],pub large695:[f32;640],pub weld733:Vec<[f32;4]>,pub skin737:Option<DepthSkin737>,pub texture:Arc<Texture>,pub vertices:Vec<[f32;5]>,pub masks:Vec<Mask>,pub blend:u8,pub indices:Option<Arc<[u32]>>,pub(crate) uv714:Arc<[u32]>}
pub struct Frame{pub width:u32,pub height:u32,pub parts:Vec<Part>,bytes:usize}
struct TopologyPart715{texture:u64,blend:u8,masks:Vec<TopologyMask715>}
struct TopologyMask715{texture:Option<u64>,mode:u8,threshold:f64}
struct Topology658{parts:Vec<TopologyPart715>,indices:Vec<Arc<[u32]>>,uv714:Vec<Arc<[u32]>>,bytes:usize,vertices:usize}
#[derive(Default)]struct Registry{next:u64,textures:HashMap<u64,Arc<Texture>>,tracked:Vec<Weak<Texture>>,frames:HashMap<u64,Arc<Frame>>,topologies658:HashMap<u64,Topology658>}
impl Frame{
 pub fn textures(&self)->impl Iterator<Item=&Arc<Texture>>{self.parts.iter().flat_map(|p|std::iter::once(&p.texture).chain(p.masks.iter().filter_map(|m|m.texture.as_ref())))}
}
fn uv_key658(vertices:&[[f32;5]])->Arc<[u32]>{vertices.iter().flat_map(|v|[v[2].to_bits(),v[3].to_bits()]).collect::<Vec<_>>().into()}
// Reconstruct one final vertex stream directly from the immutable UV words and
// the incoming XY/opacity words. No cloned template or zero-filled pose array.
fn read_pose715(r:&mut Wire656<'_>,uv:&[u32])->Result<Vec<[f32;5]>,String>{
 if uv.len()%2!=0||uv.len()/2>300000||uv.len()/2*12>r.rest.len(){return Err("invalid dynamic pose length".into())}
 let mut vertices=Vec::with_capacity(uv.len()/2);
 for pair in uv.chunks_exact(2){let x=f32::from_le_bytes(r.take()?);let y=f32::from_le_bytes(r.take()?);let opacity=f32::from_le_bytes(r.take()?);vertices.push([x,y,f32::from_bits(pair[0]),f32::from_bits(pair[1]),opacity]);}
 Ok(vertices)
}
impl Topology658{
 fn decode_input715(&self,width:u32,height:u32,mut geometry:impl FnMut(&[u32])->Result<Vec<[f32;5]>,String>)->Result<Input,String>{
  let mut uv=self.uv714.iter();let mut parts=Vec::with_capacity(self.parts.len());
  for p in &self.parts{
   let vertices=geometry(uv.next().ok_or("missing topology UV")?.as_ref())?;let mut masks=Vec::with_capacity(p.masks.len());
   for m in &p.masks{masks.push(InputMask{texture:m.texture,mode:m.mode,threshold:m.threshold,vertices:geometry(uv.next().ok_or("missing topology mask UV")?.as_ref())?});}
   parts.push(InputPart{texture:p.texture,blend:p.blend,vertices,masks});
  }
  if uv.next().is_some(){return Err("extra topology UV".into())}Ok(Input{width,height,parts})
 }
}
fn valid_blend(v:u8)->bool{matches!(v,0..=6|9..=13)}
fn valid_vertices(v:&[[f32;5]])->bool{v.len()%3==0&&valid_points657(v)}
fn valid_points657(v:&[[f32;5]])->bool{v.len()<=300000&&v.iter().all(|v|v.iter().all(|x|x.is_finite())&&v[0].abs()<=1e8&&v[1].abs()<=1e8&&(0.0..=1.0).contains(&v[2])&&(0.0..=1.0).contains(&v[3])&&(0.0..=1.0).contains(&v[4]))}
fn valid_geometry657(v:&[[f32;5]],idx:Option<&[u32]>)->bool{
 match idx{None=>valid_vertices(v),Some(i)=>valid_points657(v)&&i.len()%3==0&&i.len()<=300000&&v.len()<=i.len()&&i.iter().all(|&x|(x as usize)<v.len())}
}
impl Registry{
 fn id(&mut self)->Result<u64,String>{self.next=self.next.checked_add(1).filter(|v|*v<=i64::MAX as u64).ok_or("mesh token exhausted")?;Ok(self.next)}
 fn texture(&mut self,width:u32,height:u32,rgba:&[u8])->Result<u64,String>{
  if width==0||height==0||width>4096||height>4096||rgba.len()!=width as usize*height as usize*4{return Err("invalid mesh texture".into())}
  self.tracked.retain(|w|w.strong_count()>0);
  let used:usize=self.tracked.iter().filter_map(Weak::upgrade).map(|t|t.rgba.len()).sum();
  if used+rgba.len()>TEX_BUDGET||self.tracked.len()>=512{return Err("mesh texture lease budget".into())}
  let id=self.id()?;let t=Arc::new(Texture{id,width,height,rgba:Arc::from(rgba)});self.tracked.push(Arc::downgrade(&t));self.textures.insert(id,t);Ok(id)
 }
 fn frame(&mut self,input:Input)->Result<u64,String>{self.frame_indexed657(input,None)}
 fn frame_indexed657(&mut self,input:Input,indices:Option<Vec<Vec<u32>>>)->Result<u64,String>{
  self.frame_shared714(input,indices.map(|v|v.into_iter().map(Arc::<[u32]>::from).collect()),None)
 }
 // Static UV/index words are immutable, and the private dynamic decoders only
 // update X/Y/opacity. Frame admission and all geometry budgets stay in force.
 fn frame_shared714(&mut self,input:Input,indices:Option<Vec<Arc<[u32]>>>,uv714:Option<Vec<Arc<[u32]>>>)->Result<u64,String>{
  let indexed=indices.is_some();let mut indices=indices.unwrap_or_default().into_iter();let mut index_total=0usize;
  let shared_uv=uv714.is_some();let mut uv714=uv714.unwrap_or_default().into_iter();
  let mut next_uv=|v:&[[f32;5]]|->Result<Arc<[u32]>,String>{if !shared_uv{return Ok(uv_key658(v))}let key=uv714.next().ok_or("missing shared UV")?;if key.len()!=v.len()*2{return Err("invalid shared UV length".into())}Ok(key)};
  let mut next_indices=||->Result<Option<Arc<[u32]>>,String>{if !indexed{return Ok(None)}let i=indices.next().ok_or("missing PMB2 indices")?;index_total+=i.len();if index_total>300000{return Err("PMB2 index budget".into())}Ok(Some(i))};
  if crate::puppet_raster651::dimensions(input.width,input.height).is_none()||input.parts.len()>256||self.frames.len()>=32{return Err("invalid mesh frame dimensions/count".into())}
  let mut parts=Vec::new();let mut bytes=0usize;let mut textures=HashSet::new();let mut tex_bytes=0usize;let mut mask_count=0usize;
  let mut get_texture=|id:u64|->Result<Arc<Texture>,String>{let t=self.textures.get(&id).cloned().ok_or("missing mesh texture")?;if textures.insert(t.id){tex_bytes+=t.rgba.len();}if tex_bytes>128*1024*1024{return Err("mesh texture frame budget".into())}Ok(t)};
  for p in input.parts{
   let pi=next_indices()?;if p.vertices.is_empty()||pi.as_ref().is_some_and(|i|i.is_empty())||!valid_geometry657(&p.vertices,pi.as_deref())||p.masks.len()>32||!valid_blend(p.blend){return Err("invalid puppet mesh vertices/masks".into())}
   bytes+=std::mem::size_of::<Part>()+p.vertices.len()*20+pi.as_ref().map_or(0,|i|i.len()*4);if bytes>8*1024*1024{return Err("mesh geometry frame budget".into())}
   let texture=get_texture(p.texture)?;let part_uv=next_uv(&p.vertices)?;let mut masks=Vec::new();
   for m in p.masks{let mi=next_indices()?;mask_count+=1;if mask_count>256||m.mode>1||!m.threshold.is_finite()||!(0.0..=1.0).contains(&m.threshold)||!valid_geometry657(&m.vertices,mi.as_deref()){return Err("invalid puppet mask".into())}
    bytes+=std::mem::size_of::<Mask>()+m.vertices.len()*20+mi.as_ref().map_or(0,|i|i.len()*4);if bytes>8*1024*1024{return Err("mesh geometry frame budget".into())}
    let texture=m.texture.map(&mut get_texture).transpose()?;masks.push(Mask{affine659:IDENTITY659,grid661:[0.;16],lattice662:[0.;40],lattice663:[0.;144],large695:[0.;640],weld733:Vec::new(),skin737:None,texture,mode:m.mode,threshold:m.threshold,uv714:next_uv(&m.vertices)?,vertices:m.vertices,indices:mi});
   }
   parts.push(Part{affine659:IDENTITY659,grid661:[0.;16],lattice662:[0.;40],lattice663:[0.;144],large695:[0.;640],weld733:Vec::new(),skin737:None,texture,uv714:part_uv,vertices:p.vertices,masks,blend:p.blend,indices:pi});
  }
  if uv714.next().is_some()||indices.next().is_some()||(!indexed&&bytes>6*1024*1024){return Err("mesh geometry budget or extra indices".into())}
  if self.frames.values().map(|f|f.bytes).sum::<usize>()+bytes>GEOM_BUDGET{return Err("mesh geometry lease budget".into())}
  let id=self.id()?;self.frames.insert(id,Arc::new(Frame{width:input.width,height:input.height,parts,bytes}));Ok(id)
 }
}
fn registry()->&'static Mutex<Registry>{static R:OnceLock<Mutex<Registry>>=OnceLock::new();R.get_or_init(||Mutex::new(Registry::default()))}
pub fn is_mesh(path:&str)->bool{path.starts_with(PREFIX)}
pub fn insert_texture(w:u32,h:u32,rgba:&[u8])->Result<u64,String>{registry().lock().map_err(|_|"mesh registry poisoned")?.texture(w,h,rgba)}
pub fn insert_frame(json:&[u8])->Result<u64,String>{if json.len()>MAX_JSON{return Err("mesh frame JSON too large".into())}let input=serde_json::from_slice(json).map_err(|e|e.to_string())?;registry().lock().map_err(|_|"mesh registry poisoned")?.frame(input)}
// PMB1 fixed little-endian wire format. Parse into the same validated Input as JSON.
pub const MAX_BINARY656:usize=6*1024*1024+16*1024;
struct Wire656<'a>{rest:&'a[u8],vertices:usize}
impl<'a> Wire656<'a>{
 fn take<const N:usize>(&mut self)->Result<[u8;N],String>{let b=self.rest.get(..N).ok_or("truncated PMB1")?;let a=b.try_into().map_err(|_|"PMB1 field length")?;self.rest=&self.rest[N..];Ok(a)}
 fn u32(&mut self)->Result<u32,String>{Ok(u32::from_le_bytes(self.take()?))}
 fn u64(&mut self)->Result<u64,String>{Ok(u64::from_le_bytes(self.take()?))}
 fn f64(&mut self)->Result<f64,String>{Ok(f64::from_le_bytes(self.take()?))}
 fn geometry(&mut self,n:usize,empty:bool)->Result<Vec<[f32;5]>,String>{
  if (!empty&&n==0)||n%3!=0||n>300000-self.vertices||n*20>self.rest.len(){return Err("invalid PMB1 vertex count".into())}
  self.vertices+=n;let mut v=Vec::with_capacity(n);
  for _ in 0..n{let mut a=[0.;5];for x in &mut a{*x=f32::from_le_bytes(self.take()?);}v.push(a);}
  if !valid_vertices(&v){return Err("invalid PMB1 vertex".into())}Ok(v)
 }
}
fn decode656(bytes:&[u8])->Result<Input,String>{
 if bytes.len()>MAX_BINARY656{return Err("PMB1 too large".into())}
 let mut r=Wire656{rest:bytes,vertices:0};if r.take::<4>()?!=*b"PMB1"{return Err("invalid PMB1 magic".into())}
 let width=r.u32()?;let height=r.u32()?;let count=r.u32()? as usize;
 if crate::puppet_raster651::dimensions(width,height).is_none()||count>256{return Err("invalid PMB1 dimensions/count".into())}
 let mut parts=Vec::with_capacity(count);let mut masks_total=0usize;
 for _ in 0..count{
  let texture=r.u64()?;let n=r.u32()? as usize;let nm=r.u32()? as usize;let blend=r.u32()?;
  if texture==0||nm>32||masks_total+nm>256||blend>u8::MAX as u32||!valid_blend(blend as u8){return Err("invalid PMB1 part".into())}
  masks_total+=nm;let vertices=r.geometry(n,false)?;let mut masks=Vec::with_capacity(nm);
  for _ in 0..nm{
   let tex=r.u64()?;let mode=r.u32()?;let n=r.u32()? as usize;let threshold=r.f64()?;
   if mode>1||!threshold.is_finite()||!(0.0..=1.0).contains(&threshold){return Err("invalid PMB1 mask".into())}
   masks.push(InputMask{texture:if tex==0{None}else{Some(tex)},mode:mode as u8,threshold,vertices:r.geometry(n,true)?});
  }
  parts.push(InputPart{texture,vertices,masks,blend:blend as u8});
 }
 if !r.rest.is_empty(){return Err("trailing PMB1 bytes".into())}Ok(Input{width,height,parts})
}
pub fn insert_frame656(bytes:&[u8])->Result<u64,String>{let input=decode656(bytes)?;registry().lock().map_err(|_|"mesh registry poisoned")?.frame(input)}
// PMB2 retains the ordered triangle list as indices; no expansion on receive.
pub const MAX_BINARY657:usize=8*1024*1024;
fn geometry657(r:&mut Wire656<'_>,n:usize,k:usize,empty:bool)->Result<(Vec<[f32;5]>,Vec<u32>),String>{
 if (!empty&&k==0)||k%3!=0||k>300000-r.vertices||n>k||n*20+k*4>r.rest.len(){return Err("invalid PMB2 geometry counts".into())}
 r.vertices+=k;let mut v=Vec::with_capacity(n);let mut idx=Vec::with_capacity(k);
 for _ in 0..n{let mut a=[0.;5];for x in &mut a{*x=f32::from_le_bytes(r.take()?);}v.push(a);}
 for _ in 0..k{idx.push(r.u32()?);}
 if !valid_geometry657(&v,Some(&idx)){return Err("invalid PMB2 geometry".into())}Ok((v,idx))
}
fn decode657(bytes:&[u8])->Result<(Input,Vec<Vec<u32>>),String>{
 if bytes.len()>MAX_BINARY657{return Err("PMB2 too large".into())}
 let mut r=Wire656{rest:bytes,vertices:0};if r.take::<4>()?!=*b"PMB2"{return Err("invalid PMB2 magic".into())}
 let width=r.u32()?;let height=r.u32()?;let count=r.u32()? as usize;
 if crate::puppet_raster651::dimensions(width,height).is_none()||count>256{return Err("invalid PMB2 dimensions/count".into())}
 let mut parts=Vec::with_capacity(count);let mut indices=Vec::new();let mut masks_total=0usize;
 for _ in 0..count{
  let texture=r.u64()?;let n=r.u32()? as usize;let k=r.u32()? as usize;let nm=r.u32()? as usize;let blend=r.u32()?;
  if texture==0||nm>32||masks_total+nm>256||blend>u8::MAX as u32||!valid_blend(blend as u8){return Err("invalid PMB2 part".into())}
  masks_total+=nm;let (vertices,idx)=geometry657(&mut r,n,k,false)?;indices.push(idx);let mut masks=Vec::with_capacity(nm);
  for _ in 0..nm{
   let tex=r.u64()?;let mode=r.u32()?;let n=r.u32()? as usize;let k=r.u32()? as usize;let threshold=r.f64()?;
   if mode>1||!threshold.is_finite()||!(0.0..=1.0).contains(&threshold){return Err("invalid PMB2 mask".into())}
   let (vertices,idx)=geometry657(&mut r,n,k,true)?;indices.push(idx);masks.push(InputMask{texture:if tex==0{None}else{Some(tex)},mode:mode as u8,threshold,vertices});
  }
  parts.push(InputPart{texture,vertices,masks,blend:blend as u8});
 }
 if !r.rest.is_empty(){return Err("trailing PMB2 bytes".into())}Ok((Input{width,height,parts},indices))
}
pub fn insert_frame657(bytes:&[u8])->Result<u64,String>{let (input,indices)=decode657(bytes)?;registry().lock().map_err(|_|"mesh registry poisoned")?.frame_indexed657(input,Some(indices))}
// PMD3 references a validated, immutable PMB2 template. Only XY/opacity vary.
// Texture IDs are revalidated by frame_indexed657 on every frame; a template
// never pins textures and can be released independently of submitted frames.
pub const MAX_DYNAMIC658:usize=20+300000*12;
impl Registry{
 fn topology658(&mut self,bytes:&[u8])->Result<u64,String>{
  let (input,indices)=decode657(bytes)?;
  if input.width!=320||input.height!=180{return Err("noncanonical topology dimensions".into())}
  let vertices=input.parts.iter().flat_map(|p|std::iter::once(&p.vertices).chain(p.masks.iter().map(|m|&m.vertices)));
  let mut n=0usize;
  for v in vertices{n+=v.len();if v.iter().any(|a|[a[0],a[1],a[4]].iter().any(|x|x.to_bits()!=0)){return Err("noncanonical topology dynamic fields".into())}}
  if self.topologies658.len()>=16||self.topologies658.values().map(|t|t.bytes).sum::<usize>()+bytes.len()>TOPOLOGY_BUDGET658{return Err("topology lease budget".into())}
  let uv714=input.parts.iter().flat_map(|p|std::iter::once(&p.vertices).chain(p.masks.iter().map(|m|&m.vertices))).map(|v|uv_key658(v)).collect();
  let indices=indices.into_iter().map(Arc::<[u32]>::from).collect();
  let parts=input.parts.into_iter().map(|p|TopologyPart715{texture:p.texture,blend:p.blend,masks:p.masks.into_iter().map(|m|TopologyMask715{texture:m.texture,mode:m.mode,threshold:m.threshold}).collect()}).collect();
  let id=self.id()?;self.topologies658.insert(id,Topology658{parts,indices,uv714,bytes:bytes.len(),vertices:n});Ok(id)
 }
 fn dynamic658(&mut self,bytes:&[u8])->Result<u64,String>{
  if bytes.len()>MAX_DYNAMIC658{return Err("PMD3 too large".into())}
  let mut r=Wire656{rest:bytes,vertices:0};if r.take::<4>()?!=*b"PMD3"{return Err("invalid PMD3 magic".into())}
  let id=r.u64()?;let width=r.u32()?;let height=r.u32()?;
  if crate::puppet_raster651::dimensions(width,height).is_none(){return Err("invalid PMD3 dimensions".into())}
  let template=self.topologies658.get(&id).ok_or("missing topology lease")?;
  if r.rest.len()!=template.vertices*12{return Err("invalid PMD3 dynamic length".into())}
  let input=template.decode_input715(width,height,|uv|read_pose715(&mut r,uv))?;
  let indices=template.indices.clone();let uv714=template.uv714.clone();
  if !r.rest.is_empty(){return Err("trailing PMD3 bytes".into())}
  self.frame_shared714(input,Some(indices),Some(uv714))
 }
}
pub fn insert_topology658(bytes:&[u8])->Result<u64,String>{registry().lock().map_err(|_|"mesh registry poisoned")?.topology658(bytes)}
pub fn insert_dynamic658(bytes:&[u8])->Result<u64,String>{registry().lock().map_err(|_|"mesh registry poisoned")?.dynamic658(bytes)}
// PMD4 is PMD3 with local coordinates and an affine matrix for each draw.
pub const MAX_AFFINE659:usize=8*1024*1024+MAX_DYNAMIC658+512*(24+64+160+576+2560+4)+8*1024*1024;
fn read_affine659(r:&mut Wire656<'_>,uv:&[u32])->Result<([f32;6],Vec<[f32;5]>),String>{
 let mut a=[0.;6];for x in &mut a{*x=f32::from_le_bytes(r.take()?);}
 if a.iter().any(|x|!x.is_finite()||x.abs()>1e8){return Err("invalid PMD4 affine".into())}
 let vertices=read_pose715(r,uv)?;let(mut mx,mut my)=(0f64,0f64);
 for v in &vertices{if !valid_points657(std::slice::from_ref(v)){return Err("invalid PMD4 local vertex".into())}mx=mx.max(f64::from(v[0]).abs());my=my.max(f64::from(v[1]).abs());}
 for row in a.chunks_exact(3){let bound=f64::from(row[0]).abs()*mx+f64::from(row[1]).abs()*my+f64::from(row[2]).abs();if bound>16.0001{return Err("PMD4 precision bound".into())}}
 Ok((a,vertices))
}
fn validate_lattice662(g:&[f32;16],b:&[f32;40])->Result<(),String>{
 if b.iter().any(|x|!x.is_finite()||x.abs()>4.){return Err("invalid PMD6 lattice data".into())}
 if g[3]==12.||g[3]==11.&&g[13]==1.{return Ok(())}
 if g[3]!=2.{if b.iter().any(|x|*x!=0.){return Err("unused PMD6 lattice data".into())}return Ok(())}
 let nx=g[8] as usize;let ny=g[9] as usize;
 if !(2..=4).contains(&nx)||!(2..=4).contains(&ny)||g[8]!=nx as f32||g[9]!=ny as f32||g[10..].iter().any(|x|*x!=0.){return Err("invalid PMD6 dimensions".into())}
 for (start,n) in [(0,nx),(4,ny)]{let a=&b[start..start+n];if a[0]!=0.||a[n-1]!=1.||a.windows(2).any(|w|w[1]-w[0]<0.05)||b[start+n..start+4].iter().any(|x|*x!=0.){return Err("invalid PMD6 axis".into())}}
 if b[8+2*nx*ny..].iter().any(|x|*x!=0.){return Err("invalid PMD6 padding".into())}Ok(())
}
fn validate_lattice663(g:&[f32;16],b:&[f32;144])->Result<(),String>{
 if b.iter().any(|x|!x.is_finite()||x.abs()>4.){return Err("invalid PMD7 lattice data".into())}
 if g[3]==8.{
  let n=g[0] as usize;if !(1..=36).contains(&n)||g[0]!=n as f32{return Err("invalid PMDC count".into())}
  if b[4*n..].iter().any(|x|*x!=0.)||b[..4*n].chunks_exact(4).any(|v|!(0.0..=1.0).contains(&v[2])||!(0.0..1.0).contains(&v[3])||(v[3]*8192.).fract()!=0.){return Err("invalid PMDC terms".into())}return Ok(())
 }
 if g[3]==7.{
  let pn=g[11] as usize;let cn=g[8] as usize;
  if !(2..=8).contains(&pn)||!(2..=8).contains(&cn)||g[11]!=pn as f32||g[8]!=cn as f32{return Err("invalid PMDB dimensions".into())}
  if b[..2*pn].iter().any(|x|x.abs()>1.)||b[2*pn..16].iter().any(|x|*x!=0.)||b[16+3*cn..40].iter().any(|x|*x!=0.)||b[43]!=0.||b[47]!=0.{return Err("invalid PMDB padding".into())}
  let gn=g[13] as usize;
  if gn==0{
   if g[13]!=0.||g[14]!=0.||b[48..].iter().any(|x|*x!=0.){return Err("invalid PMDB padding".into())}
  }else{
   if !(2..=8).contains(&gn)||g[13]!=gn as f32||!(g[14]==0.||g[14]==1.)||b[48..48+2*gn].iter().any(|x|x.abs()>1.)||b[48+2*gn..64].iter().any(|x|*x!=0.)||b[64+3*pn..88].iter().any(|x|*x!=0.)||b[91]!=0.||b[95]!=0.||b[96..].iter().any(|x|*x!=0.){return Err("invalid PMDB third stage".into())}
   for f in b[64..64+3*pn].chunks_exact(3){if !(0.0..=1.0).contains(&f[0])||f[1].abs()>1.||f[2].abs()>1.{return Err("invalid PMDB third stage frame".into())}}
  }
  if g[15]!=0.{return Err("invalid PMDB reserved metadata".into())}
  for f in b[16..16+3*cn].chunks_exact(3){if !(0.0..=1.0).contains(&f[0])||f[1].abs()>1.||f[2].abs()>1.{return Err("invalid PMDB frame".into())}}
  return Ok(())
 }
 if g[3]==6.{
  if g[14..].iter().any(|v|*v!=0.){return Err("invalid PMDA metadata padding".into())}
  let mut counts=[0usize;3];
  for (level,(x,y)) in [(g[10],g[11]),(g[12],g[13]),(g[8],g[9])].into_iter().enumerate(){
   let nx=x as usize;let ny=y as usize;
   if !(2..=3).contains(&nx)||!(2..=3).contains(&ny)||x!=nx as f32||y!=ny as f32{return Err("invalid PMDA dimensions".into())}
   let start=level*28;let mut compact=[0f32;40];compact[..28].copy_from_slice(&b[start..start+28]);
   let mut meta=*g;meta[3]=2.;meta[8]=x;meta[9]=y;meta[10..].fill(0.);validate_lattice662(&meta,&compact)?;counts[level]=nx*ny;
  }
  for level in 1..3{let start=84+(level-1)*20;let n=2*counts[level];if b[start..start+n].iter().any(|v|!(0.0..=1.0).contains(v))||b[start+n..start+20].iter().any(|v|*v!=0.){return Err("invalid PMDA sample table".into())}}
  if b[124..].iter().any(|v|*v!=0.){return Err("invalid PMDA padding".into())}
  return Ok(())
 }
 if g[3]==5.{
  // Reuse the compact lattice validator for each independent cage.
  let mut child=*g;child[3]=2.;child[10..].fill(0.);
  let mut parent=child;parent[8]=g[10];parent[9]=g[11];
  let a:[f32;40]=b[..40].try_into().unwrap();let c:[f32;40]=b[40..80].try_into().unwrap();
  validate_lattice662(&parent,&a)?;validate_lattice662(&child,&c)?;
  let n=2*(g[8] as usize)*(g[9] as usize);
  if g[12..].iter().any(|v|*v!=0.)||b[80..80+n].iter().any(|v|!(0.0..=1.0).contains(v))||b[80+n..].iter().any(|v|*v!=0.){return Err("invalid PMD9 nested samples".into())}
  return Ok(())
 }
 if g[3]==12.{
  for (j,k) in [8usize,11,13].into_iter().enumerate(){let n=g[k] as usize;let start=j*16;if !(2..=8).contains(&n)||b[start..start+2*n].iter().any(|x|x.abs()>1.)||b[start+2*n..start+16].iter().any(|x|*x!=0.){return Err("invalid PMDD triple controls".into())}}
  if [51usize,55,59,63].iter().any(|&k|b[k]!=0.){return Err("invalid PMDD triple maps".into())}return Ok(())
 }
 if g[3]==4.||g[3]==11.{let n=g[8] as usize;let end=if g[3]==11.&&g[13]==1.{16}else{144};if !(2..=8).contains(&n)||b[..2*n].iter().any(|x|x.abs()>1.)||b[2*n..end].iter().any(|x|*x!=0.){return Err("invalid PMD8 controls".into())}return Ok(())}
 if g[3]!=3.{if b.iter().any(|x|*x!=0.){return Err("unused PMD7 lattice data".into())}return Ok(())}
 let nx=g[8] as usize;let ny=g[9] as usize;
 if !(2..=8).contains(&nx)||!(2..=8).contains(&ny)||(nx<=4&&ny<=4)||g[8]!=nx as f32||g[9]!=ny as f32||g[10..].iter().any(|x|*x!=0.){return Err("invalid PMD7 dimensions".into())}
 for (start,n) in [(0,nx),(8,ny)]{let a=&b[start..start+n];if a[0]!=0.||a[n-1]!=1.||a.windows(2).any(|w|w[1]-w[0]<0.05)||b[start+n..start+8].iter().any(|x|*x!=0.){return Err("invalid PMD7 axis".into())}}
 if b[16+2*nx*ny..].iter().any(|x|*x!=0.){return Err("invalid PMD7 padding".into())}Ok(())
}
// Mode 11 extension uses the two reserved lattice planes, with exact frame
// count/padding checks. Legacy 1..120 vertex draws keep their original bytes.
fn pair_count725(g:&[f32;16],n:usize)->bool{if g[13]==0.{(1..=120).contains(&n)}else if g[13]==1.{(121..=153).contains(&n)}else{false}}
fn pair_frame725(f:&[f32])->bool{let len=f[3]*f[3]+f[4]*f[4];(0.0..=1.0).contains(&f[0])&&f[1..].iter().all(|x|x.is_finite()&&x.abs()<=1.)&&(len-1.).abs()<=0.00001}
fn validate_pair_extra725(g:&[f32;16],w:&[f32;144],l:&[f32;40],n:usize)->Result<(),String>{
 if g[3]==12.{
  if !(1..=76).contains(&n){return Err("invalid PMDD triple count".into())}
  let a=n.saturating_sub(64).min(8)*10;let b=n.saturating_sub(72)*10;
  if w[64+a..].iter().chain(l[b..].iter()).any(|x|*x!=0.)||w[64..64+a].chunks_exact(5).chain(l[..b].chunks_exact(5)).any(|f|!pair_frame725(f)){return Err("invalid PMDD triple extra frames".into())}return Ok(())
 }
 if g[3]!=11.||g[13]==0.{return Ok(())}
 if !pair_count725(g,n){return Err("invalid PMDD extended pair count".into())}
 let a=(n-120).min(25)*5;let b=n.saturating_sub(145)*5;
 if w[16+a..].iter().chain(l[b..].iter()).any(|x|*x!=0.)||w[16..16+a].chunks_exact(5).chain(l[..b].chunks_exact(5)).any(|f|!pair_frame725(f)){return Err("invalid PMDD extended pair frames".into())}
 Ok(())
}
// PMDD extends rather than reinterprets any legacy packet. All unused slots must be zero.
fn validate_large695(g:&[f32;16],b:&[f32;640],v:&[[f32;5]],matrix:&[f32;6])->Result<(),String>{
 if b.iter().any(|x|!x.is_finite()||x.abs()>4.){return Err("invalid PMDD data".into())}
 if g[3]==9.{
  let nx=g[8] as usize;let ny=g[9] as usize;
  if !(2..=17).contains(&nx)||!(2..=17).contains(&ny)||(nx<=8&&ny<=8)||g[8]!=nx as f32||g[9]!=ny as f32||g[10..].iter().any(|x|*x!=0.){return Err("invalid PMDD grid dimensions".into())}
  for (start,n) in [(0,nx),(20,ny)]{let a=&b[start..start+n];if a[0]!=0.||a[n-1]!=1.||a.windows(2).any(|w|w[1]-w[0]<0.025)||b[start+n..start+20].iter().any(|x|*x!=0.){return Err("invalid PMDD axis".into())}}
  if b[40+2*nx*ny..].iter().any(|x|*x!=0.){return Err("invalid PMDD grid padding".into())}
 }else if g[3]==12.{
  let n=v.len();if !(1..=76).contains(&n){return Err("invalid PMDD triple count".into())}
  let count=n.min(64)*10;
  if b[count..].iter().any(|x|*x!=0.)||b[..count].chunks_exact(5).any(|f|!pair_frame725(f))||matrix.chunks_exact(3).any(|r|r.iter().map(|x|x.abs()).sum::<f32>()>4.0001){return Err("invalid PMDD triple data".into())}
 }else if g[3]==11.{
  let n=g[11] as usize;let count=v.len().min(120);
  if !(2..=8).contains(&n)||g[11]!=n as f32||v.is_empty()||!pair_count725(g,v.len())||b[..2*n].iter().any(|x|x.abs()>1.)||b[2*n..16].iter().any(|x|*x!=0.)||b[19]!=0.||b[23]!=0.||b[24+5*count..].iter().any(|x|*x!=0.){return Err("invalid PMDD pair data".into())}
  for f in b[24..24+5*count].chunks_exact(5){
   let len=f[3]*f[3]+f[4]*f[4];
   if !(0.0..=1.0).contains(&f[0])||f[1..].iter().any(|x|x.abs()>1.)||(len-1.).abs()>0.00001{return Err("invalid PMDD pair frame".into())}
  }
  if matrix.chunks_exact(3).any(|r|r.iter().map(|x|x.abs()).sum::<f32>()>4.0001){return Err("invalid PMDD pair rows".into())}
 }else if g[3]==10.{
  let n=g[0] as usize;
  if !(37..=160).contains(&n)||g[0]!=n as f32||g[1..3].iter().chain(g[4..].iter()).any(|x|*x!=0.)||*matrix!=IDENTITY659||v.len()>6000||v.iter().any(|p|p[0].abs()>4.||p[1].abs()>4.){return Err("invalid PMDD weld metadata".into())}
  if b[4*n..].iter().any(|x|*x!=0.){return Err("invalid PMDD weld padding".into())}
  // Linear-time bounds check; each term contributes to exactly one vertex.
  let mut bounds:Vec<[f32;2]>=v.iter().map(|p|[p[0].abs(),p[1].abs()]).collect();
  for t in b[..4*n].chunks_exact(4){
   if !(0.0..=1.0).contains(&t[2])||!(0.0..1.0).contains(&t[3])||(t[3]*8192.).fract()!=0.{return Err("invalid PMDD weld term".into())}
   let i=(t[3]*8192.) as usize;let p=v.get(i).ok_or("invalid PMDD vertex index")?;
   for k in 0..2{bounds[i][k]+=((t[k]-p[k])*t[2]).abs();}
  }
  if bounds.iter().any(|a|a.iter().any(|x|*x>4.0001)){return Err("invalid PMDD precision bound".into())}
 }else if b.iter().any(|x|*x!=0.){return Err("unused PMDD data".into())}
 Ok(())
}
fn validate_dynamic_weld733(g:&[f32;16],terms:&[[f32;4]],v:&[[f32;5]],matrix:&[f32;6])->Result<(),String>{
 let n=terms.len();
 if g[3]!=13.||!(161..=6000).contains(&n)||g[0]!=n as f32||g[1..3].iter().chain(g[4..].iter()).any(|x|*x!=0.)||*matrix!=IDENTITY659||v.len()>6000||v.iter().any(|p|p[0].abs()>4.||p[1].abs()>4.){return Err("invalid PMDE weld metadata".into())}
 let mut bounds:Vec<[f32;2]>=v.iter().map(|p|[p[0].abs(),p[1].abs()]).collect();let mut previous=-1.0f32;
 for t in terms{
  if !t.iter().all(|x|x.is_finite())||t[0].abs()>4.||t[1].abs()>4.||!(0.0..=1.0).contains(&t[2])||!(0.0..1.0).contains(&t[3])||(t[3]*8192.).fract()!=0.||t[3]<previous{return Err("invalid PMDE weld term".into())}
  previous=t[3];let i=(t[3]*8192.) as usize;let p=v.get(i).ok_or("invalid PMDE vertex index")?;
  for k in 0..2{bounds[i][k]+=((t[k]-p[k])*t[2]).abs();}
 }
 if bounds.iter().any(|a|a.iter().any(|x|*x>4.0001)){return Err("invalid PMDE precision bound".into())}
 Ok(())
}
impl Registry{
 fn affine659(&mut self,bytes:&[u8])->Result<u64,String>{
  if bytes.len()>MAX_AFFINE659{return Err("PMD4 too large".into())}
  let mut r=Wire656{rest:bytes,vertices:0};let magic=r.take::<4>()?;let skin737=magic==*b"PMDF";let dynamicWeld733=magic==*b"PMDE"||skin737;let large695=magic==*b"PMDD"||dynamicWeld733;let weld694=magic==*b"PMDC"||large695||dynamicWeld733;let nestedPath688=magic==*b"PMDB"||magic==*b"PMDC"||large695||dynamicWeld733;let nested686=magic==*b"PMDA"||nestedPath688;let nested674=magic==*b"PMD9"||nested686;let curve668=magic==*b"PMD8"||nested674;let lattice663=magic==*b"PMD7"||curve668||dynamicWeld733;let lattice662=magic==*b"PMD6"||lattice663||dynamicWeld733;let grid661=magic==*b"PMD5"||lattice662||dynamicWeld733;if magic!=*b"PMD4"&&!grid661&&!skin737{return Err("invalid PMD4/5 magic".into())}
  let id=r.u64()?;let width=r.u32()?;let height=r.u32()?;
  if crate::puppet_raster651::dimensions(width,height).is_none(){return Err("invalid PMD4 dimensions".into())}
  let template=self.topologies658.get(&id).ok_or("missing topology lease")?;
  let geometries=template.uv714.len();
  let fixed_len=template.vertices*12+geometries*(24+if large695{64+160+576+2560}else if lattice663{64+160+576}else if lattice662{64+160}else if grid661{64}else{0});
  if dynamicWeld733{if r.rest.len()<fixed_len+geometries*4{return Err("invalid PMDE length".into())}}else if r.rest.len()!=fixed_len{return Err("invalid PMD4 length".into())}
  let mut matrices=Vec::with_capacity(geometries);
  let input=template.decode_input715(width,height,|uv|{let (matrix,vertices)=read_affine659(&mut r,uv)?;matrices.push(matrix);Ok(vertices)})?;
  let indices=template.indices.clone();let uv714=template.uv714.clone();
  let mut grids=Vec::with_capacity(geometries);
  if grid661{for v in input.parts.iter().flat_map(|p|std::iter::once(&p.vertices).chain(p.masks.iter().map(|m|&m.vertices))){
   let mut g=[0f32;16];for x in &mut g{*x=f32::from_le_bytes(r.take()?);}
   if g.iter().any(|x|!x.is_finite()||x.abs()>1e8)||!(g[3]==0.||g[3]==1.||(lattice662&&g[3]==2.)||(lattice663&&g[3]==3.)||(curve668&&g[3]==4.)||(nested674&&g[3]==5.)||(nested686&&g[3]==6.)||(nestedPath688&&g[3]==7.)||(weld694&&g[3]==8.)||(large695&&(g[3]==9.||g[3]==10.||g[3]==11.||g[3]==12.))||(dynamicWeld733&&g[3]==13.)||(skin737&&(g[3]==14.||g[3]==15.)))||g[7]!=0.||g[8..].iter().any(|x|x.abs()>(if g[3]==9.||g[3]==14.&&g[10]==9.{17.}else if g[3]>=3.{8.}else{4.})){return Err("invalid PMD5 grid".into())}
   if g[3]==0.&&g.iter().any(|x|*x!=0.){return Err("invalid disabled PMD5 grid".into())}
   if g[3]==1.||g[3]==2.||g[3]==3.||g[3]==14.||g[3]==15.||g[3]==5.||g[3]==6.||g[3]==9.{for p in v{for k in [0,4]{let bound=f64::from(g[k]).abs()*f64::from(p[0]).abs()+f64::from(g[k+1]).abs()*f64::from(p[1]).abs()+f64::from(g[k+2]).abs();if bound>(if g[3]>=2.{2.0001}else{8.0001}){return Err("PMD5 grid precision bound".into())}}}}
   if g[3]==4.{let n=g[8] as usize;if !(2..=8).contains(&n)||g[8]!=n as f32||!(g[9]==0.||g[9]==1.)||!(0.0..=1.0).contains(&g[10])||g[..3].iter().chain(g[4..8].iter()).chain(g[11..].iter()).any(|x|*x!=0.)||v.iter().any(|p|!(0.0..=1.0).contains(&p[0])||p[1].abs()>1.){return Err("invalid PMD8 curve".into())}}
   if g[3]==15.{let n=g[8] as usize;if !(2..=8).contains(&n)||g[8]!=n as f32||!(g[9]==0.||g[9]==1.)||g[10]!=4.||!(0.0..=1.0).contains(&g[11])||g[..3].iter().chain(g[4..8].iter()).chain(g[12..].iter()).any(|x|*x!=0.)||v.iter().any(|p|!(0.0..=1.0).contains(&p[0])||p[1].abs()>1.){return Err("invalid PMDF Path curve".into())}}
   if g[3]==7.{let n=g[8] as usize;let pn=g[11] as usize;if !(2..=8).contains(&n)||!(2..=8).contains(&pn)||g[8]!=n as f32||g[11]!=pn as f32||!(g[9]==0.||g[9]==1.)||!(g[12]==0.||g[12]==1.)||!(0.0..=1.0).contains(&g[10])||g[..3].iter().chain(g[4..8].iter()).chain(g[15..].iter()).any(|x|*x!=0.)||(g[13]==0.&&g[14]!=0.)||(g[13]!=0.&&(!(2..=8).contains(&(g[13] as usize))||g[13]!=(g[13] as usize) as f32||!(g[14]==0.||g[14]==1.)))||v.iter().any(|p|!(0.0..=1.0).contains(&p[0])||p[1].abs()>1.){return Err("invalid PMDB curve".into())}}
   if g[3]==12.{if [8usize,11,13].iter().any(|&k|!(2..=8).contains(&(g[k] as usize))||g[k]!=(g[k] as usize) as f32||!(g[k+1]==0.||g[k+1]==1.))||!(0.0..=1.0).contains(&g[10])||g[..3].iter().chain(g[4..8].iter()).chain(g[15..].iter()).any(|x|*x!=0.)||!(1..=76).contains(&v.len())||v.iter().any(|p|!(0.0..=1.0).contains(&p[0])||p[1].abs()>1.){return Err("invalid PMDD triple metadata".into())}}
   if g[3]==11.{let n=g[8] as usize;let n2=g[11] as usize;if !(2..=8).contains(&n)||g[8]!=n as f32||!(2..=8).contains(&n2)||g[11]!=n2 as f32||!(g[9]==0.||g[9]==1.)||!(g[12]==0.||g[12]==1.)||!(0.0..=1.0).contains(&g[10])||g[..3].iter().chain(g[4..8].iter()).chain(g[14..].iter()).any(|x|*x!=0.)||!pair_count725(&g,v.len())||v.iter().any(|p|!(0.0..=1.0).contains(&p[0])||p[1].abs()>1.){return Err("invalid PMDD pair metadata".into())}}
   if g[3]==8.{let n=g[0] as usize;if !(1..=36).contains(&n)||g[0]!=n as f32||g[1..3].iter().chain(g[4..].iter()).any(|x|*x!=0.)||matrices[grids.len()]!=[1.,0.,0.,0.,1.,0.]||v.len()>6000||v.iter().any(|p|p[0].abs()>4.||p[1].abs()>4.){return Err("invalid PMDC gather metadata".into())}}
   if g[3]==13.{let n=g[0] as usize;if !dynamicWeld733||!(161..=6000).contains(&n)||g[0]!=n as f32||g[1..3].iter().chain(g[4..].iter()).any(|x|*x!=0.)||matrices[grids.len()]!=IDENTITY659||v.len()>6000||v.iter().any(|p|p[0].abs()>4.||p[1].abs()>4.){return Err("invalid PMDE weld metadata".into())}}
   grids.push(g);
  }}
  let mut lattices=Vec::with_capacity(geometries);
  if lattice662{for g in &grids{let mut b=[0f32;40];for x in &mut b{*x=f32::from_le_bytes(r.take()?);}
   let mut vg=*g;if vg[3]==14.||vg[3]==15.{vg[3]=vg[10];vg[10..].fill(0.);}validate_lattice662(&vg,&b)?;lattices.push(b);
  }}
  let mut wide_lattices=Vec::with_capacity(geometries);
  if lattice663{for (g,v) in grids.iter().zip(input.parts.iter().flat_map(|p|std::iter::once(&p.vertices).chain(p.masks.iter().map(|m|&m.vertices)))){let mut b=[0f32;144];for x in &mut b{*x=f32::from_le_bytes(r.take()?);}let mut vg=*g;if vg[3]==14.||vg[3]==15.{vg[3]=vg[10];vg[10..].fill(0.);}validate_lattice663(&vg,&b)?;if g[3]==8.{
    let terms=&b[..4*g[0] as usize];if terms.chunks_exact(4).any(|t|(t[3]*8192.) as usize>=v.len()){return Err("invalid PMDC vertex index".into())}
    // Same per-vertex addition order, without scanning every term for every vertex.
    let mut bounds:Vec<[f32;2]>=v.iter().map(|p|[p[0].abs(),p[1].abs()]).collect();
    for t in terms.chunks_exact(4){let i=(t[3]*8192.) as usize;let p=&v[i];for k in 0..2{bounds[i][k]+=((t[k]-p[k])*t[2]).abs();}}
    if bounds.iter().any(|a|a.iter().any(|x|*x>4.0001)){return Err("invalid PMDC precision bound".into())}
   }wide_lattices.push(b);}}
  let mut large_blocks=Vec::with_capacity(geometries);
  if large695{for ((g,v),matrix) in grids.iter().zip(input.parts.iter().flat_map(|p|std::iter::once(&p.vertices).chain(p.masks.iter().map(|m|&m.vertices)))).zip(matrices.iter()){
   let mut b=[0f32;640];for x in &mut b{*x=f32::from_le_bytes(r.take()?);}
   let mut vg=*g;if vg[3]==14.||vg[3]==15.{vg[3]=vg[10];vg[10..].fill(0.);}validate_large695(&vg,&b,v,matrix)?;validate_pair_extra725(&vg,&wide_lattices[large_blocks.len()],&lattices[large_blocks.len()],v.len())?;large_blocks.push(b);
  }}
  let mut dynamic_weld_blocks=Vec::with_capacity(geometries);let mut dynamic_weld_bytes=0usize;
  if dynamicWeld733{for ((g,v),matrix) in grids.iter().zip(input.parts.iter().flat_map(|p|std::iter::once(&p.vertices).chain(p.masks.iter().map(|m|&m.vertices)))).zip(matrices.iter()){
   let n=r.u32()? as usize;if n>6000{return Err("PMDE weld term count".into())}
   if g[3]==13.{if n!=g[0] as usize{return Err("PMDE weld count mismatch".into())}}else if n!=0{return Err("unexpected PMDE terms".into())}
   dynamic_weld_bytes=dynamic_weld_bytes.checked_add(n*16).ok_or("PMDE size overflow")?;if dynamic_weld_bytes>8*1024*1024{return Err("PMDE frame data budget".into())}
   let mut terms=Vec::with_capacity(n);for _ in 0..n{let mut term=[0f32;4];for x in &mut term{*x=f32::from_le_bytes(r.take()?);}terms.push(term);}
   if g[3]==13.{validate_dynamic_weld733(g,&terms,v,matrix)?;}else if !terms.is_empty(){return Err("PMDE terms without mode".into())}
   dynamic_weld_blocks.push(terms);
  }}
  let mut skin_blocks737=Vec::with_capacity(geometries);let mut skin_bytes737=0usize;
  if skin737{for (g,v) in grids.iter().zip(input.parts.iter().flat_map(|p|std::iter::once(&p.vertices).chain(p.masks.iter().map(|m|&m.vertices)))){
   let point_count=r.u32()? as usize;let source_count=r.u32()? as usize;let influences=r.u32()?;let falloff=r.u32()?;
   let mut clip=[0f32;4];for x in &mut clip{*x=f32::from_le_bytes(r.take()?);}
   if point_count==0{
    if source_count!=0||influences!=0||falloff!=0||clip.iter().any(|x|*x!=0.)||g[3]==14.||g[3]==15.{return Err("invalid empty PMDF skin slot".into())}
    skin_blocks737.push(None);skin_bytes737+=32;continue;
   }
   let nx=g[8] as usize;let ny=g[9] as usize;let mode=g[10];
   let path_mode=g[3]==15.;
   let path_shape_ok=path_mode&&point_count==nx&&(2..=8).contains(&nx)&&(g[9]==0.||g[9]==1.)&&mode==4.&&g[11]>=0.&&g[11]<=1.;
   let grid_shape_ok=!path_mode&&g[3]==14.&&point_count==nx.checked_mul(ny).ok_or("PMDF point count overflow")?&&(2..=17).contains(&nx)&&(2..=17).contains(&ny)&&(mode==2.0||mode==3.0||mode==9.0);
   if !(path_shape_ok||grid_shape_ok)||!(1..=128).contains(&source_count)||!(1..=16).contains(&influences)||falloff>1||clip.iter().any(|x|!x.is_finite()||x.abs()>1e6)||v.is_empty(){return Err("invalid PMDF skin metadata".into())}
   if !path_mode&&((mode==2.0&&(nx>4||ny>4))||(mode==3.0&&(nx>8||ny>8||nx<=4&&ny<=4))||(mode==9.0&&(nx<=8&&ny<=8))){return Err("invalid PMDF grid mode".into())}
   let point_words=point_count.checked_mul(4).ok_or("PMDF points overflow")?;let source_words=source_count.checked_mul(20).ok_or("PMDF sources overflow")?;
   let mut point_data=Vec::with_capacity(point_count);let mut flat_points=Vec::with_capacity(point_words);
   for _ in 0..point_count{let mut point=[0f32;4];for x in &mut point{*x=f32::from_le_bytes(r.take()?);}flat_points.extend_from_slice(&point);point_data.push(point);}
   let mut source_data=Vec::with_capacity(source_count);let mut flat_sources=Vec::with_capacity(source_words);
   for _ in 0..source_count{let mut source=[0f32;20];for x in &mut source{*x=f32::from_le_bytes(r.take()?);}flat_sources.extend_from_slice(&source);source_data.push(source);}
   crate::gpu_skin672::validate(&flat_points,&flat_sources,influences)?;
   skin_bytes737=skin_bytes737.checked_add(32+point_words*4+source_words*4).ok_or("PMDF size overflow")?;if skin_bytes737>8*1024*1024{return Err("PMDF skin data budget".into())}
   skin_blocks737.push(Some(DepthSkin737{points:point_data,sources:source_data,influences,linear:falloff==1,clip_from_rig:clip}));
  }}
  if !r.rest.is_empty(){return Err("trailing PMD5 bytes".into())}

  let id=self.frame_shared714(input,Some(indices),Some(uv714))?;
  // Newly inserted frame is exclusively owned by the registry until return.
  {
   let frame=Arc::get_mut(self.frames.get_mut(&id).unwrap()).unwrap();let mut matrices=matrices.into_iter();let mut skin_blocks737=skin_blocks737.into_iter();
   let mut large_blocks=large_blocks.into_iter();let mut wide_lattices=wide_lattices.into_iter();let mut lattices=lattices.into_iter();let mut grids=grids.into_iter();let mut dynamic_weld_blocks=dynamic_weld_blocks.into_iter();
   for p in &mut frame.parts{p.affine659=matrices.next().unwrap();p.grid661=grids.next().unwrap_or([0.;16]);p.lattice662=lattices.next().unwrap_or([0.;40]);p.lattice663=wide_lattices.next().unwrap_or([0.;144]);p.large695=large_blocks.next().unwrap_or([0.;640]);p.weld733=dynamic_weld_blocks.next().unwrap_or_default();p.skin737=skin_blocks737.next().unwrap_or(None);for m in &mut p.masks{m.affine659=matrices.next().unwrap();m.grid661=grids.next().unwrap_or([0.;16]);m.lattice662=lattices.next().unwrap_or([0.;40]);m.lattice663=wide_lattices.next().unwrap_or([0.;144]);m.large695=large_blocks.next().unwrap_or([0.;640]);m.weld733=dynamic_weld_blocks.next().unwrap_or_default();m.skin737=skin_blocks737.next().unwrap_or(None);}}
   frame.bytes+=dynamic_weld_bytes+skin_bytes737;
  }
  if self.frames.values().map(|f|f.bytes).sum::<usize>()>GEOM_BUDGET{self.frames.remove(&id);return Err("PMDE geometry lease budget".into())}
  Ok(id)
 }
}
pub fn insert_affine659(bytes:&[u8])->Result<u64,String>{registry().lock().map_err(|_|"mesh registry poisoned")?.affine659(bytes)}
pub fn release(id:u64){if let Ok(mut r)=registry().lock(){r.frames.remove(&id);r.textures.remove(&id);r.topologies658.remove(&id);}}
pub fn snapshot(path:&str)->Result<Arc<Frame>,String>{let raw=path.strip_prefix(PREFIX).ok_or("not mesh lease")?;let id=raw.parse::<u64>().map_err(|_|"invalid mesh token")?;if id==0||id.to_string()!=raw{return Err("invalid mesh token".into())}registry().lock().map_err(|_|"mesh registry poisoned")?.frames.get(&id).cloned().ok_or_else(||"missing mesh frame".into())}
#[cfg(test)]mod tests{use super::*;#[test]fn lease_texture_lifetime(){let mut r=Registry::default();let t=r.texture(1,1,&[1,2,3,4]).unwrap();let f=r.frame(Input{width:320,height:180,parts:vec![InputPart{texture:t,vertices:vec![[0.,0.,0.,0.,1.];3],masks:vec![],blend:0}]}).unwrap();r.textures.remove(&t);assert_eq!(r.frames[&f].parts[0].texture.rgba[0],1);assert!(r.frame(Input{width:320,height:180,parts:vec![InputPart{texture:t,vertices:vec![[0.;5];3],masks:vec![],blend:0}]}).is_err());}}
#[cfg(test)]mod mask654_tests{
 use super::*;
 #[test]fn source_texture_pinned_and_bad_mask_rejected(){
  let mut r=Registry::default();let t=r.texture(1,1,&[255;4]).unwrap();let s=r.texture(1,1,&[128;4]).unwrap();
  let make=|mode|Input{width:320,height:180,parts:vec![InputPart{texture:t,vertices:vec![[0.;5];3],masks:vec![InputMask{texture:Some(s),mode,threshold:0.5,vertices:vec![[0.;5];3]}],blend:0}]};
  assert!(r.frame(make(2)).is_err());let f=r.frame(make(0)).unwrap();r.textures.remove(&s);assert_eq!(r.frames[&f].parts[0].masks[0].texture.as_ref().unwrap().rgba[3],128);assert!(r.frame(make(0)).is_err());
 }
}
#[cfg(test)]mod blend655_tests{
 use super::*;
 #[test]fn accepted_standard_ids_and_legacy_default(){
  let mut r=Registry::default();let t=r.texture(1,1,&[255;4]).unwrap();
  for blend in 0..=19{let input=Input{width:320,height:180,parts:vec![InputPart{texture:t,vertices:vec![[0.;5];3],masks:vec![],blend}]};let result=r.frame(input);assert_eq!(result.is_ok(),matches!(blend,0..=6|9..=13));if let Ok(id)=result{assert_eq!(r.frames.remove(&id).unwrap().parts[0].blend,blend);}}
  let input:Input=serde_json::from_value(serde_json::json!({"width":320,"height":180,"parts":[{"texture":t,"vertices":[[0,0,0,0,1],[0,0,0,0,1],[0,0,0,0,1]]}]})).unwrap();assert_eq!(input.parts[0].blend,0);
 }
}
#[cfg(test)]mod wire656_tests{
 use super::*;
 fn fixture()->Vec<u8>{let hex=include_str!("../../../Tests/niji656_fixture.hex").trim().as_bytes();hex.chunks_exact(2).map(|p|u8::from_str_radix(std::str::from_utf8(p).unwrap(),16).unwrap()).collect()}
 #[test]fn binary_fixture_and_json_equivalence(){
  let b=fixture();let f=decode656(&b).unwrap();assert_eq!((f.width,f.height),(320,180));assert_eq!(f.parts.len(),1);let p=&f.parts[0];assert_eq!(p.texture,0x123456789abc);assert_eq!(p.blend,13);assert_eq!(p.vertices[0],[-0.5,0.25,0.,1.,0.5]);assert_eq!(p.masks.len(),2);assert!(p.masks[0].texture.is_none());assert!(p.masks[0].vertices.is_empty());assert_eq!(p.masks[0].threshold,0.375);assert_eq!(p.masks[1].texture,Some(2));assert_eq!(p.masks[1].vertices,p.vertices);
  let mut r=Registry::default();let t=r.texture(1,1,&[255;4]).unwrap();let m=r.texture(1,1,&[128;4]).unwrap();let mut f=f;f.parts[0].texture=t;f.parts[0].masks[1].texture=Some(m);let id=r.frame(f).unwrap();assert_eq!(r.frames[&id].parts[0].blend,13);assert_eq!(r.frames[&id].parts[0].masks[1].texture.as_ref().unwrap().rgba[0],128);
 }
 #[test]fn rejects_truncation_and_invalid_counts(){
  let b=fixture();for i in 0..b.len(){assert!(decode656(&b[..i]).is_err());}
  for (offset,value) in [(0,0u32),(4,0),(12,257),(24,u32::MAX),(28,33),(32,256),(36,0x7fc00000)]{let mut a=b.clone();a[offset..offset+4].copy_from_slice(&value.to_le_bytes());assert!(decode656(&a).is_err());}
  let mut a=b;a.push(0);assert!(decode656(&a).is_err());
 }
}
#[cfg(test)]mod wire657_tests{
 use super::*;
 fn fixture()->Vec<u8>{include_str!("../../../Tests/niji657_fixture.hex").trim().as_bytes().chunks_exact(2).map(|p|u8::from_str_radix(std::str::from_utf8(p).unwrap(),16).unwrap()).collect()}
 #[test]fn indexed_fixture_and_registry(){
  let (mut f,idx)=decode657(&fixture()).unwrap();assert_eq!(f.parts[0].vertices.len(),4);assert_eq!(idx,vec![vec![0,1,2,0,2,3],vec![],vec![0,1,2,0,2,3]]);
  let mut r=Registry::default();let t=r.texture(1,1,&[255;4]).unwrap();let m=r.texture(1,1,&[128;4]).unwrap();f.parts[0].texture=t;f.parts[0].masks[1].texture=Some(m);
  let id=r.frame_indexed657(f,Some(idx)).unwrap();let frame=&r.frames[&id];assert_eq!(frame.parts[0].indices.as_deref(),Some(&[0,1,2,0,2,3][..]));assert_eq!(frame.parts[0].masks[0].indices.as_deref(),Some(&[][..]));assert_eq!(frame.parts[0].blend,13);
 }
 #[test]fn malformed_indices_and_truncation(){let b=fixture();for i in 0..b.len(){assert!(decode657(&b[..i]).is_err());}for (offset,value) in [(24,u32::MAX),(28,u32::MAX),(40,0x7fc00000),(120,4)]{let mut c=b.clone();c[offset..offset+4].copy_from_slice(&value.to_le_bytes());assert!(decode657(&c).is_err());}let mut c=b;c.push(0);assert!(decode657(&c).is_err());}
}
#[cfg(test)]mod topology658_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{s.trim().as_bytes().chunks_exact(2).map(|p|u8::from_str_radix(std::str::from_utf8(p).unwrap(),16).unwrap()).collect()}
 fn fixtures()->(Vec<u8>,Vec<u8>){(hex(include_str!("../../../Tests/niji658_topology.hex")),hex(include_str!("../../../Tests/niji658_dynamic.hex")))}
 #[test]fn dynamic_reconstruction_and_independent_lease(){
  let (t,mut d)=fixtures();let mut r=Registry::default();assert_eq!(r.texture(1,1,&[255;4]).unwrap(),1);assert_eq!(r.texture(1,1,&[128;4]).unwrap(),2);
  let id=r.topology658(&t).unwrap();d[4..12].copy_from_slice(&id.to_le_bytes());let f=r.dynamic658(&d).unwrap();let (expected,indices)=decode657(&hex(include_str!("../../../Tests/niji657_fixture.hex"))).unwrap();let actual=&r.frames[&f];assert_eq!(actual.parts[0].vertices,expected.parts[0].vertices);assert_eq!(actual.parts[0].indices.as_deref(),Some(indices[0].as_slice()));assert_eq!(actual.parts[0].masks[1].vertices,expected.parts[0].masks[1].vertices);r.topologies658.remove(&id);assert!(r.dynamic658(&d).is_err());assert_eq!(r.frames[&f].parts[0].vertices[0],[-0.5,0.25,0.,1.,0.5]);
 }
 #[test]fn malformed_dynamic_and_canonical_template(){let (mut t,mut d)=fixtures();let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();let id=r.topology658(&t).unwrap();d[4..12].copy_from_slice(&id.to_le_bytes());for i in 0..d.len(){assert!(r.dynamic658(&d[..i]).is_err());}let mut bad=d.clone();bad[20..24].copy_from_slice(&f32::NAN.to_le_bytes());assert!(r.dynamic658(&bad).is_err());bad=d.clone();bad.push(0);assert!(r.dynamic658(&bad).is_err());t[40..44].copy_from_slice(&1f32.to_le_bytes());assert!(r.topology658(&t).is_err());}
}
#[cfg(test)]mod affine659_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{s.trim().as_bytes().chunks_exact(2).map(|p|u8::from_str_radix(std::str::from_utf8(p).unwrap(),16).unwrap()).collect()}
 fn setup()->(Registry,Vec<u8>){let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();let t=hex(include_str!("../../../Tests/niji658_topology.hex"));let id=r.topology658(&t).unwrap();let mut d=hex(include_str!("../../../Tests/niji659_affine.hex"));d[4..12].copy_from_slice(&id.to_le_bytes());(r,d)}
 #[test]fn affine_draw_and_mask_rows(){let(mut r,d)=setup();let id=r.affine659(&d).unwrap();let f=&r.frames[&id];let p=&f.parts[0];assert_eq!(p.affine659,[0.25,0.125,0.3,-0.2,0.5,-0.1]);assert_eq!(p.masks[1].affine659,p.affine659);assert_eq!(p.vertices[0],[-0.5,0.25,0.,1.,0.5]);assert_eq!(p.indices.as_deref(),Some(&[0,1,2,0,2,3][..]));}
 #[test]fn invalid_packet_and_legacy_identity(){let(mut r,d)=setup();for i in 0..d.len(){assert!(r.affine659(&d[..i]).is_err());}let mut bad=d.clone();bad[20..24].copy_from_slice(&f32::NAN.to_le_bytes());assert!(r.affine659(&bad).is_err());let mut old=hex(include_str!("../../../Tests/niji658_dynamic.hex"));old[4..12].copy_from_slice(&d[4..12]);let id=r.dynamic658(&old).unwrap();assert_eq!(r.frames[&id].parts[0].affine659,IDENTITY659);}
}
#[cfg(test)]mod grid661_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{let s=s.trim();(0..s.len()).step_by(2).map(|i|u8::from_str_radix(&s[i..i+2],16).unwrap()).collect()}
 #[test]fn pmd5_mixed_draws_and_validation(){
  let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();let id=r.topology658(&hex(include_str!("../../../Tests/niji658_topology.hex"))).unwrap();let mut d=hex(include_str!("../../../Tests/niji659_affine.hex"));d[0..4].copy_from_slice(b"PMD5");d[4..12].copy_from_slice(&id.to_le_bytes());let start=d.len();let g:[f32;16]=[1.,0.,0.,1.,0.,1.,0.,0.,0.,0.,1.,0.,0.,1.,1.,1.];for v in g{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;128]);let fid=r.affine659(&d).unwrap();assert_eq!(r.frames[&fid].parts[0].grid661,g);assert_eq!(r.frames[&fid].parts[0].masks[1].grid661,[0.;16]);
  for i in start..d.len(){assert!(r.affine659(&d[..i]).is_err());}let mut bad=d.clone();bad[start..start+4].copy_from_slice(&f32::NAN.to_le_bytes());assert!(r.affine659(&bad).is_err());bad=d.clone();bad[start+12..start+16].copy_from_slice(&2f32.to_le_bytes());assert!(r.affine659(&bad).is_err());
 }
}
#[cfg(test)]mod lattice662_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{let s:String=s.chars().filter(|c|!c.is_whitespace()).collect();(0..s.len()).step_by(2).map(|i|u8::from_str_radix(&s[i..i+2],16).unwrap()).collect()}
 #[test]fn mixed_pmd6_roundtrip(){
  let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();let id=r.topology658(&hex(include_str!("../../../Tests/niji658_topology.hex"))).unwrap();let mut d=hex(include_str!("../../../Tests/niji659_affine.hex"));d[0..4].copy_from_slice(b"PMD6");d[4..12].copy_from_slice(&id.to_le_bytes());
  let g:[f32;16]=[1.,0.,0.,2.,0.,1.,0.,0.,3.,4.,0.,0.,0.,0.,0.,0.];let mut b=[0f32;40];b[..8].copy_from_slice(&[0.,0.25,1.,0.,0.,0.25,0.75,1.]);b[8..32].fill(0.1);
  for v in g{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;128]);let start=d.len();for v in b{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;320]);
  let fid=r.affine659(&d).unwrap();assert_eq!(r.frames[&fid].parts[0].lattice662,b);assert_eq!(r.frames[&fid].parts[0].masks[0].lattice662,[0.;40]);
  assert!(r.affine659(&d[..d.len()-1]).is_err());d[start+4..start+8].copy_from_slice(&0f32.to_le_bytes());assert!(r.affine659(&d).is_err());
 }
}
#[cfg(test)]mod lattice663_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{let s=s.trim();(0..s.len()).step_by(2).map(|i|u8::from_str_radix(&s[i..i+2],16).unwrap()).collect()}
 #[test]fn mixed_pmd7_and_padding(){
  let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();let id=r.topology658(&hex(include_str!("../../../Tests/niji658_topology.hex"))).unwrap();let mut d=hex(include_str!("../../../Tests/niji659_affine.hex"));d[..4].copy_from_slice(b"PMD7");d[4..12].copy_from_slice(&id.to_le_bytes());
  let g:[f32;16]=[1.,0.,0.,3.,0.,1.,0.,0.,8.,5.,0.,0.,0.,0.,0.,0.];let small:[f32;16]=[1.,0.,0.,2.,0.,1.,0.,0.,3.,3.,0.,0.,0.,0.,0.,0.];
  for v in g.into_iter().chain(small){d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;64]);
  let mut b=[0f32;40];b[..8].copy_from_slice(&[0.,0.5,1.,0.,0.,0.5,1.,0.]);b[8..26].fill(0.1);d.extend_from_slice(&[0;160]);for v in b{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;160]);
  let mut wide=[0f32;144];wide[..8].copy_from_slice(&[0.,0.125,0.25,0.375,0.5,0.625,0.875,1.]);wide[8..13].copy_from_slice(&[0.,0.25,0.5,0.75,1.]);wide[16..96].fill(0.1);let start=d.len();for v in wide{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;1152]);
  let fid=r.affine659(&d).unwrap();let p=&r.frames[&fid].parts[0];assert_eq!(p.lattice663,wide);assert_eq!(p.masks[0].lattice662,b);assert_eq!(p.masks[0].lattice663,[0.;144]);
  assert!(r.affine659(&d[..d.len()-1]).is_err());let mut bad=d.clone();bad[start+4..start+8].copy_from_slice(&0f32.to_le_bytes());assert!(r.affine659(&bad).is_err());let mut bad=d.clone();bad[start+576..start+580].copy_from_slice(&1f32.to_le_bytes());assert!(r.affine659(&bad).is_err());
 }
}
#[cfg(test)]mod curve668_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{let s=s.trim();(0..s.len()).step_by(2).map(|i|u8::from_str_radix(&s[i..i+2],16).unwrap()).collect()}
 #[test]fn pmd8_curve_mixed_with_legacy_mask(){
  let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();let id=r.topology658(&hex(include_str!("../../../Tests/niji658_topology.hex"))).unwrap();
  let mut d=hex(include_str!("../../../Tests/niji659_affine.hex"));d[..4].copy_from_slice(b"PMD8");d[4..12].copy_from_slice(&id.to_le_bytes());
  for i in 0..4{let at=44+i*12;d[at..at+4].copy_from_slice(&(i as f32/3.).to_le_bytes());}
  let start=d.len();let g:[f32;16]=[0.,0.,0.,4.,0.,0.,0.,0.,8.,1.,0.65,0.,0.,0.,0.,0.];for v in g{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;128+480]);
  let mut b=[0f32;144];for i in 0..8{b[i*2]=i as f32/7.;}let controls=d.len();for v in b{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;1152]);
  let f=r.affine659(&d).unwrap();let p=&r.frames[&f].parts[0];assert_eq!(p.grid661,g);assert_eq!(p.lattice663,b);assert_eq!(p.vertices[0][0],0.);assert_eq!(p.vertices[0][4],0.5);assert_eq!(p.masks[1].grid661,[0.;16]);
  for (offset,value) in [(start+32,9f32),(start+36,2.),(start+40,1.1),(controls+64,1.),(44,-0.1),(controls,f32::NAN)]{let mut bad=d.clone();bad[offset..offset+4].copy_from_slice(&value.to_le_bytes());assert!(r.affine659(&bad).is_err());}
  let mut old=d.clone();old[..4].copy_from_slice(b"PMD7");assert!(r.affine659(&old).is_err());assert!(r.affine659(&d[..d.len()-1]).is_err());
 }
}
#[cfg(test)]mod nested674_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{let s=s.trim();(0..s.len()).step_by(2).map(|i|u8::from_str_radix(&s[i..i+2],16).unwrap()).collect()}
 #[test]fn pmd9_valid_and_rejects_bad_samples(){
  let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();let id=r.topology658(&hex(include_str!("../../../Tests/niji658_topology.hex"))).unwrap();
  let mut d=hex(include_str!("../../../Tests/niji659_affine.hex"));d[..4].copy_from_slice(b"PMD9");d[4..12].copy_from_slice(&id.to_le_bytes());
  let g:[f32;16]=[1.,0.,0.,5.,0.,1.,0.,0.,2.,2.,2.,2.,0.,0.,0.,0.];for v in g{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;128+480]);
  let mut b=[0f32;144];for start in [0,40]{b[start+1]=1.;b[start+5]=1.;b[start+8..start+16].fill(0.1);}b[80..88].copy_from_slice(&[0.,0.,1.,0.,0.,1.,1.,1.]);let at=d.len();for v in b{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;1152]);
  let f=r.affine659(&d).unwrap();assert_eq!(r.frames[&f].parts[0].lattice663,b);
  for (offset,value) in [(at+320,1.1f32),(at+352,1.),(at+4,0.),(at+192,f32::NAN)]{let mut bad=d.clone();bad[offset..offset+4].copy_from_slice(&value.to_le_bytes());assert!(r.affine659(&bad).is_err());}
  let mut old=d.clone();old[..4].copy_from_slice(b"PMD8");assert!(r.affine659(&old).is_err());
 }
}

#[cfg(test)]mod nested686_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{let s=s.trim();(0..s.len()).step_by(2).map(|i|u8::from_str_radix(&s[i..i+2],16).unwrap()).collect()}
 #[test]fn pmd_a_packet_and_legacy_rejection(){
  let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();
  let id=r.topology658(&hex(include_str!("../../../Tests/niji658_topology.hex"))).unwrap();
  let mut d=hex(include_str!("../../../Tests/niji659_affine.hex"));d[..4].copy_from_slice(b"PMDA");d[4..12].copy_from_slice(&id.to_le_bytes());
  let g:[f32;16]=[1.,0.,0.,6.,0.,1.,0.,0.,2.,2.,2.,2.,2.,2.,0.,0.];for v in g{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;128+480]);
  let mut b=[0f32;144];for start in [0,28,56]{b[start+1]=1.;b[start+5]=1.;b[start+8..start+16].fill(0.1);}b[84..92].fill(0.5);b[104..112].fill(0.5);
  for v in b{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;1152]);
  let f=r.affine659(&d).unwrap();assert_eq!(r.frames[&f].parts[0].lattice663,b);
  d[..4].copy_from_slice(b"PMD9");assert!(r.affine659(&d).is_err());
 }

 #[test]fn pmd_a_validate_dimensions_samples_and_padding(){
  let g=[1.,0.,0.,6.,0.,1.,0.,0.,3.,3.,2.,3.,3.,2.,0.,0.];
  let mut b=[0f32;144];
  for (level,(nx,ny)) in [(2usize,3usize),(3,2),(3,3)].into_iter().enumerate(){
   let start=28*level;
   for i in 0..nx{b[start+i]=i as f32/(nx-1) as f32;}
   for i in 0..ny{b[start+4+i]=i as f32/(ny-1) as f32;}
   b[start+8..start+8+2*nx*ny].fill(0.1);
   if level>0{let at=84+20*(level-1);b[at..at+2*nx*ny].fill(0.5);}
  }
  assert!(validate_lattice663(&g,&b).is_ok());
  for (i,value) in [(1,0.),(26,0.1),(84,1.1),(96,0.5),(122,0.5),(124,0.5),(64,f32::NAN)]{let mut bad=b;bad[i]=value;assert!(validate_lattice663(&g,&bad).is_err(),"bad slot {i}");}
  for (i,value) in [(10,4.),(12,2.5),(8,0.),(14,1.)]{let mut bad=g;bad[i]=value;assert!(validate_lattice663(&bad,&b).is_err());}
 }
}

#[cfg(test)]mod nested_path688_tests{
 use super::*;
 #[test]fn pmd_b_frame_bounds_and_padding(){
  let g=[0.,0.,0.,7.,0.,0.,0.,0.,2.,0.,1.,2.,0.,0.,0.,0.];
  let mut b=[0f32;144];b[2]=1.;b[19]=1.;b[40]=1.;b[45]=1.;
  assert!(validate_lattice663(&g,&b).is_ok());
  for (i,v) in [(19,1.1),(17,-1.1),(4,0.1),(22,0.1),(43,1.),(48,1.),(0,f32::NAN)]{let mut bad=b;bad[i]=v;assert!(validate_lattice663(&g,&bad).is_err());}
 } #[test]fn pmd_b_third_stage_bounds722(){
  let g=[0.,0.,0.,7.,0.,0.,0.,0.,2.,0.,1.,2.,0.,2.,1.,0.];
  let mut b=[0f32;144];b[2]=1.;b[19]=1.;b[40]=1.;b[45]=1.;b[50]=1.;b[67]=1.;b[88]=1.;b[93]=1.;
  assert!(validate_lattice663(&g,&b).is_ok());
  for (i,v) in [(50,1.1),(52,0.1),(64,-0.1),(65,1.1),(70,0.1),(91,1.),(95,1.),(96,0.1)]{let mut bad=b;bad[i]=v;assert!(validate_lattice663(&g,&bad).is_err(),"slot {i}");}
  for (i,v) in [(13,0.),(13,1.),(13,2.5),(13,9.),(14,2.),(15,1.)]{let mut bad=g;bad[i]=v;assert!(validate_lattice663(&bad,&b).is_err(),"meta {i}");}
 }
}

#[cfg(test)]mod weld694_tests{
 use super::*;
 #[test]fn pmd_c_term_bounds_and_padding(){
  let mut g=[0f32;16];g[0]=2.;g[3]=8.;let mut b=[0f32;144];b[..8].copy_from_slice(&[0.2,0.1,0.5,0.,0.3,-0.1,0.5,0.]);
  assert!(validate_lattice663(&g,&b).is_ok());
  for (i,value) in [(0,5.),(2,1.1),(3,0.1),(7,1.),(8,0.5),(4,f32::NAN)]{let mut bad=b;bad[i]=value;assert!(validate_lattice663(&g,&bad).is_err());}
  for count in [0.,37.,1.5]{let mut bad=g;bad[0]=count;assert!(validate_lattice663(&bad,&b).is_err());}
 }
}

#[cfg(test)]mod large695_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{let s=s.trim();(0..s.len()).step_by(2).map(|i|u8::from_str_radix(&s[i..i+2],16).unwrap()).collect()}
 #[test]fn pmd_d_grid_and_legacy_mask_packet(){
  let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();
  let id=r.topology658(&hex(include_str!("../../../Tests/niji658_topology.hex"))).unwrap();
  let mut d=hex(include_str!("../../../Tests/niji659_affine.hex"));d[..4].copy_from_slice(b"PMDD");d[4..12].copy_from_slice(&id.to_le_bytes());
  let g:[f32;16]=[1.,0.,0.,9.,0.,1.,0.,0.,17.,17.,0.,0.,0.,0.,0.,0.];for v in g{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;128+480+1728]);
  let mut b=[0f32;640];for i in 0..17{b[i]=i as f32/16.;b[20+i]=b[i];}b[40..618].fill(0.1);let at=d.len();for v in b{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;5120]);
  let f=r.affine659(&d).unwrap();assert_eq!(r.frames[&f].parts[0].large695,b);assert_eq!(r.frames[&f].parts[0].masks[0].large695,[0.;640]);
  for (offset,value) in [(at+4,0f32),(at+618*4,1.),(at+2560,1.)]{let mut bad=d.clone();bad[offset..offset+4].copy_from_slice(&value.to_le_bytes());assert!(r.affine659(&bad).is_err());}
  assert!(r.affine659(&d[..d.len()-1]).is_err());
 }
 #[test]fn pmd_d_weld_count_vertex_and_bound(){
  let mut g=[0f32;16];g[0]=160.;g[3]=10.;let v=[[0f32;5];3];let mut b=[0f32;640];
  for t in b.chunks_exact_mut(4){t.copy_from_slice(&[0.001,-0.001,0.5,1./8192.]);}
  assert!(validate_large695(&g,&b,&v,&IDENTITY659).is_ok());
  for (i,value) in [(3,3./8192.),(2,1.1),(0,f32::NAN),(7,0.1)]{let mut bad=b;bad[i]=value;assert!(validate_large695(&g,&bad,&v,&IDENTITY659).is_err());}
  let mut bad=b;for t in bad.chunks_exact_mut(4){t[0]=1.;}assert!(validate_large695(&g,&bad,&v,&IDENTITY659).is_err());
  g[0]=161.;assert!(validate_large695(&g,&b,&v,&IDENTITY659).is_err());
 }
}

#[cfg(test)]mod topology714_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{s.trim().as_bytes().chunks_exact(2).map(|p|u8::from_str_radix(std::str::from_utf8(p).unwrap(),16).unwrap()).collect()}
 #[test]fn shared_static_words_across_dynamic_and_affine_leases(){
  let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();
  let id=r.topology658(&hex(include_str!("../../../Tests/niji658_topology.hex"))).unwrap();
  let mut d=hex(include_str!("../../../Tests/niji658_dynamic.hex"));d[4..12].copy_from_slice(&id.to_le_bytes());
  let mut a=hex(include_str!("../../../Tests/niji659_affine.hex"));a[4..12].copy_from_slice(&id.to_le_bytes());
  let first=r.dynamic658(&d).unwrap();let second=r.affine659(&a).unwrap();
  let p=&r.frames[&first].parts[0];let q=&r.frames[&second].parts[0];
  assert!(Arc::ptr_eq(p.indices.as_ref().unwrap(),q.indices.as_ref().unwrap()));assert!(Arc::ptr_eq(&p.uv714,&q.uv714));
  for (i,(m,n)) in p.masks.iter().zip(&q.masks).enumerate(){assert!(Arc::ptr_eq(m.indices.as_ref().unwrap(),n.indices.as_ref().unwrap()));assert!(Arc::ptr_eq(&m.uv714,&n.uv714));assert!(Arc::ptr_eq(&m.uv714,&r.topologies658[&id].uv714[i+1]));}
  let retained=Arc::clone(&r.frames[&first]);r.topologies658.remove(&id);r.frames.remove(&first);r.frames.remove(&second);assert!(r.dynamic658(&d).is_err());
  assert_eq!(retained.parts[0].indices.as_deref(),Some(&[0,1,2,0,2,3][..]));assert_eq!(&*retained.parts[0].uv714,&*uv_key658(&retained.parts[0].vertices));
 }
 #[test]fn legacy_uv_bits_and_shared_uv_length_guard(){
  let mut r=Registry::default();let t=r.texture(1,1,&[255;4]).unwrap();
  let input=Input{width:320,height:180,parts:vec![InputPart{texture:t,vertices:vec![[0.,0.,-0.,1.,1.];3],masks:vec![],blend:0}]};
  let id=r.frame(input.clone()).unwrap();let part=&r.frames[&id].parts[0];assert!(part.indices.is_none());assert_eq!(part.uv714[0],(-0.0f32).to_bits());
  assert!(r.frame_shared714(input.clone(),None,Some(vec![])).is_err());assert!(r.frame_shared714(input,None,Some(vec![Arc::<[u32]>::from(vec![0u32;2])])).is_err());
 }
}

#[cfg(test)]mod pose715_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{s.trim().as_bytes().chunks_exact(2).map(|p|u8::from_str_radix(std::str::from_utf8(p).unwrap(),16).unwrap()).collect()}
 #[test]fn direct_pose_preserves_all_five_words_and_empty_draw(){
  let uv=[(-0.0f32).to_bits(),1f32.to_bits(),0.5f32.to_bits(),0u32];
  let words=[(-0.0f32).to_bits(),2f32.to_bits(),0.75f32.to_bits(),3f32.to_bits(),(-4f32).to_bits(),1f32.to_bits()];
  let bytes:Vec<u8>=words.iter().flat_map(|w|w.to_le_bytes()).collect();
  let mut r=Wire656{rest:&bytes,vertices:0};assert!(read_pose715(&mut r,&[]).unwrap().is_empty());
  let v=read_pose715(&mut r,&uv).unwrap();assert!(r.rest.is_empty());
  assert_eq!(v[0].map(f32::to_bits),[words[0],words[1],uv[0],uv[1],words[2]]);
  assert_eq!(v[1].map(f32::to_bits),[words[3],words[4],uv[2],uv[3],words[5]]);
  let mut r=Wire656{rest:&bytes[..11],vertices:0};assert!(read_pose715(&mut r,&uv[..2]).is_err());assert!(read_pose715(&mut r,&uv[..1]).is_err());
 }
 #[test]fn direct_decode_matches_legacy_template_and_rejects_invalid_pose(){
  let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();
  let top=hex(include_str!("../../../Tests/niji658_topology.hex"));let id=r.topology658(&top).unwrap();
  let mut d=hex(include_str!("../../../Tests/niji658_dynamic.hex"));d[4..12].copy_from_slice(&id.to_le_bytes());
  let (mut expected,_)=decode657(&top).unwrap();let mut wire=Wire656{rest:&d[20..],vertices:0};
  for p in &mut expected.parts{for stream in std::iter::once(&mut p.vertices).chain(p.masks.iter_mut().map(|m|&mut m.vertices)){for v in stream{for i in [0,1,4]{v[i]=f32::from_le_bytes(wire.take().unwrap());}}}}
  assert!(wire.rest.is_empty());let f=r.dynamic658(&d).unwrap();let frame=&r.frames[&f];
  for (p,q) in frame.parts.iter().zip(&expected.parts){assert_eq!(p.vertices,q.vertices);assert_eq!(p.blend,q.blend);for (m,n) in p.masks.iter().zip(&q.masks){assert_eq!(m.vertices,n.vertices);assert_eq!(m.threshold,n.threshold);}}
  let mut bad=d.clone();bad[20..24].copy_from_slice(&f32::NAN.to_le_bytes());assert!(r.dynamic658(&bad).is_err());
  bad=d.clone();bad[28..32].copy_from_slice(&2f32.to_le_bytes());assert!(r.dynamic658(&bad).is_err());assert!(r.dynamic658(&d[..d.len()-1]).is_err());
 }
}

#[cfg(test)]mod pair724_tests{
 use super::*;
 #[test]fn bounded_pair_frame_and_padding(){
  let mut g=[0.;16];g[3]=11.;g[8]=2.;g[11]=2.;g[10]=0.7;
  let mut wide=[0.;144];wide[2]=1.;assert!(validate_lattice663(&g,&wide).is_ok());wide[4]=0.1;assert!(validate_lattice663(&g,&wide).is_err());
  let mut b=[0.;640];b[2]=1.;b[16]=1.;b[21]=1.;
  let vertices=vec![[0.5,0.,0.,0.,0.5];120];
  for i in 0..120{b[24+i*5]=0.5;b[27+i*5]=1.;}
  assert!(validate_large695(&g,&b,&vertices,&IDENTITY659).is_ok());
  b[27]=0.5;assert!(validate_large695(&g,&b,&vertices,&IDENTITY659).is_err());b[27]=1.;
  b[624]=1.;assert!(validate_large695(&g,&b,&vertices,&IDENTITY659).is_err());b[624]=0.;
  assert!(validate_large695(&g,&b,&vec![[0.;5];121],&IDENTITY659).is_err());
 }
}

#[cfg(test)]mod pair725_tests{
 use super::*;
 #[test]fn extended_pair_planes_validate_exact_counts_and_padding(){
  let mut g=[0.;16];g[3]=11.;g[8]=2.;g[11]=2.;g[13]=1.;
  let mut w=[0.;144];w[2]=1.;let mut l=[0.;40];let mut b=[0.;640];b[2]=1.;b[16]=1.;b[21]=1.;
  for i in 0..120{b[24+5*i]=0.5;b[27+5*i]=1.;}
  for n in [121usize,145,146,153]{
   w[16..].fill(0.);l.fill(0.);
   for i in 120..n{if i<145{w[16+5*(i-120)]=0.5;w[19+5*(i-120)]=1.;}else{l[5*(i-145)]=0.5;l[3+5*(i-145)]=1.;}}
   assert!(validate_lattice662(&g,&l).is_ok());assert!(validate_lattice663(&g,&w).is_ok());
   assert!(validate_large695(&g,&b,&vec![[0.5,0.,0.,0.,0.5];n],&IDENTITY659).is_ok());
   assert!(validate_pair_extra725(&g,&w,&l,n).is_ok());
   w[19]=0.5;assert!(validate_pair_extra725(&g,&w,&l,n).is_err());w[19]=1.;
   w[143]=0.25;assert!(validate_pair_extra725(&g,&w,&l,n).is_err());w[143]=0.;
  }
  assert!(!pair_count725(&g,120));assert!(!pair_count725(&g,154));g[13]=0.;assert!(!pair_count725(&g,121));assert!(pair_count725(&g,120));
 }
}

#[cfg(test)]mod triple726_tests{
 use super::*;
 #[test]fn triple_planes_and_padding(){
  let mut g=[0.;16];g[3]=12.;g[8]=2.;g[11]=2.;g[13]=2.;
  for n in [1usize,64,65,72,73,76]{
   let mut w=[0.;144];let mut l=[0.;40];let mut b=[0.;640];
   for j in 0..3{w[j*16+2]=1.;}
   for j in 0..2{w[48+j*8]=1.;w[53+j*8]=1.;}
   for i in 0..n{let (p,at):(&mut [f32],usize)=if i<64{(&mut b,i*10)}else if i<72{(&mut w,64+(i-64)*10)}else{(&mut l,(i-72)*10)};p[at..at+10].copy_from_slice(&[0.5,0.,0.,1.,0.,0.5,0.,0.,1.,0.]);}
   let v=vec![[0.5,0.,0.,0.,0.5];n];
   assert!(validate_lattice662(&g,&l).is_ok());assert!(validate_lattice663(&g,&w).is_ok());assert!(validate_large695(&g,&b,&v,&IDENTITY659).is_ok());assert!(validate_pair_extra725(&g,&w,&l,n).is_ok());
   assert!(validate_pair_extra725(&g,&w,&l,77).is_err());
   b[3]=0.;assert!(validate_large695(&g,&b,&v,&IDENTITY659).is_err());
  }
 }
}

#[cfg(test)]mod pmdf737_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{s.trim().as_bytes().chunks_exact(2).map(|p|u8::from_str_radix(std::str::from_utf8(p).unwrap(),16).unwrap()).collect()}
 fn fixture(r:&mut Registry)->Vec<u8>{
  r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();
  let id=r.topology658(&hex(include_str!("../../../Tests/niji658_topology.hex"))).unwrap();
  let mut d=hex(include_str!("../../../Tests/niji659_affine.hex"));d[..4].copy_from_slice(b"PMDF");d[4..12].copy_from_slice(&id.to_le_bytes());
  // Three draw geometries: one skinned direct 2x2 grid, two empty masks.
  let mut grids=[0f32;48];grids[0]=1.;grids[3]=14.;grids[5]=1.;grids[8]=2.;grids[9]=2.;grids[10]=2.;
  for v in grids{d.extend_from_slice(&v.to_le_bytes());}
  let mut lattices=[0f32;120];lattices[0]=0.;lattices[1]=1.;lattices[4]=0.;lattices[5]=1.;
  for v in lattices{d.extend_from_slice(&v.to_le_bytes());}
  d.extend_from_slice(&[0;3*144*4]);d.extend_from_slice(&[0;3*640*4]);
  for _ in 0..3{d.extend_from_slice(&0u32.to_le_bytes());}
  // Header: 4 cage points, one source, top-1 Gaussian, identity clip transform.
  for v in [4u32,1,1,0]{d.extend_from_slice(&v.to_le_bytes());}
  for v in [1f32,0.,0.,1.]{d.extend_from_slice(&v.to_le_bytes());}
  for point in [[0f32,0.,0.,0.],[1.,0.,0.,0.],[0.,1.,0.,0.],[1.,1.,0.,0.]]{for v in point{d.extend_from_slice(&v.to_le_bytes());}}
  let mut source=[0f32;20];source[5]=1.;source[11]=1.;source[16]=1.;source[17]=1.;source[19]=10.;
  for v in source{d.extend_from_slice(&v.to_le_bytes());}
  // Empty per-geometry headers for the two masks.
  d.extend_from_slice(&[0;64]);d
 }
 #[test]fn pmdf_no_readback_skin_packet_decodes_and_is_owned(){
  let mut r=Registry::default();let d=fixture(&mut r);let id=r.affine659(&d).unwrap();let p=&r.frames[&id].parts[0];
  assert_eq!(p.grid661[3],14.);let skin=p.skin737.as_ref().unwrap();assert_eq!(skin.points.len(),4);assert_eq!(skin.sources.len(),1);assert_eq!(skin.influences,1);assert!(!skin.linear);assert_eq!(skin.clip_from_rig,[1.,0.,0.,1.]);
  assert!(p.masks.iter().all(|m|m.skin737.is_none()));
 }

 #[test]fn pmdf_path_skin_packet_decodes_control_polygon(){
  let mut r=Registry::default();r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();
  let topology=r.topology658(&hex(include_str!("../../../Tests/niji658_topology.hex"))).unwrap();
  let mut d=hex(include_str!("../../../Tests/niji659_affine.hex"));d[..4].copy_from_slice(b"PMDF");d[4..12].copy_from_slice(&topology.to_le_bytes());
  // The first four dynamic vertices are path samples (t, signed along, normal).
  let path_vertices=[0f32,0.,0.5,1.,0.,0.5,0.5,0.1,0.5,0.5,-0.1,0.5];for (i,v) in path_vertices.iter().enumerate(){d[44+i*4..48+i*4].copy_from_slice(&v.to_le_bytes());}
  let mut grids=[0f32;48];grids[3]=15.;grids[8]=2.;grids[9]=0.;grids[10]=4.;grids[11]=0.75;for v in grids{d.extend_from_slice(&v.to_le_bytes());}
  d.extend_from_slice(&[0;3*40*4]);let mut wide=[0f32;432];wide[2]=1.;for v in wide{d.extend_from_slice(&v.to_le_bytes());}
  d.extend_from_slice(&[0;3*640*4]);for _ in 0..3{d.extend_from_slice(&0u32.to_le_bytes());}
  for v in [2u32,1,1,0]{d.extend_from_slice(&v.to_le_bytes());}for v in [0.1f32,0.,0.,0.1]{d.extend_from_slice(&v.to_le_bytes());}
  for point in [[0f32,0.,0.,0.],[1.,0.,0.,0.]]{for v in point{d.extend_from_slice(&v.to_le_bytes());}}
  let mut source=[0f32;20];source[5]=1.;source[11]=1.;source[16]=1.;source[17]=1.;source[19]=10.;for v in source{d.extend_from_slice(&v.to_le_bytes());}d.extend_from_slice(&[0;64]);
  let id=r.affine659(&d).unwrap();let p=&r.frames[&id].parts[0];assert_eq!(p.grid661[3],15.);let skin=p.skin737.as_ref().unwrap();assert_eq!(skin.points.len(),2);assert_eq!(skin.clip_from_rig,[0.1,0.,0.,0.1]);assert_eq!(skin.sources.len(),1);
 }
 #[test]fn pmdf_rejects_bad_skin_counts_and_nonfinite_transform(){
  let mut r=Registry::default();let d=fixture(&mut r);let mut bad=d.clone();let skin_header=d.len()-64-(32+4*16+80);bad[skin_header..skin_header+4].copy_from_slice(&3u32.to_le_bytes());assert!(r.affine659(&bad).is_err());
  let mut bad=d.clone();bad[skin_header+16..skin_header+20].copy_from_slice(&f32::NAN.to_le_bytes());assert!(r.affine659(&bad).is_err());
  let mut bad=d.clone();bad.extend_from_slice(&[0]);assert!(r.affine659(&bad).is_err());
 }
}

#[cfg(test)]mod dynamic_weld733_tests{
 use super::*;
 fn hex(s:&str)->Vec<u8>{let s=s.trim();(0..s.len()).step_by(2).map(|i|u8::from_str_radix(&s[i..i+2],16).unwrap()).collect()}
 fn pmde_fixture(r:&mut Registry)->(Vec<u8>,u64){
  r.texture(1,1,&[255;4]).unwrap();r.texture(1,1,&[128;4]).unwrap();
  let id=r.topology658(&hex(include_str!("../../../Tests/niji658_topology.hex"))).unwrap();
  let mut d=hex(include_str!("../../../Tests/niji659_affine.hex"));d[..4].copy_from_slice(b"PMDE");d[4..12].copy_from_slice(&id.to_le_bytes());
  // First geometry is the welded Part; its affine must remain identity.
  for (i,v) in [1f32,0.,0.,0.,1.,0.].into_iter().enumerate(){d[20+i*4..24+i*4].copy_from_slice(&v.to_le_bytes());}
  let mut grids=[0f32;48];grids[0]=161.;grids[3]=13.;for v in grids{d.extend_from_slice(&v.to_le_bytes());}
  d.extend_from_slice(&[0;3*40*4]);d.extend_from_slice(&[0;3*144*4]);d.extend_from_slice(&[0;3*640*4]);
  // The first vertex is (-0.5, 0.25); all terms gather that same stable anchor.
  for count in [161u32,0,0]{d.extend_from_slice(&count.to_le_bytes());for _ in 0..count{for v in [-0.5f32,0.25,0.5,0.0]{d.extend_from_slice(&v.to_le_bytes());}}}
  (d,id)
 }
 #[test]fn pmde_variable_weld_plane_decodes_and_is_owned_by_frame(){
  let mut r=Registry::default();let (d,_)=pmde_fixture(&mut r);let id=r.affine659(&d).unwrap();
  assert_eq!(r.frames[&id].parts[0].weld733.len(),161);
  assert!(r.frames[&id].parts[0].masks.iter().all(|m|m.weld733.is_empty()));
  assert_eq!(r.frames[&id].parts[0].weld733[0],[-0.5,0.25,0.5,0.0]);
 }
 #[test]fn pmde_rejects_bad_counts_indices_and_trailing_bytes(){
  let mut r=Registry::default();let (d,_)=pmde_fixture(&mut r);let count_offset=d.len()-(161*16+4+8);
  let mut bad=d.clone();bad[count_offset..count_offset+4].copy_from_slice(&160u32.to_le_bytes());assert!(r.affine659(&bad).is_err());
  let mut bad=d.clone();let term=d.len()-(161*16+8);bad[term+12..term+16].copy_from_slice(&(8192f32).to_le_bytes());assert!(r.affine659(&bad).is_err());
  let mut bad=d.clone();bad.extend_from_slice(&[0]);assert!(r.affine659(&bad).is_err());
 }
 #[test]fn pmde_dynamic_terms_are_bounded_and_counted(){
  let mut g=[0f32;16];g[0]=161.;g[3]=13.;let v=[[0.0f32,0.0,0.5,0.5,1.0];3];let matrix=IDENTITY659;
  let terms=vec![[0.0,0.0,0.5,0.0];161];assert!(validate_dynamic_weld733(&g,&terms,&v,&matrix).is_ok());
  let mut bad=terms.clone();bad[0][2]=1.1;assert!(validate_dynamic_weld733(&g,&bad,&v,&matrix).is_err());
  let mut bad=terms.clone();bad[0][3]=3./8192.;assert!(validate_dynamic_weld733(&g,&bad,&v,&matrix).is_err());
  let mut bad=terms.clone();bad[0][3]=1./8192.;bad[1][3]=0.;assert!(validate_dynamic_weld733(&g,&bad,&v,&matrix).is_err());
  let mut bad=g;bad[0]=160.;assert!(validate_dynamic_weld733(&bad,&terms,&v,&matrix).is_err());
 }
}
