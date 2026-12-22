//! Object pose is placement-owned, never a mesh asset edit. Common project history owns it.
use super::*;
include!("scene_curves851.rs");
#[derive(Clone,Copy,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Pose {pub location:[f64;3],pub rotation:[f64;3],pub scale:[f64;3]}
impl Default for Pose{fn default()->Self{Self{location:[0.;3],rotation:[0.;3],scale:[1.;3]}}}
impl Pose{
 pub fn valid(&self)->bool{self.location.iter().all(|v|(-1000.0..=1000.0).contains(v))&&self.rotation.iter().all(|v|(-360.0..=360.0).contains(v))&&self.scale.iter().all(|v|(0.001..=100.0).contains(v))}
 /// Blender display axes (X,Y,Z) to internal render axes (X,Z,-Y).
 pub fn apply(&self,p:[f64;3])->[f64;3]{let mut p=[p[0],-p[2],p[1]];for i in 0..3{p[i]*=self.scale[i];}let [x,y,z]=self.rotation.map(f64::to_radians);let(s,c)=x.sin_cos();p=[p[0],c*p[1]-s*p[2],s*p[1]+c*p[2]];let(s,c)=y.sin_cos();p=[c*p[0]+s*p[2],p[1],-s*p[0]+c*p[2]];let(s,c)=z.sin_cos();p=[c*p[0]-s*p[1],s*p[0]+c*p[1],p[2]];let q:[f64;3]=std::array::from_fn(|i|p[i]+self.location[i]);[q[0],q[2],-q[1]]}
}
const KEY:&str="scene_pose_v1";
pub(crate) fn native(p:&Project,n:&Node)->bool{p.assets.iter().any(|a|Some(&a.id)==n.asset.as_ref()&&a.kind=="model3d"&&mesh::is_native(&a.path))}
pub(crate) fn read(n:&Node)->R<Pose>{let pose=match n.legacy.get(KEY){Some(v)=>serde_json::from_value::<Pose>(v.clone()).map_err(|_|"invalid scene pose")?,None=>Pose::default()};require(pose.valid(),"scene pose outside limits")?;Ok(pose)}
pub(crate) fn validate(p:&Project,n:&Node)->R<()>{if n.legacy.get(KEY).is_some(){require(native(p,n),"scene pose requires native mesh placement")?;read(n)?;}if n.legacy.get(POSE_KEYS).is_some(){require(native(p,n),"scene keys require native mesh placement")?;pose_keys(n)?;}if let Some(v)=n.legacy.get("scene_parent_animation_v1"){require(native(p,n)&&v.is_boolean(),"invalid scene parent animation flag")?;}if relative_bind(n)?.is_some(){require(native(p,n),"relative scene keys require native mesh")?;}if n.legacy.get(SCENE_CURVES851).is_some(){require(native(p,n),"scene curves require native mesh")?;require(curves851(n)?.is_empty()||relative_bind(n)?.is_none(),"scene curves require world pose keys")?;}if rigid_settings883(n)?.is_some(){require(native(p,n),"rigid body requires native mesh placement")?;}validate_memberships(p,n)?;Ok(())}
#[derive(Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Edit {pub id:String,pub pose:Pose}
// Column-major world-space matrices in Blender display axes. The persisted Euler
// fields remain backward compatible; matrix composition is exact, including gimbal
// positions, and is decomposed only after checking for unsupported shear.
type V = [f64;3];
type M = [V;3];
fn dot(a:V,b:V)->f64{a.into_iter().zip(b).map(|(x,y)|x*y).sum()}
fn add(a:V,b:V)->V{std::array::from_fn(|i|a[i]+b[i])}
fn sub(a:V,b:V)->V{std::array::from_fn(|i|a[i]-b[i])}
fn mul(a:V,k:f64)->V{a.map(|x|x*k)}
fn cross(a:V,b:V)->V{[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]}
fn length(a:V)->f64{dot(a,a).sqrt()}
fn mv(m:M,v:V)->V{std::array::from_fn(|i|m[0][i]*v[0]+m[1][i]*v[1]+m[2][i]*v[2])}
fn mm(a:M,b:M)->M{b.map(|v|mv(a,v))}
fn transpose(m:M)->M{std::array::from_fn(|i|std::array::from_fn(|j|m[j][i]))}
fn basis(i:usize)->V{std::array::from_fn(|j|if i==j{1.}else{0.})}
fn rotation(axis:V,amount:f64)->M{let (s,c)=amount.to_radians().sin_cos();std::array::from_fn(|i|{let v=basis(i);add(add(mul(v,c),mul(cross(axis,v),s)),mul(axis,dot(axis,v)*(1.-c)))})}
fn orientation(p:Pose)->M{mm(rotation(basis(2),p.rotation[2]),mm(rotation(basis(1),p.rotation[1]),rotation(basis(0),p.rotation[0])))}
fn linear(p:Pose)->M{let r=orientation(p);std::array::from_fn(|i|mul(r[i],p.scale[i]))}
fn inverse_linear(p:Pose)->M{let t=transpose(orientation(p));t.map(|v|std::array::from_fn(|i|v[i]/p.scale[i]))}
fn decompose(m:M,location:V)->R<Pose>{
 let scale=m.map(length);require(scale.iter().all(|v|v.is_finite()&&*v>0.),"invalid scene matrix")?;
 let r:M=std::array::from_fn(|i|mul(m[i],1./scale[i]));
 require(dot(r[0],r[1]).abs()<1e-8&&dot(r[0],r[2]).abs()<1e-8&&dot(r[1],r[2]).abs()<1e-8&&dot(cross(r[0],r[1]),r[2])>1.-1e-8,"world transform requires shear or reflection")?;
 let cy=r[0][0].hypot(r[0][1]);let y=(-r[0][2]).atan2(cy);let(x,z)=if cy>1e-10{(r[1][2].atan2(r[2][2]),r[0][1].atan2(r[0][0]))}else{(0.,(-r[1][0]).atan2(r[1][1]))};
 let pose=Pose{location,rotation:[x,y,z].map(f64::to_degrees),scale};require(pose.valid(),"scene pose outside limits")?;
 let reconstructed=linear(pose);require((0..3).all(|i|length(sub(m[i],reconstructed[i]))<=1e-7*scale[i].max(1.)),"world transform cannot be decomposed")?;Ok(pose)
}
fn compose_pose(up:Pose,local:Pose)->R<Pose>{decompose(mm(linear(up),linear(local)),add(up.location,mv(linear(up),local.location)))}
fn relative_pose(up:Pose,world:Pose)->R<Pose>{let inv=inverse_linear(up);decompose(mm(inv,linear(world)),mv(inv,sub(world.location,up.location)))}
const RELATIVE_BIND:&str="scene_relative_bind_v1";
fn relative_bind(n:&Node)->R<Option<Pose>>{n.legacy.get(RELATIVE_BIND).map(|v|{let p:Pose=serde_json::from_value(v.clone()).map_err(|_|"invalid relative key bind pose")?;require(p.valid(),"invalid relative key bind pose")?;Ok(p)}).transpose()}
fn inherited_pose(child:Pose,old:Pose,new:Pose)->R<Pose>{
 if old==new{return Ok(child)}let delta=mm(linear(new),inverse_linear(old));decompose(mm(delta,linear(child)),add(new.location,mv(delta,sub(child.location,old.location))))
}
const PARENT:&str="scene_parent_v1";
pub(crate) fn parent(n:&Node)->Option<&str>{n.legacy.get(PARENT).and_then(Value::as_str)}
fn write_parent(n:&mut Node,value:Option<&str>){if let Some(id)=value{if !n.legacy.is_object(){n.legacy=json!({});}n.legacy.as_object_mut().unwrap().insert(PARENT.into(),json!(id));}else if let Some(m)=n.legacy.as_object_mut(){m.remove(PARENT);}}
// Link only sibling native mesh placements in an ordinary timeline folder.
// A scene parent is not the timeline parent: time, lane and folder membership stay intact.
fn linkable(p:&Project,n:&Node,target:&Node)->bool{n.id!=target.id&&n.parent.is_some()&&n.parent==target.parent&&native(p,n)&&native(p,target)}
pub(crate) fn validate_links(p:&Project)->R<()>{
 let nodes:HashMap<_,_>=p.nodes.iter().map(|n|(n.id.as_str(),n)).collect();
 for n in &p.nodes{if n.legacy.get(PARENT).is_none(){continue}let id=parent(n).ok_or("invalid scene parent")?;let target=*nodes.get(id).ok_or("missing scene parent")?;require(linkable(p,n,target),"scene parent requires sibling native meshes")?;
 let mut seen=HashSet::from([n.id.as_str()]);let mut cur=Some(id);while let Some(id)=cur{require(seen.insert(id)&&seen.len()<=64,"scene parent cycle or depth limit")?;cur=parent(*nodes.get(id).ok_or("missing scene parent")?);}}
 Ok(())
}
/// Other common edit commands can remove a parent or move it outside the scope.
/// Detach orphaned links, retaining the child's canonical world pose.
pub(crate) fn detach_invalid(p:&mut Project){let invalid:HashSet<_>=p.nodes.iter().filter(|n|parent(n).is_some_and(|id|p.node(id).map_or(true,|t|!linkable(p,n,t)))).map(|n|n.id.clone()).collect();for n in &mut p.nodes{if invalid.contains(&n.id){write_parent(n,None);}}}
pub(crate) fn remap_parent(n:&mut Node,ids:&HashMap<String,String>){let next=parent(n).and_then(|id|ids.get(id)).cloned();write_parent(n,next.as_deref());}
pub(crate) fn retain_parent(n:&mut Node,ids:&HashSet<String>){if parent(n).is_some_and(|id|!ids.contains(id)){write_parent(n,None);}}
pub(crate) fn set_parent(p:&mut Project,folder:&str,ids:Vec<String>,target:Option<String>)->R<()>{
 require(p.node(folder)?.folder(),"scene scope must be a folder")?;p.editable(folder)?;let scope=p.descendants(folder);let mut seen=HashSet::new();require(!ids.is_empty()&&ids.len()<=MAX_ITEMS,"scene parent target count")?;
 if let Some(id)=&target{require(scope.contains(id)&&native(p,p.node(id)?),"scene parent outside scope")?;p.editable(id)?;}
 for id in &ids{let n=p.node(id)?;require(seen.insert(id.clone())&&scope.contains(id)&&native(p,n),"invalid scene child")?;p.editable(id)?;if relative_bind(n)?.is_some()&&parent(n)!=target.as_deref(){require(!has_pose_animation851(n)?,"remove relative pose keys before changing parent")?;}if let Some(t)=&target{require(linkable(p,n,p.node(t)?),"scene parent requires sibling native meshes")?;}}
 for n in &mut p.nodes{if seen.contains(&n.id){if parent(n)!=target.as_deref(){if let Some(m)=n.legacy.as_object_mut(){m.remove(RELATIVE_BIND);}}write_parent(n,target.as_deref());}}
 validate_links(p)
}
fn resolve(p:&Project,id:&str,direct:&HashMap<String,Pose>,done:&mut HashMap<String,Pose>)->R<Pose>{
 if let Some(v)=done.get(id){return Ok(*v)}let node=p.node(id)?;let old=read(node)?;
 let next=if let Some(v)=direct.get(id){*v}else if let Some(up)=parent(node){inherited_pose(old,read(p.node(up)?)?,resolve(p,up,direct,done)?)?}else{old};done.insert(id.to_owned(),next);Ok(next)
}
/// World TRS is canonical (legacy ExpandPoses486). Explicit child changes win,
/// so selecting parent and child together never applies a transform twice.
const MANUAL_LOCKS880:&str="scene_manual_locks880";
fn lock_index880(channel:&str,axis:usize)->R<usize>{
 require(axis<3,"invalid scene lock axis")?;
 Ok(match channel{"location"=>axis,"rotation"=>3+axis,"scale"=>6+axis,_=>return Err("invalid scene lock channel".into())})
}
fn manual_locks880(n:&Node)->u16{
 n.legacy.get(MANUAL_LOCKS880).and_then(Value::as_u64).filter(|x|*x<=511).unwrap_or(0) as u16
}
pub(crate) fn set_manual_lock880(p:&mut Project,folder:&str,ids:Vec<String>,channel:&str,axis:usize,locked:bool)->R<()>{
 require(p.node(folder)?.folder(),"scene lock requires folder")?;
 p.editable(folder)?;
 let scope=p.descendants(folder);let mut seen=HashSet::new();let bit=1u16<<lock_index880(channel,axis)?;
 require(!ids.is_empty()&&ids.len()<=MAX_ITEMS,"scene lock selection")?;
 for id in &ids{let n=p.node(id)?;require(scope.contains(id)&&native(p,n)&&seen.insert(id),"invalid scene lock target")?;p.editable(id)?;}
 for id in ids{
  let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();
  let old=manual_locks880(n);let m=if locked{old|bit}else{old&!bit};
  if m!=0{if !n.legacy.is_object(){n.legacy=json!({});}n.legacy[MANUAL_LOCKS880]=json!(m);}
  else if let Some(l)=n.legacy.as_object_mut(){l.remove(MANUAL_LOCKS880);}
 }
 Ok(())
}
fn respect_manual_locks880(n:&Node,mut pose:Pose)->R<Pose>{
 let bits=manual_locks880(n);
 if bits==0{return Ok(pose);}
 let old=read(n)?;
 for i in 0..3{
  if bits&(1<<i)!=0{pose.location[i]=old.location[i];}
  if bits&(1<<(3+i))!=0{pose.rotation[i]=old.rotation[i];}
  if bits&(1<<(6+i))!=0{pose.scale[i]=old.scale[i];}
 }
 Ok(pose)
}
pub(crate) fn edit(p:&mut Project,folder:&str,edits:Vec<Edit>)->R<()>{
 require(p.node(folder)?.folder(),"scene scope must be a folder")?;p.editable(folder)?;validate_links(p)?;
 require(!edits.is_empty()&&edits.len()<=MAX_ITEMS,"scene edit count")?;
 let scope=p.descendants(folder);let mut direct=HashMap::new();
 for e in edits{require(scope.contains(&e.id)&&native(p,p.node(&e.id)?)&&e.pose.valid()&&!direct.contains_key(&e.id),"invalid scene pose target or value")?;p.editable(&e.id)?;let pose=respect_manual_locks880(p.node(&e.id)?,e.pose)?;direct.insert(e.id,pose);}
 let mut done=HashMap::new();for n in &p.nodes{if scope.contains(&n.id)&&native(p,n){resolve(p,&n.id,&direct,&mut done)?;}}
 let mut changes=Vec::new();for (id,pose) in done{if direct.contains_key(&id)||read(p.node(&id)?)?!=pose{p.editable(&id)?;changes.push((id,pose));}}
 for (id,pose) in changes{let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}n.legacy.as_object_mut().unwrap().insert(KEY.into(),json!(pose));}
 let binds:Vec<_>=p.nodes.iter().filter(|n|n.legacy.get(RELATIVE_BIND).is_some()).filter_map(|n|parent(n).map(|id|(n.id.clone(),id.to_owned()))).map(|(id,up)|Ok((id,read(p.node(&up)?)?))).collect::<R<Vec<_>>>()?;for (id,bind) in binds{p.nodes.iter_mut().find(|n|n.id==id).unwrap().legacy[RELATIVE_BIND]=json!(bind);}Ok(())
}
#[derive(Debug,Deserialize,Default,Clone,Copy)]
#[serde(rename_all="snake_case")]
pub enum Pivot{#[default] Median,Bounds,Individual,Cursor}
/// Legacy ChangeGroup: shared median/bounds/cursor or individual origins. Axis
/// scale is evaluated in world space, rejecting shear rather than losing geometry.
pub(crate) fn group_edit(p:&mut Project,folder:&str,ids:Vec<String>,operation:&str,amount:f64,pivot:Pivot,cursor:V,local:bool,vector:Option<V>)->R<()>{
 require(!ids.is_empty()&&ids.len()<=MAX_ITEMS&&amount.is_finite(),"invalid group transform")?;
 let mut edits=Vec::with_capacity(ids.len());for id in ids{let pose=read(p.node(&id)?)?;edits.push(Edit{id,pose});}
 let center:V=match pivot{Pivot::Bounds=>std::array::from_fn(|i|{let lo=edits.iter().map(|e|e.pose.location[i]).fold(f64::INFINITY,f64::min);let hi=edits.iter().map(|e|e.pose.location[i]).fold(f64::NEG_INFINITY,f64::max);(lo+hi)*0.5}),Pivot::Cursor=>{require(cursor.iter().all(|v|(-1000.0..=1000.0).contains(v)),"invalid scene cursor")?;cursor},_=>std::array::from_fn(|i|edits.iter().map(|e|e.pose.location[i]).sum::<f64>()/edits.len() as f64)};
 let axis=match operation{ "move_x"|"rotate_x"|"scale_x"=>0,"move_y"|"rotate_y"|"scale_y"=>1,"move_z"|"rotate_z"|"scale_z"=>2,"scale_uniform"=>3,"move_vector"|"rotate_axis"=>4,_=>return Err("unsupported group transform".into())};
 let dir=if axis==4{
   require(!local,"explicit scene vector must use world coordinates")?;
   let v=vector.ok_or("explicit scene transform vector missing")?;
   require(v.iter().all(|x|x.is_finite()&&x.abs()<=2000.),"invalid explicit scene transform vector")?;
   if operation=="rotate_axis"{let norm=length(v);require(norm>1e-10,"invalid scene view rotation axis")?;mul(v,1./norm)}else{v}
 }else{
   require(vector.is_none(),"unused explicit scene transform vector")?;
   if axis==3{[0.;3]}else if local{orientation(edits.last().unwrap().pose)[axis]}else{basis(axis)}
 };
 for e in &mut edits{let pose=e.pose;let origin=if matches!(pivot,Pivot::Individual){pose.location}else{center};
  if operation.starts_with("move_"){e.pose.location=add(pose.location,mul(dir,amount));}
  else{let transform=if operation.starts_with("rotate_"){rotation(dir,amount)}else{require(amount>0.,"positive group scale required")?;std::array::from_fn(|i|{let v=basis(i);if axis==3{mul(v,amount)}else{add(v,mul(dir,dot(v,dir)*(amount-1.)))}})};
   e.pose=decompose(mm(transform,linear(pose)),add(origin,mv(transform,sub(pose.location,origin))))?;
  }
 }edit(p,folder,edits)
}
// Folder-owned camera/light settings. The camera looks along its local -Z,
// as in StudioModelingCamera453. No artificial media assets are registered.
const VIEW_KEY:&str="scene_render_v1";
pub const EXTRA_LIGHTS:usize=7;
#[derive(Clone,Copy,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SceneLight{pub rotation:V,pub strength:f64,pub color:V,#[serde(default)] pub kind:LightKind,#[serde(default)] pub location:V,#[serde(default="default_area_size")] pub size:f64,#[serde(default="default_area_power")] pub power:f64}
#[derive(Clone,Copy,Debug,Default,PartialEq,Serialize,Deserialize)]
#[serde(rename_all="snake_case")]
pub enum LightKind{#[default] Directional,Area,Point}
fn default_area_size()->f64{4.}
fn default_area_power()->f64{700.}
impl Default for SceneLight{fn default()->Self{Self{rotation:[0.;3],strength:0.,color:[1.;3],kind:LightKind::Directional,location:[0.;3],size:default_area_size(),power:default_area_power()}}}
impl SceneLight{fn valid(&self)->bool{self.rotation.iter().all(|v|(-360.0..=360.0).contains(v))&&(0.0..=4.0).contains(&self.strength)&&self.color.iter().all(|v|(0.0..=1.0).contains(v))&&self.location.iter().all(|v|(-1000.0..=1000.0).contains(v))&&(0.01..=1000.).contains(&self.size)&&(0.0..=400000.).contains(&self.power)&&self.power*self.strength<=400000.}}
#[derive(Clone,Copy,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SceneRender {
 pub location:V,pub rotation:V,pub perspective:bool,pub fov:f64,pub ortho_scale:f64,
 pub near:f64,pub far:f64,pub light_rotation:V,pub light_strength:f64,pub ambient:f64,
 #[serde(default)] pub shadow_strength:f64,#[serde(default)] pub hdr_strength:f64,#[serde(default)] pub hdr_yaw:f64,
 #[serde(default)] pub extra_lights:[SceneLight;EXTRA_LIGHTS],
}
impl Default for SceneRender{fn default()->Self{Self{location:[0.,-6.,3.],rotation:[63.434948822922,0.,0.],perspective:true,fov:60.,ortho_scale:6.,near:0.05,far:1000.,light_rotation:[35.,-25.,0.],light_strength:1.,ambient:0.25,shadow_strength:0.,hdr_strength:0.,hdr_yaw:0.,extra_lights:[SceneLight::default();EXTRA_LIGHTS]}}}
impl SceneRender{
 pub fn valid(&self)->bool{self.location.iter().all(|v|(-1000.0..=1000.0).contains(v))&&self.rotation.iter().chain(&self.light_rotation).all(|v|(-360.0..=360.0).contains(v))&&(5.0..=150.0).contains(&self.fov)&&(0.1..=1000.0).contains(&self.ortho_scale)&&(0.01..=100.0).contains(&self.near)&&(0.1..=10000.0).contains(&self.far)&&self.far>self.near&&(0.0..=4.0).contains(&self.light_strength)&&(0.0..=1.0).contains(&self.ambient)&&(0.0..=1.0).contains(&self.shadow_strength)&&(0.0..=4.0).contains(&self.hdr_strength)&&(-180.0..=180.0).contains(&self.hdr_yaw)&&self.extra_lights.iter().all(SceneLight::valid)}
 fn camera_basis(&self)->M{transpose(orientation(Pose{rotation:self.rotation,..Pose::default()}))}
 pub(crate) fn point(&self,p:V)->V{mv(self.camera_basis(),sub([p[0],-p[2],p[1]],self.location))}
 pub(crate) fn world_point(&self,p:V)->V{add(self.location,mv(transpose(self.camera_basis()),p))}
 pub(crate) fn light(&self)->V{let r=orientation(Pose{rotation:self.light_rotation,..Pose::default()});mv(self.camera_basis(),r[2])}
 pub(crate) fn extra_light_direction(&self,l:SceneLight)->V{mv(self.camera_basis(),orientation(Pose{rotation:l.rotation,..Pose::default()})[2])}
 pub(crate) fn extra_light_basis(&self,l:SceneLight)->M{mm(self.camera_basis(),orientation(Pose{rotation:l.rotation,..Pose::default()}))}
 pub(crate) fn extra_light_position(&self,l:SceneLight)->V{mv(self.camera_basis(),sub(l.location,self.location))}
 // Horizontal field of view, just as the legacy camera ray generator.
 pub(crate) fn projection(&self)->(f64,f64){self.projection_aspect(crate::mesh::WIDTH as f64/crate::mesh::HEIGHT as f64)}
 pub(crate) fn projection_aspect(&self,aspect:f64)->(f64,f64){let x=if self.perspective{1./(self.fov.to_radians()*0.5).tan()}else{2./self.ortho_scale};(x,x*aspect)}
}
const OUTPUT_KEY:&str="scene_output_v1";
#[derive(Clone,Copy,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SceneOutput {pub width:u32,pub height:u32,pub percentage:u32}
impl Default for SceneOutput{fn default()->Self{Self{width:960,height:540,percentage:100}}}
impl SceneOutput{
 pub fn valid(&self)->bool{(1..=1920).contains(&self.width)&&(1..=1920).contains(&self.height)&&(1..=100).contains(&self.percentage)}
 pub fn dimensions(&self,preview:bool)->(u32,u32){let scale=|v:u32|((v*self.percentage+50)/100).max(1);let (w,h)=(scale(self.width),scale(self.height));let m=w.max(h);if preview&&m>960{(((w*960+m/2)/m).max(1),((h*960+m/2)/m).max(1))}else{(w,h)}}
}
pub(crate) fn output_settings(n:&Node)->R<SceneOutput>{let v=match n.legacy.get(OUTPUT_KEY){None=>SceneOutput::default(),Some(v)=>serde_json::from_value(v.clone()).map_err(|_|"invalid scene output settings")?};require(v.valid(),"scene output size outside limits")?;Ok(v)}
pub(crate) fn set_output(p:&mut Project,folder:&str,settings:SceneOutput)->R<()>{p.editable(folder)?;require(p.node(folder)?.folder()&&settings.valid(),"invalid scene output settings/target")?;let n=p.nodes.iter_mut().find(|n|n.id==folder).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}n.legacy[OUTPUT_KEY]=json!(settings);Ok(())}
pub(crate) fn validate_render(n:&Node)->R<()> {if n.legacy.get(OUTPUT_KEY).is_some(){require(n.folder(),"scene output requires folder")?;output_settings(n)?;}if n.legacy.get(CAMERA_BANK).is_some(){require(n.folder(),"camera bank requires folder")?;camera_bank(n)?;}if n.legacy.get(RENDER_PRESETS).is_some(){require(n.folder(),"render presets require folder")?;render_presets(n)?;}if let Some(v)=n.legacy.get(VIEW_KEY){require(n.folder(),"scene render settings require a folder")?;let r:SceneRender=serde_json::from_value(v.clone()).map_err(|_|"invalid scene render settings")?;require(r.valid(),"scene render settings outside limits")?;}Ok(())}
pub(crate) fn set_render(p:&mut Project,folder:&str,settings:SceneRender)->R<()>{p.editable(folder)?;require(p.node(folder)?.folder()&&settings.valid(),"invalid scene render target/settings")?;let n=p.nodes.iter_mut().find(|n|n.id==folder).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}n.legacy.as_object_mut().unwrap().insert(VIEW_KEY.into(),json!(settings));Ok(())}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct RenderObject{pub path:String,pub pose:Pose,pub selected:bool,#[serde(default,skip_serializing_if="Option::is_none")] pub shape_time853:Option<[u64;2]>}
/// Optional fixed editor view. Never used for camera rendering or saved project pose.
#[derive(Clone,Copy,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SceneViewFit{pub center:[f64;3],pub fit:f64}
impl SceneViewFit{pub fn valid(&self)->bool{self.center.iter().all(|v|v.is_finite()&&v.abs()<=1e9)&&self.fit.is_finite()&&self.fit>0.&&self.fit<=2.65e6}}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SceneRequest{#[serde(default,skip_serializing_if="Option::is_none")] pub view_fit:Option<SceneViewFit>,pub objects:Vec<RenderObject>,pub yaw:f64,pub pitch:f64,pub zoom:f64,#[serde(default)] pub material:bool,#[serde(default)] pub camera:Option<SceneRender>,#[serde(default)] pub lighting:Option<SceneRender>}
impl SceneRequest{pub fn valid(&self)->bool{self.view_fit.as_ref().map_or(true,|v|v.valid()&&self.camera.is_none())&&self.camera.as_ref().map_or(true,SceneRender::valid)&&self.lighting.as_ref().map_or(true,SceneRender::valid)&&!(self.camera.is_some()&&self.lighting.is_some())&&!self.objects.is_empty()&&self.objects.len()<=32&&(-180.0..=180.0).contains(&self.yaw)&&(-90.0..=90.0).contains(&self.pitch)&&(0.05..=8.0).contains(&self.zoom)&&self.objects.iter().all(|o|o.path.len()<=32768&&mesh::is_native(&o.path)&&o.pose.valid()&&o.shape_time853.is_none_or(|t|t[1]>0))}}
#[cfg(test)]mod tests{use super::*;#[test]fn placement_trs(){let p=Pose{location:[1.,2.,3.],rotation:[0.,0.,90.],scale:[2.,1.,1.]};let v=p.apply([1.,0.,0.]);assert!((v[0]-1.).abs()<1e-9&&(v[1]-3.).abs()<1e-9&&(v[2]+4.).abs()<1e-9);assert!(!Pose{scale:[0.,1.,1.],..p}.valid());}}
#[cfg(test)]mod transaction_tests{
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn batch_scene_pose_keeps_asset_and_undo_atomic(){
  let mut e=Engine::default();run(&mut e,json!({"op":"add_folder","name":"scene","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let folder=e.project.nodes[0].id.clone();
  // Pose validation does not decode files. Use a bounded local fixture for admission.
  let path=std::env::temp_dir().join(format!("avs-scene-pose-{}.avsm",std::process::id()));std::fs::write(&path,serde_json::to_vec(&json!({"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[100,120,130]})).unwrap()).unwrap();
  run(&mut e,json!({"op":"add_asset","name":"cube","kind":"model3d","path":path})).unwrap();let asset=e.project.assets[0].id.clone();
  for _ in 0..2{run(&mut e,json!({"op":"place","asset":asset,"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();}
  let before=e.project.clone();let ids:Vec<_>=before.nodes[1..].iter().map(|n|n.id.clone()).collect();let rev=e.revision;
  let edits=json!([{"id":ids[0],"pose":{"location":[-2,0,0],"rotation":[0,0,0],"scale":[1,1,1]}},{"id":ids[1],"pose":{"location":[2,0,0],"rotation":[0,0,90],"scale":[1,2,1]}}]);
  let mut invalid=edits.clone();invalid[1]["pose"]["scale"][0]=json!(0);assert!(run(&mut e,json!({"op":"set_scene_poses","folder":folder,"expected_revision":rev,"edits":invalid})).is_err());assert_eq!(e.project,before);
  run(&mut e,json!({"op":"set_scene_poses","folder":folder,"expected_revision":rev,"edits":edits})).unwrap();assert_eq!(e.project.assets,before.assets);assert_eq!(e.project.nodes.len(),before.nodes.len());assert_eq!(read(&e.project.nodes[1]).unwrap().location,[-2.,0.,0.]);
  let before_preview=e.project.clone();let before_rev=e.revision;let before_undo=e.undo.len();let result=run(&mut e,json!({"op":"scene_group_preview","folder":folder,"ids":ids,"operation":"move_x","amount":3.,"expected_revision":before_rev,"expected_tick":0})).unwrap();assert!((result["scene_group_preview"][ids[0].as_str()]["location"][0].as_f64().unwrap()-1.).abs()<1e-9);assert_eq!(e.project,before_preview);assert_eq!(e.revision,before_rev);assert_eq!(e.undo.len(),before_undo);
  let posed=e.project.clone();let current=e.revision;run(&mut e,json!({"op":"transform_scene_group","folder":folder,"ids":ids,"operation":"rotate_z","amount":90,"expected_revision":current})).unwrap();let a=read(&e.project.nodes[1]).unwrap();assert!(a.location[0].abs()<1e-9&&(a.location[1]+2.).abs()<1e-9);run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,posed);
  let saved=serde_json::to_value(&e.project).unwrap();let loaded:Project=serde_json::from_value(saved).unwrap();assert!(loaded.validate().is_ok());assert_eq!(loaded,e.project);
  assert!(run(&mut e,json!({"op":"set_scene_poses","folder":folder,"expected_revision":rev,"edits":edits})).is_err());
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,loaded);std::fs::remove_file(path).unwrap();
 }
}
#[cfg(test)]mod parent_and_transform_tests{
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn near(a:V,b:V){assert!(length(sub(a,b))<1e-7,"{a:?} != {b:?}")}
 #[test]fn matrix_roundtrip_and_all_axes(){
  for x in [-170.,-45.,0.,45.,170.]{for y in [-90.,-89.999999,0.,45.,89.999999,90.]{for z in [-120.,0.,45.,179.]{let p=Pose{location:[3.,4.,5.],rotation:[x,y,z],scale:[1.,2.,3.]};let m=linear(p);let q=decompose(m,p.location).unwrap();for i in 0..3{near(m[i],linear(q)[i]);}near(mv(inverse_linear(p),mv(m,[3.,2.,1.])),[3.,2.,1.]);}}}
  for i in 0..3{let q=rotation(basis(i),90.);near(mv(q,basis((i+1)%3)),basis((i+2)%3));}
  let shear=[[1.,0.,0.],[1.,1.,0.],[0.,0.,1.]];assert!(decompose(shear,[0.;3]).is_err());
 }
 #[test]fn parent_chain_atomic_and_copy_remaps(){
  let mut e=Engine::default();run(&mut e,json!({"op":"add_folder","name":"Scene","parent":null,"lane":"lane-1","start":0,"duration":1000,"folder_kind":"scene"})).unwrap();let folder=e.project.nodes[0].id.clone();
  let path=std::env::temp_dir().join(format!("avs-scene-parent-{}.avsm",std::process::id()));std::fs::write(&path,br#"{"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[100,120,130]}"#).unwrap();
  run(&mut e,json!({"op":"add_asset","name":"cube","kind":"model3d","path":path})).unwrap();let asset=e.project.assets[0].id.clone();
  for _ in 0..3{run(&mut e,json!({"op":"place","asset":asset,"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();}
  let ids:Vec<String>=e.project.nodes[1..].iter().map(|n|n.id.clone()).collect();let rev=e.revision;
  run(&mut e,json!({"op":"set_scene_poses","folder":folder,"expected_revision":rev,"edits":[{"id":ids[1],"pose":{"location":[0,2,0],"rotation":[0,0,0],"scale":[1,1,1]}},{"id":ids[2],"pose":{"location":[0,4,0],"rotation":[0,0,0],"scale":[1,1,1]}}]})).unwrap();
  for i in 1..3{let rev=e.revision;run(&mut e,json!({"op":"set_scene_parent","folder":folder,"ids":[ids[i]],"parent":ids[i-1],"expected_revision":rev})).unwrap();}
  let before=e.project.clone();let rev=e.revision;assert!(run(&mut e,json!({"op":"set_scene_parent","folder":folder,"ids":[ids[0]],"parent":ids[2],"expected_revision":rev})).is_err());assert_eq!(e.project,before);
  run(&mut e,json!({"op":"transform_scene_group","folder":folder,"ids":[ids[0]],"operation":"rotate_x","amount":90,"expected_revision":rev})).unwrap();near(read(e.project.node(&ids[1]).unwrap()).unwrap().location,[0.,0.,2.]);near(read(e.project.node(&ids[2]).unwrap()).unwrap().location,[0.,0.,4.]);
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
  let rev=e.revision;run(&mut e,json!({"op":"transform_scene_group","folder":folder,"ids":[ids[0],ids[1]],"operation":"move_x","amount":3,"expected_revision":rev})).unwrap();near(read(e.project.node(&ids[2]).unwrap()).unwrap().location,[3.,4.,0.]);near(read(e.project.node(&ids[1]).unwrap()).unwrap().location,[3.,2.,0.]);
  assert_eq!(e.project.assets,before.assets);
  let rev=e.revision;run(&mut e,json!({"op":"duplicate_folder","id":folder,"parent":null,"lane":"lane-1","tick":2000,"expected_revision":rev})).unwrap();let copied=e.selection[0].clone();let copies:Vec<_>=e.project.nodes.iter().filter(|n|n.parent.as_deref()==Some(copied.as_str())).collect();assert_eq!(copies.len(),3);assert_eq!(parent(copies[1]),Some(copies[0].id.as_str()));assert_eq!(parent(copies[2]),Some(copies[1].id.as_str()));
  run(&mut e,json!({"op":"delete","ids":[ids[0]]})).unwrap();assert_eq!(parent(e.project.node(&ids[1]).unwrap()),None);near(read(e.project.node(&ids[1]).unwrap()).unwrap().location,[3.,2.,0.]);
  let saved:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();assert!(saved.validate().is_ok());std::fs::remove_file(path).unwrap();
 }
}

#[cfg(test)]mod camera_tests{use super::*;
 #[test]fn camera_legacy_projection_and_transaction(){let r=SceneRender::default();assert!(r.valid());let p=r.point([0.;3]);assert!(p[0].abs()<1e-9&&p[1].abs()<1e-9&&p[2] < -6.);let (x,y)=r.projection();assert!((y/x-16./9.).abs()<1e-9);assert!((length(r.light())-1.).abs()<1e-9);
 let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());run(&mut e,json!({"op":"add_folder","name":"scene","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let id=e.project.nodes[0].id.clone();let rev=e.revision;let old=e.project.clone();run(&mut e,json!({"op":"set_scene_render","folder":id,"settings":r,"expected_revision":rev})).unwrap();assert_eq!(e.project.nodes[0].legacy[VIEW_KEY],json!(r));assert_eq!(old.assets,e.project.assets);let good=e.project.clone();let rev=e.revision;let bad=SceneRender{near:2.,far:1.,..r};assert!(run(&mut e,json!({"op":"set_scene_render","folder":id,"settings":bad,"expected_revision":rev})).is_err());assert_eq!(e.project,good);run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,old);run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,good);assert!(serde_json::from_value::<Project>(serde_json::to_value(&good).unwrap()).unwrap().validate().is_ok());}
}

const CURSOR_KEY:&str="scene_cursor_v1";
pub(crate) fn validate_cursor(n:&Node)->R<()> {if let Some(v)=n.legacy.get(CURSOR_KEY){let cursor:V=serde_json::from_value(v.clone()).map_err(|_|"invalid scene cursor")?;require(n.folder()&&cursor.iter().all(|v|(-1000.0..=1000.0).contains(v)),"invalid scene cursor")?;}Ok(())}
pub(crate) fn set_cursor(p:&mut Project,folder:&str,cursor:V)->R<()> {p.editable(folder)?;require(p.node(folder)?.folder()&&cursor.iter().all(|v|(-1000.0..=1000.0).contains(v)),"invalid scene cursor")?;let n=p.nodes.iter_mut().find(|n|n.id==folder).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}n.legacy.as_object_mut().unwrap().insert(CURSOR_KEY.into(),json!(cursor));Ok(())}
/// Resolve only visible placements of the current project. No path supplied by the GUI.
fn pick_request(p:&Project,folder:&str,tick:i64,yaw:f64,pitch:f64,zoom:f64,material:bool,camera:bool,view_fit:Option<SceneViewFit>)->R<(Vec<String>,SceneRequest)>{
 require(p.node(folder)?.folder(),"scene pick requires folder view")?;
 let active:HashMap<_,_>=preview::plan(p,tick).into_iter().filter(|v|v.kind=="model3d"&&v.parents.contains(&folder)&&mesh::is_native(v.path)).map(|v|(v.id,(v.path,v.source_time))).collect();
 let mut ids=Vec::new();let mut objects=Vec::new();for n in &p.nodes{if let Some((path,shape_time853))=active.get(n.id.as_str()){if !p.assets.iter().any(|a|Some(&a.id)==n.asset.as_ref()&&a.legacy.get("mesh_profile").and_then(Value::as_bool)==Some(true)){continue;}ids.push(n.id.clone());objects.push(RenderObject{path:(*path).to_owned(),pose:evaluated(p,n,tick)?,selected:false,shape_time853:*shape_time853});}}
 let req=SceneRequest{objects,yaw,pitch,zoom,material,view_fit,lighting:None,camera:if camera{Some(render_settings(p.node(folder)?))}else{None}};Ok((ids,req))
}
pub(crate) fn view_fit(p:&Project,folder:&str,tick:i64)->R<Value>{
 let (_,req)=pick_request(p,folder,tick,0.,0.,1.,false,false,None)?;
 let (center,fit)=mesh::scene_view_fit(&req)?;Ok(json!({"center":center,"fit":fit}))
}
pub(crate) fn pick(p:&Project,folder:&str,tick:i64,yaw:f64,pitch:f64,zoom:f64,x:f64,y:f64,material:bool,snap_mode:&str,camera:bool,view_fit:Option<SceneViewFit>)->R<Option<(String,V)>>{
 let (ids,req)=pick_request(p,folder,tick,yaw,pitch,zoom,material,camera,view_fit)?;if ids.is_empty(){return Ok(None)}let(w,h)=output_settings(p.node(folder)?)?.dimensions(true);Ok(mesh::scene_pick_mode_aspect(&req,x,y,snap_mode,w as f64/h as f64)?.map(|(i,point)|(ids[i].clone(),point)))
}
pub(crate) fn cursor_plane(p:&Project,folder:&str,tick:i64,yaw:f64,pitch:f64,zoom:f64,x:f64,y:f64,material:bool,view_fit:Option<SceneViewFit>)->R<Option<V>>{
 let (_,req)=pick_request(p,folder,tick,yaw,pitch,zoom,material,false,view_fit)?;if req.objects.is_empty(){return Ok(None)}let cursor:V=p.node(folder)?.legacy.get(CURSOR_KEY).map(|v|serde_json::from_value(v.clone()).map_err(|_|"invalid scene cursor")).transpose()?.unwrap_or([0.;3]);Ok(Some(mesh::scene_cursor_plane(&req,x,y,cursor)?))
}
pub(crate) fn pick_element(p:&Project,folder:&str,tick:i64,yaw:f64,pitch:f64,zoom:f64,x:f64,y:f64,material:bool,mode:&str,camera:bool,view_fit:Option<SceneViewFit>)->R<Option<(String,usize)>>{
 let (ids,req)=pick_request(p,folder,tick,yaw,pitch,zoom,material,camera,view_fit)?;if ids.is_empty(){return Ok(None)}let(w,h)=output_settings(p.node(folder)?)?.dimensions(true);Ok(mesh::scene_pick_element_aspect(&req,x,y,mode,w as f64/h as f64)?.map(|(i,element)|(ids[i].clone(),element)))
}

#[cfg(test)]mod scene_cursor_tests{
 use super::*;
 #[test]fn cursor_is_folder_owned_and_atomic(){
  let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  run(&mut e,json!({"op":"add_folder","name":"scene","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let id=e.project.nodes[0].id.clone();let rev=e.revision;let before=e.project.clone();
  run(&mut e,json!({"op":"set_scene_cursor","folder":id,"cursor":[1.,2.,3.],"expected_revision":rev})).unwrap();assert_eq!(e.project.nodes[0].legacy[CURSOR_KEY],json!([1.,2.,3.]));assert_eq!(before.assets,e.project.assets);let after=e.project.clone();
  assert!(run(&mut e,json!({"op":"set_scene_cursor","folder":id,"cursor":[2000.,0.,0.],"expected_revision":rev+1})).is_err());assert_eq!(e.project,after);
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,after);
 }
}

const POSE_KEYS:&str="scene_pose_keys_v1";
const COMPOSITE:&str="scene_camera_composite_v1";
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PoseKey{pub tick:i64,pub pose:Pose,#[serde(default)] pub ease:visual::Ease,#[serde(default,skip_serializing_if="Option::is_none")] pub bezier:Option<[f64;4]>}
fn valid_bezier(h:[f64;4])->bool{h.iter().all(|x|(0.0..=1.0).contains(x))&&h[0]<=h[2]}
fn bezier_progress(h:[f64;4],t:f64)->f64{let t=t.clamp(0.,1.);if t==0.||t==1.{return t}let cubic=|a:f64,b:f64,u:f64|{let v=1.-u;3.*v*v*u*a+3.*v*u*u*b+u*u*u};let(mut lo,mut hi)=(0.,1.);for _ in 0..32{let u=(lo+hi)*0.5;if cubic(h[0],h[2],u)<t{lo=u}else{hi=u}}cubic(h[1],h[3],(lo+hi)*0.5)}
fn pose_keys(n:&Node)->R<Vec<PoseKey>>{
 let keys:Vec<PoseKey>=match n.legacy.get(POSE_KEYS){Some(v)=>serde_json::from_value(v.clone()).map_err(|_|"invalid scene pose keys")?,None=>vec![]};
 require(keys.len()<=visual::MAX_KEYS&&keys.iter().all(|k|(0..=MAX_TIME).contains(&k.tick)&&k.pose.valid()&&k.bezier.map_or(true,valid_bezier))&&keys.windows(2).all(|w|w[0].tick<w[1].tick),"invalid scene pose key range/order")?;Ok(keys)
}
fn interpolate(a:Pose,b:Pose,t:f64)->Pose{
 let lerp=|a:V,b:V|std::array::from_fn(|i|a[i]+(b[i]-a[i])*t);
 Pose{location:lerp(a.location,b.location),scale:lerp(a.scale,b.scale),rotation:std::array::from_fn(|i|{let d=(b.rotation[i]-a.rotation[i]+180.).rem_euclid(360.)-180.;(a.rotation[i]+d*t+180.).rem_euclid(360.)-180.})}
}
fn sample_pose_keys851(n:&Node,source_tick:i64)->R<Pose>{
 let keys=pose_keys(n)?;if keys.is_empty(){return read(n)}
 let i=keys.partition_point(|k|k.tick<=source_tick);if i==0{return Ok(keys[0].pose)}if i==keys.len()||keys[i-1].tick==source_tick{return Ok(keys[i-1].pose)}
 let(a,b)=(&keys[i-1],&keys[i]);let t=(source_tick-a.tick) as f64/(b.tick-a.tick) as f64;Ok(interpolate(a.pose,b.pose,a.bezier.map_or_else(||a.ease.progress(t),|h|bezier_progress(h,t))))
}
pub(crate) fn sample(n:&Node,source_tick:i64)->R<Pose>{with_curves851(n,sample_pose_keys851(n,source_tick)?,source_tick)}
fn evaluated_inner(p:&Project,n:&Node,tick:i64,depth:usize)->R<Pose>{
 require(depth<=64,"scene animation parent depth")?;
 let local=lane_loop::local_tick(p,n,tick).ok_or("scene placement inactive")?;
 let pose=sample(n,n.source_in.saturating_add(local))?;
 if let Some(bind)=relative_bind(n)?{if has_pose_animation851(n)?{let up=if let Some(id)=parent(n){let pnode=p.node(id)?;if lane_loop::local_tick(p,pnode,tick).is_some(){evaluated_inner(p,pnode,tick,depth+1)?}else{read(pnode)?}}else{bind};return compose_pose(up,pose);}}
 if n.legacy.get("scene_parent_animation_v1").and_then(Value::as_bool)==Some(true){if let Some(id)=parent(n){let up=p.node(id)?;if lane_loop::local_tick(p,up,tick).is_some(){return inherited_pose(pose,read(up)?,evaluated_inner(p,up,tick,depth+1)?);}}}
 Ok(pose)
}
pub(crate) fn evaluated(p:&Project,n:&Node,tick:i64)->R<Pose>{evaluated_inner(p,n,tick,0)}
pub(crate) fn set_relative_key_space(p:&mut Project,id:&str,enabled:bool)->R<()>{
 p.editable(id)?;let n=p.node(id)?;require(native(p,n)&&!has_pose_animation851(n)?&&curves851(n)?.is_empty(),"change relative key space before adding keys")?;
 let bind=if enabled{Some(read(p.node(parent(n).ok_or("relative keys require a parent")?)?)?)}else{None};
 let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}if let Some(bind)=bind{n.legacy[RELATIVE_BIND]=json!(bind);n.legacy["scene_parent_animation_v1"]=json!(true);}else{n.legacy.as_object_mut().unwrap().remove(RELATIVE_BIND);}Ok(())
}
pub(crate) fn set_parent_animation(p:&mut Project,id:&str,enabled:bool)->R<()>{p.editable(id)?;let n=p.node(id)?;require(native(p,n)&&parent(n).is_some()&&relative_bind(n)?.is_none(),"parent animation requires linked mesh with world keys")?;let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();n.legacy["scene_parent_animation_v1"]=json!(enabled);Ok(())}
pub(crate) fn edit_pose_key(p:&mut Project,id:&str,old_tick:i64,new_tick:i64,pose:Pose,ease:visual::Ease,bezier:Option<[f64;4]>)->R<()>{
 p.editable(id)?;let n=p.node(id)?;require(native(p,n)&&pose.valid()&&bezier.map_or(true,valid_bezier)&&(0..=MAX_TIME).contains(&new_tick),"invalid pose key target or value")?;let mut keys=pose_keys(n)?;
 let i=keys.binary_search_by_key(&old_tick,|k|k.tick).map_err(|_|"pose key missing")?;keys.remove(i);
 let index=keys.binary_search_by_key(&new_tick,|k|k.tick).err().ok_or("pose key time collision")?;keys.insert(index,PoseKey{tick:new_tick,pose,ease,bezier});
 let mut curves=curves851(n)?;for (channel,items) in &mut curves{
  let Ok(at)=items.binary_search_by_key(&old_tick,|k|k.tick)else{continue};
  let mut item=items.remove(at);let to=items.binary_search_by_key(&new_tick,|k|k.tick).err().ok_or("scene curve time collision")?;
  let (group,axis)=curve_axis851(channel).unwrap();item.tick=new_tick;item.value=channel_value851(pose,group,axis);item.ease=ease;item.bezier=bezier;items.insert(to,item);
 }
 let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();n.legacy[POSE_KEYS]=json!(keys);write_curves851(n,&curves);Ok(())
}
pub(crate) fn set_pose_ease(p:&mut Project,id:&str,tick:i64,ease:visual::Ease)->R<()>{
 p.editable(id)?;let n=p.node(id)?;require(native(p,n),"scene pose ease requires native mesh")?;
 let local=lane_loop::local_tick(p,n,tick).ok_or("scene placement inactive")?;let source=n.source_in.checked_add(local).ok_or("scene key time overflow")?;
 let mut keys=pose_keys(n)?;let mut found=false;
 if let Ok(i)=keys.binary_search_by_key(&source,|k|k.tick){keys[i].ease=ease;keys[i].bezier=None;found=true;}
 let mut curves=curves851(n)?;for items in curves.values_mut(){if let Ok(i)=items.binary_search_by_key(&source,|k|k.tick){items[i].ease=ease;items[i].bezier=None;found=true;}}
 require(found,"no scene key at current time")?;
 let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();if !keys.is_empty(){n.legacy[POSE_KEYS]=json!(keys);}write_curves851(n,&curves);Ok(())
}
pub(crate) fn set_pose_key(p:&mut Project,id:&str,tick:i64,pose:Option<Pose>)->R<()>{
 p.editable(id)?;let n=p.node(id)?;require(native(p,n),"scene pose key requires native mesh")?;
 let local=lane_loop::local_tick(p,n,tick).ok_or("scene placement inactive")?;let source=n.source_in.checked_add(local).ok_or("scene key time overflow")?;require((0..=MAX_TIME).contains(&source),"scene key time outside limits")?;
 let pose=if let (Some(bind),Some(world))=(relative_bind(n)?,pose){let up=if let Some(id)=parent(n){let up=p.node(id)?;if lane_loop::local_tick(p,up,tick).is_some(){evaluated(p,up,tick)?}else{read(up)?}}else{bind};Some(relative_pose(up,world)?)}else{pose};
 let mut curves=curves851(n)?;let removed=sync_curve_pose851(&mut curves,source,pose)?;
 let mut keys=pose_keys(n)?;match (keys.binary_search_by_key(&source,|k|k.tick),pose){(Ok(i),Some(pose))=>{require(pose.valid(),"invalid scene key pose")?;keys[i].pose=pose;},(Err(i),Some(pose))=>{require(pose.valid()&&keys.len()<visual::MAX_KEYS,"invalid scene key pose/count")?;keys.insert(i,PoseKey{tick:source,pose,ease:visual::Ease::Linear,bezier:None});},(Ok(i),None)=>{keys.remove(i);},(Err(_),None)=>{require(removed,"no scene pose key at current time")?;}}
 let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}let m=n.legacy.as_object_mut().unwrap();if keys.is_empty(){m.remove(POSE_KEYS);}else{m.insert(POSE_KEYS.into(),json!(keys));}write_curves851(n,&curves);Ok(())
}
pub(crate) fn validate_composite(n:&Node)->R<()>{if let Some(v)=n.legacy.get(COMPOSITE){require(n.folder()&&v.is_boolean(),"invalid scene camera composition flag")?;}Ok(())}
pub(crate) fn composite(n:&Node)->bool{n.folder()&&n.legacy.get(COMPOSITE).and_then(Value::as_bool)==Some(true)}
pub(crate) fn set_composite(p:&mut Project,id:&str,enabled:bool)->R<()>{p.editable(id)?;require(p.node(id)?.folder(),"scene composition requires folder")?;let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}n.legacy.as_object_mut().unwrap().insert(COMPOSITE.into(),json!(enabled));Ok(())}
pub(crate) fn render_settings(n:&Node)->SceneRender{n.legacy.get(VIEW_KEY).and_then(|v|serde_json::from_value(v.clone()).ok()).unwrap_or_default()}
#[cfg(test)]mod animation_tests{use super::*;
 #[test]fn keys_interpolate_and_clamp(){let mut n=Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:"n".into(),name:"n".into(),parent:None,lane:"lane-1".into(),start:100,duration:1000,source_in:50,asset:None,locked:false,visible:true,legacy:json!({})};
 n.legacy[POSE_KEYS]=json!([PoseKey{tick:50,pose:Pose::default(),ease:visual::Ease::Linear,bezier:None},PoseKey{tick:150,pose:Pose{location:[4.,0.,0.],rotation:[0.,0.,90.],scale:[3.,1.,1.]},ease:visual::Ease::Linear,bezier:None}]);
 let a=sample(&n,100).unwrap();assert_eq!(a.location,[2.,0.,0.]);assert_eq!(a.rotation,[0.,0.,45.]);assert_eq!(a.scale,[2.,1.,1.]);assert_eq!(sample(&n,0).unwrap(),Pose::default());assert_eq!(sample(&n,999).unwrap().location,[4.,0.,0.]);
 n.legacy[POSE_KEYS]=json!([PoseKey{tick:150,pose:Pose::default(),ease:visual::Ease::Linear,bezier:None},PoseKey{tick:50,pose:Pose::default(),ease:visual::Ease::Linear,bezier:None}]);assert!(sample(&n,100).is_err());}
}

/// Scene cursor commands ported from SnapCursor458 / SnapSelection459.
pub(crate) fn snap(p:&mut Project,folder:&str,ids:Vec<String>,operation:&str)->R<()>{
 p.editable(folder)?;require(p.node(folder)?.folder(),"scene snap requires folder")?;
 if operation=="cursor_origin"{return set_cursor(p,folder,[0.;3])}
 let scope=p.descendants(folder);let mut seen=HashSet::new();let mut edits=Vec::new();
 require(!ids.is_empty()&&ids.len()<=MAX_ITEMS,"select scene objects")?;
 for id in ids{let n=p.node(&id)?;require(scope.contains(&id)&&native(p,n)&&seen.insert(id.clone()),"invalid scene snap target")?;edits.push(Edit{id,pose:read(n)?});}
 let center:V=std::array::from_fn(|i|edits.iter().map(|e|e.pose.location[i]).sum::<f64>()/edits.len() as f64);
 match operation{
 "cursor_selection"=>set_cursor(p,folder,center),
 "cursor_active"=>set_cursor(p,folder,edits.last().unwrap().pose.location),
 "selection_cursor"|"selection_cursor_offset"=>{let cursor:V=p.node(folder)?.legacy.get(CURSOR_KEY).and_then(|v|serde_json::from_value(v.clone()).ok()).unwrap_or([0.;3]);for e in &mut edits{e.pose.location=if operation=="selection_cursor"{cursor}else{add(e.pose.location,sub(cursor,center))};}edit(p,folder,edits)},
 _=>Err("unknown scene snap operation".into())}
}
const MEMBERSHIPS:&str="scene_collections_v1";
const HIDDEN:&str="scene_hidden_collections_v1";
fn collection_paths(v:Option<&Value>,default:Vec<String>)->R<Vec<String>>{
 let paths:Vec<String>=match v{Some(v)=>serde_json::from_value(v.clone()).map_err(|_|"invalid scene collection paths")?,None=>default};
 let mut unique=HashSet::new();require(paths.len()<=64&&paths.iter().all(|s|s.len()<=256&&s.split('/').all(|x|!x.is_empty()&&x.trim()==x&&x!="."&&x!=".."&&!x.chars().any(char::is_control))&&unique.insert(s)),"invalid scene collection path/count")?;Ok(paths)
}
fn memberships(n:&Node)->R<Vec<String>>{let paths=collection_paths(n.legacy.get(MEMBERSHIPS),vec!["Collection".into()])?;require(!paths.is_empty(),"object requires collection membership")?;Ok(paths)}
fn validate_memberships(p:&Project,n:&Node)->R<()>{if let Some(v)=n.legacy.get(COLLECTIONS){require(n.folder(),"collection registry requires folder")?;collection_paths(Some(v),vec![])?;}for key in [VIEW_HIDDEN,RENDER_HIDDEN]{if let Some(v)=n.legacy.get(key){require(native(p,n)&&v.is_boolean(),"invalid scene object restriction")?;}}if n.legacy.get(VIEW_LAYERS).is_some(){require(n.folder(),"view layers require folder")?;view_layers(n)?;}if n.legacy.get(MEMBERSHIPS).is_some(){require(native(p,n),"collection membership requires native mesh")?;memberships(n)?;}if n.legacy.get(HIDDEN).is_some(){require(n.folder(),"collection visibility requires folder")?;collection_paths(n.legacy.get(HIDDEN),vec![])?;}Ok(())}
const COLLECTIONS:&str="scene_collections_registry_v1";
const VIEW_HIDDEN:&str="scene_object_view_hidden_v1";
const RENDER_HIDDEN:&str="scene_object_render_hidden_v1";
fn under_collection(path:&str,parent:&str)->bool{path==parent||path.strip_prefix(parent).is_some_and(|tail|tail.starts_with('/'))}
pub(crate) fn object_visible(n:&Node,render:bool)->bool{n.legacy.get(if render{RENDER_HIDDEN}else{VIEW_HIDDEN}).and_then(Value::as_bool)!=Some(true)}
pub(crate) fn set_object_visibility(p:&mut Project,folder:&str,ids:Vec<String>,visible:bool,render:bool)->R<()>{
 p.editable(folder)?;require(p.node(folder)?.folder()&&!ids.is_empty()&&ids.len()<=MAX_ITEMS,"invalid scene visibility scope")?;let scope=p.descendants(folder);let mut seen=HashSet::new();for id in &ids{p.editable(id)?;require(scope.contains(id)&&native(p,p.node(id)?)&&seen.insert(id.clone()),"invalid scene visibility target")?;}
 for n in &mut p.nodes{if seen.contains(&n.id){if !n.legacy.is_object(){n.legacy=json!({});}n.legacy[if render{RENDER_HIDDEN}else{VIEW_HIDDEN}]=json!(!visible);}}Ok(())
}
/// Paths483: explicit empty paths and implied parents of each membership.
fn all_collections(p:&Project,folder:&str)->R<Vec<String>>{
 let root=p.node(folder)?;let scope=p.descendants(folder);let mut raw=collection_paths(root.legacy.get(COLLECTIONS),vec![])?;
 for n in &p.nodes{if scope.contains(&n.id)&&native(p,n){raw.extend(memberships(n)?);}}
 let mut paths=std::collections::BTreeSet::new();for path in raw{let parts:Vec<_>=path.split('/').collect();for i in 1..=parts.len(){paths.insert(parts[..i].join("/"));}}
 Ok(paths.into_iter().collect())
}
/// CreateCollection483, RenameCollection482, DeleteCollection483. Rename all
/// memberships and every view layer's masks in one common project transaction.
pub(crate) fn edit_collection(p:&mut Project,folder:&str,action:&str,path:String,next:String)->R<()>{
 p.editable(folder)?;require(p.node(folder)?.folder(),"collection scope must be folder")?;
 collection_paths(Some(&json!([path])),vec![])?;let paths=all_collections(p,folder)?;let scope=p.descendants(folder);let mut registry=collection_paths(p.node(folder)?.legacy.get(COLLECTIONS),vec![])?;let mut layers=view_layers(p.node(folder)?)?;
 match action{
 "create"=>{require(!paths.contains(&path),"collection already exists")?;registry.push(path.clone());},
 "delete"=>{require(paths.contains(&path),"collection does not exist")?;for n in &p.nodes{if scope.contains(&n.id)&&native(p,n){require(!memberships(n)?.iter().any(|v|under_collection(v,&path)),"move member objects before deleting collection")?;}}registry.retain(|v|!under_collection(v,&path));for l in &mut layers.layers{l.hidden.retain(|v|!under_collection(v,&path));l.render_hidden.retain(|v|!under_collection(v,&path));}},
 "rename"=>{collection_paths(Some(&json!([next])),vec![])?;require(paths.contains(&path),"collection does not exist")?;if path==next{return Ok(())}require(!under_collection(&next,&path)&&!paths.iter().any(|v|under_collection(v,&next)&&!under_collection(v,&path)),"collection destination overlaps existing collection")?;
 let rename=|v:&String|if under_collection(v,&path){format!("{}{}",next,&v[path.len()..])}else{v.clone()};
 let mut changes=Vec::new();for n in &p.nodes{if scope.contains(&n.id)&&native(p,n){let old=memberships(n)?;let new:Vec<_>=old.iter().map(&rename).collect();if new!=old{p.editable(&n.id)?;collection_paths(Some(&json!(new)),vec![])?;changes.push((n.id.clone(),new));}}}
 registry=registry.iter().map(&rename).collect();for l in &mut layers.layers{l.hidden=l.hidden.iter().map(&rename).collect();l.render_hidden=l.render_hidden.iter().map(&rename).collect();collection_paths(Some(&json!(l.hidden)),vec![])?;collection_paths(Some(&json!(l.render_hidden)),vec![])?;}
 for (id,value) in changes{let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}n.legacy[MEMBERSHIPS]=json!(value);}},
 _=>return Err("invalid collection operation".into())}
 collection_paths(Some(&json!(registry)),vec![])?;let root=p.nodes.iter_mut().find(|n|n.id==folder).unwrap();write_layers(root,layers);root.legacy[COLLECTIONS]=json!(registry);Ok(())
}
pub(crate) fn set_memberships(p:&mut Project,folder:&str,ids:Vec<String>,paths:Vec<String>,mode:&str)->R<()>{
 require(matches!(mode,""|"replace"|"add"|"remove"),"invalid collection membership operation")?;p.editable(folder)?;require(p.node(folder)?.folder(),"collection scope must be folder")?;let scope=p.descendants(folder);let mut seen=HashSet::new();require(!ids.is_empty()&&ids.len()<=MAX_ITEMS,"select scene objects")?;
 for id in &ids{p.editable(id)?;require(scope.contains(id)&&native(p,p.node(id)?)&&seen.insert(id.clone()),"invalid collection member")?;}
 let value=json!(paths);require(!collection_paths(Some(&value),vec![])?.is_empty(),"object requires collection membership")?;
 let mut changes=Vec::new();for n in &p.nodes{if seen.contains(&n.id){let mut next=memberships(n)?;match mode{"add"=>{for path in &paths{if !next.contains(path){next.push(path.clone());}}},"remove"=>next.retain(|path|!paths.contains(path)),_=>next=paths.clone()};let encoded=json!(next);require(!collection_paths(Some(&encoded),vec![])?.is_empty(),"object requires collection membership")?;changes.push((n.id.clone(),encoded));}}
 for (id,value) in changes{let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}n.legacy[MEMBERSHIPS]=value;}Ok(())
}
pub(crate) fn set_hidden_collections(p:&mut Project,folder:&str,paths:Vec<String>)->R<()>{p.editable(folder)?;let n=p.node(folder)?;require(n.folder(),"collection visibility requires folder")?;collection_paths(Some(&json!(paths)),vec![])?;let mut value=view_layers(n)?;value.layers[value.active].hidden=paths.clone();value.layers[value.active].render_hidden=paths;write_layers(p.nodes.iter_mut().find(|n|n.id==folder).unwrap(),value);Ok(())}
/// An object remains visible through any enabled membership, as in Avalonia.
pub(crate) fn collection_visible(n:&Node,folder:&Node,render:bool)->bool{let Ok(paths)=memberships(n) else{return false};let Ok(layers)=view_layers(folder) else{return false};let layer=&layers.layers[layers.active];let hidden=if render{&layer.render_hidden}else{&layer.hidden};paths.iter().any(|p|!hidden.iter().any(|h|p==h||p.strip_prefix(h.as_str()).is_some_and(|tail|tail.starts_with('/'))))}
const VIEW_LAYERS:&str="scene_view_layers_v1";
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
struct ViewLayer{name:String,hidden:Vec<String>,render_hidden:Vec<String>}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
struct ViewLayers{active:usize,layers:Vec<ViewLayer>}
fn view_layers(n:&Node)->R<ViewLayers>{
 let value:ViewLayers=if let Some(v)=n.legacy.get(VIEW_LAYERS){serde_json::from_value(v.clone()).map_err(|_|"invalid scene view layers")?}else{let hidden=collection_paths(n.legacy.get(HIDDEN),vec![])?;ViewLayers{active:0,layers:vec![ViewLayer{name:"View Layer".into(),hidden:hidden.clone(),render_hidden:hidden}]}};
 let mut names=HashSet::new();require(!value.layers.is_empty()&&value.layers.len()<=16&&value.active<value.layers.len(),"invalid view layer count/index")?;
 for l in &value.layers{require(!l.name.trim().is_empty()&&l.name.len()<=80&&names.insert(l.name.as_str()),"invalid view layer name")?;collection_paths(Some(&json!(l.hidden)),vec![])?;collection_paths(Some(&json!(l.render_hidden)),vec![])?;}
 Ok(value)
}
fn write_layers(n:&mut Node,value:ViewLayers){if !n.legacy.is_object(){n.legacy=json!({});}n.legacy[HIDDEN]=json!(value.layers[value.active].hidden);n.legacy[VIEW_LAYERS]=json!(value);}
pub(crate) fn set_layer_mask(p:&mut Project,folder:&str,paths:Vec<String>,render:bool)->R<()>{
 p.editable(folder)?;let n=p.node(folder)?;require(n.folder(),"collection visibility requires folder")?;collection_paths(Some(&json!(paths)),vec![])?;
 let mut value=view_layers(n)?;let l=&mut value.layers[value.active];if render{l.render_hidden=paths;}else{l.hidden=paths;}
 write_layers(p.nodes.iter_mut().find(|n|n.id==folder).unwrap(),value);Ok(())
}
pub(crate) fn edit_view_layer(p:&mut Project,folder:&str,action:&str,name:String,index:usize)->R<()>{
 p.editable(folder)?;let n=p.node(folder)?;require(n.folder(),"view layers require folder")?;let mut value=view_layers(n)?;let name=name.trim().to_owned();
 match action{"add"=>{require(value.layers.len()<16&&!name.is_empty()&&name.len()<=80&&value.layers.iter().all(|l|l.name!=name),"invalid layer name/count")?;value.layers.push(ViewLayer{name,hidden:vec![],render_hidden:vec![]});value.active=value.layers.len()-1;},"switch"=>{require(index<value.layers.len(),"invalid layer index")?;value.active=index;},"remove"=>{require(value.layers.len()>1,"cannot remove last view layer")?;value.layers.remove(value.active);value.active=value.active.min(value.layers.len()-1);},"rename"=>{require(!name.is_empty()&&name.len()<=80&&value.layers.iter().enumerate().all(|(i,l)|i==value.active||l.name!=name),"invalid layer name")?;value.layers[value.active].name=name;},_=>return Err("invalid view layer operation".into())}
 write_layers(p.nodes.iter_mut().find(|n|n.id==folder).unwrap(),value);Ok(())
}

const RENDER_PRESETS:&str="scene_render_presets_v1";
#[derive(Clone,Debug,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct RenderPreset{pub name:String,pub settings:SceneRender}
fn render_presets(n:&Node)->R<Vec<RenderPreset>>{let list:Vec<RenderPreset>=match n.legacy.get(RENDER_PRESETS){Some(v)=>serde_json::from_value(v.clone()).map_err(|_|"invalid render presets")?,None=>vec![]};let mut names=HashSet::new();require(list.len()<=32&&list.iter().all(|v|valid_name(&v.name)&&v.settings.valid()&&names.insert(v.name.as_str())),"invalid render preset name/settings")?;Ok(list)}
pub(crate) fn edit_render_preset(p:&mut Project,folder:&str,name:String,action:&str)->R<()>{
 p.editable(folder)?;let n=p.node(folder)?;require(n.folder()&&valid_name(&name),"invalid render preset target")?;let mut list=render_presets(n)?;let i=list.iter().position(|v|v.name==name);
 match action{ "save"=>{let v=RenderPreset{name,settings:render_settings(n)};if let Some(i)=i{list[i]=v;}else{require(list.len()<32,"render preset limit")?;list.push(v);}},"load_camera"|"load_light"=>{let saved=list.get(i.ok_or("unknown render preset")?).ok_or("unknown render preset")?.settings;let mut next=render_settings(n);if action=="load_camera"{next.location=saved.location;next.rotation=saved.rotation;next.perspective=saved.perspective;next.fov=saved.fov;next.ortho_scale=saved.ortho_scale;next.near=saved.near;next.far=saved.far;}else{next.light_rotation=saved.light_rotation;next.light_strength=saved.light_strength;next.ambient=saved.ambient;next.shadow_strength=saved.shadow_strength;next.hdr_strength=saved.hdr_strength;next.hdr_yaw=saved.hdr_yaw;next.extra_lights=saved.extra_lights;}return set_render(p,folder,next)},"delete"=>{list.remove(i.ok_or("unknown render preset")?);},_=>return Err("unknown render preset operation".into())}
 let n=p.nodes.iter_mut().find(|n|n.id==folder).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}n.legacy[RENDER_PRESETS]=json!(list);Ok(())
}

/// SceneGlb453 camera-node enumeration mapped to the existing named camera settings.
pub(crate) fn merge_camera_presets(p:&mut Project,folder:&str,entries:Vec<RenderPreset>)->R<()>{
 if entries.is_empty(){return Ok(())}p.editable(folder)?;let mut presets=render_presets(p.node(folder)?)?;require(entries.len()+presets.len()<=32,"camera preset limit")?;
 for mut entry in entries{require(valid_name(&entry.name)&&entry.settings.valid(),"invalid imported camera preset")?;if presets.iter().any(|v|v.name==entry.name){let base=entry.name.clone();let mut index=2;loop{let candidate=format!("{} ({})",base,index);require(valid_name(&candidate),"imported camera name too long")?;if !presets.iter().any(|v|v.name==candidate){entry.name=candidate;break}index+=1;}}presets.push(entry);}
 let n=p.nodes.iter_mut().find(|n|n.id==folder).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}n.legacy[RENDER_PRESETS]=json!(presets);Ok(())
}
#[derive(Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ImportedSceneMesh{#[serde(default)] pub view_hidden:bool,#[serde(default)] pub render_hidden:bool,pub source_id:String,pub name:String,pub path:String,pub pose:Pose,pub parent:Option<String>,pub collections:Vec<String>,#[serde(default)] pub pose_keys:Vec<PoseKey>,#[serde(default)] pub(crate) pose_curves851:CurveMap851,#[serde(default)] pub relative_bind:Option<Pose>,#[serde(default)] pub parent_animation:bool,#[serde(default)] pub source_in:i64,#[serde(default)] pub tick_rate:Option<i64>}
fn interchange_tick(t:i64,source:i64,target:i64)->R<i64>{require((0..=MAX_TIME).contains(&t)&&(1..=1_000_000).contains(&source),"invalid interchange key clock")?;let n=i128::from(t)*i128::from(target)+i128::from(source)/2;let v=i64::try_from(n/i128::from(source)).map_err(|_|"interchange tick overflow")?;require(v<=MAX_TIME,"interchange key time limit")?;Ok(v)}
/// AVS scene interchange. Build all objects before committing any; scale source ticks, never silently merge colliding keys.
pub(crate) fn import_scene(p:&mut Project,folder:&str,entries:Vec<ImportedSceneMesh>,settings:SceneRender)->R<Vec<String>>{
 p.editable(folder)?;let root=p.node(folder)?.clone();require(root.folder()&&!entries.is_empty()&&entries.len()<=32&&settings.valid(),"invalid scene import")?;
 let mut original=HashSet::new();for e in &entries{require(valid_name(&e.source_id)&&original.insert(e.source_id.clone())&&valid_name(&e.name)&&mesh::is_native(&e.path)&&e.pose.valid()&&!e.collections.is_empty(),"invalid scene mesh entry")?;collection_paths(Some(&json!(e.collections)),vec![])?;}
 for e in &entries{require(e.parent.as_ref().map_or(true,|id|original.contains(id)),"unknown imported scene parent")?;}
 let mut remap=HashMap::new();let mut ids=Vec::new();
 for mut e in entries{
  let rate=e.tick_rate.unwrap_or(p.tick_rate);let source_in=interchange_tick(e.source_in,rate,p.tick_rate)?;
  for k in &mut e.pose_keys{k.tick=interchange_tick(k.tick,rate,p.tick_rate)?;}
  for keys in e.pose_curves851.values_mut(){for k in keys{k.tick=interchange_tick(k.tick,rate,p.tick_rate)?;}}curve_valid851(&e.pose_curves851)?;
  require(e.pose_keys.len()<=visual::MAX_KEYS&&e.pose_keys.windows(2).all(|w|w[0].tick<w[1].tick)&&e.pose_keys.iter().all(|k|k.pose.valid()&&k.bezier.map_or(true,valid_bezier))&&e.relative_bind.map_or(true,|b|b.valid()),"invalid or colliding imported pose keys")?;
  let metadata=mesh::metadata(&e.path)?;let lane=p.lanes.iter().find(|l|!l.locked&&!l.loop_enabled&&!p.nodes.iter().any(|n|n.parent.as_deref()==Some(folder)&&n.lane==l.id&&n.start<root.end().unwrap_or(MAX_TIME)&&root.start<n.end().unwrap_or(MAX_TIME))).map(|l|l.id.clone());
  let lane=match lane{Some(id)=>id,None=>{require(p.lanes.len()<256,"lane limit")?;let id=p.id("lane")?;let name=format!("レイヤー {}",p.lanes.len()+1);p.lanes.insert(0,Lane{id:id.clone(),name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});id}};
  p.range(&Some(folder.into()),&lane,root.start,root.duration)?;let asset=p.id("asset")?;let id=p.id("placement")?;
  p.assets.push(Asset{id:asset.clone(),name:e.name.clone(),kind:"model3d".into(),path:e.path,legacy:metadata});let mut node=Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name:e.name,parent:Some(folder.into()),lane,start:root.start,duration:root.duration,source_in,asset:Some(asset),locked:false,visible:true,legacy:json!({"scene_pose_v1":e.pose,"scene_collections_v1":e.collections})};if !e.pose_keys.is_empty(){node.legacy[POSE_KEYS]=json!(e.pose_keys);}write_curves851(&mut node,&e.pose_curves851);if let Some(bind)=e.relative_bind{node.legacy[RELATIVE_BIND]=json!(bind);}if e.parent_animation{node.legacy["scene_parent_animation_v1"]=json!(true);}if e.view_hidden{node.legacy[VIEW_HIDDEN]=json!(true);}if e.render_hidden{node.legacy[RENDER_HIDDEN]=json!(true);}write_parent(&mut node,e.parent.as_deref());p.nodes.push(node);remap.insert(e.source_id,id.clone());ids.push(id);
 }
 for n in &mut p.nodes{if ids.contains(&n.id){remap_parent(n,&remap);}}validate_links(p)?;set_render(p,folder,settings)?;Ok(ids)
}
#[cfg(test)]mod parity190_tests{
 use super::*;
 #[test]fn collection_visibility_requires_all_memberships_hidden(){let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  run(&mut e,json!({"op":"add_folder","name":"Scene","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let folder=e.project.nodes[0].id.clone();
  let path=std::env::temp_dir().join(format!("avs-190-{}.avsm",std::process::id()));std::fs::write(&path,br#"{"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[100,120,130]}"#).unwrap();
  run(&mut e,json!({"op":"add_asset","name":"Mesh","kind":"model3d","path":path})).unwrap();let asset=e.project.assets[0].id.clone();
  run(&mut e,json!({"op":"place","asset":asset,"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();let id=e.project.nodes[1].id.clone();let rev=e.revision;
  run(&mut e,json!({"op":"set_scene_memberships","folder":folder,"ids":[id],"paths":["A/Child","B"],"expected_revision":rev})).unwrap();let rev=e.revision;
  run(&mut e,json!({"op":"set_scene_hidden_collections","folder":folder,"paths":["A"],"expected_revision":rev})).unwrap();assert_eq!(preview::plan(&e.project,0).len(),1);let rev=e.revision;
  run(&mut e,json!({"op":"set_scene_hidden_collections","folder":folder,"paths":["A","B"],"expected_revision":rev})).unwrap();assert!(preview::plan(&e.project,0).is_empty());run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(preview::plan(&e.project,0).len(),1);
  let rev=e.revision;run(&mut e,json!({"op":"set_scene_cursor","folder":folder,"cursor":[2,3,4],"expected_revision":rev})).unwrap();let rev=e.revision;run(&mut e,json!({"op":"set_scene_snap","folder":folder,"ids":[id],"operation":"selection_cursor_offset","expected_revision":rev})).unwrap();assert_eq!(read(e.project.node(&id).unwrap()).unwrap().location,[2.,3.,4.]);
  std::fs::remove_file(path).unwrap();
 }
 #[test]fn ease_legacy_default_and_parent_delta(){let key:PoseKey=serde_json::from_value(json!({"tick":0,"pose":Pose::default()})).unwrap();assert_eq!(key.ease,visual::Ease::Linear);assert_eq!(visual::Ease::EaseIn.progress(0.5),0.25);assert_eq!(visual::Ease::Step.progress(0.5),0.);let child=Pose{location:[0.,2.,0.],..Pose::default()};let parent=Pose{rotation:[0.,0.,90.],..Pose::default()};let moved=inherited_pose(child,Pose::default(),parent).unwrap();assert!((moved.location[0]+2.).abs()<1e-8&&moved.location[1].abs()<1e-8);}
}

#[cfg(test)]mod multi_light_tests{use super::*;
 #[test]fn legacy_default_and_light_validation(){let mut value=json!(SceneRender::default());value.as_object_mut().unwrap().remove("extra_lights");let mut r:SceneRender=serde_json::from_value(value).unwrap();assert!(r.valid());assert!(r.extra_lights.iter().all(|l|l.strength==0.));r.extra_lights[0]=SceneLight{rotation:[20.,40.,0.],strength:2.,color:[1.,0.2,0.],..SceneLight::default()};assert!(r.valid());assert!((length(r.extra_light_direction(r.extra_lights[0]))-1.).abs()<1e-9);let p=[2.,3.,-4.];let q=r.world_point(r.point(p));assert!(length(sub(q,[p[0],-p[2],p[1]]))<1e-9);r.extra_lights[6].color=[1.1,0.,0.];assert!(!r.valid());}
}

#[cfg(test)] mod parity193_tests{
 use super::*;
 #[test]fn bounded_bezier_and_relative_matrix(){
  let h=[0.25,0.1,0.75,0.9];assert!(valid_bezier(h));assert!(!valid_bezier([0.8,0.,0.2,1.]));
  assert_eq!(bezier_progress(h,0.),0.);assert_eq!(bezier_progress(h,1.),1.);assert!((bezier_progress(h,0.5)-0.5).abs()<1e-8);
  let parent=Pose{location:[2.,3.,4.],rotation:[0.,0.,90.],scale:[2.;3]};let child=Pose{location:[1.,0.,0.],rotation:[0.,0.,30.],scale:[1.;3]};let world=compose_pose(parent,child).unwrap();let recovered=relative_pose(parent,world).unwrap();
  assert!(length(sub(recovered.location,child.location))<1e-8);assert!(length(sub(recovered.rotation,child.rotation))<1e-8);assert!(length(sub(recovered.scale,child.scale))<1e-8);
 }
 #[test]fn view_layer_masks_are_independent_and_undoable(){
  let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  run(&mut e,json!({"op":"add_folder","name":"Scene","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let folder=e.project.nodes[0].id.clone();
  let path=std::env::temp_dir().join(format!("avs-193-layers-{}.avsm",std::process::id()));std::fs::write(&path,br#"{"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[100,120,130]}"#).unwrap();
  run(&mut e,json!({"op":"add_asset","name":"Mesh","kind":"model3d","path":path})).unwrap();let asset=e.project.assets[0].id.clone();run(&mut e,json!({"op":"place","asset":asset,"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();let id=e.project.nodes[1].id.clone();
  let rev=e.revision;run(&mut e,json!({"op":"set_scene_memberships","folder":folder,"ids":[id],"paths":["A/Child","B"],"expected_revision":rev})).unwrap();
  let rev=e.revision;run(&mut e,json!({"op":"set_scene_layer_mask","folder":folder,"paths":["A","B"],"render":false,"expected_revision":rev})).unwrap();assert!(preview::plan(&e.project,0).is_empty());assert_eq!(preview::render_plan(&e.project,0).len(),1);
  let rev=e.revision;run(&mut e,json!({"op":"edit_scene_view_layer","folder":folder,"action":"add","name":"Second","expected_revision":rev})).unwrap();assert_eq!(preview::plan(&e.project,0).len(),1);
  let rev=e.revision;run(&mut e,json!({"op":"set_scene_layer_mask","folder":folder,"paths":["A","B"],"render":true,"expected_revision":rev})).unwrap();assert_eq!(preview::plan(&e.project,0).len(),1);assert!(preview::render_plan(&e.project,0).is_empty());
  let rev=e.revision;run(&mut e,json!({"op":"edit_scene_view_layer","folder":folder,"action":"switch","index":0,"expected_revision":rev})).unwrap();assert!(preview::plan(&e.project,0).is_empty());assert_eq!(preview::render_plan(&e.project,0).len(),1);
  run(&mut e,json!({"op":"undo"})).unwrap();assert!(preview::render_plan(&e.project,0).is_empty());assert_eq!(preview::plan(&e.project,0).len(),1);
  let restored:Project=serde_json::from_value(json!(e.project)).unwrap();restored.validate().unwrap();assert_eq!(restored,e.project);std::fs::remove_file(path).unwrap();
 }
}

#[cfg(test)] mod closure194_tests{
 use super::*;
 #[test]fn registry_and_light_legacy_defaults(){
 let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
 run(&mut e,json!({"op":"add_folder","name":"Scene","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let folder=e.project.nodes[0].id.clone();
 let rev=e.revision;run(&mut e,json!({"op":"edit_scene_collection","folder":folder,"action":"create","path":"Empty/Child","expected_revision":rev})).unwrap();assert_eq!(all_collections(&e.project,&folder).unwrap(),vec!["Empty","Empty/Child"]);
 let rev=e.revision;run(&mut e,json!({"op":"edit_scene_collection","folder":folder,"action":"rename","path":"Empty","next":"Renamed","expected_revision":rev})).unwrap();assert_eq!(all_collections(&e.project,&folder).unwrap(),vec!["Renamed","Renamed/Child"]);
 let rev=e.revision;run(&mut e,json!({"op":"edit_scene_collection","folder":folder,"action":"delete","path":"Renamed","expected_revision":rev})).unwrap();assert!(all_collections(&e.project,&folder).unwrap().is_empty());run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(all_collections(&e.project,&folder).unwrap().len(),2);
 let legacy:SceneLight=serde_json::from_value(json!({"rotation":[0,0,0],"strength":1,"color":[1,1,1]})).unwrap();assert!(legacy.valid());assert_eq!(legacy.kind,LightKind::Directional);let area=SceneLight{kind:LightKind::Area,..legacy};assert!(area.valid());
 }
}

// Scene-owned named camera data; only the active camera is passed to the existing
// render/pick pipeline. Other camera poses are persisted without changing lighting.
const CAMERA_BANK:&str="scene_camera_bank_v1";
#[derive(Clone,Debug,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
struct CameraBank{active:String,cameras:Vec<RenderPreset>}
fn camera_bank(n:&Node)->R<CameraBank>{
 let bank:CameraBank=match n.legacy.get(CAMERA_BANK){Some(v)=>serde_json::from_value(v.clone()).map_err(|_|"invalid camera bank")?,None=>CameraBank{active:"Camera".into(),cameras:vec![RenderPreset{name:"Camera".into(),settings:render_settings(n)}]}};
 let mut names=HashSet::new();require(!bank.cameras.is_empty()&&bank.cameras.len()<=32&&bank.cameras.iter().all(|v|valid_name(&v.name)&&v.settings.valid()&&names.insert(v.name.as_str()))&&names.contains(bank.active.as_str()),"invalid camera bank entries")?;Ok(bank)
}
fn copy_camera(mut target:SceneRender,source:SceneRender)->SceneRender{target.location=source.location;target.rotation=source.rotation;target.perspective=source.perspective;target.fov=source.fov;target.ortho_scale=source.ortho_scale;target.near=source.near;target.far=source.far;target}
pub(crate) fn edit_camera_bank(p:&mut Project,folder:&str,name:String,action:&str,new_name:Option<String>,settings:Option<SceneRender>)->R<()>{
 p.editable(folder)?;let n=p.node(folder)?;require(n.folder()&&valid_name(&name),"invalid camera target")?;
 let mut bank=camera_bank(n)?;let current=render_settings(n);let active=bank.cameras.iter().position(|v|v.name==bank.active).ok_or("active camera missing")?;bank.cameras[active].settings=current;
 let index=bank.cameras.iter().position(|v|v.name==name);let mut next=current;
 match action{
  "add"=>{require(index.is_none()&&bank.cameras.len()<32,"camera name or limit")?;let mut created=current;created.location=n.legacy.get(CURSOR_KEY).and_then(|v|serde_json::from_value(v.clone()).ok()).unwrap_or([0.;3]);bank.cameras.push(RenderPreset{name,settings:created});},
  "update"=>{let i=index.ok_or("unknown camera")?;let value=settings.ok_or("camera settings missing")?;require(value.valid(),"invalid camera settings")?;bank.cameras[i].settings=copy_camera(current,value);if bank.active==name{next=copy_camera(current,value);}},
  "activate"=>{let i=index.ok_or("unknown camera")?;next=copy_camera(current,bank.cameras[i].settings);bank.active=name;},
  "rename"=>{let i=index.ok_or("unknown camera")?;let new=new_name.ok_or("missing camera name")?;require(valid_name(&new)&&!bank.cameras.iter().any(|v|v.name==new),"invalid/duplicate camera name")?;bank.cameras[i].name=new.clone();if bank.active==name{bank.active=new;}},
  "delete"=>{require(bank.cameras.len()>1,"at least one camera required")?;let i=index.ok_or("unknown camera")?;bank.cameras.remove(i);if bank.active==name{bank.active=bank.cameras[0].name.clone();next=copy_camera(current,bank.cameras[0].settings);}},
  _=>return Err("unknown camera bank operation".into()),
 }
 set_render(p,folder,next)?;let n=p.nodes.iter_mut().find(|n|n.id==folder).unwrap();n.legacy[CAMERA_BANK]=json!(bank);Ok(())
}
#[cfg(test)]mod camera_bank_tests{
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn camera_switch_preserves_lighting_and_undo(){
  let mut e=Engine::default();run(&mut e,json!({"op":"add_folder","name":"Scene","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let folder=e.project.nodes[0].id.clone();
  let command=|e:&mut Engine,name:&str,action:&str|{let rev=e.revision;run(e,json!({"op":"edit_scene_camera","folder":folder,"name":name,"action":action,"expected_revision":rev}))};
  command(&mut e,"Camera.001","add").unwrap();command(&mut e,"Camera.001","activate").unwrap();let mut settings=render_settings(&e.project.nodes[0]);settings.location=[1.,2.,3.];settings.ambient=0.7;let rev=e.revision;run(&mut e,json!({"op":"set_scene_render","folder":folder,"settings":settings,"expected_revision":rev})).unwrap();let before=e.project.clone();
  command(&mut e,"Camera","activate").unwrap();let got=render_settings(&e.project.nodes[0]);assert_eq!(got.location,SceneRender::default().location);assert_eq!(got.ambient,0.7);run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);command(&mut e,"Camera","activate").unwrap();command(&mut e,"Camera.001","activate").unwrap();assert_eq!(render_settings(&e.project.nodes[0]).location,[1.,2.,3.]);let mut other=render_settings(&e.project.nodes[0]);other.location=[5.,6.,7.];let rev=e.revision;run(&mut e,json!({"op":"edit_scene_camera","folder":folder,"name":"Camera","action":"update","settings":other,"expected_revision":rev})).unwrap();assert_eq!(render_settings(&e.project.nodes[0]).location,[1.,2.,3.]);command(&mut e,"Camera","activate").unwrap();assert_eq!(render_settings(&e.project.nodes[0]).location,[5.,6.,7.]);assert!(command(&mut e,"Camera.001","add").is_err());command(&mut e,"Camera","delete").unwrap();assert!(command(&mut e,"Camera.001","delete").is_err());assert!(e.project.validate().is_ok());
 }
}

#[cfg(test)] mod scene_output331_tests {
 use super::*;
 #[test] fn output_rounding_and_project_transaction(){
  let mut e=Engine::default();
  let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  run(&mut e,json!({"op":"add_folder","name":"Scene","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();
  let folder=e.project.nodes[0].id.clone();let before=e.project.clone();let rev=e.revision;
  assert_eq!(output_settings(&e.project.nodes[0]).unwrap(),SceneOutput::default());
  let output=SceneOutput{width:1080,height:1920,percentage:100};
  assert_eq!(output.dimensions(false),(1080,1920));assert_eq!(output.dimensions(true),(540,960));
  let invalid=SceneOutput{width:1921,..output};
  assert!(run(&mut e,json!({"op":"set_scene_output","folder":folder,"settings":invalid,"expected_revision":rev})).is_err());assert_eq!(e.project,before);
  run(&mut e,json!({"op":"set_scene_output","folder":folder,"settings":output,"expected_revision":rev})).unwrap();
  assert_eq!(output_settings(&e.project.nodes[0]).unwrap(),output);assert_eq!(e.project.assets,before.assets);
  assert_eq!(render_settings(&e.project.nodes[0]),render_settings(&before.nodes[0]));
  assert!(run(&mut e,json!({"op":"set_scene_output","folder":folder,"settings":output,"expected_revision":rev})).is_err());
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(output_settings(&e.project.nodes[0]).unwrap(),SceneOutput::default());
  run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(output_settings(&e.project.nodes[0]).unwrap(),output);
 }
}
