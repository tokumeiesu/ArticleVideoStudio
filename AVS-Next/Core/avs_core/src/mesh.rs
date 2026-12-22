//! Bounded editable indexed triangle mesh. GPU geometry payload and independent CPU reference.
use serde::Deserialize;
use crate::mesh_environment::{self,Environment};
use serde_json::{json,Value};
use std::{fs::File,io::Read,path::Path};
pub const WIDTH:u32=960;
pub const HEIGHT:u32=540;
const LIMIT:u64=16*1024*1024;
const MAX_TEXTURE_PIXELS:u64=2*1024*1024;
const MAX_VERTICES:usize=4096;
const MAX_FACES:usize=8192;
type V=[f64;3];
const CAMERA_DISTANCE:f64=16.; // all allowed vertices lie inside radius sqrt(3)*6 < 16
#[derive(Clone,Copy,Deserialize)]
#[serde(deny_unknown_fields,rename_all="camelCase")]
struct RenderSettings{perspective:bool,pitch:f64,yaw:f64,light_yaw:f64,light_pitch:f64,ambient:f64,#[serde(default)] specular:f64,#[serde(default="default_roughness")] roughness:f64,#[serde(default)] emission:f64,#[serde(default)] unlit:bool,#[serde(default)] pbr:bool,#[serde(default)] metallic:f64,#[serde(default="default_occlusion")] occlusion:f64,#[serde(default="default_occlusion")] opacity:f64,#[serde(default="default_ior")] ior:f64,#[serde(default)] transmission:f64,#[serde(default="default_environment_strength")] environment_strength:f64,#[serde(default)] environment_yaw:f64,#[serde(default)] shadow_strength:f64,#[serde(default="default_shadow_bias")] shadow_bias:f64,#[serde(default)] exposure:f64,#[serde(default)] tone_map:u8,#[serde(default)] environment_background:bool}
fn default_shadow_bias()->f64{0.08}
fn default_environment_strength()->f64{1.}
fn default_roughness()->f64{0.5}
fn default_occlusion()->f64{1.}
fn default_ior()->f64{1.5}
impl Default for RenderSettings{fn default()->Self{Self{perspective:false,pitch:0.,yaw:0.,light_yaw:-24.22774531795417,light_pitch:28.685402014118925,ambient:0.25,specular:0.,roughness:0.5,emission:0.,unlit:false,pbr:false,metallic:0.,occlusion:1.,opacity:1.,ior:1.5,transmission:0.,environment_strength:1.,environment_yaw:0.,shadow_strength:0.,shadow_bias:0.08,exposure:0.,tone_map:0,environment_background:false}}}
impl RenderSettings{
 fn valid(self)->bool{(-8.0..=8.0).contains(&self.exposure)&&self.tone_map<=2&&[self.pitch,self.yaw,self.light_yaw,self.environment_yaw].iter().all(|v|(-180.0..=180.0).contains(v))&&(-90.0..=90.0).contains(&self.light_pitch)&&(0.005..=0.5).contains(&self.shadow_bias)&&(0.0..=1.0).contains(&self.shadow_strength)&&(0.0..=4.0).contains(&self.environment_strength)&&(1.0..=2.5).contains(&self.ior)&&[self.opacity,self.transmission,self.ambient,self.specular,self.roughness,self.emission,self.metallic,self.occlusion].iter().all(|v|(0.0..=1.0).contains(v))}
 fn shade(self,n:V,length:f64,rgb:[u8;3])->[u8;3]{
  self.shade_visible(n,length,rgb,1.)
 }
 fn shade_visible(self,n:V,length:f64,rgb:[u8;3],visibility:f64)->[u8;3]{
  if self.unlit{return rgb}
  if self.pbr{return pbr_shade_visible(self,n.map(|x|x/length),rgb.map(|x|srgb_linear(x as f64/255.)),None,visibility)}
  let light=self.light();let diffuse=(dot(n,light)/length).clamp(0.,1.);
  let intensity=self.ambient+(1.-self.ambient)*diffuse*visibility;
  // Camera-relative Blinn-Phong approximation; no PBR or actual light emission.
  let half=[light[0],light[1],light[2]+1.];let half_len=dot(half,half).sqrt();
  let shine=if self.specular>0.&&diffuse>0.&&half_len>1e-6{self.specular*(dot(n,half)/(length*half_len)).clamp(0.,1.).powf(128.-124.*self.roughness)}else{0.};
  rgb.map(|x|(x as f64*(intensity+self.emission)+255.*shine*visibility).clamp(0.,255.).round() as u8)
 }
 fn camera(self,p:V)->V{let(s,c)=self.yaw.to_radians().sin_cos();let x=c*p[0]+s*p[2];let z=-s*p[0]+c*p[2];let(s,c)=self.pitch.to_radians().sin_cos();[x,c*p[1]-s*z,s*p[1]+c*z]}
 fn light(self)->V{let default=Self::default();if self.light_yaw==default.light_yaw&&self.light_pitch==default.light_pitch{return [-0.36,0.48,0.8]}let(s,c)=self.light_yaw.to_radians().sin_cos();let(sp,cp)=self.light_pitch.to_radians().sin_cos();[s*cp,sp,c*cp]}
 fn project(self,v:V)->V{let inv=1.0/(CAMERA_DISTANCE-v[2]);let factor=if self.perspective{CAMERA_DISTANCE*inv}else{1.};[WIDTH as f64/2.+v[0]*92.*factor,HEIGHT as f64/2.-v[1]*92.*factor,if self.perspective{inv}else{v[2]}]}
}
// Direct-light metallic/roughness GGX. AO attenuates ambient only (not direct light).
fn srgb_linear(x:f64)->f64{if x<=0.04045{x/12.92}else{((x+0.055)/1.055).powf(2.4)}}
fn linear_srgb(x:f64)->f64{let x=x.clamp(0.,1.);if x<=0.0031308{12.92*x}else{1.055*x.powf(1./2.4)-0.055}}
// Scene-linear exposure followed by optional display compression. Legacy mode is unchanged at EV 0.
fn tone_display(x:f64,r:RenderSettings)->f64{let x=x.max(0.)*2f64.powf(r.exposure);let mapped=match r.tone_map{1=>x/(1.+x),2=>(x*(2.51*x+0.03))/(x*(2.43*x+0.59)+0.14),_=>x};linear_srgb(mapped)}
fn background_ray(x:f64,y:f64)->V{unit([(x-WIDTH as f64/2.)/(92.*CAMERA_DISTANCE),(HEIGHT as f64/2.-y)/(92.*CAMERA_DISTANCE),-1.],[0.,0.,-1.])}
fn background_color(atlas:&[u8],r:RenderSettings,x:f64,y:f64)->[u8;4]{let c=mesh_environment::sample(atlas,background_ray(x,y),0.,r.yaw.to_radians(),r.pitch.to_radians(),r.environment_yaw.to_radians());[(255.*tone_display(c[0],r)).round() as u8,(255.*tone_display(c[1],r)).round() as u8,(255.*tone_display(c[2],r)).round() as u8,255]}
fn pbr_shade(r:RenderSettings,n:V,base:V)->[u8;3]{pbr_shade_environment(r,n,base,None)}
fn pbr_shade_environment(r:RenderSettings,n:V,base:V,environment:Option<&[u8]>)->[u8;3]{pbr_shade_visible(r,n,base,environment,1.)}
fn pbr_shade_visible(r:RenderSettings,n:V,base:V,environment:Option<&[u8]>,visibility:f64)->[u8;3]{
 let l=r.light();let v=[0.,0.,1.];let nl=dot(n,l).max(0.);let nv=dot(n,v).max(0.);
 let h=unit([l[0],l[1],l[2]+1.],v);let nh=dot(n,h).clamp(0.,1.);let vh=dot(v,h).clamp(0.,1.);
 let a=r.roughness.max(0.045).powi(2);let a2=a*a;let d=a2/(std::f64::consts::PI*((1.-nh*nh)+nh*nh*a2).powi(2)).max(1e-12);
 let k=(r.roughness.max(0.045)+1.).powi(2)/8.;let g=|x:f64|x/(x*(1.-k)+k);let vis=g(nl)*g(nv)/(4.*nl*nv).max(1e-6);
 let env=environment.map(|atlas|{let(yaw,pitch,world)=(r.yaw.to_radians(),r.pitch.to_radians(),r.environment_yaw.to_radians());let reflection=[2.*n[2]*n[0],2.*n[2]*n[1],2.*n[2]*n[2]-1.];(mesh_environment::diffuse(atlas,n,yaw,pitch,world),mesh_environment::specular(atlas,reflection,r.roughness,yaw,pitch,world),mesh_environment::brdf(atlas,nv,r.roughness))});
 let transmitted=environment.and_then(|atlas|{if r.transmission==0.||r.environment_strength==0.{return None}let front=n[2]>=0.;let normal=if front{n}else{n.map(|x|-x)};let eta=if front{1./r.ior}else{r.ior};let cos=normal[2];let k=1.-eta*eta*(1.-cos*cos);if k<0.{return None}let dir=std::array::from_fn(|i| -eta*v[i]+(eta*cos-k.sqrt())*normal[i]);Some(mesh_environment::sample(atlas,dir,r.roughness*7.,r.yaw.to_radians(),r.pitch.to_radians(),r.environment_yaw.to_radians()))});
 std::array::from_fn(|i|{let c=base[i];let f0=((r.ior-1.)/(r.ior+1.)).powi(2)*(1.-r.metallic)+c*r.metallic;let f=f0+(1.-f0)*(1.-vh).powi(5);let direct=if nl>0.&&nv>0.{((1.-f)*(1.-r.metallic)*c/std::f64::consts::PI+d*vis*f)*nl*(1.-r.ambient)*std::f64::consts::PI}else{0.};let indirect=if let Some((diffuse,reflected,ab))=env{let fenv=(f0*ab[0]+ab[1]).clamp(0.,1.);r.ambient*r.occlusion*r.environment_strength*(diffuse[i]*(1.-fenv)*c*(1.-r.metallic)+if nv>0.{reflected[i]*fenv}else{0.})}else{r.ambient*r.occlusion*c*(1.-r.metallic)};let surface=direct*visibility+indirect;let mix=transmitted.map_or(surface,|t|{let weight=r.transmission*(1.-r.metallic)*(1.-f0);surface*(1.-weight)+t[i]*c*r.environment_strength*weight});(255.*tone_display(mix+c*r.emission,r)).round() as u8})
}

#[derive(Clone,Copy,Deserialize)]
#[serde(rename_all="snake_case")]
enum Primitive{Cube,Pyramid,Cylinder,Sphere}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Material {#[serde(default)] name:Option<String>,#[serde(default,deserialize_with="crate::mesh_shader_graph::read")] shader_graph:Option<crate::mesh_shader_graph::Graph>,rgb:[u8;3],specular:f64,roughness:f64,emission:f64,unlit:bool,#[serde(default)] pbr:bool,#[serde(default)] metallic:f64,#[serde(default="default_occlusion")] occlusion:f64,#[serde(default="default_occlusion")] opacity:f64,#[serde(default="default_ior")] ior:f64,#[serde(default)] transmission:f64,#[serde(default,deserialize_with="read_texture")] texture:Option<Texture>,#[serde(default,deserialize_with="read_texture")] orm_map:Option<Texture>,#[serde(default,deserialize_with="read_texture")] normal_map:Option<Texture>,#[serde(default="default_normal_strength")] normal_strength:f64}
impl Material {
 fn valid(&self)->bool{self.name.as_ref().is_none_or(|n|!n.is_empty()&&n.len()<=128&&n.trim()==n&&!n.chars().any(char::is_control))&&self.shader_graph.as_ref().is_none_or(|g|g.valid())&&(1.0..=2.5).contains(&self.ior)&&[self.opacity,self.transmission,self.specular,self.roughness,self.emission,self.metallic,self.occlusion].iter().all(|v|(0.0..=1.0).contains(v))}
 fn apply(&self,mut r:RenderSettings)->RenderSettings{r.specular=self.specular;r.roughness=self.roughness;r.emission=self.emission;r.unlit=self.unlit;r.pbr=self.pbr;r.metallic=self.metallic;r.occlusion=self.occlusion;r.opacity=self.opacity;r.ior=self.ior;r.transmission=self.transmission;r}
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Palette{slots:Vec<Material>,faces:Vec<usize>}
fn read_palette<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Palette>,D::Error>{Palette::deserialize(d).map(Some)}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Document{#[serde(default,deserialize_with="read_sculpt_mask898")] sculpt_mask898:Option<Vec<f64>>,#[serde(default)] action_nla868:Option<ImportedNlaStack869>,#[serde(default)] gltf_actions867:Option<Value>,#[serde(default)] shape_keys852:Option<Vec<ShapeKey852>>,#[serde(default,deserialize_with="read_skin")] skin:Option<Skin>,#[serde(default,deserialize_with="read_armature")] armature:Option<Vec<RestJoint>>,#[serde(default,deserialize_with="read_uv_seams")] uv_seams:Option<Vec<[usize;2]>>,#[serde(default,deserialize_with="read_curve_recipe")] curve_recipe:Option<Vec<CurveSpec>>,#[serde(default,deserialize_with="read_mesh_weights")] mesh_weights:Option<MeshWeights>,#[serde(default,deserialize_with="read_logical_faces")] logical_faces:Option<Vec<Vec<usize>>>,#[serde(default,deserialize_with="read_modifiers")] modifiers:Vec<Modifier>,#[serde(default,deserialize_with="read_displacement")] displacement:Option<Displacement>,#[serde(default,deserialize_with="crate::mesh_shader_graph::read")] shader_graph:Option<crate::mesh_shader_graph::Graph>,schema:u32,primitive:Primitive,rotation:V,scale:V,rgb:[u8;3],#[serde(default)] vertices:Option<Vec<V>>,#[serde(default)] faces:Option<Vec<[usize;3]>>,#[serde(default,deserialize_with="read_render")] render:Option<RenderSettings>,#[serde(default,deserialize_with="read_palette")] palette:Option<Palette>,#[serde(default)] smooth_angle:f64,#[serde(default,deserialize_with="read_uv")] uv:Option<Vec<[f64;2]>>,#[serde(default,deserialize_with="read_texture")] texture:Option<Texture>,#[serde(default,deserialize_with="read_texture")] normal_map:Option<Texture>,#[serde(default="default_normal_strength")] normal_strength:f64,#[serde(default,deserialize_with="read_texture")] orm_map:Option<Texture>,#[serde(default,deserialize_with="read_environment")] environment:Option<Environment>}
// The mask follows base vertex IDs; it is editing metadata, never a render input.
fn read_sculpt_mask898<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Vec<f64>>,D::Error>{Vec::<f64>::deserialize(d).map(Some)}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct ShapeKey852{name:String,value:f64,muted:bool,deltas:Vec<V>,#[serde(default)] animation853:Vec<ShapeFrame853>}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct ShapeFrame853{us:u64,value:f64,ease:ShapeEase853}
#[derive(Clone,Copy)]
#[derive(Deserialize)]
#[serde(rename_all="snake_case")]
enum ShapeEase853{Linear,Constant,Smooth}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct ImportedNla868{index:usize,name:String,start_us:u64,end_us:u64,offset_us:u64,weight:u8,#[serde(default)] fade_in_us:u64,#[serde(default)] fade_out_us:u64,bones:Vec<OverlayBone868>,shapes:Vec<OverlayShape868>}
#[derive(Deserialize)]
#[serde(untagged)]
enum ImportedNlaStack869{Single(ImportedNla868),Stack(Vec<ImportedNla868>)}
impl ImportedNlaStack869{
 fn strips(&self)->&[ImportedNla868]{match self{Self::Single(s)=>std::slice::from_ref(s),Self::Stack(s)=>s}}
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct OverlayBone868{joint:u32,mask:u8,keys:Vec<BoneKey857>}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct OverlayShape868{name:String,keys:Vec<ShapeFrame853>}
impl ImportedNla868{
 fn end(&self)->u64{self.offset_us.saturating_add(self.end_us.saturating_sub(self.start_us))}
 fn sample(&self,us:u64)->Option<(u64,f64)>{
  if self.weight==0||us<self.offset_us||us>=self.end(){None}
  else {
    let fade_in=if self.fade_in_us==0{1.}else{((us-self.offset_us)as f64/self.fade_in_us as f64).min(1.)};
    let fade_out=if self.fade_out_us==0{1.}else{((self.end()-us)as f64/self.fade_out_us as f64).min(1.)};
    Some((self.start_us+us-self.offset_us,fade_in.min(fade_out)*self.weight as f64/100.))
  }
 }
}
fn shape_sample868(keys:&[ShapeFrame853],fallback:f64,us:u64)->f64{
  if keys.is_empty(){return fallback}
  let i=keys.partition_point(|f|f.us<=us);
  if i==0{return keys[0].value}
  let a=&keys[i-1];if i==keys.len(){return a.value}
  let b=&keys[i];let t=(us-a.us)as f64/(b.us-a.us)as f64;
  let x=match a.ease{ShapeEase853::Linear=>t,ShapeEase853::Constant=>0.,ShapeEase853::Smooth=>t*t*(3.-2.*t)};
  a.value+(b.value-a.value)*x
 }
impl ShapeKey852{
 fn value_at(&self,us:u64)->f64{shape_sample868(&self.animation853,self.value,us)}
 fn valid_animation(&self)->bool{
  self.animation853.len()<=256&&self.animation853.iter().all(|k|k.us<=86_400_000_000&&(0.0..=1.0).contains(&k.value))&&self.animation853.windows(2).all(|w|w[0].us<w[1].us)
 }
}
pub(crate) fn shape_time853(time:Option<[u64;2]>)->Option<u64>{
 let [tick,rate]=time?;if rate==0 {return None}
 Some(((u128::from(tick)*1_000_000+u128::from(rate)/2)/u128::from(rate)).min(u128::from(u64::MAX))as u64)
}
// Rest joint graph, independent of skin and pose.
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct RestJoint{id:u32,#[serde(deserialize_with="read_joint_parent")] parent:Option<u32>,name:String,local:V}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Skin{weights:Vec<Vec<(u32,f64)>>,pose:Vec<(u32,f64,f64,f64)>,#[serde(default)] animation857:Vec<BoneTrack857>,#[serde(default)] trs858:Vec<(u32,BoneTrs858)>,#[serde(default,deserialize_with="read_strip859")] strip859:Option<BoneStrip859>,#[serde(default)] layers860:Vec<BoneLayer860>}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct BoneTrack857{joint:u32,keys:Vec<BoneKey857>}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct BoneKey857{us:u64,rotation:V,ease:ShapeEase853,#[serde(default)] trs858:BoneTrs858}
#[derive(Clone,Copy,Deserialize)]
#[serde(deny_unknown_fields)]
struct BoneTrs858{location:V,scale:V}
impl Default for BoneTrs858{fn default()->Self{Self{location:[0.;3],scale:[1.;3]}}}
impl BoneTrs858{
 fn valid(&self)->bool{self.location.iter().all(|x|(-2.0..=2.0).contains(x))&&self.scale.iter().all(|x|(0.25..=2.0).contains(x))}
 fn identity(&self)->bool{self.location==[0.;3]&&self.scale==[1.;3]}
 fn mix(self,b:Self,f:f64)->Self{let mix=|a:V,b:V|std::array::from_fn(|i|a[i]+(b[i]-a[i])*f);Self{location:mix(self.location,b.location),scale:mix(self.scale,b.scale)}}
}
impl BoneTrack857{
 fn at(&self,us:u64)->(V,BoneTrs858){bone_sample868(&self.keys,us)}
}
fn bone_sample868(keys:&[BoneKey857],us:u64)->(V,BoneTrs858){
  let i=keys.partition_point(|k|k.us<=us);
  if i==0{return (keys[0].rotation,keys[0].trs858)}
  let a=&keys[i-1];if i==keys.len(){return (a.rotation,a.trs858)}
  let b=&keys[i];let t=(us-a.us)as f64/(b.us-a.us)as f64;
  let f=match a.ease{ShapeEase853::Linear=>t,ShapeEase853::Constant=>0.,ShapeEase853::Smooth=>t*t*(3.-2.*t)};
  (std::array::from_fn(|i|a.rotation[i]+(b.rotation[i]-a.rotation[i])*f),a.trs858.mix(b.trs858,f))
 }

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct BoneStrip859{name:String,start_us:u64,end_us:u64,offset_us:u64,repeat:u64,speed:u64,reverse:bool}
fn read_strip859<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<BoneStrip859>,D::Error>{BoneStrip859::deserialize(d).map(Some)}
impl BoneStrip859{
 fn duration_us(&self)->u64{((self.end_us-self.start_us)*self.repeat*100).div_ceil(self.speed)}
 fn valid(&self,tracks:&[BoneTrack857])->bool{
  let range=tracks.iter().flat_map(|t|t.keys.iter().map(|k|k.us));
  let min=range.clone().min().unwrap_or(u64::MAX);
  let max=range.max().unwrap_or(0);
  !self.name.is_empty()&&self.name.trim()==self.name&&self.name.chars().count()<=80&&min<=self.start_us&&self.start_us<self.end_us&&self.end_us<=max&&self.end_us<=86_400_000_000&&self.offset_us<=86_400_000_000&&(1..=16).contains(&self.repeat)&&(25..=400).contains(&self.speed)
 }
 fn time(&self,us:u64)->u64{
  let span=self.end_us-self.start_us;
  if us<=self.offset_us{return if self.reverse{self.end_us}else{self.start_us}}
  let local=us-self.offset_us;
  let duration=(span*self.repeat*100).div_ceil(self.speed);
  if local>=duration{return if self.reverse{self.start_us}else{self.end_us}}
  let step=(local*self.speed/100)%span;
  if self.reverse{self.end_us-step}else{self.start_us+step}
 }
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct BoneLayer860{strip:BoneStrip859,tracks:Vec<BoneTrack857>,fade_in_us:u64,fade_out_us:u64,influence:u64,muted:bool}
impl BoneLayer860{
 fn strength(&self,us:u64)->f64{
  let Some(t)=us.checked_sub(self.strip.offset_us) else{return 0.};
  let d=((self.strip.end_us-self.strip.start_us)*self.strip.repeat*100).div_ceil(self.strip.speed);
  if self.muted||t>d{return 0.}
  let i=if self.fade_in_us==0{1.}else{(t as f64/self.fade_in_us as f64).min(1.)};
  let o=if self.fade_out_us==0{1.}else{((d-t) as f64/self.fade_out_us as f64).min(1.)};
  i.min(o)*self.influence as f64/100.
 }
}
fn valid_bone_tracks860(tracks:&[BoneTrack857],ids:&std::collections::BTreeMap<u32,&RestJoint>)->bool{
 let mut tracked=std::collections::BTreeSet::new();
 tracks.len()<=ids.len()&&tracks.iter().all(|t|ids.contains_key(&t.joint)&&tracked.insert(t.joint)&&(1..=256).contains(&t.keys.len())&&t.keys.iter().all(|k|k.us<=86_400_000_000&&k.trs858.valid()&&k.rotation.iter().all(|a|(-360.0..=360.0).contains(a)))&&t.keys.windows(2).all(|w|w[0].us<w[1].us))
}
fn sample_bone_layers860(s:&mut Skin,us:u64,overlay:Option<&ImportedNlaStack869>){
 use std::collections::BTreeMap;
 let mut pose:BTreeMap<_,_>=s.pose.iter().map(|&(id,x,y,z)|(id,[x,y,z])).collect();
 let mut extra:BTreeMap<_,_>=s.trs858.iter().copied().collect();
 let mut apply=|tracks:&[BoneTrack857],time:u64,k:f64|{
  if k<=0.{return}
  for track in tracks{
   let (rot,t)=track.at(time);
   let id=track.joint;
   if k==1.{pose.insert(id,rot);extra.insert(id,t);}
   else{
    let a=pose.get(&id).copied().unwrap_or([0.;3]);
    pose.insert(id,std::array::from_fn(|i|a[i]+(rot[i]-a[i])*k));
    let a=extra.get(&id).copied().unwrap_or_default();extra.insert(id,a.mix(t,k));
   }
  }
 };
 if s.layers860.is_empty(){apply(&s.animation857,s.strip859.as_ref().map_or(us,|t|t.time(us)),1.);}
 else{for l in &s.layers860{apply(&l.tracks,l.strip.time(us),l.strength(us));}}
 for (strip,(at,weight)) in overlay.into_iter().flat_map(|s|s.strips().iter()).filter_map(|s|s.sample(us).map(|x|(s,x))){
  if weight<=0.{continue;}
  for track in &strip.bones {
   let (rot,t)=bone_sample868(&track.keys,at);
   let id=track.joint;
   if track.mask&1!=0{let a=pose.get(&id).copied().unwrap_or([0.;3]);pose.insert(id,std::array::from_fn(|i|a[i]+(rot[i]-a[i])*weight));}
   if track.mask&6!=0{let a=extra.get(&id).copied().unwrap_or_default();let mixed=a.mix(t,weight);
      extra.insert(id,BoneTrs858{location:if track.mask&2!=0{mixed.location}else{a.location},scale:if track.mask&4!=0{mixed.scale}else{a.scale}});}
  }
 }
 s.pose=pose.into_iter().map(|(id,[x,y,z])|(id,x,y,z)).collect();
 s.trs858=extra.into_iter().collect();
}
fn read_skin<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Skin>,D::Error>{Skin::deserialize(d).map(Some)}
fn skin_rotate(v:V,a:V)->V{
 let [x,y,z]=a.map(f64::to_radians);let (sx,cx)=x.sin_cos();let (sy,cy)=y.sin_cos();let (sz,cz)=z.sin_cos();
 let u=v[0]*cz-v[1]*sz;let w=v[0]*sz+v[1]*cz;let q=w*cx-v[2]*sx;let r=w*sx+v[2]*cx;[u*cy+r*sy,q,-u*sy+r*cy]
}
fn skin_apply(b:[V;3],v:V)->V{std::array::from_fn(|k|b[0][k]*v[0]+b[1][k]*v[1]+b[2][k]*v[2])}
fn evaluate_skin(d:&Document,shaped:Option<EvaluatedGeometry>)->Result<Option<EvaluatedGeometry>,String>{
 use std::collections::{BTreeMap,BTreeSet};
 let Some(s)=&d.skin else{return Ok(None)};
 let rig=d.armature.as_ref().ok_or("AVSM skin requires armature")?;validate_armature(rig)?;
 if d.displacement.is_some()||d.curve_recipe.is_some(){return Err("AVSM skin incompatible with image displacement or curve".into())}
 let EvaluatedGeometry{v,f,uv,slots}=match shaped{
  Some(g)=>g,
  None=>{
   let (v,f)=match (&d.vertices,&d.faces){(Some(v),Some(f))=>(v.clone(),f.clone()),_=>geometry(d.primitive)};
   let slots=d.palette.as_ref().map_or_else(||vec![0;f.len()],|p|p.faces.clone());
   EvaluatedGeometry{v,f,uv:d.uv.clone(),slots}
  }
 };
 let ids:BTreeMap<_,_>=rig.iter().map(|j|(j.id,j)).collect();
 if s.weights.len()!=v.len()||s.pose.len()>rig.len(){return Err("AVSM skin count".into())}
 for row in &s.weights{let mut seen=BTreeSet::new();if !(1..=4).contains(&row.len())||row.iter().any(|&(id,w)|!ids.contains_key(&id)||!seen.insert(id)||!w.is_finite()||w<=0.||w>1.)||(row.iter().map(|x|x.1).sum::<f64>()-1.).abs()>1e-5{return Err("AVSM skin weights invalid".into())}}
 let mut angles=BTreeMap::new();for &(id,x,y,z) in &s.pose{let a=[x,y,z];if !ids.contains_key(&id)||a.iter().any(|x|!x.is_finite()||x.abs()>360.)||angles.insert(id,a).is_some(){return Err("AVSM skin pose invalid".into())}}
 if !valid_bone_tracks860(&s.animation857,&ids){return Err("AVSM bone animation invalid".into())}
 if s.strip859.as_ref().is_some_and(|t|!t.valid(&s.animation857)){return Err("AVSM action strip invalid".into())}
 let mut count=0usize;
 if s.layers860.len()>8||s.layers860.iter().any(|l|{
  count+=l.tracks.iter().map(|t|t.keys.len()).sum::<usize>();
  if count>8192||!valid_bone_tracks860(&l.tracks,&ids)||!l.strip.valid(&l.tracks)||l.influence>100{return true}
  let duration=((l.strip.end_us-l.strip.start_us)*l.strip.repeat*100).div_ceil(l.strip.speed);
  l.fade_in_us>duration||l.fade_out_us>duration
 }){return Err("AVSM action stack invalid".into())}
 let mut trs=BTreeMap::new();
 if s.trs858.len()>rig.len()||s.trs858.iter().any(|&(id,t)|!ids.contains_key(&id)||!t.valid()||trs.insert(id,t).is_some()){return Err("AVSM bone transform invalid".into())}
 type Frame=(V,V,[V;3]); // rest position, posed position, posed basis columns
 fn visit(id:u32,ids:&BTreeMap<u32,&RestJoint>,angles:&BTreeMap<u32,V>,trs:&BTreeMap<u32,BoneTrs858>,out:&mut BTreeMap<u32,Frame>)->Frame{
  if let Some(p)=out.get(&id){return *p}let j=ids[&id];let a=angles.get(&id).copied().unwrap_or([0.;3]);let t=trs.get(&id).copied().unwrap_or_default();let pivot=std::array::from_fn(|i|j.local[i]+t.location[i]);let basis:[V;3]=std::array::from_fn(|k|skin_rotate(std::array::from_fn(|i|if i==k{t.scale[k]}else{0.}),a));
  let frame=if let Some(parent)=j.parent{let (rest,pos,b)=visit(parent,ids,angles,trs,out);let q=skin_apply(b,pivot);(std::array::from_fn(|i|rest[i]+j.local[i]),std::array::from_fn(|i|pos[i]+q[i]),basis.map(|x|skin_apply(b,x)))}else{(j.local,pivot,basis)};out.insert(id,frame);frame
 }
 let mut frames=BTreeMap::new();for j in rig{visit(j.id,&ids,&angles,&trs,&mut frames);}
 if angles.values().all(|a|a.iter().all(|x|*x==0.))&&trs.values().all(BoneTrs858::identity){return Ok(Some(EvaluatedGeometry{v,f,uv,slots}))}
 let mut points=Vec::with_capacity(v.len());for (p,row) in v.iter().zip(&s.weights){let mut sum=[0.;3];for &(id,w) in row{let (rest,pos,b)=frames[&id];let q=sub(*p,rest);for k in 0..3{sum[k]+=w*(pos[k]+b[0][k]*q[0]+b[1][k]*q[1]+b[2][k]*q[2]);}}if sum.iter().any(|x|!(-4.0..=4.0).contains(x)){return Err("AVSM skin vertex bounds".into())}points.push(sum);}
 for &[a,b,c] in &f{let n=cross(sub(points[b],points[a]),sub(points[c],points[a]));if dot(n,n)<=1e-12{return Err("AVSM skin degenerate triangle".into())}}
 Ok(Some(EvaluatedGeometry{v:points,f,uv,slots}))
}
fn read_joint_parent<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<u32>,D::Error>{Option::<u32>::deserialize(d)}
fn read_armature<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Vec<RestJoint>>,D::Error>{Vec::<RestJoint>::deserialize(d).map(Some)}
fn validate_armature(joints:&[RestJoint])->Result<(),String>{
 use std::collections::{BTreeMap,BTreeSet};
 fn bounded(p:V)->bool{p.iter().all(|x|(-4.0..=4.0).contains(x))}
 if !(1..=128).contains(&joints.len()){return Err("AVSM armature count".into())}
 let mut ids=BTreeMap::new();
 for j in joints{if j.id==0||j.id>2147483647||ids.insert(j.id,j).is_some()||j.name.trim().is_empty()||j.name.trim()!=j.name||j.name.chars().count()>80||!bounded(j.local){return Err("AVSM armature joint invalid".into())}}
 fn visit(id:u32,chain:usize,ids:&BTreeMap<u32,&RestJoint>,world:&mut BTreeMap<u32,(V,usize)>,active:&mut BTreeSet<u32>)->Result<(V,usize),String>{
  if chain>32{return Err("AVSM armature depth".into())}if let Some(p)=world.get(&id){return Ok(*p)}
  let j=ids.get(&id).ok_or("AVSM armature missing parent")?;if !active.insert(id){return Err("AVSM armature cycle".into())}
  let (mut p,mut depth)=(j.local,1);if let Some(parent)=j.parent{if dot(p,p)<1e-10{return Err("AVSM armature zero bone".into())}let (base,d)=visit(parent,chain+1,ids,world,active)?;p=std::array::from_fn(|i|base[i]+p[i]);depth=d+1;}
  if depth>32||!bounded(p){return Err("AVSM armature depth or world position".into())}active.remove(&id);world.insert(id,(p,depth));Ok((p,depth))
 }
 let mut world=BTreeMap::new();let mut active=BTreeSet::new();for j in joints{visit(j.id,1,&ids,&mut world,&mut active)?;}Ok(())
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct CurveSpec{controls:Vec<[f64;3]>,kind:CurveKind,resolution:usize,sides:usize,radius:f64,taper:f64,aspect:f64,caps:bool,closed:bool,weights:Vec<f64>,radii:Vec<f64>,tilts:Vec<f64>,material:usize,#[serde(default,deserialize_with="read_curve_degree")] degree:Option<usize>,#[serde(default,deserialize_with="read_curve_knots")] knots:Option<Vec<f64>>,#[serde(default)] trim_start:f64,#[serde(default="curve_trim_end")] trim_end:f64,#[serde(default)] reverse:bool,#[serde(default,deserialize_with="read_curve_section")] section:Option<Vec<[f64;2]>>,#[serde(default)] section_open:bool,#[serde(default,deserialize_with="read_curve_section")] taper_profile:Option<Vec<[f64;2]>>,#[serde(default)] hole_scale:f64,#[serde(default,deserialize_with="read_curve_holes")] section_holes:Option<Vec<Vec<[f64;2]>>>,#[serde(default)] section_hierarchy:bool}
#[derive(Deserialize,PartialEq,Eq)]
#[serde(rename_all="snake_case")]
enum CurveKind{Bezier,Rational,Poly,Nurbs}
fn read_curve_degree<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<usize>,D::Error>{usize::deserialize(d).map(Some)}
fn read_curve_knots<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Vec<f64>>,D::Error>{Vec::<f64>::deserialize(d).map(Some)}
fn curve_controls_valid(s:&CurveSpec)->bool{
 let n=s.controls.len();if s.weights.len()!=n||s.radii.len()!=n||s.tilts.len()!=n{return false}
 if s.kind!=CurveKind::Nurbs{return n==4&&s.degree.is_none()&&s.knots.is_none()}
 let (Some(p),Some(k))=(s.degree,s.knots.as_ref()) else{return false};
 if s.closed{return (3..=16).contains(&n)&&(1..=5).contains(&p)&&p<n&&k.len()==n+2*p+1&&k.iter().enumerate().all(|(i,x)|x.is_finite()&&(*x-i as f64/(n+2*p) as f64).abs()<=1e-12)}
 (2..=16).contains(&n)&&(1..=5).contains(&p)&&p<n&&k.len()==n+p+1&&k.iter().all(|x|(0.0..=1.0).contains(x))&&(0..=p).all(|i|k[i]==0.&&k[n+i]==1.)&&(p+1..n).all(|i|k[i]-k[i-1]>=1e-6&&1.-k[i]>=1e-6)
}
// Homogeneous de Boor evaluation, with the same arithmetic order as the editor.
fn curve_nurbs_point(s:&CurveSpec,span:usize,t:f64)->[f64;3]{
 let p=s.degree.unwrap();let periodic:Vec<f64>;let k=if s.closed{let m=s.controls.len()+2*p;periodic=(0..=m).map(|i|i as f64/m as f64).collect();&periodic}else{s.knots.as_ref().unwrap()};let mut d:Vec<[f64;4]>=(0..=p).map(|j|{let i=(span-p+j)%s.controls.len();let w=s.weights[i];[s.controls[i][0]*w,s.controls[i][1]*w,s.controls[i][2]*w,w]}).collect();
 for r in 1..=p{for j in (r..=p).rev(){let i=span-p+j;let den=k[i+p-r+1]-k[i];let a=if den>0.{(t-k[i])/den}else{0.};for c in 0..4{d[j][c]=d[j-1][c]*(1.-a)+d[j][c]*a;}}}
 std::array::from_fn(|a|d[p][a]/d[p][3])
}
fn read_curve_recipe<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Vec<CurveSpec>>,D::Error>{let v=Vec::<CurveSpec>::deserialize(d)?;if !(1..=4).contains(&v.len()){return Err(serde::de::Error::custom("AVSM curve spline count"))}Ok(Some(v))}
fn curve_trim_end()->f64{1.}
fn read_curve_section<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Vec<[f64;2]>>,D::Error>{Vec::<[f64;2]>::deserialize(d).map(Some)}
const CURVE_PROFILE_EPS:f64=1e-8;
fn curve_cross2(a:[f64;2],b:[f64;2],c:[f64;2])->f64{(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])}
fn curve_section_hit(a:[f64;2],b:[f64;2],c:[f64;2],d:[f64;2])->bool{
 let e=CURVE_PROFILE_EPS;let (x,y,z,w)=(curve_cross2(a,b,c),curve_cross2(a,b,d),curve_cross2(c,d,a),curve_cross2(c,d,b));
 let on=|a:[f64;2],b:[f64;2],p:[f64;2],cross:f64|cross.abs()<=e&&(0..2).all(|i|p[i]>=a[i].min(b[i])-e&&p[i]<=a[i].max(b[i])+e);
 ((x>e&&y< -e||x< -e&&y>e)&&(z>e&&w< -e||z< -e&&w>e))||on(a,b,c,x)||on(a,b,d,y)||on(c,d,a,z)||on(c,d,b,w)
}
fn curve_section_valid(p:&[[f64;2]],sides:usize,open:bool)->bool{
 let e=CURVE_PROFILE_EPS;if p.len()!=sides||sides<(if open{2}else{3})||sides>24||!p.iter().flatten().all(|x|(-2.0..=2.0).contains(x)){return false}
 for i in 0..sides{for j in i+1..sides{let x=p[i][0]-p[j][0];let y=p[i][1]-p[j][1];if x*x+y*y<=1e-12{return false}}}
 let edges=if open{sides-1}else{sides};for i in 0..edges{for j in i+1..edges{if j==i+1||!open&&i==0&&j==edges-1{continue}if curve_section_hit(p[i],p[(i+1)%sides],p[j],p[(j+1)%sides]){return false}}}
 for i in (if open{1}else{0})..(if open{sides-1}else{sides}){let (a,b,c)=(p[(i+sides-1)%sides],p[i],p[(i+1)%sides]);if curve_cross2(a,b,c).abs()<=e{let dot=(a[0]-b[0])*(c[0]-b[0])+(a[1]-b[1])*(c[1]-b[1]);if !open||dot>=0.{return false}}}
 open||(0..sides).map(|i|{let a=p[i];let b=p[(i+1)%sides];a[0]*b[1]-a[1]*b[0]}).sum::<f64>()>2.*e
}
fn curve_hole_valid(s:&CurveSpec)->bool{
 if s.hole_scale==0.{return true}if !(0.05..=0.95).contains(&s.hole_scale)||s.section_open{return false}
 if let Some(p)=&s.section{(0..p.len()).all(|i|curve_cross2(p[i],p[(i+1)%p.len()],[0.,0.])>CURVE_PROFILE_EPS)}else{true}
}
fn read_curve_holes<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Vec<Vec<[f64;2]>>>,D::Error>{Vec::<Vec<[f64;2]>>::deserialize(d).map(Some)}
fn curve_contains(poly:&[[f64;2]],p:[f64;2])->bool{
 let mut inside=false;for i in 0..poly.len(){let(a,b)=(poly[i],poly[(i+1)%poly.len()]);if curve_section_hit(a,b,p,p){return false}if (a[1]>p[1])!=(b[1]>p[1])&&p[0]<(b[0]-a[0])*(p[1]-a[1])/(b[1]-a[1])+a[0]{inside=!inside}}inside
}
fn curve_section_depths(loops:&[&[[f64;2]]])->Option<Vec<usize>>{
 if loops.is_empty()||loops.len()>4||loops.iter().map(|p|p.len()).sum::<usize>()>64||!loops.iter().all(|p|curve_section_valid(p,p.len(),false)){return None}
 let mut depths=vec![0;loops.len()];
 for i in 0..loops.len(){for j in 0..i{let(a,b)=(loops[i],loops[j]);if (0..a.len()).any(|x|(0..b.len()).any(|y|curve_section_hit(a[x],a[(x+1)%a.len()],b[y],b[(y+1)%b.len()]))){return None}if curve_contains(b,a[0]){depths[i]+=1}if curve_contains(a,b[0]){depths[j]+=1}}}Some(depths)
}
fn curve_hierarchy_depths(s:&CurveSpec)->Option<Vec<usize>>{
 if s.section_open||s.hole_scale!=0.||!(3..=24).contains(&s.sides){return None}
 let regular:Vec<[f64;2]>=(0..s.sides).map(|j|{let a=2.*std::f64::consts::PI*j as f64/s.sides as f64;[a.cos(),a.sin()]}).collect();
 let mut loops=vec![s.section.as_deref().unwrap_or(&regular)];if let Some(extra)=&s.section_holes{if extra.is_empty(){return None}loops.extend(extra.iter().map(Vec::as_slice));}curve_section_depths(&loops)
}
fn curve_explicit_holes_valid(s:&CurveSpec)->bool{
 if s.section_hierarchy{return curve_hierarchy_depths(s).is_some()}
 let Some(holes)=&s.section_holes else{return true};if s.section_open||s.hole_scale!=0.||!(1..=3).contains(&holes.len())||s.sides+holes.iter().map(Vec::len).sum::<usize>()>64{return false}
 let regular:Vec<[f64;2]>=(0..s.sides).map(|j|{let a=2.*std::f64::consts::PI*j as f64/s.sides as f64;[a.cos(),a.sin()]}).collect();let outer=s.section.as_deref().unwrap_or(&regular);
 if !curve_section_valid(outer,s.sides,false){return false}
 let touch=|a:&[[f64;2]],b:&[[f64;2]]|(0..a.len()).any(|i|(0..b.len()).any(|j|curve_section_hit(a[i],a[(i+1)%a.len()],b[j],b[(j+1)%b.len()])));
 for (i,h) in holes.iter().enumerate(){if !curve_section_valid(h,h.len(),false)||!h.iter().all(|&p|curve_contains(outer,p))||touch(outer,h){return false}for q in &holes[..i]{if touch(h,q)||curve_contains(h,q[0])||curve_contains(q,h[0]){return false}}}true
}
fn curve_taper_valid(p:&[[f64;2]],closed:bool)->bool{
 (2..=16).contains(&p.len())&&p.iter().all(|v|(0.0..=1.).contains(&v[0])&&(0.1..=2.).contains(&v[1]))&&p[0][0]==0.&&p[p.len()-1][0]==1.&&(!closed||(p[0][1]-p[p.len()-1][1]).abs()<=1e-8)&&p.windows(2).all(|w|w[1][0]-w[0][0]>=1e-6)
}
fn curve_ring_count(s:&CurveSpec)->Result<usize,String>{
 if !(0.0..=1.).contains(&s.trim_start)||!(0.0..=1.).contains(&s.trim_end)||s.trim_end-s.trim_start<1e-6||s.closed&&(s.trim_start!=0.||s.trim_end!=1.){return Err("AVSM curve trim invalid".into())}
 if !curve_controls_valid(s)||!(2..=32).contains(&s.resolution){return Err("AVSM curve controls invalid".into())}
 let count=if s.kind==CurveKind::Poly{if s.closed{4*s.resolution}else{3*s.resolution+1}}else if s.kind==CurveKind::Nurbs{if s.closed{s.controls.len()*s.resolution}else{(s.controls.len()-s.degree.unwrap())*s.resolution+1}}else{s.resolution+1};
 if s.trim_start==0.&&s.trim_end==1.{return Ok(count)}
 let mut p:Vec<[f64;3]>=Vec::with_capacity(count);
 if s.kind==CurveKind::Poly{for i in 0..3{for j in 0..s.resolution{let t=j as f64/s.resolution as f64;p.push(std::array::from_fn(|a|s.controls[i][a]*(1.-t)+s.controls[i+1][a]*t));}}p.push(s.controls[3]);}
 else if s.kind==CurveKind::Nurbs{let k=s.knots.as_ref().unwrap();for span in s.degree.unwrap()..s.controls.len(){for j in 0..s.resolution{let t=k[span]+(k[span+1]-k[span])*j as f64/s.resolution as f64;p.push(curve_nurbs_point(s,span,t));}}p.push(*s.controls.last().unwrap());}
 else{for j in 0..=s.resolution{let t=j as f64/s.resolution as f64;let u=1.-t;let mut b=[u*u*u,3.*u*u*t,3.*u*t*t,t*t*t];if s.kind==CurveKind::Rational{for i in 0..4{b[i]*=s.weights[i];}}let sum=b.iter().copied().reduce(|a,b|a+b).unwrap();p.push(std::array::from_fn(|a|(0..4).map(|i|b[i]*s.controls[i][a]).reduce(|a,b|a+b).unwrap()/sum));}}
 if s.reverse{p.reverse();}let mut lengths=vec![0.];for w in p.windows(2){let d:[f64;3]=std::array::from_fn(|a|w[1][a]-w[0][a]);let len=(d[0]*d[0]+d[1]*d[1]+d[2]*d[2]).sqrt();if len<1e-8{return Err("AVSM zero length curve segment".into())}lengths.push(lengths.last().copied().unwrap()+len);}
 let total=*lengths.last().unwrap();let lo=s.trim_start*total;let hi=s.trim_end*total;let eps=total*1e-9;
 Ok(2+lengths[1..lengths.len()-1].iter().filter(|&&x|x>lo+eps&&x<hi-eps).count())
}
fn validate_curve_recipe(d:&Document)->Result<(),String>{
 let Some(recipe)=&d.curve_recipe else{return Ok(())};
 let (Some(v),Some(f))=(&d.vertices,&d.faces) else{return Err("AVSM curve requires baked geometry".into())};
 if d.uv.is_none()||d.mesh_weights.is_some()||!(1..=4).contains(&recipe.len()){return Err("AVSM curve metadata invalid".into())}
 let(mut nv,mut nf)=(0,0);let materials=d.palette.as_ref().map_or(0,|p|p.slots.len());
 for s in recipe{if !curve_controls_valid(s)||!(2..=32).contains(&s.resolution)||s.sides<(if s.section_open{2}else{3})||s.sides>24||!(0.01..=0.5).contains(&s.radius)||!(0.1..=2.).contains(&s.taper)||!(0.25..=2.).contains(&s.aspect)||!s.controls.iter().flatten().all(|x|(-4.0..=4.0).contains(x))||!s.weights.iter().all(|x|(0.1..=10.).contains(x))||!s.radii.iter().all(|x|(0.1..=2.).contains(x))||!s.tilts.iter().all(|x|(-180.0..=180.).contains(x))||s.material>materials||s.closed&&((s.kind!=CurveKind::Poly&&s.kind!=CurveKind::Nurbs)||s.caps||s.taper!=1.){return Err("AVSM curve settings outside limits".into())}
  if s.section_open&&(s.section.is_none()||s.caps)||s.section.as_ref().is_some_and(|p|!curve_section_valid(p,s.sides,s.section_open))||s.taper_profile.as_ref().is_some_and(|p|!curve_taper_valid(p,s.closed)){return Err("AVSM curve section invalid".into())}if !curve_hole_valid(s)||!curve_explicit_holes_valid(s){return Err("AVSM hollow section invalid".into())}let rings=curve_ring_count(s)?;
  let hollow=s.hole_scale>0.;let contours=if hollow{2}else{1};let links=if s.closed{rings}else{rings-1};
  let count=if let Some(holes)=&s.section_holes{let stride=s.sides+holes.iter().map(Vec::len).sum::<usize>();nv+=rings*stride;2*links*stride+if s.caps{2*(if s.section_hierarchy{let depths=curve_hierarchy_depths(s).ok_or("AVSM curve hierarchy invalid")?;let voids=depths.iter().filter(|&&d|d%2==1).count();stride+2*voids-2*(depths.len()-voids)}else{stride+2*holes.len()-2})}else{0}}else{nv+=rings*s.sides*contours;2*links*(if s.section_open{s.sides-1}else{s.sides})*contours+if s.caps{if hollow{4*s.sides}else{2*(s.sides-2)}}else{0}};
  if nf+count>f.len()||d.palette.as_ref().is_some_and(|p|p.faces.get(nf..nf+count).is_none_or(|slots|slots.iter().any(|&m|m!=s.material))){return Err("AVSM curve face/material mismatch".into())}nf+=count;
 }
 if nv!=v.len()||nf!=f.len(){return Err("AVSM curve baked geometry count mismatch".into())}Ok(())
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Displacement{image:Texture,strength:f64,midpoint:f64,enabled:bool}
fn read_displacement<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Displacement>,D::Error>{Displacement::deserialize(d).map(Some)}
#[derive(Clone,Deserialize)]
#[serde(deny_unknown_fields)]
struct Modifier{kind:ModifierKind,axis:usize,offset:f64,count:usize,enabled:bool,#[serde(default,deserialize_with="read_modifier_path")] path:Option<Vec<V>>,#[serde(default,deserialize_with="read_boolean_operand")] operand:Option<BooleanOperand>,#[serde(default)] graph849:Option<GeometryGraph849>}
fn read_modifier_path<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Vec<V>>,D::Error>{Vec::<V>::deserialize(d).map(Some)}
include!("mesh_path_deform.rs");
include!("mesh_geometry_nodes849.rs");
include!("geometry_instances850.rs");
#[derive(Clone,Copy,Deserialize)]
#[serde(rename_all="snake_case")]
enum ModifierKind{Mirror,Array,Subdivide,Loop,CatmullClark,Smooth,Solidify,BevelBox,BevelRoundBox,ConvexBevel,CurveBend,CurvePath,MeshBoolean,BooleanUnion,BooleanDifference,BooleanIntersection,WeldDistance,Decimate,GeometryNodes849}
fn read_modifiers<'de,D:serde::Deserializer<'de>>(d:D)->Result<Vec<Modifier>,D::Error>{
 let m=Vec::<Modifier>::deserialize(d)?;if m.is_empty()||m.len()>8{return Err(serde::de::Error::custom("AVSM modifier count"))}Ok(m)
}
#[derive(Clone)]
struct EvaluatedGeometry{v:Vec<V>,f:Vec<[usize;3]>,uv:Option<Vec<[f64;2]>>,slots:Vec<usize>}
impl EvaluatedGeometry{
 fn add_vertex(&mut self,p:V)->Result<usize,String>{if self.v.len()>=MAX_VERTICES||p.iter().any(|x|!(-4.0..=4.0).contains(x)){return Err("AVSM evaluated vertex limit".into())}let i=self.v.len();self.v.push(p);Ok(i)}
 fn add_face(&mut self,f:[usize;3],slot:usize,uv:Option<[[f64;2];3]>)->Result<(),String>{
  if self.f.len()>=MAX_FACES{return Err("AVSM evaluated face limit".into())}
  let [a,b,c]=f;let n=cross(sub(self.v[b],self.v[a]),sub(self.v[c],self.v[a]));if dot(n,n)<=1e-12{return Err("AVSM evaluated degenerate triangle".into())}
  self.f.push(f);self.slots.push(slot);if let Some(out)=&mut self.uv{out.extend(uv.ok_or("AVSM modifier UV missing")?);}Ok(())
 }
 fn corners(&self,i:usize)->Option<[[f64;2];3]>{self.uv.as_ref().map(|u|[u[3*i],u[3*i+1],u[3*i+2]])}
 fn midpoint(&mut self,edges:&mut std::collections::BTreeMap<(usize,usize),usize>,a:usize,b:usize)->Result<usize,String>{
  let key=(a.min(b),a.max(b));if let Some(&i)=edges.get(&key){return Ok(i)}let p=std::array::from_fn(|i|(self.v[a][i]+self.v[b][i])*0.5);let i=self.add_vertex(p)?;edges.insert(key,i);Ok(i)
 }
 // Port of StudioMeshFix61.BevelBox: exact one-segment chamfer of an axis-aligned box.
 fn box_bounds(&self)->Result<(V,V),String>{
  let invalid=||"AVSM requires canonical outward axis-aligned box".to_string();
  if self.v.len()!=8||self.f.len()!=12{return Err(invalid())}
  let lo:V=std::array::from_fn(|a|self.v.iter().map(|p|p[a]).fold(f64::INFINITY,f64::min));
  let hi:V=std::array::from_fn(|a|self.v.iter().map(|p|p[a]).fold(f64::NEG_INFINITY,f64::max));
  let mut bits=Vec::new();for p in &self.v{let mut b=0usize;for a in 0..3{if p[a]==hi[a]{b|=1<<a}else if p[a]!=lo[a]{return Err(invalid())}}bits.push(b);}
  if bits.iter().collect::<std::collections::BTreeSet<_>>().len()!=8{return Err(invalid())}
  let (cv,cf)=geometry(Primitive::Cube);let cb:Vec<usize>=cv.iter().map(|p|(0..3).filter(|&a|p[a]>0.).map(|a|1usize<<a).sum()).collect();
  let keys=|f:&[[usize;3]],b:&[usize]|{let mut k:Vec<_>=f.iter().map(|t|{let mut x=t.map(|i|b[i]);x.sort();x}).collect();k.sort();k};
  if keys(&self.f,&bits)!=keys(&cf,&cb){return Err(invalid())}
  let center:V=std::array::from_fn(|a|(hi[a]+lo[a])*0.5);
  for &[a,b,c] in &self.f{if dot(cross(sub(self.v[b],self.v[a]),sub(self.v[c],self.v[a])),sub(self.v[a],center))<=0.{return Err(invalid())}}
  Ok((lo,hi))
 }
 fn bevel_box(&self,width:f64)->Result<Self,String>{self.bevel_round_box(width,1)}
 fn bevel_round_box(&self,width:f64,segments:usize)->Result<Self,String>{
  if !(1..=8).contains(&segments){return Err("AVSM bevel segments".into())}
  let (lo,hi)=self.box_bounds()?;
  if (0..3).any(|a|2.*width>=hi[a]-lo[a]){return Err("AVSM bevel width reaches half box edge".into())}
  // Each rectangular side has one material and one affine UV chart. The chamfer uses its lowest-axis adjacent side.
  let mut side_faces=[0usize;6];
  let mut side_uv=[[ [0.;2];4];6];
  for a in 0..3 {for side in 0..2 {let key=2*a+side;let plane=if side==0{lo[a]}else{hi[a]};let ids:Vec<_>=self.f.iter().enumerate().filter(|(_,f)|f.iter().all(|&i|self.v[i][a]==plane)).map(|(i,_)|i).collect();if ids.len()!=2||self.slots[ids[0]]!=self.slots[ids[1]]{return Err("AVSM bevel requires one material per box side".into())}side_faces[key]=ids[0];
   if let Some(uv)=&self.uv{let u=(a+1)%3;let w=(a+2)%3;let mut corners=[None;4];for i in ids{for j in 0..3{let p=self.v[self.f[i][j]];let k=(p[u]==hi[u]) as usize+2*(p[w]==hi[w]) as usize;let value=uv[3*i+j];if corners[k].is_some_and(|old:[f64;2]|(old[0]-value[0]).abs()>1e-8||(old[1]-value[1]).abs()>1e-8){return Err("AVSM bevel UV seam inside box side".into())}corners[k]=Some(value);}}let [p,q,r,t]=corners.map(|x|x.unwrap());if (0..2).any(|j|(q[j]+r[j]-p[j]-t[j]).abs()>1e-8){return Err("AVSM bevel requires affine side UV".into())}side_uv[key]=[p,q,r,t];}
  }}
  let mut out=Self{v:vec![],f:vec![],uv:self.uv.as_ref().map(|_|vec![]),slots:vec![]};
  let sign=|c:usize,a:usize|if c&(1<<a)!=0{1.}else{-1.};
  let mut ids=std::collections::BTreeMap::new();
  // Preserve legacy vertex order for one segment. Higher levels use a shared octant lattice.
  for c in 0..8{let mut weights=Vec::new();if segments==1{weights.extend([[1,0,0],[0,1,0],[0,0,1]]);}else{for i in 0..=segments{for j in 0..=segments-i{weights.push([i,j,segments-i-j]);}}}for w in weights{let length=(w.iter().map(|&x| (x*x) as f64).sum::<f64>()).sqrt();let id=out.add_vertex(std::array::from_fn(|a|{if w[a]==segments{return if sign(c,a)>0.{hi[a]}else{lo[a]}}let base=if sign(c,a)>0.{hi[a]-width}else{lo[a]+width};base+sign(c,a)*width*w[a] as f64/length}))?;ids.insert((c,w),id);}}
  let vertex=|c:usize,w:[usize;3]|ids[&(c,w)];
  let axis_vertex=|c:usize,a:usize|{let mut w=[0;3];w[a]=segments;vertex(c,w)};
  let mut polygon=|mut ids:Vec<usize>,n:V|->Result<(),String>{let a=(0..3).find(|&a|n[a]!=0.).unwrap();let side=2*a+(n[a]>0.) as usize;let u_axis=(a+1)%3;let w_axis=(a+2)%3;let [p,q,r,_]=side_uv[side];let center:V=std::array::from_fn(|a|ids.iter().map(|&i|out.v[i][a]).sum::<f64>()/ids.len() as f64);let n=unit(n,[0.,0.,1.]);let u=unit(cross(n,if n[0].abs()<0.8{[1.,0.,0.]}else{[0.,1.,0.]}),[0.,0.,1.]);let w=cross(n,u);let angle=|i:usize|{let d=sub(out.v[i],center);dot(d,w).atan2(dot(d,u))};ids.sort_by(|&a,&b|angle(a).total_cmp(&angle(b)));let first=ids.iter().position(|i|Some(i)==ids.iter().min()).unwrap();ids.rotate_left(first);for i in 1..ids.len()-1{let face=[ids[0],ids[i],ids[i+1]];let uv=self.uv.as_ref().map(|_|face.map(|j|{let x=((out.v[j][u_axis]-lo[u_axis])/(hi[u_axis]-lo[u_axis])).clamp(0.,1.);let y=((out.v[j][w_axis]-lo[w_axis])/(hi[w_axis]-lo[w_axis])).clamp(0.,1.);std::array::from_fn(|k|p[k]+x*(q[k]-p[k])+y*(r[k]-p[k]))}));out.add_face(face,self.slots[side_faces[side]],uv)?;}Ok(())};
  for a in 0..3{for s in [-1.,1.]{let mut n=[0.;3];n[a]=s;polygon((0..8).filter(|&c|sign(c,a)==s).map(|c|axis_vertex(c,a)).collect(),n)?;}}
  for a in 0..3{for b in a+1..3{for sa in [-1.,1.]{for sb in [-1.,1.]{let mut n=[0.;3];n[a]=sa;n[b]=sb;for t in 0..segments{let mut w=[0;3];w[a]=segments-t;w[b]=t;let mut next=w;next[a]-=1;next[b]+=1;polygon((0..8).filter(|&c|sign(c,a)==sa&&sign(c,b)==sb).flat_map(|c|[vertex(c,w),vertex(c,next)]).collect(),n)?;}}}}}
  for c in 0..8{let n=std::array::from_fn(|a|sign(c,a));for i in 0..segments{for j in 0..segments-i{let p=|i:usize,j:usize|vertex(c,[i,j,segments-i-j]);polygon(vec![p(i,j),p(i+1,j),p(i,j+1)],n)?;if i+j+1<segments{polygon(vec![p(i+1,j),p(i+1,j+1),p(i,j+1)],n)?;}}}}
  Ok(out)
 }
 // Port of StudioMeshBooleanFix63 coordinate partition. Operand is a local cube, not a scene object.
 fn boolean_box(&self,m:&Modifier)->Result<Self,String>{
  let (lo,hi)=self.box_bounds()?;
  if self.uv.is_some()||self.slots.iter().any(|&x|x!=self.slots[0]){return Err("AVSM box boolean requires uniform material and no UV".into())}
  let center:V=std::array::from_fn(|a|(lo[a]+hi[a])*0.5+if a==m.axis{m.offset}else{0.});let half=m.count as f64*0.25;
  let low=center.map(|x|x-half);let high=center.map(|x|x+half);
  if low.iter().chain(high.iter()).any(|x|!(-4.0..=4.0).contains(x)){return Err("AVSM boolean operand outside bounds".into())}
  let q:[Vec<f64>;3]=std::array::from_fn(|a|{let mut v=vec![lo[a],hi[a],low[a],high[a]];v.sort_by(f64::total_cmp);v.dedup();v});
  if q.iter().any(|v|v.windows(2).any(|x|x[1]-x[0]<0.002)){return Err("AVSM boolean planes too close".into())}
  let n:[i32;3]=std::array::from_fn(|a|q[a].len() as i32-1);
  let inside=|p:[i32;3],l:V,h:V|(0..3).all(|a|q[a][p[a] as usize]>=l[a]&&q[a][p[a] as usize+1]<=h[a]);
  let filled=|p:[i32;3]|{if (0..3).any(|a|p[a]<0||p[a]>=n[a]){return false}let a=inside(p,lo,hi);let b=inside(p,low,high);match m.kind{ModifierKind::BooleanUnion=>a||b,ModifierKind::BooleanDifference=>a&&!b,ModifierKind::BooleanIntersection=>a&&b,_=>false}};
  let mut out=Self{v:vec![],f:vec![],uv:None,slots:vec![]};let mut ids=std::collections::BTreeMap::new();
  for x in 0..n[0]{for y in 0..n[1]{for z in 0..n[2]{let p=[x,y,z];if !filled(p){continue}for a in 0..3{for sign in [-1,1]{let mut adjacent=p;adjacent[a]+=sign;if filled(adjacent){continue}let u=(a+1)%3;let w=(a+2)%3;let mut f=[0usize;4];for (i,(du,dw)) in [(0,0),(1,0),(1,1),(0,1)].into_iter().enumerate(){let mut k=p;k[a]+=if sign>0{1}else{0};k[u]+=du;k[w]+=dw;f[i]=if let Some(&id)=ids.get(&k){id}else{let id=out.add_vertex(std::array::from_fn(|j|q[j][k[j] as usize]))?;ids.insert(k,id);id};}if sign<0{f.reverse()}out.add_face([f[0],f[1],f[2]],self.slots[0],None)?;out.add_face([f[0],f[2],f[3]],self.slots[0],None)?;}}}}}
  if out.f.is_empty(){return Err("AVSM empty boolean result".into())}
  let mut edges=std::collections::BTreeMap::new();let mut links=vec![Vec::new();out.v.len()];for &[a,b,c] in &out.f{for (i,j,k) in [(a,b,c),(b,c,a),(c,a,b)]{let e=edges.entry((i.min(j),i.max(j))).or_insert((0,0));e.0+=1;e.1+=if i<j{1}else{-1};links[i].push((j,k));}}
  if edges.values().any(|e|*e!=(2,0)){return Err("AVSM non-manifold boolean edge".into())}for link in links{let mut seen=std::collections::BTreeSet::from([link[0].0]);loop{let before=seen.len();for &(a,b) in &link{if seen.contains(&a){seen.insert(b);}if seen.contains(&b){seen.insert(a);}}if before==seen.len(){break}}if link.iter().any(|(a,b)|!seen.contains(a)||!seen.contains(b)){return Err("AVSM non-manifold boolean vertex".into())}}
  Ok(out)
 }
 // Deterministic distance clusters and conservative short-edge reduction. Corner UVs survive welding.
 fn remap_topology(&self,parent:&[usize],points:&[V],uv_override:&[Option<[f64;2]>])->Result<Self,String>{
  use std::collections::{BTreeMap,BTreeSet};
  let mut out=Self{v:vec![],f:vec![],uv:self.uv.as_ref().map(|_|vec![]),slots:vec![]};
  let mut ids=vec![0;parent.len()];for i in 0..parent.len(){if parent[i]==i{ids[i]=out.add_vertex(points[i])?;}}
  let mut seen=BTreeSet::new();let mut edges=BTreeMap::<(usize,usize),(usize,i32)>::new();let mut links=vec![BTreeMap::<usize,Vec<usize>>::new();out.v.len()];
  for (i,&old) in self.f.iter().enumerate(){let f=old.map(|j|ids[parent[j]]);if f[0]==f[1]||f[1]==f[2]||f[2]==f[0]{continue}
   let mut key=f;key.sort();if !seen.insert(key){return Err("AVSM topology duplicate face".into())}
   let [a,b,c]=old;let [x,y,z]=f;let n=cross(sub(self.v[b],self.v[a]),sub(self.v[c],self.v[a]));let q=cross(sub(out.v[y],out.v[x]),sub(out.v[z],out.v[x]));if dot(n,q)<=0.{return Err("AVSM topology face reversal".into())}
   let uv=self.corners(i).map(|u|std::array::from_fn(|j|uv_override[old[j]].unwrap_or(u[j])));out.add_face(f,self.slots[i],uv)?;
   for (a,b,c) in [(x,y,z),(y,z,x),(z,x,y)]{let e=edges.entry((a.min(b),a.max(b))).or_insert((0,0));e.0+=1;e.1+=if a<b{1}else{-1};links[a].entry(b).or_default().push(c);links[a].entry(c).or_default().push(b);}
  }
  if out.f.is_empty()||edges.values().any(|&(n,dir)|n>2||n==2&&dir!=0){return Err("AVSM topology empty or non-manifold edge".into())}
  for link in links{if link.is_empty(){continue}if link.values().any(|n|n.len()>2){return Err("AVSM topology branching vertex".into())}let mut todo=vec![*link.keys().next().unwrap()];let mut seen=BTreeSet::new();while let Some(i)=todo.pop(){if seen.insert(i){todo.extend(link[&i].iter().copied());}}if seen.len()!=link.len(){return Err("AVSM topology disconnected vertex fan".into())}}
  Ok(out)
 }
 fn weld_distance(self,distance:f64)->Result<Self,String>{
  fn root(p:&mut [usize],mut i:usize)->usize{while p[i]!=i{p[i]=p[p[i]];i=p[i];}i}
  let n=self.v.len();let mut parent:Vec<_>=(0..n).collect();let mut order:Vec<_>=(0..n).collect();order.sort_by(|&a,&b|self.v[a][0].total_cmp(&self.v[b][0]).then(a.cmp(&b)));
  for (i,&a) in order.iter().enumerate(){for &b in &order[i+1..]{if self.v[b][0]-self.v[a][0]>distance{break}let q=sub(self.v[a],self.v[b]);if dot(q,q)<=distance*distance{let x=root(&mut parent,a);let y=root(&mut parent,b);parent[x.max(y)]=x.min(y);}}}
  for i in 0..n{parent[i]=root(&mut parent,i);}if parent.iter().enumerate().all(|(i,&r)|i==r){return Ok(self)}
  let mut points=vec![[0.;3];n];let mut sizes=vec![0;n];for (i,&r) in parent.iter().enumerate(){sizes[r]+=1;for a in 0..3{points[r][a]+=self.v[i][a];}}for i in 0..n{if sizes[i]>0{for a in 0..3{points[i][a]/=sizes[i] as f64;}}}
  self.remap_topology(&parent,&points,&vec![None;n])
 }
 fn decimate(self,distance:f64,budget:usize)->Result<Self,String>{
  use std::collections::{BTreeMap,BTreeSet};
  let n=self.v.len();let mut edges=BTreeMap::<(usize,usize),Vec<(usize,usize)>>::new();let mut neighbours=vec![BTreeSet::new();n];let mut faces=vec![Vec::<usize>::new();n];let mut locked=vec![false;n];let mut mat=vec![None;n];let mut chart=vec![None;n];
  for (i,&t) in self.f.iter().enumerate(){for j in 0..3{let a=t[j];let b=t[(j+1)%3];let c=t[(j+2)%3];faces[a].push(i);neighbours[a].insert(b);neighbours[b].insert(a);edges.entry((a.min(b),a.max(b))).or_default().push((a,c));if mat[a].is_some_and(|m|m!=self.slots[i]){locked[a]=true}mat[a]=Some(self.slots[i]);if let Some(uv)=&self.uv{let u=uv[3*i+j];if chart[a].is_some_and(|q|q!=u){locked[a]=true}chart[a]=Some(u);}}}
  for (&(a,b),e) in &edges{if e.len()!=2||e[0].0==e[1].0{locked[a]=true;locked[b]=true;}}
  let mut candidates=Vec::new();for (&(a,b),e) in &edges{if locked[a]||locked[b]||e.len()!=2||mat[a]!=mat[b]{continue}let common:BTreeSet<_>=neighbours[a].intersection(&neighbours[b]).copied().collect();if common.len()!=2||common!=BTreeSet::from([e[0].1,e[1].1]){continue}let q=sub(self.v[a],self.v[b]);let len=dot(q,q);if len<=distance*distance{candidates.push((len,a,b));}}
  candidates.sort_by(|x,y|x.0.total_cmp(&y.0).then(x.1.cmp(&y.1)).then(x.2.cmp(&y.2)));
  let mut parent:Vec<_>=(0..n).collect();let mut points=self.v.clone();let mut uv=vec![None;n];let mut used=vec![false;n];let mut done=0;
  for (_,a,b) in candidates{if done>=budget{break}if used[a]||used[b]{continue}let p:V=std::array::from_fn(|k|(self.v[a][k]+self.v[b][k])*0.5);let incident:BTreeSet<_>=faces[a].iter().chain(&faces[b]).copied().collect();let mut seen=BTreeSet::new();let mut valid=true;
   for i in incident{let t=self.f[i];let f=t.map(|j|if j==b{a}else{j});if f[0]==f[1]||f[1]==f[2]||f[2]==f[0]{continue}let mut key=f;key.sort();let [x,y,z]=t.map(|j|self.v[j]);let [q,r,s]=f.map(|j|if j==a{p}else{self.v[j]});let normal=cross(sub(y,x),sub(z,x));let next=cross(sub(r,q),sub(s,q));if !seen.insert(key)||dot(normal,next)<=0.||dot(next,next)<=1e-12{valid=false;break}}
   if !valid{continue}parent[b]=a;points[a]=p;if let (Some(u),Some(v))=(chart[a],chart[b]){let m=[(u[0]+v[0])*0.5,(u[1]+v[1])*0.5];uv[a]=Some(m);uv[b]=Some(m);}used[a]=true;used[b]=true;for &j in neighbours[a].iter().chain(&neighbours[b]){used[j]=true;}done+=1;
  }
  if done==0{return Ok(self)}self.remap_topology(&parent,&points,&uv)
 }
 fn stage(self,m:&Modifier)->Result<Self,String>{
  if matches!(m.kind,ModifierKind::WeldDistance|ModifierKind::Decimate)&&!(0.0001..=1.0).contains(&m.offset)||m.axis>2||!(-8.0..=8.0).contains(&m.offset)||!(1..=8).contains(&m.count)||matches!(m.kind,ModifierKind::Mirror)&&m.offset.abs()>4.||matches!(m.kind,ModifierKind::Array)&&m.count>1&&m.offset.abs()<1e-6||matches!(m.kind,ModifierKind::Smooth)&&!(0.0..=1.0).contains(&m.offset)||matches!(m.kind,ModifierKind::Solidify|ModifierKind::BevelBox|ModifierKind::BevelRoundBox)&&!(0.01..=1.0).contains(&m.offset){return Err("AVSM modifier settings".into())}
  if matches!(m.kind,ModifierKind::CurveBend)&&(!(-0.5..=0.5).contains(&m.offset)||m.count!=1){return Err("AVSM circular bend settings".into())}
  if !m.enabled{return Ok(self)}
  if matches!(m.kind,ModifierKind::CurvePath){return self.curve_path(m)}
  if matches!(m.kind,ModifierKind::WeldDistance){return self.weld_distance(m.offset)}
  if matches!(m.kind,ModifierKind::Decimate){return self.decimate(m.offset,m.count*16)}
  if matches!(m.kind,ModifierKind::BevelBox){return self.bevel_box(m.offset)}
  if matches!(m.kind,ModifierKind::BevelRoundBox){return self.bevel_round_box(m.offset,m.count)}
  if matches!(m.kind,ModifierKind::BooleanUnion|ModifierKind::BooleanDifference|ModifierKind::BooleanIntersection){return self.boolean_box(m)}
  let mut out=Self{v:self.v.clone(),f:vec![],uv:self.uv.as_ref().map(|_|vec![]),slots:vec![]};
  let mut incidence=std::collections::BTreeMap::<(usize,usize),Vec<(usize,usize,usize,usize)>>::new();
  let mut neighbours=vec![std::collections::BTreeSet::<usize>::new();self.v.len()];let mut boundary=neighbours.clone();
  if matches!(m.kind,ModifierKind::Loop|ModifierKind::Smooth|ModifierKind::Solidify){
   for(i,&[a,b,c])in self.f.iter().enumerate(){for(a,b,c)in [(a,b,c),(b,c,a),(c,a,b)]{neighbours[a].insert(b);neighbours[b].insert(a);incidence.entry((a.min(b),a.max(b))).or_default().push((a,b,c,i));}}
   for e in incidence.values(){if e.len()>2||(e.len()==2&&e[0].0==e[1].0){return Err("AVSM inconsistent/non-manifold edge".into())}if e.len()==1{let(a,b,_,_)=e[0];boundary[a].insert(b);boundary[b].insert(a);}}
   if boundary.iter().any(|n|!n.is_empty()&&n.len()!=2){return Err("AVSM branching boundary".into())}
  }
  let check_move=|before:&[V],after:&[V]|->Result<(),String>{for &[a,b,c] in &self.f{let n=cross(sub(before[b],before[a]),sub(before[c],before[a]));let q=cross(sub(after[b],after[a]),sub(after[c],after[a]));if dot(n,q)<=0.||dot(q,q)<=1e-12{return Err("AVSM modifier flips or collapses face".into())}}Ok(())};
  match m.kind{
   ModifierKind::GeometryNodes849|ModifierKind::MeshBoolean|ModifierKind::CurvePath|ModifierKind::ConvexBevel|ModifierKind::CatmullClark|ModifierKind::BevelBox|ModifierKind::BevelRoundBox|ModifierKind::BooleanUnion|ModifierKind::BooleanDifference|ModifierKind::BooleanIntersection|ModifierKind::WeldDistance|ModifierKind::Decimate=>unreachable!(),
   ModifierKind::CurveBend=>{
    let k=m.offset;let a=m.axis;let r=(a+1)%3;
    if k.abs()>=1e-8{for (i,p) in self.v.iter().enumerate(){let t=k*p[a];let factor=1.+k*p[r];if t.abs()>std::f64::consts::PI/3.||factor<=0.05{return Err("AVSM circular bend angle or radius".into())}out.v[i][a]=factor*t.sin()/k;out.v[i][r]=p[r]*t.cos()-2.*(t/2.).sin().powi(2)/k;}check_move(&self.v,&out.v)?;}
    out.f=self.f.clone();out.slots=self.slots.clone();out.uv=self.uv.clone();
   },ModifierKind::Smooth=>{
    for _ in 0..m.count{let before=out.v.clone();for (i,p) in out.v.iter_mut().enumerate(){let n=&neighbours[i];if n.is_empty()||!boundary[i].is_empty(){continue}*p=std::array::from_fn(|a|before[i][a]*(1.-m.offset)+m.offset*n.iter().map(|&j|before[j][a]).sum::<f64>()/n.len() as f64);}check_move(&before,&out.v)?;}
    out.f=self.f.clone();out.slots=self.slots.clone();out.uv=self.uv.clone();
   },ModifierKind::Solidify=>{
    if !incidence.values().any(|e|e.len()==1){return Err("AVSM solidify needs open surface".into())}
    let size=self.v.len();let mut normals=vec![[0.;3];size];for &[a,b,c] in &self.f{let n=cross(sub(self.v[b],self.v[a]),sub(self.v[c],self.v[a]));for i in [a,b,c]{for j in 0..3{normals[i][j]+=n[j];}}}
    let mut back=Vec::with_capacity(size);for(i,&p)in self.v.iter().enumerate(){let n=normals[i];let len=dot(n,n).sqrt();if len<=1e-12{return Err("AVSM solidify undefined normal".into())}out.v[i]=std::array::from_fn(|a|p[a]+n[a]/len*m.offset*0.5);back.push(std::array::from_fn(|a|p[a]-n[a]/len*m.offset*0.5));}
    check_move(&self.v,&out.v)?;check_move(&self.v,&back)?;for p in back{out.add_vertex(p)?;}
    for(i,&[a,b,c])in self.f.iter().enumerate(){out.add_face([a,b,c],self.slots[i],self.corners(i))?;out.add_face([a+size,c+size,b+size],self.slots[i],self.corners(i).map(|[a,b,c]|[a,c,b]))?;}
    // Preserve input face order for side faces, matching Dart insertion order.
    for(i,&[a,b,c])in self.f.iter().enumerate(){for(a,b)in [(a,b),(b,c),(c,a)]{if incidence[&(a.min(b),a.max(b))].len()!=1{continue}out.add_face([b,a,a+size],self.slots[i],Some([[1.,1.],[0.,1.],[0.,0.]]))?;out.add_face([b,a+size,b+size],self.slots[i],Some([[1.,1.],[0.,0.],[1.,0.]]))?;}}
   },ModifierKind::Mirror=>{
    let mut map=Vec::with_capacity(self.v.len());for(i,&p)in self.v.iter().enumerate(){if p[m.axis]==m.offset{map.push(i);}else{let mut q=p;q[m.axis]=2.*m.offset-p[m.axis];map.push(out.add_vertex(q)?);}}
    for(i,&f)in self.f.iter().enumerate(){out.add_face(f,self.slots[i],self.corners(i))?;}
    for(i,&[a,b,c])in self.f.iter().enumerate(){if [a,b,c].iter().all(|&j|map[j]==j){continue}out.add_face([map[a],map[c],map[b]],self.slots[i],self.corners(i).map(|[a,b,c]|[a,c,b]))?;}
   },ModifierKind::Array=>{
    for copy in 0..m.count{let start=copy*self.v.len();if copy>0{for &p in &self.v{let mut q=p;q[m.axis]+=copy as f64*m.offset;out.add_vertex(q)?;}}
     for(i,&f)in self.f.iter().enumerate(){out.add_face(f.map(|j|j+start),self.slots[i],self.corners(i))?;}}
   },ModifierKind::Subdivide|ModifierKind::Loop=>{
    let is_loop=matches!(m.kind,ModifierKind::Loop);
    if is_loop{for(i,p)in out.v.iter_mut().enumerate(){let n=&neighbours[i];let rim=&boundary[i];if n.is_empty(){continue}if !rim.is_empty(){*p=std::array::from_fn(|a|0.75*self.v[i][a]+0.125*rim.iter().map(|&j|self.v[j][a]).sum::<f64>());}else{let k=n.len() as f64;if k<3.{return Err("AVSM Loop valence".into())}let beta=(0.625-(0.375+0.25*(2.*std::f64::consts::PI/k).cos()).powi(2))/k;*p=std::array::from_fn(|a|(1.-k*beta)*self.v[i][a]+beta*n.iter().map(|&j|self.v[j][a]).sum::<f64>());}}}
    let mut edges=std::collections::BTreeMap::new();
    for(i,&[a,b,c])in self.f.iter().enumerate(){let mut mid=|a:usize,b:usize|->Result<usize,String>{if !is_loop{return out.midpoint(&mut edges,a,b)}let key=(a.min(b),a.max(b));if let Some(&i)=edges.get(&key){return Ok(i)}let e=&incidence[&key];let p=std::array::from_fn(|i|if e.len()==2{0.375*(self.v[a][i]+self.v[b][i])+0.125*(self.v[e[0].2][i]+self.v[e[1].2][i])}else{0.5*(self.v[a][i]+self.v[b][i])});let j=out.add_vertex(p)?;edges.insert(key,j);Ok(j)};let ab=mid(a,b)?;let bc=mid(b,c)?;let ca=mid(c,a)?;
     let local=self.corners(i).map(|[a,b,c]|{let mid=|a:[f64;2],b:[f64;2]|[(a[0]+b[0])*0.5,(a[1]+b[1])*0.5];[a,b,c,mid(a,b),mid(b,c),mid(c,a)]});
     for(f,ids)in [([a,ab,ca],[0,3,5]),([ab,b,bc],[3,1,4]),([ca,bc,c],[5,4,2]),([ab,bc,ca],[3,4,5])]{if is_loop{let n=cross(sub(self.v[b],self.v[a]),sub(self.v[c],self.v[a]));let [x,y,z]=f;let q=cross(sub(out.v[y],out.v[x]),sub(out.v[z],out.v[x]));if dot(n,q)<=0.{return Err("AVSM Loop flips face".into())}}out.add_face(f,self.slots[i],local.map(|u|ids.map(|j|u[j])))?;}
    }
   }
  }if out.v.iter().flatten().any(|x|!(-4.0..=4.0).contains(x)){return Err("AVSM evaluated coordinate limit".into())}Ok(out)
 }
}
include!("mesh_weights.rs");
include!("mesh_catmull_clark.rs");
include!("mesh_convex_bevel.rs");
include!("mesh_convex_boolean.rs");
fn evaluate_shapes852(d:&Document,keys:&[ShapeKey852])->Result<EvaluatedGeometry,String>{
 let bad=||"AVSM shape key data or topology invalid".to_string();
 if keys.is_empty()||keys.len()>16||d.curve_recipe.is_some()||d.displacement.is_some(){return Err(bad())}
 let (base,f)=match (&d.vertices,&d.faces){(Some(v),Some(f))=>(v.clone(),f.clone()),_=>geometry(d.primitive)};
 let mut v=base.clone();let mut names=std::collections::HashSet::new();names.insert("Basis");
 let valid=|pts:&[V]|pts.iter().flatten().all(|x|(-4.0..=4.0).contains(x))&&f.iter().all(|[a,b,c]|{
   let n=cross(sub(pts[*b],pts[*a]),sub(pts[*c],pts[*a]));dot(n,n)>1e-12
 });
 for k in keys {
   if k.name.is_empty()||k.name.trim()!=k.name||k.name.chars().count()>80||!names.insert(&k.name)||
     !k.valid_animation()||!(0.0..=1.0).contains(&k.value)||k.deltas.len()!=v.len()||k.deltas.iter().flatten().any(|x|!(-8.0..=8.0).contains(x)){return Err(bad())}
   let target:Vec<V>=base.iter().zip(&k.deltas).map(|(a,b)|std::array::from_fn(|i|a[i]+b[i])).collect();
   if !valid(&target){return Err(bad())}
   if !k.muted&&k.value!=0.0 {for (p,delta) in v.iter_mut().zip(&k.deltas){for axis in 0..3{p[axis]+=k.value*delta[axis];}}}
 }
 if !valid(&v){return Err(bad())}
 let slots=d.palette.as_ref().map_or_else(||vec![0;f.len()],|p|p.faces.clone());
 Ok(EvaluatedGeometry{v,f,slots,uv:d.uv.clone()})
}
fn evaluate_modifiers(d:&Document,displaced:Option<Vec<V>>)->Result<Option<EvaluatedGeometry>,String>{
 // Like the Blender virtual shape-key modifier, evaluate deltas before the skin.
 // AVS places its integrated armature before the explicit mesh modifier stack.
 let shaped=d.shape_keys852.as_ref().map(|keys|evaluate_shapes852(d,keys)).transpose()?;
 let deformed=if d.skin.is_some(){evaluate_skin(d,shaped)?}else{shaped};
 if d.modifiers.is_empty(){return Ok(deformed)}
 if d.modifiers.len()>8{return Err("AVSM modifier count".into())}
 let mut g=match deformed{Some(g)=>g,None=>{
  let (v,f)=match (&d.vertices,&d.faces){(Some(v),Some(f))=>(v.clone(),f.clone()),_=>geometry(d.primitive)};
  let slots=d.palette.as_ref().map_or_else(||vec![0;f.len()],|p|p.faces.clone());
  EvaluatedGeometry{v:displaced.unwrap_or(v),f,uv:d.uv.clone(),slots}
 }};let mut groups=d.logical_faces.clone();let mut weights=d.mesh_weights.clone().unwrap_or_default();
 for m in &d.modifiers{
  if matches!(m.kind,ModifierKind::GeometryNodes849){
   if m.axis!=0||m.offset!=0.||m.count!=1{return Err("Geometry Nodes: invalid modifier settings".into())}
   let graph=m.graph849.as_ref().ok_or("Geometry Nodes: missing graph")?;graph.validate()?;
   if m.enabled{if !weights.is_empty(){return Err("Geometry Nodes: mesh weights unsupported".into())}g=graph.eval(g)?;groups=None;}
   continue
  }
  if m.graph849.is_some(){return Err("Geometry Nodes: unexpected graph".into())}
  path_modifier_valid(m)?;
  boolean_operand_valid(m,d.palette.as_ref().map_or(0,|p|p.slots.len()))?;
  if matches!(m.kind,ModifierKind::CatmullClark){
   if m.axis>2||!(0.0..=1.0).contains(&m.offset)||!(1..=4).contains(&m.count){return Err("AVSM Catmull-Clark settings".into())}if !m.enabled{continue}
   for _ in 0..m.count{let (next,partition,next_weights)=g.catmull_clark(groups.as_ref().ok_or("AVSM Catmull-Clark requires saved logical faces")?,m.offset,&weights)?;g=next;groups=Some(partition);weights=next_weights;}
  }else if matches!(m.kind,ModifierKind::MeshBoolean){
   if !m.enabled{continue}if !weights.is_empty(){return Err("AVSM boolean does not preserve weights".into())}
   let (next,partition)=g.mesh_boolean(m)?;g=next;groups=Some(partition);
  }else if matches!(m.kind,ModifierKind::ConvexBevel){
   if m.axis>2||!(0.001..=1.0).contains(&m.offset)||!(1..=8).contains(&m.count){return Err("AVSM convex bevel settings".into())}if !m.enabled{continue}
   let (next,partition,next_weights)=g.convex_bevel(groups.as_ref().ok_or("AVSM convex bevel requires saved logical faces")?,&weights,m.axis,m.offset,m.count)?;g=next;groups=Some(partition);weights=next_weights;
  }else{if m.enabled&&!weights.is_empty()&&!matches!(m.kind,ModifierKind::Smooth|ModifierKind::CurveBend|ModifierKind::CurvePath){return Err("AVSM modifier does not preserve mesh weights".into())}let old=g.f.clone();g=g.stage(m)?;if g.f!=old{groups=None;}}
 }Ok(Some(g))
}
/// Same area-weighted vertex displacement as the shared editor. No topology changes.
fn displaced(d:&Document)->Result<Option<Vec<V>>,String>{
 let Some(m)=&d.displacement else{return Ok(None)};
 if !m.image.valid()||m.image.width>256||m.image.height>256||!(-2.0..=2.0).contains(&m.strength)||!(0.0..=1.0).contains(&m.midpoint){return Err("AVSM displacement limits".into())}
 let uv=d.uv.as_ref().ok_or("AVSM displacement requires UV")?;
 if !m.enabled||m.strength==0.{return Ok(None)}
 let (v,f)=match (&d.vertices,&d.faces){(Some(v),Some(f))=>(v.clone(),f.clone()),_=>geometry(d.primitive)};
 let mut normals=vec![[0.;3];v.len()];let mut heights=vec![0.;v.len()];let mut weights=vec![0.;v.len()];let rgba=m.image.rgba();
 for (i,&[a,b,c]) in f.iter().enumerate(){let n=cross(sub(v[b],v[a]),sub(v[c],v[a]));let area=dot(n,n).sqrt();
  for (j,k) in [a,b,c].into_iter().enumerate(){let [u,vv]=uv[3*i+j];let x=(u*m.image.width as f64).floor().clamp(0.,(m.image.width-1) as f64) as usize;let y=((1.-vv)*m.image.height as f64).floor().clamp(0.,(m.image.height-1) as f64) as usize;let p=(y*m.image.width as usize+x)*4;
   let h=(0.2126*rgba[p] as f64+0.7152*rgba[p+1] as f64+0.0722*rgba[p+2] as f64)/255.;
   for t in 0..3{normals[k][t]+=n[t];}heights[k]+=area*h;weights[k]+=area;
  }}
 let mut out=v.clone();for i in 0..v.len(){if weights[i]==0.{continue}let len=dot(normals[i],normals[i]).sqrt();if len<=1e-6{return Err("AVSM displacement vertex normal undefined".into())}let delta=(heights[i]/weights[i]-m.midpoint)*m.strength;for t in 0..3{out[i][t]+=normals[i][t]/len*delta;}}
 if out.iter().flatten().any(|x|!(-4.0..=4.0).contains(x)){return Err("AVSM displaced coordinates outside limits".into())}
 for [a,b,c] in f{let n=cross(sub(v[b],v[a]),sub(v[c],v[a]));let q=cross(sub(out[b],out[a]),sub(out[c],out[a]));if dot(n,q)<=0.||dot(q,q)<=1e-12{return Err("AVSM displacement flips or collapses face".into())}}
 Ok(Some(out))
}
fn read_environment<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Environment>,D::Error>{Environment::deserialize(d).map(Some)}
fn default_normal_strength()->f64{1.}
// Portable, bounded opaque RGB8 map, row-major from top left. No external file references.
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct Texture{pub(crate) width:u32,pub(crate) height:u32,rgb_hex:String}
impl Texture{
 pub(crate) fn valid(&self)->bool{(1..=1024).contains(&self.width)&&(1..=1024).contains(&self.height)&&self.rgb_hex.len()==(self.width*self.height*6) as usize&&self.rgb_hex.bytes().all(|b|b.is_ascii_digit()||(b'a'..=b'f').contains(&b))}
 pub(crate) fn rgba(&self)->Vec<u8>{let digit=|b:u8|if b<=b'9'{b-b'0'}else{b-b'a'+10};let mut out=Vec::with_capacity((self.width*self.height*4) as usize);for p in self.rgb_hex.as_bytes().chunks_exact(6){for j in 0..3{out.push(digit(p[2*j])*16+digit(p[2*j+1]));}out.push(255);}out}
}
pub(crate) fn read_texture<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Texture>,D::Error>{Texture::deserialize(d).map(Some)}
fn read_logical_faces<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Vec<Vec<usize>>>,D::Error>{Vec::<Vec<usize>>::deserialize(d).map(Some)}
fn validate_logical_faces(groups:&[Vec<usize>],faces:&[[usize;3]])->Result<(),String>{
 use std::collections::{BTreeMap,BTreeSet};
 let bad=|| "AVSM logical face partition invalid".to_string();
 if groups.is_empty()||groups.len()>faces.len(){return Err(bad())}
 let mut used=BTreeSet::new();
 for g in groups {
  if g.is_empty()||g.len()>64||g.iter().any(|&i|i>=faces.len()||!used.insert(i)){return Err(bad())}
  if g.len()==1{continue}
  let mut edges=BTreeMap::<(usize,usize),Vec<bool>>::new();let mut vertices=BTreeSet::new();
  for &i in g{let t=faces[i];vertices.extend(t);for j in 0..3{let(a,b)=(t[j],t[(j+1)%3]);edges.entry((a.min(b),a.max(b))).or_default().push(a<b);}}
  let mut next=BTreeMap::new();let mut incoming=BTreeSet::new();
  for ((a,b),h) in edges {if h.len()>2||h.len()==2&&h[0]==h[1]{return Err(bad())}if h.len()==1{let(a,b)=if h[0]{(a,b)}else{(b,a)};if next.insert(a,b).is_some()||!incoming.insert(b){return Err(bad())}}}
  if next.len()!=g.len()+2||vertices.len()!=next.len()||!next.keys().all(|i|incoming.contains(i)){return Err(bad())}
  let start=*next.keys().next().ok_or_else(bad)?;let mut at=start;let mut seen=BTreeSet::new();
  loop{if !seen.insert(at){return Err(bad())}at=*next.get(&at).ok_or_else(bad)?;if at==start{break}}
  if seen.len()!=next.len(){return Err(bad())}
 }
 if used.len()!=faces.len(){return Err(bad())}Ok(())
}
fn read_uv_seams<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Vec<[usize;2]>>,D::Error>{Vec::<[usize;2]>::deserialize(d).map(Some)}
fn read_uv<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<Vec<[f64;2]>>,D::Error>{Vec::<[f64;2]>::deserialize(d).map(Some)}
fn read_render<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<RenderSettings>,D::Error>{RenderSettings::deserialize(d).map(Some)}
pub fn is_native(path:&str)->bool{Path::new(path).extension().and_then(|x|x.to_str()).is_some_and(|x|x.eq_ignore_ascii_case("avsm"))}
fn load_base(path:&str)->Result<Document,String>{
 let f=File::open(path).map_err(|e|e.to_string())?;let meta=f.metadata().map_err(|e|e.to_string())?;
 if !meta.is_file()||meta.len()>LIMIT{return Err("AVSM must be a regular file <= 16 MiB".into())}
 let mut bytes=Vec::new();f.take(LIMIT+1).read_to_end(&mut bytes).map_err(|e|e.to_string())?;
 if bytes.len() as u64>LIMIT{return Err("AVSM size limit".into())}
 let doc:Document=serde_json::from_slice(&bytes).map_err(|e|e.to_string())?;validate(&doc)?;Ok(doc)
}
fn load(path:&str)->Result<Document,String>{load_at853(path,None)}
fn load_at853(path:&str,time:Option<[u64;2]>)->Result<Document,String>{
 let mut doc=load_base(path)?;
 if let (Some(us),Some(keys))=(shape_time853(time),&mut doc.shape_keys852){
  let overlay:Vec<_>=doc.action_nla868.iter().flat_map(|s|s.strips().iter()).filter_map(|s|s.sample(us).map(|x|(s,x))).collect();
  for key in keys{
   key.value=key.value_at(us);
   for &(strip,(at,weight)) in &overlay{if let Some(track)=strip.shapes.iter().find(|s|s.name==key.name){key.value+=(shape_sample868(&track.keys,key.value,at)-key.value)*weight;}}
  }
 }
 if let (Some(us),Some(s))=(shape_time853(time),&mut doc.skin){
  if !s.animation857.is_empty()||!s.layers860.is_empty()||doc.action_nla868.is_some(){sample_bone_layers860(s,us,doc.action_nla868.as_ref());}
 }
 // Only the transient render document is evaluated; source bytes remain untouched.
 let displaced_vertices=displaced(&doc)?;
 if let Some(g)=evaluate_modifiers(&doc,displaced_vertices.clone())?{doc.vertices=Some(g.v);doc.faces=Some(g.f);doc.uv=g.uv;if let Some(p)=&mut doc.palette{p.faces=g.slots;}doc.schema=2;}
 else if let Some(v)=displaced_vertices{if doc.faces.is_none(){doc.faces=Some(geometry(doc.primitive).1);}doc.vertices=Some(v);doc.schema=2;}
 doc.action_nla868=None;doc.shape_keys852=None;doc.skin=None;doc.displacement=None;doc.modifiers.clear();doc.logical_faces=None;doc.mesh_weights=None;doc.curve_recipe=None;doc.uv_seams=None;Ok(doc)
}
fn validate(d:&Document)->Result<(),String>{
 if let Some(stack)=&d.action_nla868{
  let strips=stack.strips();
  if !(1..=8).contains(&strips.len())||strips.iter().flat_map(|s|&s.bones).map(|b|b.keys.len()).sum::<usize>()>8192
      ||strips.iter().flat_map(|s|&s.shapes).map(|b|b.keys.len()).sum::<usize>()>16384{return Err("AVSM imported NLA stack limit".into())}
  for s in strips{
  let mut ids=std::collections::BTreeSet::new();let mut names=std::collections::BTreeSet::new();
  if s.index>=16||s.name.trim().is_empty()||s.name.chars().count()>80||s.start_us>=s.end_us||s.end_us>86_400_000_000||s.end()>86_400_000_000||s.weight>100||s.fade_in_us>s.end_us.saturating_sub(s.start_us)||s.fade_out_us>s.end_us.saturating_sub(s.start_us)
    ||s.bones.len()>128||s.shapes.len()>16||(s.bones.is_empty()&&s.shapes.is_empty())
    ||s.bones.iter().map(|b|b.keys.len()).sum::<usize>()>8192
    ||s.bones.iter().any(|b|d.skin.is_none()||!(1..=7).contains(&b.mask)||!ids.insert(b.joint)||!d.armature.as_ref().is_some_and(|a|a.iter().any(|j|j.id==b.joint))
      ||!(1..=256).contains(&b.keys.len())||b.keys.iter().any(|k|k.us>86_400_000_000||!k.trs858.valid()||!k.rotation.iter().all(|a|(-360.0..=360.0).contains(a)))
      ||b.keys.windows(2).any(|w|w[0].us>=w[1].us))
    ||s.shapes.iter().any(|t|!names.insert(t.name.as_str())||!d.shape_keys852.as_ref().is_some_and(|keys|keys.iter().any(|k|k.name==t.name))
      ||!(1..=256).contains(&t.keys.len())||t.keys.iter().any(|k|k.us>86_400_000_000||!(0.0..=1.0).contains(&k.value))||t.keys.windows(2).any(|w|w[0].us>=w[1].us))
   {return Err("AVSM invalid imported NLA strip or incompatible binding".into())}
  }
 }
 if let Some(rig)=&d.armature{validate_armature(rig)?;}
 if !matches!(d.schema,1|2)||!d.rotation.iter().all(|x|(-180.0..=180.0).contains(x))||!d.scale.iter().all(|x|(0.25..=1.5).contains(x)){return Err("AVSM schema, rotation or scale outside limits".into())}
 if !(0.0..=180.0).contains(&d.smooth_angle){return Err("AVSM smooth_angle outside limits".into())}
 if d.shader_graph.as_ref().is_some_and(|g|!g.valid()){return Err("AVSM shader graph invalid".into())}
 if d.environment.as_ref().is_some_and(|e|!e.valid()){return Err("AVSM HDR environment invalid".into())}
 if d.render.is_some_and(|r|!r.valid()){return Err("AVSM render settings outside limits".into())}
 match (d.schema,&d.vertices,&d.faces){
 (1,None,None)=>{},
 (2,Some(v),Some(f))=>{
 if !(3..=MAX_VERTICES).contains(&v.len())||!(1..=MAX_FACES).contains(&f.len())||!v.iter().flatten().all(|x|(-4.0..=4.0).contains(x)){return Err("AVSM geometry limits".into())}
 for &[a,b,c] in f {if a>=v.len()||b>=v.len()||c>=v.len()||a==b||b==c||a==c{return Err("AVSM invalid triangle indices".into())}let n=cross(sub(v[b],v[a]),sub(v[c],v[a]));if dot(n,n)<=1e-12{return Err("AVSM degenerate triangle".into())}}
 },_=>return Err("AVSM schema/geometry mismatch".into())
 }
 if let Some(mask)=&d.sculpt_mask898{
  let count=d.vertices.as_ref().map(|v|v.len()).unwrap_or_else(||geometry(d.primitive).0.len());
  if mask.len()!=count||mask.iter().any(|x|!x.is_finite()||!(0.0..=1.0).contains(x)){
   return Err("AVSM sculpt_mask898 requires one finite 0..1 value per base vertex".into());
  }
 }
 if let Some(seams)=&d.uv_seams{
  let faces=d.faces.clone().unwrap_or_else(||geometry(d.primitive).1);let mut edges=std::collections::BTreeSet::new();for f in &faces{for j in 0..3{let a=f[j];let b=f[(j+1)%3];edges.insert([a.min(b),a.max(b)]);}}
  let mut seen=std::collections::BTreeSet::new();if seams.is_empty()||seams.len()>edges.len()||seams.iter().any(|e|!edges.contains(e)||!seen.insert(*e))||d.curve_recipe.is_some()||d.modifiers.iter().any(|m|m.enabled&&!matches!(m.kind,ModifierKind::Smooth|ModifierKind::CurveBend|ModifierKind::CurvePath)){return Err("AVSM UV seams invalid or incompatible topology modifier".into())}
 }
 if let Some(groups)=&d.logical_faces{if let Some(f)=&d.faces{validate_logical_faces(groups,f)?;}else{validate_logical_faces(groups,&geometry(d.primitive).1)?;}}
 if let Some(w)=&d.mesh_weights{let (v,f)=match (&d.vertices,&d.faces){(Some(v),Some(f))=>(v.clone(),f.clone()),_=>geometry(d.primitive)};w.validate(d.logical_faces.as_deref(),&f,v.len())?;}
 if let Some(p)=&d.palette{let count=d.faces.as_ref().map(|f|f.len()).unwrap_or_else(||geometry(d.primitive).1.len());if p.slots.is_empty()||p.slots.len()>15||p.faces.len()!=count||p.faces.iter().any(|&i|i>p.slots.len())||p.slots.iter().any(|m|!m.valid()||!(0.0..=2.0).contains(&m.normal_strength)||m.normal_map.is_none()&&m.normal_strength!=1.){return Err("AVSM material palette invalid".into())}}
 if d.uv.is_none()&&(d.shader_graph.as_ref().is_some_and(|g|g.live())||d.palette.iter().flat_map(|p|p.slots.iter()).any(|m|m.shader_graph.as_ref().is_some_and(|g|g.live()))){return Err("AVSM live graph requires UV".into())}
 if let Some(uv)=&d.uv{let count=d.faces.as_ref().map(|f|f.len()).unwrap_or_else(||geometry(d.primitive).1.len());if uv.len()!=count*3||!uv.iter().flatten().all(|x|(-100.0..=100.0).contains(x)){return Err("AVSM UV coordinates invalid".into())}}
 if !(0.0..=2.0).contains(&d.normal_strength)||d.normal_map.is_none()&&d.normal_strength!=1.{return Err("AVSM normal strength invalid".into())}
 let maps=d.texture.iter().chain(d.normal_map.iter()).chain(d.orm_map.iter()).chain(d.palette.iter().flat_map(|p|p.slots.iter().flat_map(|m|m.texture.iter().chain(m.normal_map.iter()).chain(m.orm_map.iter()))));let mut pixels=d.shader_graph.as_ref().map_or(0,|g|g.image_pixels())+d.palette.iter().flat_map(|p|p.slots.iter()).filter_map(|m|m.shader_graph.as_ref()).map(|g|g.image_pixels()).sum::<u64>();
 if pixels>MAX_TEXTURE_PIXELS{return Err("AVSM aggregate graph image pixel budget".into())}
 if let Some(m)=&d.displacement{if !m.image.valid(){return Err("AVSM displacement image invalid".into())}pixels+=u64::from(m.image.width)*u64::from(m.image.height);if pixels>MAX_TEXTURE_PIXELS{return Err("AVSM displacement image budget".into())}}
 for t in maps{if d.uv.is_none()||!t.valid(){return Err("AVSM texture requires UV and valid bounded RGB8 data".into())}pixels+=u64::from(t.width)*u64::from(t.height);if pixels>MAX_TEXTURE_PIXELS{return Err("AVSM aggregate texture pixel budget".into())}}
 validate_curve_recipe(d)?;
 evaluate_modifiers(d,displaced(d)?)?;
 Ok(())
}
pub fn metadata(path:&str)->Result<Value,String>{
 let raw=load_base(path)?;let mut m=json!({"mesh_profile":true,"width":WIDTH,"height":HEIGHT});
 if let Some(b)=&raw.gltf_actions867{if let (Some(a),Some(i))=(b["actions"].as_array(),b["active"].as_u64()){if (2..=16).contains(&a.len())&&(i as usize)<a.len(){if let Some(name)=a[i as usize]["name"].as_str().filter(|v|v.chars().count()<=80){m["gltf_action867"]=json!(name);}}}}
 // Bone-only clips also require the shared source clock, even when the
 // asset has no shape keys or holds only imported Action snapshots.
 if let Some(s)=raw.skin.as_ref().filter(|s|!s.animation857.is_empty()||!s.layers860.is_empty()){
  m["bone_animated861"]=json!(true);
  let end=if !s.layers860.is_empty(){
   s.layers860.iter().map(|l|l.strip.offset_us.saturating_add(l.strip.duration_us())).max().unwrap_or(0)
  }else if let Some(t)=s.strip859.as_ref(){
   t.offset_us.saturating_add(t.duration_us())
  }else{
   s.animation857.iter().flat_map(|t|t.keys.iter().map(|k|k.us)).max().unwrap_or(0)
  };
  if end>0 {m["bone_duration_us864"]=json!(end);}
 }
 if let Some(stack)=&raw.action_nla868{
  let strips=stack.strips();m["gltf_nla868"]=json!(strips[0].name);
  m["gltf_nla_count869"]=json!(strips.len());
  if let Some(end)=strips.iter().filter(|s|!s.bones.is_empty()).map(|s|s.end()).max(){
    m["bone_animated861"]=json!(true);m["bone_duration_us864"]=json!(end.max(m["bone_duration_us864"].as_u64().unwrap_or(0)));
  }
 }
 if let Some(keys)=raw.shape_keys852{
  let mut times:Vec<_>=keys.iter().flat_map(|k|k.animation853.iter().map(|f|f.us)).collect();
  if let Some(stack)=&raw.action_nla868{for s in stack.strips(){if !s.shapes.is_empty(){times.extend([s.offset_us,s.end()]);}}}
  times.sort_unstable();times.dedup();if !times.is_empty(){m["shape_key_times853"]=json!(times);}
 }
 Ok(m)
}
pub fn dimensions(meta:&Value)->Option<[u32;2]>{(meta.get("mesh_profile").and_then(Value::as_bool)==Some(true)&&meta.get("width").and_then(Value::as_u64)==Some(WIDTH as u64)&&meta.get("height").and_then(Value::as_u64)==Some(HEIGHT as u64)).then_some([WIDTH,HEIGHT])}
fn round_preset(sphere:bool)->(Vec<V>,Vec<[usize;3]>){
 let sides=12;let rings=if sphere{5}else{2};let mut v=vec![[0.,1.,0.]];let mut f=Vec::new();
 for r in 0..rings{let theta=std::f64::consts::PI*(r+1) as f64/(rings+1) as f64;let radius=if sphere{theta.sin()}else{1.};let y=if sphere{theta.cos()}else if r==0{1.}else{-1.};for i in 0..sides{let a=2.*std::f64::consts::PI*i as f64/sides as f64;v.push([radius*a.cos(),y,radius*a.sin()]);}}
 let bottom=v.len();v.push([0.,-1.,0.]);
 for i in 0..sides{let j=(i+1)%sides;f.push([0,1+j,1+i]);for r in 0..rings-1{let a=1+r*sides+i;let b=1+r*sides+j;let c=a+sides;let d=b+sides;f.push([a,b,d]);f.push([a,d,c]);}f.push([bottom,1+(rings-1)*sides+i,1+(rings-1)*sides+j]);}(v,f)
}
fn geometry(p:Primitive)->(Vec<V>,Vec<[usize;3]>){
 let mut v=vec![[-1.,-1.,-1.],[1.,-1.,-1.],[1.,-1.,1.],[-1.,-1.,1.]];
 let mut f=vec![[0,1,2],[0,2,3]]; // bottom, outward -Y
 match p{Primitive::Cube=>{v.extend([[-1.,1.,-1.],[1.,1.,-1.],[1.,1.,1.],[-1.,1.,1.]]);f.extend([[4,7,6],[4,6,5],[0,4,5],[0,5,1],[1,5,6],[1,6,2],[2,6,7],[2,7,3],[3,7,4],[3,4,0]]);},Primitive::Pyramid=>{v.push([0.,1.,0.]);f.extend([[0,4,1],[1,4,2],[2,4,3],[3,4,0]]);},Primitive::Cylinder=>return round_preset(false),Primitive::Sphere=>return round_preset(true)}(v,f)
}
fn rotate(mut v:V,d:&Document)->V{
 for i in 0..3{v[i]*=d.scale[i];}
 let [x,y,z]=d.rotation.map(f64::to_radians);let(s,c)=x.sin_cos();v=[v[0],c*v[1]-s*v[2],s*v[1]+c*v[2]];
 let(s,c)=y.sin_cos();v=[c*v[0]+s*v[2],v[1],-s*v[0]+c*v[2]];
 let(s,c)=z.sin_cos();[c*v[0]-s*v[1],s*v[0]+c*v[1],v[2]]
}
fn sub(a:V,b:V)->V{[a[0]-b[0],a[1]-b[1],a[2]-b[2]]}
fn cross(a:V,b:V)->V{[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]}
fn dot(a:V,b:V)->f64{a[0]*b[0]+a[1]*b[1]+a[2]*b[2]}
// Edge-connected corner fans, ported from StudioMeshEditing480.CornerNormals481.
fn unit(n:V,fallback:V)->V{let l=dot(n,n).sqrt();if l>1e-12{n.map(|x|x/l)}else{fallback}}
fn root(parents:&mut [usize],mut i:usize)->usize{while parents[i]!=i{parents[i]=parents[parents[i]];i=parents[i];}i}
fn corner_normals(v:&[V],f:&[[usize;3]],angle:f64)->Vec<[V;3]>{
 let raw:Vec<_>=f.iter().map(|[a,b,c]|cross(sub(v[*b],v[*a]),sub(v[*c],v[*a]))).collect();
 let units:Vec<_>=raw.iter().map(|&n|unit(n,[0.,0.,1.])).collect();
 if angle==0.{return units.into_iter().map(|n|[n;3]).collect()}
 let mut parents:Vec<_>=(0..f.len()*3).collect();let mut edges=std::collections::BTreeMap::<(usize,usize),Vec<usize>>::new();
 for (i,face) in f.iter().enumerate(){for j in 0..3{let(a,b)=(face[j],face[(j+1)%3]);edges.entry((a.min(b),a.max(b))).or_default().push(i);}}
 let threshold=angle.to_radians().cos();
 for ((a,b),faces) in edges{if faces.len()!=2{continue}let(i,j)=(faces[0],faces[1]);if dot(units[i],units[j])+1e-6<threshold{continue}for vertex in [a,b]{let x=root(&mut parents,i*3+f[i].iter().position(|&k|k==vertex).unwrap());let y=root(&mut parents,j*3+f[j].iter().position(|&k|k==vertex).unwrap());parents[y]=x;}}
 let mut sums=vec![[0.;3];parents.len()];for i in 0..parents.len(){let r=root(&mut parents,i);for k in 0..3{sums[r][k]+=raw[i/3][k];}}
 (0..f.len()).map(|i|std::array::from_fn(|j|unit(sums[root(&mut parents,i*3+j)],units[i]))).collect()
}
fn normal_to_camera(n:V,d:&Document,r:RenderSettings)->V{
 // rotate() applies scale, so predivide twice for inverse transpose.
 unit(r.camera(rotate(std::array::from_fn(|i|n[i]/(d.scale[i]*d.scale[i])),d)),[0.,0.,1.])
}
fn edge(a:V,b:V,x:f64,y:f64)->f64{(b[0]-a[0])*(y-a[1])-(b[1]-a[1])*(x-a[0])}
// In perspective mode projected z is reciprocal camera distance. It is affine
// in screen-space barycentric coordinates and larger values are nearer.
fn triangle_shaded(out:&mut image::RgbaImage,depth:&mut [f64],p:[V;3],opacity:f64,shade:impl Fn([f64;3])->([u8;3],f64)){
 if opacity<=0.{return}let [a,b,c]=p;let area=edge(a,b,c[0],c[1]);if area.abs()<1e-9{return}
 let bound=|axis:usize,max:f64|{let lo=a[axis].min(b[axis]).min(c[axis]).floor().clamp(0.,max) as u32;let hi=a[axis].max(b[axis]).max(c[axis]).ceil().clamp(0.,max) as u32;(lo,hi)};
 let (x0,x1)=bound(0,WIDTH as f64);let(y0,y1)=bound(1,HEIGHT as f64);
 for y in y0..y1{for x in x0..x1{let(px,py)=(x as f64+0.5,y as f64+0.5);let u=edge(b,c,px,py)/area;let v=edge(c,a,px,py)/area;let w=1.-u-v;if u< -1e-9||v< -1e-9||w< -1e-9{continue}
 if opacity<1.{let top_left=|a:V,b:V|{let (a,b)=if area>0.{(a,b)}else{(b,a)};let dy=b[1]-a[1];dy<0.||(dy==0.&&b[0]>a[0])};if (u.abs()<1e-9&&!top_left(b,c))||(v.abs()<1e-9&&!top_left(c,a))||(w.abs()<1e-9&&!top_left(a,b)){continue}}
 let z=u*a[2]+v*b[2]+w*c[2];let index=(y*WIDTH+x) as usize;if z>depth[index]{let (rgb,alpha)=shade([u,v,w]);if alpha<=0.{continue}if opacity>=1.{depth[index]=z;out.put_pixel(x,y,image::Rgba([rgb[0],rgb[1],rgb[2],255]));}else{let old=out.get_pixel(x,y).0;out.put_pixel(x,y,image::Rgba(source_over(rgb,alpha,old)));}}
 }}
}
fn source_over(rgb:[u8;3],alpha:f64,bg:[u8;4])->[u8;4]{let back=bg[3] as f64/255.*(1.-alpha);let a=alpha+back;if (a*255.).round()==0.{return [0;4]}std::array::from_fn(|i|if i==3{(a*255.).round() as u8}else{((rgb[i] as f64*alpha+bg[i] as f64*back)/a).round() as u8})}
#[cfg(test)]
fn triangle(out:&mut image::RgbaImage,depth:&mut [f64],p:[V;3],rgb:[u8;3]){triangle_shaded(out,depth,p,1.,|_|(rgb,1.))}
// Independent CPU reference for projection and per-pixel corner normal lighting.
fn face_material(d:&Document,i:usize)->(RenderSettings,[u8;3]){
 let r=d.render.unwrap_or_default();if let Some(p)=&d.palette{let slot=p.faces[i];if slot>0{let m=&p.slots[slot-1];return (m.apply(r),m.rgb)}}(r,d.rgb)
}
fn projected_triangles(d:&Document)->Vec<(usize,[V;3],[V;3],V,RenderSettings,[u8;3],Option<(V,f64)>)>{
 let(v,f)=match (&d.vertices,&d.faces){(Some(v),Some(f))=>(v.clone(),f.clone()),_=>geometry(d.primitive)};
 let normals=corner_normals(&v,&f,d.smooth_angle);let settings=d.render.unwrap_or_default();let v:Vec<_>=v.into_iter().map(|p|settings.camera(rotate(p,d))).collect();
 let mut out=Vec::with_capacity(f.len());
 for (face,[i,j,k]) in f.into_iter().enumerate(){let(a,b,c)=(v[i],v[j],v[k]);let n=cross(sub(b,a),sub(c,a));let length=dot(n,n).sqrt();if length<1e-9{continue}let (material,color)=face_material(d,face);let normal=unit(n,[0.,0.,1.]);let corners=if d.smooth_angle==0.{[normal;3]}else{normals[face].map(|n|normal_to_camera(n,d,settings))};out.push((face,[settings.project(a),settings.project(b),settings.project(c)],corners,normal,material,color,d.uv.as_ref().and_then(|uv|tangent_frame([a,b,c],[uv[face*3],uv[face*3+1],uv[face*3+2]],normal))));}out
}
// Tangent in transformed camera space, with mirrored UV handedness.
fn tangent_frame(p:[V;3],uv:[[f64;2];3],n:V)->Option<(V,f64)>{
 let e1=sub(p[1],p[0]);let e2=sub(p[2],p[0]);let du1=uv[1][0]-uv[0][0];let dv1=uv[1][1]-uv[0][1];let du2=uv[2][0]-uv[0][0];let dv2=uv[2][1]-uv[0][1];let det=du1*dv2-du2*dv1;
 if det.abs()<1e-8{return None}let t:V=std::array::from_fn(|i|(e1[i]*dv2-e2[i]*dv1)/det);let b:V=std::array::from_fn(|i|(e2[i]*du1-e1[i]*du2)/det);if dot(t,t)<1e-16||dot(b,b)<1e-16{return None}let t=unit(t,[1.,0.,0.]);Some((t,if dot(cross(n,t),b)<0.{-1.}else{1.}))
}
fn mapped_normal(n:V,frame:Option<(V,f64)>,sample:[u8;3],strength:f64)->V{
 let Some((t,sign))=frame else{return n};if strength==0.{return n}let t:V=std::array::from_fn(|i|t[i]-n[i]*dot(n,t));if dot(t,t)<1e-12{return n}let t=unit(t,[1.,0.,0.]);let b=cross(n,t).map(|x|x*sign);
 let q=sample.map(|x|((x as f64-128.)/127.).clamp(-1.,1.));let result:V=std::array::from_fn(|i|strength*(q[0]*t[i]+q[1]*b[i])+q[2]*n[i]);if dot(result,result)<=1e-12{n}else{unit(result,n)}
}
fn sample_normal(pixels:&[u8],width:u32,height:u32,uv:[f64;2])->[u8;3]{sample_tint(pixels,width,height,uv,[255;3])}
fn sample_tint(pixels:&[u8],width:u32,height:u32,uv:[f64;2],rgb:[u8;3])->[u8;3]{
 let x=(uv[0]*width as f64).floor().clamp(0.,(width-1) as f64) as usize;
 let y=((1.-uv[1])*height as f64).floor().clamp(0.,(height-1) as f64) as usize;
 let i=(y*width as usize+x)*4;std::array::from_fn(|j|((rgb[j] as u32*pixels[i+j] as u32+127)/255) as u8)
}
// Index zero is the legacy global map (or white); explicit maps override per material.
fn texture_slot(d:&Document,face:usize)->usize{if let Some(p)=&d.palette{let slot=p.faces[face];if slot>0&&(p.slots[slot-1].texture.is_some()||p.slots[slot-1].normal_map.is_some()||p.slots[slot-1].orm_map.is_some()||d.orm_map.is_some()||p.slots[slot-1].shader_graph.as_ref().is_some_and(|g|g.live())||d.shader_graph.as_ref().is_some_and(|g|g.live())){return slot}}0}
fn graph_programs(d:&Document)->Vec<crate::mesh_shader_graph::GraphProgram>{
 let compile=|g:Option<&crate::mesh_shader_graph::Graph>|g.map_or_else(crate::mesh_shader_graph::GraphProgram::disabled,|g|g.program());
 let mut programs=vec![compile(d.shader_graph.as_ref())];if let Some(p)=&d.palette{programs.extend(p.slots.iter().map(|m|compile(m.shader_graph.as_ref())));}programs
}
fn texture_maps(d:&Document)->Vec<Option<(Vec<u8>,[u32;2])>>{let decode=|t:&Texture|(t.rgba(),[t.width,t.height]);let mut maps=vec![d.texture.as_ref().map(decode)];if let Some(p)=&d.palette{maps.extend(p.slots.iter().map(|m|m.texture.as_ref().map(decode)));}maps}
type PixelMap=Option<(Vec<u8>,[u32;2])>;
fn decode_map(t:Option<&Texture>)->PixelMap{t.map(|t|(t.rgba(),[t.width,t.height]))}
fn data_maps(d:&Document)->(Vec<PixelMap>,Vec<PixelMap>,Vec<f32>){
 let mut orm=vec![decode_map(d.orm_map.as_ref())];let mut normals=vec![None];let mut strengths=vec![0.];
 if let Some(p)=&d.palette{for m in &p.slots{orm.push(decode_map(m.orm_map.as_ref()));normals.push(decode_map(m.normal_map.as_ref()));strengths.push(m.normal_strength as f32);}}
 (orm,normals,strengths)
}
fn orm_factors(mut r:RenderSettings,pixel:[u8;3])->RenderSettings{r.occlusion*=pixel[0] as f64/255.;r.roughness*=pixel[1] as f64/255.;r.metallic*=pixel[2] as f64/255.;r}
// Directional shadow map in camera coordinates. The permitted transformed mesh fits in radius sqrt(3)*6.
pub(crate) const SHADOW_SIZE:u32=512;
const SHADOW_EXTENT:f64=12.;
struct ShadowMap{depth:Vec<f64>,basis:[V;3]}
impl ShadowMap{
 fn basis(light:V)->[V;3]{let l=unit(light,[0.,0.,1.]);let up=if l[1].abs()>0.99{[1.,0.,0.]}else{[0.,1.,0.]};let x=unit(cross(up,l),[1.,0.,0.]);[x,cross(l,x),l]}
 fn project(basis:[V;3],p:V)->V{let q=basis.map(|a|dot(a,p));let size=SHADOW_SIZE as f64;[(0.5+q[0]/(2.*SHADOW_EXTENT))*size,(0.5-q[1]/(2.*SHADOW_EXTENT))*size,q[2]]}
 fn build(d:&Document,graphs:&[crate::mesh_shader_graph::GraphProgram])->Option<Self>{let r=d.render.unwrap_or_default();if r.shadow_strength==0.{return None}let basis=Self::basis(r.light());let size=SHADOW_SIZE as usize;let mut depth=vec![f64::NEG_INFINITY;size*size];let(v,f)=match (&d.vertices,&d.faces){(Some(v),Some(f))=>(v.clone(),f.clone()),_=>geometry(d.primitive)};let v:Vec<_>=v.into_iter().map(|p|Self::project(basis,r.camera(rotate(p,d)))).collect();for (i,face) in f.iter().enumerate(){if pass_opacity(face_material(d,i).0,&graphs[texture_slot(d,i)])<1.{continue}let [a,b,c]=face.map(|j|v[j]);let area=edge(a,b,c[0],c[1]);if area.abs()<1e-9{continue}let bound=|axis:usize| (a[axis].min(b[axis]).min(c[axis]).floor().clamp(0.,size as f64) as usize,a[axis].max(b[axis]).max(c[axis]).ceil().clamp(0.,size as f64) as usize);let(x0,x1)=bound(0);let(y0,y1)=bound(1);for y in y0..y1{for x in x0..x1{let(px,py)=(x as f64+0.5,y as f64+0.5);let u=edge(b,c,px,py)/area;let v=edge(c,a,px,py)/area;let w=1.-u-v;if u>= -1e-9&&v>= -1e-9&&w>= -1e-9{let z=u*a[2]+v*b[2]+w*c[2];let i=y*size+x;depth[i]=depth[i].max(z);}}}}Some(Self{depth,basis})}
 fn visibility(&self,p:V,r:RenderSettings)->f64{let q=Self::project(self.basis,p);let size=SHADOW_SIZE as i32;let x=q[0].floor() as i32;let y=q[1].floor() as i32;let mut blocked=0;for dy in -1..=1{for dx in -1..=1{let(a,b)=(x+dx,y+dy);if a>=0&&b>=0&&a<size&&b<size&&self.depth[(b*size+a) as usize]>q[2]+r.shadow_bias{blocked+=1;}}}1.-r.shadow_strength*blocked as f64/9.}
}
fn raster(d:&Document)->image::RgbaImage{
 let mut out=image::RgbaImage::new(WIDTH,HEIGHT);let mut depth=vec![f64::NEG_INFINITY;(WIDTH*HEIGHT) as usize];
 let environment=d.environment.as_ref().map(Environment::atlas);let settings=d.render.unwrap_or_default();if settings.environment_background{if let Some(atlas)=environment.as_deref(){for (x,y,pixel) in out.enumerate_pixels_mut(){*pixel=image::Rgba(background_color(atlas,settings,x as f64+0.5,y as f64+0.5));}}}let maps=texture_maps(d);let normal_map=decode_map(d.normal_map.as_ref());let (orm_maps,normal_overrides,strengths)=data_maps(d);
 let graphs=graph_programs(d);let shadow=ShadowMap::build(d,&graphs);let mut projected=projected_triangles(d);projected.sort_by(|a,b| draw_order(pass_opacity(a.4,&graphs[texture_slot(d,a.0)]),depth_key(a.1),a.0,pass_opacity(b.4,&graphs[texture_slot(d,b.0)]),depth_key(b.1),b.0));
 for (index,p,normals,face,r,rgb,frame) in projected{let slot=texture_slot(d,index);let tex=maps[slot].as_ref().or(maps[0].as_ref());let override_map=normal_overrides[slot].as_ref();let normal=override_map.or(normal_map.as_ref());let strength=if override_map.is_some(){strengths[slot] as f64}else{d.normal_strength};let orm=orm_maps[slot].as_ref();let graph=&graphs[slot];if shadow.is_none()&&!graph.active()&&tex.is_none()&&normal.is_none()&&orm.is_none()&&(d.smooth_angle==0.||r.unlit){let color=if r.pbr&&!r.unlit{pbr_shade_environment(r,face,rgb.map(|x|srgb_linear(x as f64/255.)),environment.as_deref())}else{r.shade(face,1.,rgb)};triangle_shaded(&mut out,&mut depth,p,r.opacity,|_|(color,r.opacity));continue}triangle_shaded(&mut out,&mut depth,p,pass_opacity(r,graph),|w|{
  let weights:[f64;3]=std::array::from_fn(|i|w[i]*if r.perspective{p[i][2]}else{1.});
  let visibility=shadow.as_ref().map_or(1.,|map|{let z=(0..3).map(|i|w[i]*p[i][2]).sum::<f64>();let x=(0..3).map(|i|w[i]*p[i][0]).sum::<f64>();let y=(0..3).map(|i|w[i]*p[i][1]).sum::<f64>();let factor=if r.perspective{CAMERA_DISTANCE*z}else{1.};map.visibility([(x-WIDTH as f64/2.)/(92.*factor),(HEIGHT as f64/2.-y)/(92.*factor),if r.perspective{CAMERA_DISTANCE-1./z}else{z}],r)});
  let tex_rgb=if let (Some((pixels,[width,height])),Some(uv))=(tex,&d.uv){let sum=weights.iter().sum::<f64>();let coord=std::array::from_fn(|k|(0..3).map(|i|weights[i]*uv[3*index+i][k]).sum::<f64>()/sum);sample_normal(pixels,*width,*height,coord)}else{[255;3]};
  let base=std::array::from_fn(|j|((rgb[j] as u32*tex_rgb[j] as u32+127)/255) as u8);
  let mut n=if d.smooth_angle==0.||r.unlit{face}else{unit(std::array::from_fn(|k|(0..3).map(|i|weights[i]*normals[i][k]).sum()),face)};
  if let (Some((pixels,[width,height])),Some(uv))=(normal,&d.uv){let sum=weights.iter().sum::<f64>();let coord=std::array::from_fn(|k|(0..3).map(|i|weights[i]*uv[3*index+i][k]).sum::<f64>()/sum);n=mapped_normal(n,frame,sample_normal(pixels,*width,*height,coord),strength);}
  let r=if let (true,Some((pixels,[width,height])),Some(uv))=(r.pbr&&!r.unlit,orm,&d.uv){let sum=weights.iter().sum::<f64>();let coord=std::array::from_fn(|k|(0..3).map(|i|weights[i]*uv[3*index+i][k]).sum::<f64>()/sum);orm_factors(r,sample_normal(pixels,*width,*height,coord))}else{r};
  if r.pbr&&!r.unlit{let mut r=r;let mut color=std::array::from_fn(|j|srgb_linear(rgb[j] as f64/255.)*srgb_linear(tex_rgb[j] as f64/255.));if graph.active(){let uv=d.uv.as_ref().expect("validated live UV");let sum=weights.iter().sum::<f64>();let coord=std::array::from_fn(|k|(0..3).map(|i|weights[i]*uv[3*index+i][k]).sum::<f64>()/sum);let [c,m,q,e,a,o]=graph.evaluate(coord);if let Some(c)=c{color=c}if let Some(m)=m{r.metallic=m[0]}if let Some(q)=q{r.roughness=q[0]}if let Some(e)=e{r.emission=e[0]}if let Some(a)=a{r.opacity=a[0]}if let Some(o)=o{r.occlusion=o[0]}}(pbr_shade_visible(r,n,color,environment.as_deref(),visibility),r.opacity)}else{(r.shade_visible(n,1.,base,visibility),r.opacity)}
 });}out
}
// One triangle instance contains local positions, face material and three local corner normals.
// Six vec4 uniform rows are tightly packed at 16-byte offsets (96 bytes).
// Dynamic alpha must never be culled or depth-written using the center-UV scalar.
fn pass_opacity(r:RenderSettings,g:&crate::mesh_shader_graph::GraphProgram)->f64{if r.pbr&&!r.unlit&&g.dynamic_alpha(){0.5}else{r.opacity}}
fn depth_key(p:[V;3])->f64{p.iter().map(|v|v[2]).sum::<f64>()/3.}
fn draw_order(a:f64,az:f64,ai:usize,b:f64,bz:f64,bi:usize)->std::cmp::Ordering{(a<1.).cmp(&(b<1.)).then_with(||if a<1.&&b<1.{az.total_cmp(&bz).then(ai.cmp(&bi))}else{ai.cmp(&bi)})}
pub(crate) const INSTANCE_BYTES:usize=148;
pub(crate) const EXTRA_LIGHT_BYTES:usize=80;
pub(crate) const MESH_UNIFORM_BYTES:usize=96+crate::scene_pose::EXTRA_LIGHTS*EXTRA_LIGHT_BYTES;
pub(crate) struct MeshPayload { pub shadow:[f32;4], pub triangles:Vec<u8>, pub uniforms:[u8;MESH_UNIFORM_BYTES], pub normal_map:Option<(Vec<u8>,[u32;2])>, pub textures:Vec<Option<(Vec<u8>,[u32;2])>>, pub draws:Vec<(std::ops::Range<u32>,usize)>, pub orm_maps:Vec<PixelMap>, pub normal_overrides:Vec<PixelMap>, pub normal_strengths:Vec<f32>, pub environment:Option<Vec<u8>>, pub transparent_draws:Vec<(std::ops::Range<u32>,usize)>, pub graphs:Vec<crate::mesh_shader_graph::GraphProgram> }
fn gpu_payload(d:&Document)->MeshPayload{
 let(v,f)=match (&d.vertices,&d.faces){(Some(v),Some(f))=>(v.clone(),f.clone()),_=>geometry(d.primitive)};
 let settings=d.render.unwrap_or_default();let [lx,ly,lz]=settings.light();
 let [rx,ry,rz]=d.rotation.map(f64::to_radians);let [sx,sy,sz]=d.scale;
 let words=[sx,sy,sz,settings.specular,rx,ry,rz,settings.roughness,settings.yaw.to_radians(),settings.pitch.to_radians(),settings.ambient,if settings.perspective{1.}else{0.},lx,ly,lz,if settings.unlit{1.}else{0.},d.rgb[0] as f64,d.rgb[1] as f64,d.rgb[2] as f64,settings.emission,if d.normal_map.is_some(){d.normal_strength}else{0.},settings.environment_strength,settings.environment_yaw.to_radians(),if d.environment.is_some(){1.}else{0.}];
 let mut uniforms=[0u8;MESH_UNIFORM_BYTES];for (dst,x) in uniforms.chunks_exact_mut(4).zip(words){dst.copy_from_slice(&(x as f32).to_le_bytes());}
 let normals=corner_normals(&v,&f,d.smooth_angle);
 let graphs=graph_programs(d);let mut triangles=Vec::with_capacity(f.len()*INSTANCE_BYTES);let mut transparent=Vec::new();let mut opaque=Vec::new();
 for (i,[a,b,c]) in f.into_iter().enumerate(){for p in [v[a],v[b],v[c]]{for x in p{triangles.extend_from_slice(&(x as f32).to_le_bytes());}}let (r,rgb)=face_material(d,i);let pass=pass_opacity(r,&graphs[texture_slot(d,i)]);if pass>=1.{opaque.push(i);}else if pass>0.{let p=[a,b,c].map(|j|settings.project(settings.camera(rotate(v[j],d))));transparent.push((i,depth_key(p)));}for x in [rgb[0] as f64,rgb[1] as f64,rgb[2] as f64,r.specular,r.roughness,r.emission,if r.unlit{1.}else{0.}]{triangles.extend_from_slice(&(x as f32).to_le_bytes());}for n in normals[i]{for x in n{triangles.extend_from_slice(&(x as f32).to_le_bytes());}}for j in 0..3{for x in d.uv.as_ref().map(|uv|uv[3*i+j]).unwrap_or([0.;2]){triangles.extend_from_slice(&(x as f32).to_le_bytes());}}for x in [r.metallic,r.occlusion,if r.pbr{1.}else{0.},r.opacity,r.ior,r.transmission]{triangles.extend_from_slice(&(x as f32).to_le_bytes());}}
 let textures=texture_maps(d);let mut draws:Vec<(std::ops::Range<u32>,usize)>=Vec::new();
 // Preserve original face order, including equal-depth ties. Reuse texture bindings across runs.
 for i in opaque{let slot=texture_slot(d,i);if let Some((range,last))=draws.last_mut(){if *last==slot&&range.end==i as u32{range.end=i as u32+1;continue}}draws.push((i as u32..i as u32+1,slot));}
 transparent.sort_by(|a,b|a.1.total_cmp(&b.1).then(a.0.cmp(&b.0)));let transparent_draws=transparent.into_iter().map(|(i,_)|(i as u32..i as u32+1,texture_slot(d,i))).collect();
 let (orm_maps,normal_overrides,normal_strengths)=data_maps(d);
 MeshPayload{shadow:[settings.shadow_strength as f32,settings.shadow_bias as f32,settings.exposure as f32,settings.tone_map as f32+if settings.environment_background&&d.environment.is_some(){4.}else{0.}],triangles,uniforms,normal_map:decode_map(d.normal_map.as_ref()),textures,draws,orm_maps,normal_overrides,normal_strengths,environment:d.environment.as_ref().map(Environment::atlas),transparent_draws,graphs}
}
pub(crate) fn gpu_geometry(path:&str)->Result<MeshPayload,String>{gpu_geometry_at853(path,None)}
pub(crate) fn gpu_geometry_at853(path:&str,time:Option<[u64;2]>)->Result<MeshPayload,String>{Ok(gpu_payload(&load_at853(path,time)?))}
pub fn decode(path:&str)->Result<image::RgbaImage,String>{Ok(raster(&load(path)?))}
#[cfg(test)]mod tests{use super::*;
 #[test]fn circular_bend_preserves_topology_and_uv(){
  let mut d=doc();let base=geometry(Primitive::Cube);d.uv=Some(vec![[0.25,0.5];36]);
  for axis in 0..3{for k in [-0.2,0.2]{d.modifiers=vec![Modifier{kind:ModifierKind::CurveBend,axis,offset:k,count:1,enabled:true,path:None,operand:None,graph849:None}];let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!(g.f,base.1);assert_eq!(g.uv,d.uv);assert_ne!(g.v,base.0);let r=(axis+1)%3;for(i,p)in base.0.iter().enumerate(){let a=g.v[i][axis];let b=g.v[i][r]+1./k;assert!((a*a+b*b-(p[r]+1./k).powi(2)).abs()<1e-10);}assert!(validate(&d).is_ok());}}
  d.modifiers[0].enabled=false;assert_eq!(evaluate_modifiers(&d,None).unwrap().unwrap().v,base.0);d.modifiers[0].count=2;assert!(validate(&d).is_err());
 }
 #[test] fn logical_face_partition_validation(){
  let mut d=doc();let groups:Vec<_>=(0..6).map(|i|vec![2*i,2*i+1]).collect();d.logical_faces=Some(groups.clone());assert!(validate(&d).is_ok());
  let mut bad=groups.clone();bad[0][1]=0;d.logical_faces=Some(bad);assert!(validate(&d).is_err());
  d.logical_faces=Some(groups[..5].to_vec());assert!(validate(&d).is_err());
  d.logical_faces=Some(vec![vec![0,2],vec![1],vec![3],vec![4],vec![5],vec![6],vec![7],vec![8],vec![9],vec![10],vec![11]]);assert!(validate(&d).is_err());
  d.logical_faces=Some((0..12).map(|i|vec![i]).collect());assert!(validate(&d).is_ok());
 }
 #[test]fn convex_bevel_modifier_modes_and_base_provenance(){
  let mut d=doc();d.logical_faces=Some((0..6).map(|i|vec![2*i,2*i+1]).collect());d.uv=Some(vec![[0.25,0.5];36]);
  let base=geometry(Primitive::Cube);let original_uv=d.uv.clone();
  for mode in [0,1]{d.modifiers=vec![Modifier{kind:ModifierKind::ConvexBevel,axis:mode,offset:0.3,count:2,enabled:true,path:None,operand:None,graph849:None}];let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert!(g.v.len()>8);assert_eq!(g.uv.as_ref().unwrap().len(),g.f.len()*3);assert!(validate(&d).is_ok());}
  d.modifiers[0].axis=2;let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!(g.v,base.0);assert_eq!(g.f,base.1);
  d.mesh_weights=Some(MeshWeights{edge_bevel:vec![(0,1,0.5)],..Default::default()});d.modifiers[0].offset=0.2;d.modifiers[0].count=1;
  let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!((g.v.len(),g.f.len()),(10,16));assert_eq!(d.mesh_weights.as_ref().unwrap().edge_bevel,vec![(0,1,0.5)]);assert_eq!(d.uv,original_uv);
  d.modifiers.push(Modifier{kind:ModifierKind::CatmullClark,axis:0,offset:0.,count:1,enabled:true,path:None,operand:None,graph849:None});assert!(validate(&d).is_ok());
  d.modifiers.pop();d.modifiers[0].enabled=false;assert_eq!(evaluate_modifiers(&d,None).unwrap().unwrap().v,base.0);
  d.modifiers[0].enabled=true;d.modifiers[0].offset=0.;assert!(validate(&d).is_err());
 }
 #[test]fn curve_path_stack_preserves_topology_and_source(){
  let mut d=doc();let (v,f)=geometry(Primitive::Cube);d.uv=Some(vec![[0.,0.];f.len()*3]);
  for axis in 0..3{let path=vec![std::array::from_fn(|a|if a==axis{-1.}else{0.}),std::array::from_fn(|a|if a==axis{1.}else{0.})];d.modifiers=vec![Modifier{kind:ModifierKind::CurvePath,axis,offset:1.,count:1,enabled:true,path:Some(path),operand:None,graph849:None}];let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!(g.v,v);assert_eq!(g.f,f);assert_eq!(g.uv,d.uv);assert!(validate(&d).is_ok());}
  d.modifiers=vec![Modifier{kind:ModifierKind::Array,axis:0,offset:2.5,count:2,enabled:true,path:None,operand:None,graph849:None}];let a=evaluate_modifiers(&d,None).unwrap().unwrap();
  let path:Vec<V>=(0..=16).map(|i|{let t=i as f64/16.;[-2.+4.*t,0.3*(std::f64::consts::TAU*t).sin(),0.]}).collect();
  d.modifiers.push(Modifier{kind:ModifierKind::CurvePath,axis:0,offset:0.25,count:1,enabled:true,path:Some(path),operand:None,graph849:None});
  let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!(g.f,a.f);assert_eq!(g.uv,a.uv);assert_eq!(g.slots,a.slots);assert_ne!(g.v,a.v);assert!(validate(&d).is_ok());
  d.modifiers[1].enabled=false;assert_eq!(evaluate_modifiers(&d,None).unwrap().unwrap().v,a.v);d.modifiers[1].path=None;assert!(validate(&d).is_err());
  d.modifiers[1].path=Some(vec![[0.,0.,0.],[1.,0.,0.],[0.,0.,0.]]);assert!(validate(&d).is_err());
  d.modifiers.pop();d.modifiers[0].path=Some(vec![[0.;3],[1.,0.,0.]]);assert!(validate(&d).is_err());
 }
 #[test]fn hdr_tone_and_background(){
  let mut d=doc();let r=RenderSettings{exposure:1.,tone_map:1,environment_background:true,..Default::default()};
  assert!((tone_display(0.5,r)-linear_srgb(0.5)).abs()<1e-12);
  assert!((tone_display(2.,RenderSettings::default())-1.).abs()<1e-12);
  assert_eq!(background_ray(480.,270.),[0.,0.,-1.]);
  d.render=Some(r);assert!(validate(&d).is_ok());assert_eq!(gpu_payload(&d).shadow[3],1.);
  assert_eq!(raster(&d).get_pixel(0,0).0,[0;4]);
  d.environment=Some(Environment{rgbe_hex:"80402081".repeat(mesh_environment::W*mesh_environment::H)});
  assert!(validate(&d).is_ok());let payload=gpu_payload(&d);assert_eq!(payload.shadow,[0.,0.08,1.,5.]);
  let atlas=payload.environment.unwrap();let expected=background_color(&atlas,r,0.5,0.5);
  assert_eq!(raster(&d).get_pixel(0,0).0,expected);assert_eq!(expected[3],255);
  d.render=Some(RenderSettings{environment_background:false,..r});assert_eq!(raster(&d).get_pixel(0,0).0,[0;4]);
  d.render=Some(RenderSettings{exposure:8.01,..r});assert!(validate(&d).is_err());
  d.render=Some(RenderSettings{tone_map:3,..r});assert!(validate(&d).is_err());
 }
 fn doc()->Document{Document{sculpt_mask898:None,action_nla868:None,gltf_actions867:None,shape_keys852:None,skin:None,armature:None,uv_seams:None,curve_recipe:None,mesh_weights:None,logical_faces:None,modifiers:vec![],displacement:None,shader_graph:None,schema:1,primitive:Primitive::Cube,rotation:[0.;3],scale:[1.;3],rgb:[200,100,50],vertices:None,faces:None,render:None,palette:None,smooth_angle:0.,uv:None,texture:None,normal_map:None,normal_strength:1.,orm_map:None,environment:None}}
 #[test]fn relative_shapes852_keep_basis_and_matching_topology(){
   let mut d=doc();
   let (base,faces)=geometry(d.primitive);
   let lift=base.iter().map(|p|[0.,if p[1]>0.{2.}else{0.},0.]).collect();
   let side=vec![[1.,0.,0.];base.len()];
   d.shape_keys852=Some(vec![
     ShapeKey852{name:"Lift".into(),value:0.5,muted:false,deltas:lift,animation853:vec![]},
     ShapeKey852{name:"Shift".into(),value:0.5,muted:true,deltas:side,animation853:vec![]},
   ]);
   let shape=evaluate_modifiers(&d,None).unwrap().unwrap();
   assert_eq!(shape.v[4],[-1.,2.,-1.]);assert_eq!(shape.f,faces);
   assert_eq!(geometry(d.primitive).0,base);
   d.shape_keys852.as_mut().unwrap()[1].deltas.pop();
   assert!(validate(&d).is_err());
 }
 #[test]fn nurbs_multispan_controls_knots_and_trim(){
  let raw=serde_json::json!({"controls":[[-1.,0.,0.],[-0.5,0.,0.],[0.,0.,0.],[0.5,0.,0.],[1.,0.,0.]],"kind":"nurbs","degree":2,"knots":[0.,0.,0.,0.25,0.75,1.,1.,1.],"resolution":4,"sides":4,"radius":0.1,"taper":1.,"aspect":1.,"caps":true,"closed":false,"weights":[1.,1.,2.,1.,1.],"radii":[1.,1.,1.,1.,1.],"tilts":[0.,0.,0.,0.,0.],"material":0});
  let mut s:CurveSpec=serde_json::from_value(raw).unwrap();assert!(curve_controls_valid(&s));assert_eq!(curve_ring_count(&s).unwrap(),13);
  assert_eq!(curve_nurbs_point(&s,2,0.),[-1.,0.,0.]);assert_eq!(curve_nurbs_point(&s,4,1.),[1.,0.,0.]);
  let l=curve_nurbs_point(&s,2,0.25);let r=curve_nurbs_point(&s,3,0.25);assert!((l[0]-r[0]).abs()<1e-12);
  s.trim_start=0.1;s.trim_end=0.9;assert!(curve_ring_count(&s).unwrap()>=2);s.reverse=true;assert!(curve_ring_count(&s).unwrap()>=2);
  s.knots.as_mut().unwrap()[4]=0.25;assert!(!curve_controls_valid(&s));assert!(curve_ring_count(&s).is_err());
 }
 #[test]fn periodic_nurbs_seam_and_counts(){
  let raw=json!({"controls":[[-1.,-1.,0.],[1.,-1.,0.],[1.,1.,0.],[-1.,1.,0.]],"kind":"nurbs","degree":2,"knots":(0..=8).map(|i|i as f64/8.).collect::<Vec<_>>(),"resolution":8,"sides":6,"radius":0.04,"taper":1.,"aspect":1.,"caps":false,"closed":true,"weights":[1.,2.,1.,1.],"radii":[1.,1.,1.,1.],"tilts":[0.,0.,0.,0.],"material":0});
  let mut s:CurveSpec=serde_json::from_value(raw).unwrap();assert!(curve_controls_valid(&s));assert_eq!(curve_ring_count(&s).unwrap(),32);
  let a=curve_nurbs_point(&s,2,0.25);let b=curve_nurbs_point(&s,5,0.75);assert!((0..3).all(|i|(a[i]-b[i]).abs()<1e-12));
  s.knots.as_mut().unwrap()[3]=0.4;assert!(!curve_controls_valid(&s));assert!(curve_ring_count(&s).is_err());
 }
 #[test]fn persistent_curve_recipe_validates_baked_counts_and_materials(){
  let mut d=doc();let mut v=Vec::new();for x in [-1.,0.,1.]{for j in 0..3{let a=2.*std::f64::consts::PI*j as f64/3.;v.push([x,0.1*a.cos(),0.1*a.sin()]);}}
  let mut f=Vec::new();for i in 0..2{for j in 0..3{let a=i*3+j;let b=i*3+(j+1)%3;let c=b+3;let e=a+3;f.extend([[a,b,c],[a,c,e]]);}}
  d.schema=2;d.vertices=Some(v);d.uv=Some(vec![[0.,0.];f.len()*3]);d.faces=Some(f);
  let mut r=json!({"controls":[[-1.,0.,0.],[-0.3,0.,0.],[0.3,0.,0.],[1.,0.,0.]],"kind":"bezier","resolution":2,"sides":3,"radius":0.1,"taper":1.,"aspect":1.,"caps":false,"closed":false,"weights":[1.,1.,1.,1.],"radii":[1.,1.,1.,1.],"tilts":[0.,0.,0.,0.],"material":0});
  d.curve_recipe=Some(vec![serde_json::from_value(r.clone()).unwrap()]);assert!(validate(&d).is_ok());
  r["material"]=json!(1);d.curve_recipe=Some(vec![serde_json::from_value(r.clone()).unwrap()]);assert!(validate(&d).is_err());
  r["material"]=json!(0);r["resolution"]=json!(3);d.curve_recipe=Some(vec![serde_json::from_value(r.clone()).unwrap()]);assert!(validate(&d).is_err());
  r["resolution"]=json!(2);r["closed"]=json!(true);d.curve_recipe=Some(vec![serde_json::from_value(r).unwrap()]);assert!(validate(&d).is_err());
 }
 #[test]fn curve_profile_trim_counts_and_old_defaults(){
  let raw=json!({"controls":[[-2.,0.,0.],[-1.,0.,0.],[1.,0.,0.],[2.,0.,0.]],"kind":"poly","resolution":2,"sides":4,"radius":0.12,"taper":1.,"aspect":1.,"caps":true,"closed":false,"weights":[1.,1.,1.,1.],"radii":[1.,1.,1.,1.],"tilts":[0.,0.,0.,0.],"material":0});
  let mut s:CurveSpec=serde_json::from_value(raw.clone()).unwrap();assert_eq!(curve_ring_count(&s).unwrap(),7);assert!(s.section.is_none());
  s.trim_start=0.25;s.trim_end=0.75;assert_eq!(curve_ring_count(&s).unwrap(),3);s.reverse=true;assert_eq!(curve_ring_count(&s).unwrap(),3);
  assert!(curve_section_valid(&[[1.,0.],[0.,1.],[-0.8,0.],[0.,-1.]],4,false));assert!(!curve_section_valid(&[[1.,0.],[-1.,0.],[0.,1.],[0.,-1.]],4,false));
  s.closed=true;assert!(curve_ring_count(&s).is_err());s.closed=false;s.trim_end=0.1;assert!(curve_ring_count(&s).is_err());
  let mut bad=raw;bad["section"]=Value::Null;assert!(serde_json::from_value::<CurveSpec>(bad).is_err());
 }
 #[test]fn concave_open_profile_and_taper_validation(){
  let p=[[0.,0.],[2.,0.],[2.,2.],[1.,1.],[0.,2.]];assert!(curve_section_valid(&p,5,false));
  assert!(curve_section_valid(&[[-1.,0.],[0.,0.],[1.,0.]],3,true));assert!(curve_section_valid(&[[-1.,0.],[1.,0.]],2,true));
  assert!(!curve_section_valid(&[[0.,0.],[1.,1.],[0.,1.],[1.,0.]],4,true));assert!(!curve_section_valid(&[[0.,0.],[1.,0.],[0.5,0.]],3,true));
  assert!(curve_taper_valid(&[[0.,1.],[0.5,2.],[1.,1.]],true));assert!(!curve_taper_valid(&[[0.,1.],[1.,2.]],true));assert!(!curve_taper_valid(&[[0.,1.],[0.,2.],[1.,1.]],false));
  let mut d=doc();d.schema=2;d.vertices=Some(vec![[-1.,-0.1,0.],[-1.,0.1,0.],[0.,-0.1,0.],[0.,0.1,0.],[1.,-0.1,0.],[1.,0.1,0.]]);d.faces=Some(vec![[0,1,3],[0,3,2],[2,3,5],[2,5,4]]);d.uv=Some(vec![[0.,0.];12]);
  let mut r=json!({"controls":[[-1.,0.,0.],[-0.3,0.,0.],[0.3,0.,0.],[1.,0.,0.]],"kind":"bezier","resolution":2,"sides":2,"radius":0.1,"taper":1.,"aspect":1.,"caps":false,"closed":false,"weights":[1.,1.,1.,1.],"radii":[1.,1.,1.,1.],"tilts":[0.,0.,0.,0.],"material":0,"section_open":true,"section":[[-1.,0.],[1.,0.]],"taper_profile":[[0.,1.],[1.,2.]]});
  d.curve_recipe=Some(vec![serde_json::from_value(r.clone()).unwrap()]);assert!(validate(&d).is_ok());r["caps"]=json!(true);d.curve_recipe=Some(vec![serde_json::from_value(r).unwrap()]);assert!(validate(&d).is_err());
 }
 #[test]fn hollow_profile_recipe_counts(){
  let mut d=doc();d.schema=2;
  let mut v=Vec::new();for x in [-1.,0.,1.]{for r in [0.2,0.1]{for j in 0..4{let a=std::f64::consts::FRAC_PI_2*j as f64;v.push([x,r*a.cos(),r*a.sin()]);}}}
  let mut f=Vec::new();for i in 0..2{for j in 0..4{let a=i*8+j;let b=i*8+(j+1)%4;let c=b+8;let e=a+8;f.extend([[a,b,c],[a,c,e],[a+4,c+4,b+4],[a+4,e+4,c+4]]);}}
  for j in 0..4{let k=(j+1)%4;f.extend([[j,k+4,k],[j,j+4,k+4],[16+j,16+k,20+k],[16+j,20+k,20+j]]);}
  d.vertices=Some(v);d.uv=Some(vec![[0.,0.];f.len()*3]);d.faces=Some(f);
  let mut raw=json!({"controls":[[-1.,0.,0.],[-0.3,0.,0.],[0.3,0.,0.],[1.,0.,0.]],"kind":"bezier","resolution":2,"sides":4,"radius":0.2,"taper":1.,"aspect":1.,"caps":true,"closed":false,"weights":[1.,1.,1.,1.],"radii":[1.,1.,1.,1.],"tilts":[0.,0.,0.,0.],"material":0,"hole_scale":0.5});
  d.curve_recipe=Some(vec![serde_json::from_value(raw.clone()).unwrap()]);assert!(validate(&d).is_ok());
  raw["hole_scale"]=json!(0);d.curve_recipe=Some(vec![serde_json::from_value(raw.clone()).unwrap()]);assert!(validate(&d).is_err());
  raw["section_holes"]=json!([[[0.5,0.],[0.,0.5],[-0.5,0.],[0.,-0.5]]]);d.curve_recipe=Some(vec![serde_json::from_value(raw.clone()).unwrap()]);assert!(validate(&d).is_ok());raw.as_object_mut().unwrap().remove("section_holes");
  raw["hole_scale"]=json!(0.5);raw["section"]=json!([[0.,0.],[1.,0.],[1.,1.],[0.,1.]]);d.curve_recipe=Some(vec![serde_json::from_value(raw).unwrap()]);assert!(validate(&d).is_err());
 }
 #[test]fn explicit_hole_recipe_validation(){
  let mut raw=json!({"controls":[[-1.,0.,0.],[-0.3,0.,0.],[0.3,0.,0.],[1.,0.,0.]],"kind":"bezier","resolution":2,"sides":4,"radius":0.2,"taper":1.,"aspect":1.,"caps":true,"closed":false,"weights":[1.,1.,1.,1.],"radii":[1.,1.,1.,1.],"tilts":[0.,0.,0.,0.],"material":0,"section":[[-1.,-1.],[1.,-1.],[1.,1.],[-1.,1.]],"section_holes":[[[-0.8,-0.2],[-0.2,-0.2],[-0.2,0.2],[-0.8,0.2]],[[0.2,-0.2],[0.8,-0.2],[0.5,0.3]]]});
  let read=|raw:&serde_json::Value|serde_json::from_value::<CurveSpec>(raw.clone()).unwrap();assert!(curve_explicit_holes_valid(&read(&raw)));
  let valid=raw.clone();raw["section_holes"][1]=json!([[-0.6,-0.1],[-0.4,-0.1],[-0.5,0.1]]);assert!(!curve_explicit_holes_valid(&read(&raw)));
  raw=valid.clone();raw["section_holes"][1]=json!([[0.2,-0.2],[1.,-0.2],[0.5,0.3]]);assert!(!curve_explicit_holes_valid(&read(&raw)));
  raw=valid;raw["hole_scale"]=json!(0.5);assert!(!curve_explicit_holes_valid(&read(&raw)));
 }
 #[test]fn curve_hierarchy_parity_and_baked_counts(){
  let square=|x:f64,y:f64,r:f64|vec![[x-r,y-r],[x+r,y-r],[x+r,y+r],[x-r,y+r]];
  let loops=[square(-0.9,0.,0.8),square(-0.9,0.,0.5),square(-0.9,0.,0.2),square(1.1,0.,0.45)];
  let refs:Vec<&[[f64;2]]>=loops.iter().map(Vec::as_slice).collect();assert_eq!(curve_section_depths(&refs),Some(vec![0,1,2,0]));
  assert_eq!(curve_section_depths(&[refs[2],refs[0],refs[3],refs[1]]),Some(vec![2,0,0,1]));
  let touching=square(0.4,0.,0.5);assert!(curve_section_depths(&[refs[0],&touching]).is_none());
  let raw=json!({"controls":[[-1.,0.,0.],[-0.3,0.,0.],[0.3,0.,0.],[1.,0.,0.]],"kind":"bezier","resolution":2,"sides":4,"radius":0.2,"taper":1.,"aspect":1.,"caps":true,"closed":false,"weights":[1.,1.,1.,1.],"radii":[1.,1.,1.,1.],"tilts":[0.,0.,0.,0.],"material":0,"section":loops[0],"section_holes":loops[1..],"section_hierarchy":true});
  let mut d=doc();d.vertices=Some(vec![[0.;3];48]);d.faces=Some(vec![[0,1,2];88]);d.uv=Some(vec![[0.;2];264]);d.curve_recipe=Some(vec![serde_json::from_value(raw.clone()).unwrap()]);
  assert!(validate_curve_recipe(&d).is_ok());d.faces.as_mut().unwrap().pop();assert!(validate_curve_recipe(&d).is_err());
  let mut old=raw;old.as_object_mut().unwrap().remove("section_hierarchy");assert!(!curve_explicit_holes_valid(&serde_json::from_value(old).unwrap()));
 }
 #[test]fn graph_source_image_counts_toward_document_budget(){
  use serde_json::json;
  let mut d=doc();let node=|kind:&str|json!({"kind":kind,"rgb":[255,255,255],"value":0.5,"inputs":[],"x":0,"y":0});
  let mut image=node("image_texture");image["image"]=json!({"width":1,"height":1,"rgb_hex":"ff0000"});
  let graph=json!({"version":3,"nodes":[image,node("value"),node("rgb")],"outputs":[2,1,1,1,1]});
  d.shader_graph=Some(serde_json::from_value(graph).unwrap());assert!(validate(&d).is_ok());
  d.uv=Some(vec![[0.25,0.75];36]);let map=||Texture{width:1024,height:1024,rgb_hex:"ffffff".repeat(1024*1024)};
  d.texture=Some(map());d.orm_map=Some(map());assert!(validate(&d).is_err());d.shader_graph=None;assert!(validate(&d).is_ok());
 }
 #[test]fn shader_graph_metadata_keeps_baked_gpu_material(){
  let mut d=doc();let before=gpu_payload(&d).triangles;let node=|kind:&str|json!({"kind":kind,"rgb":[255,255,255],"value":0.5,"inputs":[],"x":0,"y":0});
  let mut j=json!({"version":1,"nodes":[node("rgb"),node("value")],"outputs":[0,1,1,1,1]});
  d.shader_graph=Some(serde_json::from_value(j.clone()).unwrap());assert!(validate(&d).is_ok());assert_eq!(gpu_payload(&d).triangles,before);
  j["outputs"][0]=json!(1);d.shader_graph=Some(serde_json::from_value(j).unwrap());assert!(validate(&d).is_err());
 }
 #[test]fn live_alpha_keeps_zero_and_one_center_faces_in_transparent_pass(){
  let mut d=doc();d.uv=Some(vec![[0.5,0.5];36]);
  let node=|kind:&str|json!({"kind":kind,"rgb":[255,255,255],"value":0.5,"inputs":[],"x":0,"y":0});
  let j=json!({"version":6,"nodes":[node("rgb"),node("value"),node("uv_u")],"outputs":[0,1,1,1,2,2]});
  d.shader_graph=Some(serde_json::from_value(j).unwrap());
  for opacity in [0.,0.5,1.]{d.render=Some(RenderSettings{pbr:true,opacity,..Default::default()});assert!(validate(&d).is_ok());let p=gpu_payload(&d);assert!(p.draws.is_empty());assert_eq!(p.transparent_draws.len(),12);}
  d.render=Some(RenderSettings{pbr:false,opacity:1.,..Default::default()});assert_eq!(gpu_payload(&d).draws,vec![(0..12,0)]);
  d.render=Some(RenderSettings{pbr:true,opacity:0.,..Default::default()});
  let m:Material=serde_json::from_value(json!({"rgb":[255,0,0],"specular":0,"roughness":0.5,"emission":0,"unlit":false,"pbr":true})).unwrap();
  let mut faces=vec![0;12];faces[1]=1;d.palette=Some(Palette{slots:vec![m],faces});let p=gpu_payload(&d);assert_eq!(p.draws,vec![(1..2,1)]);assert_eq!(p.transparent_draws.len(),11);
 }
 #[test]fn optics_alpha_and_draw_order(){
  assert_eq!(source_over([255,0,0],0.5,[0;4]),[255,0,0,128]);
  let two=source_over([0,0,255],0.5,[255,0,0,128]);assert_eq!(two,[85,0,170,192]);
  let mut d=doc();let r=RenderSettings{unlit:true,opacity:0.5,ior:1.7,transmission:0.2,..Default::default()};d.render=Some(r);
  assert!(validate(&d).is_ok());let p=gpu_payload(&d);assert!(p.draws.is_empty());assert_eq!(p.transparent_draws.len(),12);let word=|i:usize|f32::from_le_bytes(p.triangles[i*4..i*4+4].try_into().unwrap());assert_eq!([word(34),word(35),word(36)],[0.5,1.7,0.2]);
  let pixel=raster(&d).get_pixel(480,270).0;assert_eq!(pixel,[200,100,50,192]);
  d.render=Some(RenderSettings{opacity:0.,..r});assert!(gpu_payload(&d).transparent_draws.is_empty());assert_eq!(raster(&d).get_pixel(480,270).0,[0;4]);
  d.render=Some(RenderSettings{ior:2.6,..r});assert!(validate(&d).is_err());
  d.render=Some(RenderSettings{opacity:1.,..r});let m:Material=serde_json::from_value(json!({"rgb":[255,0,0],"specular":0,"roughness":0.5,"emission":0,"unlit":true,"opacity":0.5})).unwrap();let mut faces=vec![0;12];faces[1]=1;d.palette=Some(Palette{slots:vec![m],faces});let p=gpu_payload(&d);assert_eq!(p.draws,vec![(0..1,0),(2..12,0)]);assert_eq!(p.transparent_draws,vec![(1..2,0)]);
 }
 #[test]fn hdr_environment_payload_and_compatibility(){
  let mut d=doc();let r=RenderSettings{pbr:true,metallic:1.,ambient:1.,roughness:0.,..Default::default()};d.render=Some(r);let old=raster(&d);assert_eq!(old.get_pixel(480,270).0,[0,0,0,255]);
  d.environment=Some(Environment{rgbe_hex:"80402084".repeat(mesh_environment::W*mesh_environment::H)});assert!(validate(&d).is_ok());let p=gpu_payload(&d);assert_eq!(p.environment.as_ref().unwrap().len(),mesh_environment::W*mesh_environment::ATLAS_H*4);
  let word=|i:usize|f32::from_le_bytes(p.uniforms[i*4..i*4+4].try_into().unwrap());assert_eq!([word(21),word(22),word(23)],[1.,0.,1.]);assert_ne!(raster(&d),old);
  d.render=Some(RenderSettings{environment_strength:0.,..r});assert_eq!(raster(&d),old);d.render=Some(RenderSettings{pbr:false,unlit:true,..r});assert_eq!(raster(&d).get_pixel(480,270).0,[200,100,50,255]);
  d.environment.as_mut().unwrap().rgbe_hex.push('x');assert!(validate(&d).is_err());d.environment=None;d.render=Some(RenderSettings{environment_strength:4.01,..r});assert!(validate(&d).is_err());
 }
 #[test]fn per_material_data_maps(){
  let mut d=doc();d.uv=Some(vec![[0.5,0.5];36]);d.orm_map=Some(Texture{width:1,height:1,rgb_hex:"0080ff".into()});
  let m:Material=serde_json::from_value(json!({"rgb":[255,255,255],"specular":0,"roughness":1,"emission":0,"unlit":false,"pbr":true,"metallic":1,"normal_map":{"width":1,"height":1,"rgb_hex":"ff8080"},"normal_strength":0.5})).unwrap();
  let mut faces=vec![0;12];faces[8]=1;d.palette=Some(Palette{slots:vec![m],faces});assert!(validate(&d).is_ok());let p=gpu_payload(&d);
  assert_eq!(p.draws,vec![(0..8,0),(8..9,1),(9..12,0)]);assert_eq!(p.orm_maps[0].as_ref().unwrap().0,[0,128,255,255]);assert!(p.orm_maps[1].is_none());assert_eq!(p.normal_strengths[1],0.5);assert_eq!(p.normal_overrides[1].as_ref().unwrap().0,[255,128,128,255]);
  let r=orm_factors(RenderSettings{metallic:0.8,roughness:0.5,occlusion:0.75,..Default::default()},[0,128,255]);assert_eq!(r.occlusion,0.);assert_eq!(r.metallic,0.8);assert!((r.roughness-64./255.).abs()<1e-9);
  d.uv=None;assert!(validate(&d).is_err());
 }
 #[test]fn scalar_pbr_roundtrip_and_ao(){
  let mut d=doc();let r=RenderSettings{pbr:true,metallic:0.6,occlusion:0.4,..Default::default()};d.render=Some(r);assert!(validate(&d).is_ok());let p=gpu_payload(&d);let word=|i:usize|f32::from_le_bytes(p.triangles[i*4..i*4+4].try_into().unwrap());assert_eq!([word(31),word(32),word(33)],[0.6,0.4,1.]);
  let a=RenderSettings{ambient:1.,pbr:true,occlusion:0.,..Default::default()};let rgb=[200,100,50];assert_eq!(a.shade([0.,0.,1.],1.,rgb),[0;3]);assert_eq!(RenderSettings{occlusion:1.,..a}.shade([0.,0.,1.],1.,rgb),rgb);assert_eq!(RenderSettings{unlit:true,..a}.shade([0.,0.,1.],1.,rgb),rgb);
  let direct=RenderSettings{ambient:0.,pbr:true,light_yaw:0.,light_pitch:0.,roughness:0.5,..Default::default()};assert_eq!(direct.shade([0.,0.,1.],1.,rgb),RenderSettings{occlusion:0.,..direct}.shade([0.,0.,1.],1.,rgb));assert_ne!(direct.shade([0.,0.,1.],1.,rgb),RenderSettings{metallic:1.,..direct}.shade([0.,0.,1.],1.,rgb));
  let old:RenderSettings=serde_json::from_value(json!({"perspective":false,"pitch":0,"yaw":0,"lightYaw":0,"lightPitch":0,"ambient":1})).unwrap();assert!(!old.pbr);assert_eq!(old.occlusion,1.);d.render=Some(RenderSettings{metallic:1.01,..r});assert!(validate(&d).is_err());
 }
 #[test]fn depth_and_transparency(){let d=doc();let im=raster(&d);assert_eq!(im.get_pixel(480,270).0,[170,85,43,255]);assert_eq!(im.get_pixel(0,0).0,[0;4]);}
 #[test]fn directional_shadow_cpu(){
  let mut d=doc();d.schema=2;d.vertices=Some(vec![[-2.,-2.,0.],[2.,-2.,0.],[0.,2.,0.],[0.4,-0.6,1.],[1.6,-0.6,1.],[1.,0.6,1.]]);d.faces=Some(vec![[0,1,2],[3,4,5]]);
  let r=RenderSettings{light_yaw:45.,light_pitch:0.,shadow_strength:1.,..Default::default()};d.render=Some(r);assert!(validate(&d).is_ok());let map=ShadowMap::build(&d,&graph_programs(&d)).unwrap();assert_eq!(map.visibility([0.,0.,0.],r),0.);assert_eq!(map.visibility([-1.,0.,0.],r),1.);assert_eq!(map.visibility([1.,0.,1.],r),1.);
  for perspective in [false,true]{d.render=Some(RenderSettings{perspective,..r});let shadow=raster(&d);assert_eq!(shadow.get_pixel(480,270).0,[50,25,13,255]);d.render=Some(RenderSettings{perspective,shadow_strength:0.,..r});assert!(raster(&d).get_pixel(480,270).0[0]>150);}
  let p=gpu_payload(&d);assert_eq!(p.shadow,[0.,0.08,0.,0.]);assert_eq!(r.shade_visible([0.,0.,1.],1.,[200,100,50],0.),[50,25,13]);assert_eq!(RenderSettings{unlit:true,..r}.shade_visible([0.,0.,1.],1.,[200,100,50],0.),[200,100,50]);
  // Transparent caster is not included in the depth pass.
  let m:Material=serde_json::from_value(json!({"rgb":[255,255,255],"specular":0,"roughness":0.5,"emission":0,"unlit":false,"opacity":0.5})).unwrap();d.palette=Some(Palette{slots:vec![m],faces:vec![0,1]});d.render=Some(r);let map=ShadowMap::build(&d,&graph_programs(&d)).unwrap();assert_eq!(map.visibility([0.,0.,0.],r),1.);assert_eq!(gpu_payload(&d).draws,vec![(0..1,0)]);
  d.render=Some(RenderSettings{shadow_bias:0.,..r});assert!(validate(&d).is_err());
 }
 #[test]fn rotation_and_validation(){let mut d=doc();let a=raster(&d);d.rotation=[30.,45.,0.];assert_ne!(a,raster(&d));d.primitive=Primitive::Pyramid;assert_ne!(a,raster(&d));d.scale[0]=0.;assert!(validate(&d).is_err());d.scale[0]=1.;d.rotation[0]=f64::NAN;assert!(validate(&d).is_err());}
 #[test]fn catmull_clark_logical_cube(){
  let mut d=doc();d.logical_faces=Some((0..6).map(|i|vec![2*i,2*i+1]).collect());d.modifiers=vec![Modifier{kind:ModifierKind::CatmullClark,axis:0,offset:0.,count:1,enabled:true,path:None,operand:None,graph849:None}];
  let e=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!((e.v.len(),e.f.len()),(26,48));assert!(e.v[0].iter().all(|x|(x.abs()-5./9.).abs()<1e-10));
  d.modifiers[0].count=2;let e=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!((e.v.len(),e.f.len()),(98,192));
  d.modifiers[0].count=1;d.modifiers[0].offset=1.;let e=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!(e.v[0],geometry(Primitive::Cube).0[0]);
  d.logical_faces=None;assert!(evaluate_modifiers(&d,None).is_err());
 }
 #[test]fn individual_creases_and_weight_provenance(){
  let mut d=doc();let (v,f)=geometry(Primitive::Cube);let groups:Vec<_>=(0..6).map(|i|vec![2*i,2*i+1]).collect();d.logical_faces=Some(groups.clone());
  let edge_crease=vec![(0,1,1.),(0,3,1.),(0,4,1.)];let w=MeshWeights{edge_crease,vertex_crease:vec![(1,1.)],edge_bevel:vec![(0,1,0.5)],vertex_bevel:vec![(2,0.25)]};
  w.validate(Some(&groups),&f,v.len()).unwrap();d.mesh_weights=Some(w.clone());
  let g=EvaluatedGeometry{v:v.clone(),f:f.clone(),uv:None,slots:vec![0;f.len()]};let (e,partition,marks)=g.catmull_clark(&groups,0.,&w).unwrap();
  assert_eq!(e.v[0],v[0]);assert_eq!(e.v[1],v[1]);assert_eq!(marks.edge_crease.len(),6);assert_eq!(marks.edge_bevel.len(),2);assert_eq!(marks.vertex_bevel,w.vertex_bevel);marks.validate(Some(&partition),&e.f,e.v.len()).unwrap();
  let (e2,part2,marks2)=e.catmull_clark(&partition,0.,&marks).unwrap();assert_eq!(e2.v[0],v[0]);assert_eq!(marks2.edge_crease.len(),12);marks2.validate(Some(&part2),&e2.f,e2.v.len()).unwrap();
  d.modifiers=vec![Modifier{kind:ModifierKind::CatmullClark,axis:0,offset:0.,count:2,enabled:true,path:None,operand:None,graph849:None}];assert!(validate(&d).is_ok());assert_eq!(evaluate_modifiers(&d,None).unwrap().unwrap().v,e2.v);
  d.mesh_weights.as_mut().unwrap().edge_crease.push((0,2,1.));assert!(validate(&d).is_err());
  d.mesh_weights=Some(w);d.modifiers[0].kind=ModifierKind::Mirror;assert!(validate(&d).is_err());
 }
 #[test]fn topology_stack_order_and_uv(){
  let mut d=doc();d.schema=2;d.vertices=Some(vec![[0.,0.,0.],[1.,0.,0.],[0.,1.,0.]]);d.faces=Some(vec![[0,1,2]]);d.uv=Some(vec![[0.,0.],[1.,0.],[0.,1.]]);
  d.modifiers=serde_json::from_value(json!([{"kind":"mirror","axis":0,"offset":0,"count":2,"enabled":true},{"kind":"subdivide","axis":0,"offset":0,"count":2,"enabled":true}])).unwrap();
  assert!(validate(&d).is_ok());let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!((g.v.len(),g.f.len()),(9,8));assert_eq!(g.uv.as_ref().unwrap().len(),24);assert_eq!(g.slots,vec![0;8]);
  assert_eq!(d.vertices.as_ref().unwrap().len(),3);
  d.modifiers.push(Modifier{kind:ModifierKind::Array,axis:0,offset:8.,count:2,enabled:true,path:None,operand:None,graph849:None});assert!(validate(&d).is_err());
  d.modifiers.last_mut().unwrap().enabled=false;assert!(validate(&d).is_ok());
 }
 #[test]fn surface_modifiers_loop_smooth_solidify(){
  let make=|kind,offset,count|Modifier{kind,axis:0,offset,count,enabled:true,path:None,operand:None,graph849:None};
  let mut d=doc();d.schema=2;d.vertices=Some(vec![[0.,0.,0.],[1.,0.,0.],[0.,1.,0.]]);d.faces=Some(vec![[0,1,2]]);d.uv=Some(vec![[0.,0.],[1.,0.],[0.,1.]]);
  d.modifiers=vec![make(ModifierKind::Loop,0.,1)];assert!(validate(&d).is_ok());let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!((g.v.len(),g.f.len()),(6,4));assert_eq!(g.v[0],[0.125,0.125,0.]);assert_eq!(g.v[3],[0.5,0.,0.]);assert_eq!(g.uv.unwrap()[1],[0.5,0.]);
  d.modifiers=vec![make(ModifierKind::Solidify,0.2,1)];assert!(validate(&d).is_ok());let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!((g.v.len(),g.f.len()),(6,8));assert_eq!(g.f[1],[3,5,4]);assert_eq!(g.v[0][2],0.1);assert_eq!(g.v[3][2],-0.1);assert_eq!(g.uv.unwrap().len(),24);
  d.vertices=Some(vec![[0.,0.,0.],[1.,0.,0.],[1.,1.,0.],[0.,1.,0.],[0.5,0.5,1.]]);d.faces=Some(vec![[0,1,4],[1,2,4],[2,3,4],[3,0,4]]);d.uv=None;
  d.modifiers=vec![make(ModifierKind::Smooth,0.5,2)];assert!(validate(&d).is_ok());let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!(g.v[4],[0.5,0.5,0.25]);assert_eq!(&g.v[..4],&d.vertices.as_ref().unwrap()[..4]);
 }
 #[test]fn displacement_height_and_validation(){
  let mut d=doc();d.schema=2;d.vertices=Some(vec![[0.,0.,0.],[1.,0.,0.],[0.,1.,0.]]);d.faces=Some(vec![[0,1,2]]);d.uv=Some(vec![[0.,0.],[1.,0.],[0.,1.]]);
  d.displacement=Some(serde_json::from_value(json!({"image":{"width":2,"height":1,"rgb_hex":"000000ffffff"},"strength":0.4,"midpoint":0.5,"enabled":true})).unwrap());
  assert!(validate(&d).is_ok());let v=displaced(&d).unwrap().unwrap();for (p,z) in v.iter().zip([-0.2,0.2,-0.2]){assert!((p[2]-z).abs()<1e-12)}assert_eq!(d.vertices.as_ref().unwrap()[0],[0.;3]);
  d.displacement.as_mut().unwrap().enabled=false;assert!(displaced(&d).unwrap().is_none());d.uv=None;assert!(validate(&d).is_err());
 }
 #[test]fn indexed_mesh_schema(){let mut d=doc();let original=raster(&d);let (mut v,f)=geometry(d.primitive);v[6][0]=1.6;d.schema=2;d.vertices=Some(v);d.faces=Some(f);assert!(validate(&d).is_ok());assert_ne!(original,raster(&d));d.faces.as_mut().unwrap()[0]=[0,1,128];assert!(validate(&d).is_err());d.faces.as_mut().unwrap()[0]=[0,1,1];assert!(validate(&d).is_err());d.schema=1;assert!(validate(&d).is_err());}
 #[test]fn sculpt_mask898_base_vertex_contract_and_no_render_effect(){
  let parse=|value:Value|serde_json::from_value::<Document>(value);
  let mut legacy=json!({"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[200,100,50]});
  let reference=parse(legacy.clone()).unwrap();
  assert!(validate(&reference).is_ok());
  legacy["sculpt_mask898"]=json!([0.,1.,0.4,0.,0.,0.2,0.8,1.]);
  let mut masked=parse(legacy.clone()).unwrap();
  assert!(validate(&masked).is_ok());
  assert_eq!(raster(&reference).as_raw(),raster(&masked).as_raw());
  assert_eq!(gpu_payload(&reference).triangles,gpu_payload(&masked).triangles);
  masked.sculpt_mask898.as_mut().unwrap()[2]=f64::NAN;
  assert!(validate(&masked).is_err());
  for wrong in [json!([0.,1.]),json!([0.,1.,0.,0.,-0.001,0.,0.,1.]),json!([0.,1.,1.001,0.,0.,0.,0.,1.])]{
   legacy["sculpt_mask898"]=wrong;
   assert!(validate(&parse(legacy.clone()).unwrap()).is_err());
  }
  for wrong in [Value::Null,json!({"0":0.5}),json!([true]),json!(["0.5"])]{
   legacy["sculpt_mask898"]=wrong;
   assert!(parse(legacy.clone()).is_err());
  }
  let mut custom=json!({"schema":2,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[200,100,50],
      "vertices":[[0,0,0],[1,0,0],[0,1,0]],"faces":[[0,1,2]],"sculpt_mask898":[0.,0.5,1.]});
  assert!(validate(&parse(custom.clone()).unwrap()).is_ok());
  custom["sculpt_mask898"]=json!([0.,0.5,1.,0.]);
  assert!(validate(&parse(custom).unwrap()).is_err());
 }
 #[test]fn round_preset_closed(){for (p,nv,nf) in [(Primitive::Cylinder,26,48),(Primitive::Sphere,62,120)]{let(v,f)=geometry(p);assert_eq!((v.len(),f.len()),(nv,nf));let mut edges=std::collections::BTreeMap::new();for [a,b,c] in f{let n=cross(sub(v[b],v[a]),sub(v[c],v[a]));assert!(dot(n,v[a])>0.);for (i,j) in [(a,b),(b,c),(c,a)]{let e=edges.entry((i.min(j),i.max(j))).or_insert((0,0));e.0+=1;e.1+=if i<j{1}else{-1};}}assert!(edges.values().all(|x|*x==(2,0)));let mut d=doc();d.primitive=p;assert!(raster(&d).pixels().any(|x|x.0[3]==255));}}
 #[test]fn dense_mesh_and_box_bevel(){
  let mut d=doc();let m=Modifier{kind:ModifierKind::BevelBox,axis:0,offset:0.1,count:1,enabled:true,path:None,operand:None,graph849:None};d.modifiers=vec![m.clone()];assert!(validate(&d).is_ok());let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!((g.v.len(),g.f.len()),(24,44));
  let mut edges=std::collections::BTreeMap::new();for [a,b,c] in g.f{assert!(dot(cross(sub(g.v[b],g.v[a]),sub(g.v[c],g.v[a])),g.v[a])>0.);for (i,j) in [(a,b),(b,c),(c,a)]{let e=edges.entry((i.min(j),i.max(j))).or_insert((0,0));e.0+=1;e.1+=if i<j{1}else{-1};}}assert!(edges.values().all(|x|*x==(2,0)));
  d.modifiers[0].offset=1.;assert!(validate(&d).is_err());d.modifiers[0]=m;d.uv=Some(vec![[0.,0.];36]);assert!(validate(&d).is_ok());assert_eq!(evaluate_modifiers(&d,None).unwrap().unwrap().uv.unwrap().len(),132);d.uv=None;d.primitive=Primitive::Sphere;assert!(validate(&d).is_err());
  d.modifiers.clear();d.schema=2;d.vertices=Some((0..4096).map(|i|[(i%64) as f64/63.,(i/64) as f64/63.,0.]).collect());let mut f=Vec::new();for y in 0..63{for x in 0..63{let a=y*64+x;f.extend([[a,a+1,a+65],[a,a+65,a+64]]);}}d.faces=Some(f);d.smooth_angle=30.;assert!(validate(&d).is_ok());let p=gpu_payload(&d);assert_eq!(p.triangles.len(),7938*INSTANCE_BYTES);assert_eq!(p.draws,vec![(0..7938,0)]);
 }
 #[test]fn box_boolean_and_bevel_provenance(){
  let (v,f)=geometry(Primitive::Cube);let slot=|t:&[usize;3]|{let a=(0..3).find(|&a|t.iter().all(|&i|v[i][a]==v[t[0]][a])).unwrap();2*a+(v[t[0]][a]>0.) as usize};
  let slots=f.iter().map(slot).collect();let uv=f.iter().flat_map(|t|{let a=slot(t)/2;t.iter().map(move |&i| (i,a))}).map(|(i,a)|[(v[i][(a+1)%3]+1.)/2.,(v[i][(a+2)%3]+1.)/2.]).collect();
  let g=EvaluatedGeometry{v:v.clone(),f:f.clone(),uv:Some(uv),slots};let e=g.bevel_box(0.2).unwrap();assert_eq!((e.v.len(),e.f.len()),(24,44));assert_eq!(&e.slots[..12],&[0,0,1,1,2,2,3,3,4,4,5,5]);let uv=e.uv.unwrap();for (i,t) in e.f.iter().enumerate(){let a=e.slots[i]/2;for j in 0..3{let p=e.v[t[j]];assert!((uv[3*i+j][0]-(p[(a+1)%3]+1.)/2.).abs()<1e-10);assert!((uv[3*i+j][1]-(p[(a+2)%3]+1.)/2.).abs()<1e-10);}}
  let g=EvaluatedGeometry{v,f,uv:None,slots:vec![0;12]};for (kind,expected) in [(ModifierKind::BooleanUnion,11.),(ModifierKind::BooleanDifference,3.),(ModifierKind::BooleanIntersection,5.)]{let m=Modifier{kind,axis:0,offset:0.75,count:4,enabled:true,path:None,operand:None,graph849:None};let e=g.boolean_box(&m).unwrap();let volume=e.f.iter().map(|&[a,b,c]|dot(e.v[a],cross(e.v[b],e.v[c]))/6.).sum::<f64>();assert!((volume-expected).abs()<1e-10);}
  let m=Modifier{kind:ModifierKind::BooleanIntersection,axis:0,offset:3.,count:4,enabled:true,path:None,operand:None,graph849:None};assert!(g.boolean_box(&m).is_err());
 }
 #[test]fn weld_and_decimate_topology(){
  let mut d=doc();d.schema=2;d.vertices=Some(vec![[0.,0.,0.],[1.,0.,0.],[0.,1.,0.],[1.,0.,0.],[1.,1.,0.],[0.,1.,0.]]);d.faces=Some(vec![[0,1,2],[3,4,5]]);d.uv=Some(vec![[0.,0.],[1.,0.],[0.,1.],[0.,0.],[1.,0.],[1.,1.]]);
  d.modifiers=vec![Modifier{kind:ModifierKind::WeldDistance,axis:0,offset:0.01,count:1,enabled:true,path:None,operand:None,graph849:None}];assert!(validate(&d).is_ok());let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!(g.v.len(),4);assert_eq!(g.f,vec![[0,1,2],[1,3,2]]);assert_eq!(g.uv,d.uv);assert_eq!(d.vertices.as_ref().unwrap().len(),6);
  let mut sphere=doc();sphere.primitive=Primitive::Sphere;sphere.modifiers=vec![Modifier{kind:ModifierKind::Decimate,axis:0,offset:0.6,count:2,enabled:true,path:None,operand:None,graph849:None}];assert!(validate(&sphere).is_ok());let reduced=evaluate_modifiers(&sphere,None).unwrap().unwrap();assert!(reduced.f.len()<120);assert_eq!(120-reduced.f.len(),2*(62-reduced.v.len()));
  let g=EvaluatedGeometry{v:vec![[0.,0.,0.],[1.,0.,0.],[0.,1.,0.],[0.,0.,0.],[-1.,0.,0.],[0.,-1.,0.]],f:vec![[0,1,2],[3,4,5]],uv:None,slots:vec![0,0]};assert!(g.weld_distance(0.01).is_err());
 }
 #[test]fn rounded_box_bevel_segments(){
  let mut d=doc();d.uv=Some(vec![[0.,0.];36]);for count in 1..=8{d.modifiers=vec![Modifier{kind:ModifierKind::BevelRoundBox,axis:0,offset:0.25,count,enabled:true,path:None,operand:None,graph849:None}];assert!(validate(&d).is_ok());let g=evaluate_modifiers(&d,None).unwrap().unwrap();assert_eq!(g.v.len(),4*(count+1)*(count+2));assert_eq!(g.f.len(),8*count*count+24*count+12);assert_eq!(g.uv.as_ref().unwrap().len(),3*g.f.len());let mut edges=std::collections::BTreeMap::new();for &[a,b,c] in &g.f{assert!(dot(cross(sub(g.v[b],g.v[a]),sub(g.v[c],g.v[a])),g.v[a])>0.);for(i,j)in[(a,b),(b,c),(c,a)]{let e=edges.entry((i.min(j),i.max(j))).or_insert((0,0));e.0+=1;e.1+=if i<j{1}else{-1};}}assert!(edges.values().all(|e|*e==(2,0)));}
  d.modifiers[0].count=9;assert!(validate(&d).is_err());
 }
 #[test]fn expanded_geometry_limits(){let mut d=doc();d.schema=2;let mut v=vec![[0.,0.,0.];MAX_VERTICES];v[1]=[1.,0.,0.];v[2]=[0.,1.,0.];d.vertices=Some(v);d.faces=Some(vec![[0,1,2];MAX_FACES]);assert!(validate(&d).is_ok());d.faces.as_mut().unwrap().push([0,1,2]);assert!(validate(&d).is_err());d.faces.as_mut().unwrap().pop();d.vertices.as_mut().unwrap().push([0.;3]);assert!(validate(&d).is_err());}
 #[test]fn saved_render_profile(){let mut d=doc();let old=raster(&d);let mut r=RenderSettings::default();d.render=Some(r);assert_eq!(old,raster(&d));r.perspective=true;d.render=Some(r);assert_ne!(old,raster(&d));assert!(r.project([1.,0.,6.])[0]>r.project([1.,0.,-6.])[0]);assert!(r.project([1.,0.,6.])[2]>r.project([1.,0.,-6.])[2]);r.yaw=90.;r.ambient=1.;d.render=Some(r);assert_eq!(raster(&d).get_pixel(480,270).0,[200,100,50,255]);r.light_pitch=91.;d.render=Some(r);assert!(validate(&d).is_err());}
 #[test]fn gpu_geometry_encoding(){let mut d=doc();let mut r=RenderSettings::default();r.perspective=true;r.yaw=90.;r.ambient=0.5;d.render=Some(r);d.rotation=[30.,45.,60.];d.scale=[0.5,1.,1.5];let payload=gpu_payload(&d);assert_eq!(payload.triangles.len(),12*INSTANCE_BYTES);let word=|i:usize|f32::from_le_bytes(payload.uniforms[i*4..i*4+4].try_into().unwrap());assert_eq!([word(0),word(1),word(2)],[0.5,1.,1.5]);assert!((word(4)-std::f32::consts::FRAC_PI_6).abs()<1e-6);assert!((word(8)-std::f32::consts::FRAC_PI_2).abs()<1e-6);assert_eq!([word(10),word(11),word(16),word(17),word(18)],[0.5,1.,200.,100.,50.]);let (v,f)=geometry(d.primitive);for (bytes,face) in payload.triangles.chunks_exact(INSTANCE_BYTES).zip(f){for (i,x) in face.into_iter().flat_map(|j|v[j]).enumerate(){assert_eq!(f32::from_le_bytes(bytes[i*4..i*4+4].try_into().unwrap()),x as f32);}}}
 #[test]fn material_settings_and_encoding(){
  let old:RenderSettings=serde_json::from_str(r#"{"perspective":false,"pitch":0,"yaw":0,"lightYaw":0,"lightPitch":0,"ambient":0}"#).unwrap();
  assert_eq!(old.shade([0.,0.,1.],1.,[100,50,25]),[100,50,25]);
  assert_eq!(old.shade([0.,0.,-1.],1.,[100,50,25]),[0;3]);
  let mut r=old;r.specular=0.5;r.roughness=0.75;r.emission=0.2;
  assert_eq!(r.shade([0.,0.,1.],1.,[100,50,25]),[248,188,158]);
  assert_eq!(r.shade([0.,0.,-1.],1.,[100,50,25]),[20,10,5]);
  r.unlit=true;assert_eq!(r.shade([0.,0.,-1.],1.,[100,50,25]),[100,50,25]);
  let mut d=doc();d.render=Some(r);let p=gpu_payload(&d);let w=|i:usize|f32::from_le_bytes(p.uniforms[i*4..i*4+4].try_into().unwrap());
  assert_eq!([w(3),w(7),w(15),w(19)],[0.5,0.75,1.,0.2]);
  r.roughness=1.01;d.render=Some(r);assert!(validate(&d).is_err());
 }
 #[test]fn face_palette(){let mut d=doc();let m=Material{name:None,shader_graph:None,rgb:[12,34,56],specular:0.,roughness:0.5,emission:0.,unlit:true,pbr:false,metallic:0.,occlusion:1.,opacity:1.,ior:1.5,transmission:0.,texture:None,orm_map:None,normal_map:None,normal_strength:1.};let mut faces=vec![0;12];faces[8]=1;faces[9]=1;d.palette=Some(Palette{slots:vec![m],faces});assert!(validate(&d).is_ok());assert_eq!(raster(&d).get_pixel(480,270).0,[12,34,56,255]);let p=gpu_payload(&d);let word=|face:usize,i:usize|f32::from_le_bytes(p.triangles[face*INSTANCE_BYTES+i*4..face*INSTANCE_BYTES+i*4+4].try_into().unwrap());assert_eq!([word(8,9),word(8,10),word(8,11),word(8,15)],[12.,34.,56.,1.]);assert_eq!(word(0,9),200.);d.palette.as_mut().unwrap().faces[0]=2;assert!(validate(&d).is_err());}
 #[test]fn smooth_corner_fans(){let (v,f)=geometry(Primitive::Cube);let flat=corner_normals(&v,&f,0.);assert_eq!(flat,corner_normals(&v,&f,30.));let smooth=corner_normals(&v,&f,180.);assert_ne!(flat,smooth);assert!(smooth.iter().flatten().all(|n|(dot(*n,*n)-1.).abs()<1e-10));let mut d=doc();d.smooth_angle=180.;assert_ne!(raster(&d),raster(&doc()));let p=gpu_payload(&d);assert_eq!(p.triangles.len(),f.len()*INSTANCE_BYTES);for (i,bytes) in p.triangles.chunks_exact(INSTANCE_BYTES).enumerate(){for (j,x) in smooth[i].iter().flatten().enumerate(){assert_eq!(f32::from_le_bytes(bytes[64+j*4..68+j*4].try_into().unwrap()),*x as f32);}}d.smooth_angle=181.;assert!(validate(&d).is_err());}
 #[test]fn normal_inverse_scale(){let mut d=doc();d.scale=[0.5,1.,1.5];let n=unit([1.,1.,0.],[0.,0.,1.]);let actual=normal_to_camera(n,&d,RenderSettings::default());assert!(dot(actual,unit([2.,1.,0.],[0.,0.,1.]))>1.-1e-12);}
 #[test]fn embedded_texture(){let mut d=doc();d.rgb=[255;3];d.render=Some(RenderSettings{unlit:true,..Default::default()});d.texture=Some(Texture{width:2,height:2,rgb_hex:"ff000000ff000000ffffffff".into()});assert!(validate(&d).is_err());d.uv=Some(vec![[0.25,0.75];36]);assert!(validate(&d).is_ok());assert_eq!(raster(&d).get_pixel(480,270).0,[255,0,0,255]);let p=gpu_payload(&d);let (pixels,size)=p.textures[0].as_ref().unwrap();assert_eq!(*size,[2,2]);assert_eq!(&pixels[..8],&[255,0,0,255,0,255,0,255]);assert_eq!(f32::from_le_bytes(p.triangles[100..104].try_into().unwrap()),0.25);assert_eq!(sample_tint(pixels,2,2,[0.75,0.25],[123,45,67]),[123,45,67]);d.texture.as_mut().unwrap().rgb_hex.push('x');assert!(validate(&d).is_err());}
 #[test]fn uv_seam_metadata_validation(){
  let mut d=doc();d.uv_seams=Some(vec![[0,1],[0,3]]);assert!(validate(&d).is_ok());
  d.uv_seams=Some(vec![[1,0]]);assert!(validate(&d).is_err());d.uv_seams=Some(vec![[0,7]]);assert!(validate(&d).is_err());
  d.uv_seams=Some(vec![[0,1],[0,1]]);assert!(validate(&d).is_err());d.uv_seams=Some(vec![]);assert!(validate(&d).is_err());
  d.uv_seams=Some(vec![[0,1]]);d.modifiers.push(Modifier{kind:ModifierKind::Subdivide,axis:0,offset:0.5,count:1,enabled:true,path:None,operand:None,graph849:None});assert!(validate(&d).is_err());d.modifiers[0].enabled=false;assert!(validate(&d).is_ok());
  assert!(serde_json::from_value::<Document>(serde_json::json!({"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[1,2,3],"uv_seams":null})).is_err());
 }
 #[test]fn skin_binding_pose_validation(){
  let mut d=doc();d.armature=Some(serde_json::from_value(serde_json::json!([{"id":1,"parent":null,"name":"Root","local":[0.,0.,0.]}])).unwrap());
  d.skin=Some(Skin{weights:vec![vec![(1,1.)];8],pose:vec![(1,0.,0.,90.)],animation857:vec![],trs858:vec![],strip859:None,layers860:vec![]});assert!(validate(&d).is_ok());let g=evaluate_skin(&d,None).unwrap().unwrap();let base=geometry(d.primitive);assert_eq!(g.f,base.1);for (p,q) in base.0.iter().zip(&g.v){assert!((q[0]+p[1]).abs()<1e-10&&(q[1]-p[0]).abs()<1e-10&&(q[2]-p[2]).abs()<1e-10);}
  d.skin.as_mut().unwrap().weights[0]=vec![(1,0.5)];assert!(validate(&d).is_err());d.skin.as_mut().unwrap().weights[0]=vec![(2,1.)];assert!(validate(&d).is_err());
 }
 #[test]fn rest_armature_metadata_validation(){
  let raw=serde_json::json!([{"id":2,"parent":1,"name":"Child","local":[0.,1.,0.]},{"id":1,"parent":null,"name":"Root","local":[0.,0.,0.]}]);
  let mut d=doc();let before=raster(&d);d.armature=Some(serde_json::from_value(raw.clone()).unwrap());assert!(validate(&d).is_ok());assert_eq!(before,raster(&d));
  for bad in [serde_json::json!([{"id":1,"parent":1,"name":"Cycle","local":[1.,0.,0.]}]),serde_json::json!([{"id":1,"parent":2,"name":"Missing","local":[1.,0.,0.]}]),serde_json::json!([{"id":1,"parent":null,"name":"Root","local":[4.,0.,0.]},{"id":2,"parent":1,"name":"Child","local":[1.,0.,0.]}]),serde_json::json!([])]{d.armature=Some(serde_json::from_value(bad).unwrap());assert!(validate(&d).is_err());}
  assert!(serde_json::from_value::<RestJoint>(serde_json::json!({"id":1,"name":"Missing parent field","local":[0.,0.,0.]})).is_err());
 }
 #[test]fn uv_validation(){let mut d=doc();d.uv=Some(vec![[0.,1.];36]);assert!(validate(&d).is_ok());assert_eq!(raster(&d),raster(&doc()));d.uv.as_mut().unwrap()[0][0]=101.;assert!(validate(&d).is_err());d.uv=Some(vec![[0.,0.];35]);assert!(validate(&d).is_err());}
 #[test]fn depth_order(){let mut out=image::RgbaImage::new(WIDTH,HEIGHT);let mut z=vec![f64::NEG_INFINITY;(WIDTH*HEIGHT) as usize];let p=[[0.,0.,1.],[20.,0.,1.],[0.,20.,1.]];triangle(&mut out,&mut z,p,[255,0,0]);triangle(&mut out,&mut z,p.map(|mut v|{v[2]=0.;v}),[0,0,255]);assert_eq!(out.get_pixel(2,2).0,[255,0,0,255]);}
 #[test]fn per_material_texture_and_budget(){
  let mut d=doc();d.rgb=[255;3];d.render=Some(RenderSettings{unlit:true,..Default::default()});
  let map=|rgb:&str|Texture{width:1,height:1,rgb_hex:rgb.into()};
  d.texture=Some(map("ff0000"));let mut faces=vec![0;12];faces[8]=1;faces[9]=2;
  d.palette=Some(Palette{slots:vec![Material{name:None,shader_graph:None,rgb:[255;3],specular:0.,roughness:0.5,emission:0.,unlit:true,pbr:false,metallic:0.,occlusion:1.,opacity:1.,ior:1.5,transmission:0.,texture:Some(map("00ff00")),orm_map:None,normal_map:None,normal_strength:1.},Material{name:None,shader_graph:None,rgb:[255;3],specular:0.,roughness:0.5,emission:0.,unlit:true,pbr:false,metallic:0.,occlusion:1.,opacity:1.,ior:1.5,transmission:0.,texture:None,orm_map:None,normal_map:None,normal_strength:1.}],faces});
  assert!(validate(&d).is_err());d.uv=Some(vec![[0.5,0.5];36]);assert!(validate(&d).is_ok());
  let p=gpu_payload(&d);assert_eq!(p.draws,vec![(0..8,0),(8..9,1),(9..12,0)]);assert_eq!(p.textures[1].as_ref().unwrap().0,[0,255,0,255]);
  let im=raster(&d);assert_eq!(im.get_pixel(530,220).0,[0,255,0,255]);assert_eq!(im.get_pixel(430,320).0,[255,0,0,255]);
  let big=||Texture{width:1024,height:1024,rgb_hex:"ff0000".repeat(1024*1024)};
  d.texture=Some(big());d.palette.as_mut().unwrap().slots[0].texture=Some(big());assert!(validate(&d).is_ok());
  d.palette.as_mut().unwrap().slots[1].texture=Some(map("ffffff"));assert!(validate(&d).is_err());
 }
 #[test]fn tangent_normal_map(){
  let p=[[0.,0.,0.],[1.,0.,0.],[0.,1.,0.]];let n=[0.,0.,1.];let uv=[[0.,0.],[1.,0.],[0.,1.]];
  let frame=tangent_frame(p,uv,n);assert_eq!(frame,Some(([1.,0.,0.],1.)));
  assert_eq!(mapped_normal(n,frame,[128,128,255],1.),n);
  assert_eq!(mapped_normal(n,frame,[255,128,128],1.),[1.,0.,0.]);
  assert_eq!(mapped_normal(n,frame,[255,128,128],0.),n);
  let mirror=tangent_frame(p,[[0.,0.],[-1.,0.],[0.,1.]],n);assert_eq!(mirror,Some(([-1.,0.,0.],-1.)));
  assert_eq!(mapped_normal(n,mirror,[128,255,128],1.),[0.,1.,0.]);
  assert_eq!(tangent_frame(p,[[0.,0.];3],n),None);
  let mut d=doc();let old=raster(&d);d.normal_map=Some(Texture{width:1,height:1,rgb_hex:"ff8080".into()});assert!(validate(&d).is_err());
  d.uv=Some([[0.,0.],[1.,0.],[0.,1.]].repeat(12));assert!(validate(&d).is_ok());
  assert_ne!(raster(&d),old);let g=gpu_payload(&d);assert_eq!(g.normal_map.unwrap().0,[255,128,128,255]);assert_eq!(f32::from_le_bytes(g.uniforms[80..84].try_into().unwrap()),1.);
  d.normal_strength=0.;assert_eq!(raster(&d),old);d.normal_strength=2.01;assert!(validate(&d).is_err());
 }

 #[test]fn live_graph_slot_isolation_and_uv_requirement(){
  let node=|kind:&str,rgb:[u8;3],inputs:Vec<usize>|serde_json::json!({"kind":kind,"rgb":rgb,"value":0.5,"inputs":inputs,"x":0,"y":0});
  let graph=serde_json::json!({"version":4,"nodes":[node("rgb",[0;3],vec![]),node("rgb",[255;3],vec![]),node("uv_u",[255;3],vec![]),node("mix_rgb",[255;3],vec![0,1,2]),node("value",[255;3],vec![])],"outputs":[3,4,4,4,4]});
  let mut d=doc();d.shader_graph=Some(serde_json::from_value(graph.clone()).unwrap());assert!(validate(&d).is_err());d.uv=Some(vec![[0.5,0.5];36]);
  let m=Material{name:None,shader_graph:None,rgb:[12,34,56],specular:0.,roughness:0.5,emission:0.,unlit:false,pbr:true,metallic:0.,occlusion:1.,opacity:1.,ior:1.5,transmission:0.,texture:None,orm_map:None,normal_map:None,normal_strength:1.};let mut faces=vec![0;12];faces[0]=1;d.palette=Some(Palette{slots:vec![m],faces});assert!(validate(&d).is_ok());
  let p=gpu_payload(&d);assert!(p.graphs[0].active());assert!(!p.graphs[1].active());assert_eq!(p.draws[0].1,1);assert_eq!(p.draws[1].1,0);
  d.palette.as_mut().unwrap().slots[0].shader_graph=Some(serde_json::from_value(graph).unwrap());d.shader_graph=None;let p=gpu_payload(&d);assert!(!p.graphs[0].active());assert!(p.graphs[1].active());assert_eq!(p.draws[0].1,1);
 }
}

/// Multi-object view using the existing triangle raster pipeline. Each
/// object is evaluated independently, then all triangles use one depth buffer.
/// Fit is viewport-only: no asset data, material or placement is rewritten.
type SceneGeometryObject=(Vec<V>,Vec<[usize;3]>,Vec<[V;3]>,Document,bool);
fn scene_objects(req:&crate::scene_pose::SceneRequest)->Result<(Vec<SceneGeometryObject>,V,f64,usize),String>{
 if !req.valid(){return Err("invalid scene view request".into())}
 let mut objects=Vec::new();let mut min=[f64::INFINITY;3];let mut max=[f64::NEG_INFINITY;3];let mut count=0usize;let mut source_bytes=0u64;
 for o in &req.objects{
  source_bytes=source_bytes.saturating_add(std::fs::metadata(&o.path).map_err(|e|e.to_string())?.len());if source_bytes>128*1024*1024{return Err("scene source budget exceeded".into())}
  let d=load_at853(&o.path,o.shape_time853)?;let (v,f)=match (&d.vertices,&d.faces){(Some(v),Some(f))=>(v.clone(),f.clone()),_=>geometry(d.primitive)};
  count+=f.len();if count>65536{return Err("scene view exceeds 65536 triangles".into())}
  let v:Vec<_>=v.into_iter().map(|p|{let p=o.pose.apply(rotate(p,&d));req.camera.as_ref().map_or(p,|c|c.point(p))}).collect();
  for p in &v{for i in 0..3{min[i]=min[i].min(p[i]);max[i]=max[i].max(p[i]);}}
  let normals=corner_normals(&v,&f,d.smooth_angle);
  objects.push((v,f,normals,d,o.selected));
 }
 let center:[f64;3]=if req.camera.is_some(){[0.;3]}else if let Some(view)=req.view_fit{view.center}else{std::array::from_fn(|i|(min[i]+max[i])*0.5)};
 let radius=objects.iter().flat_map(|(v,_,_,_,_)|v.iter()).map(|p|dot(sub(*p,center),sub(*p,center)).sqrt()).fold(0.0f64,f64::max).max(1e-6);
 // Orthographic projection fits within the shorter (540 pixel) dimension.
 let fit=if req.camera.is_some(){1.}else if let Some(view)=req.view_fit{view.fit*req.zoom}else{2.65/radius*req.zoom};
 Ok((objects,center,fit,count))
}
/// Read-only projection metadata for the common viewport chrome. Use the exact
/// evaluated geometry and fit of scene_geometry; no separate Dart approximation.
pub(crate) fn scene_view_fit(req:&crate::scene_pose::SceneRequest)->Result<(V,f64),String>{
 if req.objects.is_empty(){return Ok(([0.;3],1.))}
 let (_,center,fit,_)=scene_objects(req)?;Ok((center,fit))
}
/// Pick against the exact evaluated solid geometry and orthographic fit used by the GPU.
/// Returns object ordinal and point in Blender display axes, not a new selection store.
#[cfg(test)]
pub(crate) fn scene_pick(req:&crate::scene_pose::SceneRequest,x:f64,y:f64)->Result<Option<(usize,V)>,String>{scene_pick_mode(req,x,y,"")}
pub(crate) fn scene_pick_mode(req:&crate::scene_pose::SceneRequest,x:f64,y:f64,mode:&str)->Result<Option<(usize,V)>,String>{scene_pick_mode_aspect(req,x,y,mode,WIDTH as f64/HEIGHT as f64)}
pub(crate) fn scene_pick_mode_aspect(req:&crate::scene_pose::SceneRequest,x:f64,y:f64,mode:&str,aspect:f64)->Result<Option<(usize,V)>,String>{Ok(scene_pick_detail(req,x,y,mode,aspect)?.map(|h|(h.object,h.point)))}
/// StudioModelingCursor458.Place miss branch: project onto the view-aligned
/// plane through the existing cursor. Camera views retain their previous miss behavior.
pub(crate) fn scene_cursor_plane(req:&crate::scene_pose::SceneRequest,x:f64,y:f64,cursor:V)->Result<V,String>{
 if req.camera.is_some()||!x.is_finite()||!y.is_finite()||!(0.0..=1.0).contains(&x)||!(0.0..=1.0).contains(&y){return Err("invalid orthographic cursor plane".into())}
 let (_,center,fit,_)=scene_objects(req)?;let r=RenderSettings{yaw:req.yaw,pitch:req.pitch,..RenderSettings::default()};let q=r.camera(sub([cursor[0],cursor[2],-cursor[1]],center).map(|v|v*fit));
 let p=[(x-0.5)*WIDTH as f64/92.,(0.5-y)*HEIGHT as f64/92.,q[2]];
 let(s,c)=req.pitch.to_radians().sin_cos();let p=[p[0],c*p[1]+s*p[2],-s*p[1]+c*p[2]];let(s,c)=req.yaw.to_radians().sin_cos();let p=[c*p[0]-s*p[2],p[1],s*p[0]+c*p[2]];
 let p:V=std::array::from_fn(|i|center[i]+p[i]/fit);Ok([p[0],-p[2],p[1]])
}
struct SceneHit{object:usize,triangle:usize,vertex:usize,edge:[usize;2],point:V}
fn nearest_elements(v:&[V],face:[usize;3],point:V)->(usize,[usize;2]){
 let distance=|q:V|dot(sub(q,point),sub(q,point));let vertex=face.into_iter().min_by(|&a,&b|distance(v[a]).total_cmp(&distance(v[b]))).unwrap();
 let edge_distance=|a:usize,b:usize|{let d=sub(v[b],v[a]);let t=(dot(sub(point,v[a]),d)/dot(d,d).max(1e-20)).clamp(0.,1.);distance(std::array::from_fn(|k|v[a][k]+d[k]*t))};
 let [a,b,c]=face;let mut edge=[[a,b],[b,c],[c,a]].into_iter().min_by(|a,b|edge_distance(a[0],a[1]).total_cmp(&edge_distance(b[0],b[1]))).unwrap();edge.sort_unstable();(vertex,edge)
}
fn scene_pick_detail(req:&crate::scene_pose::SceneRequest,x:f64,y:f64,mode:&str,aspect:f64)->Result<Option<SceneHit>,String>{
 if !matches!(mode,""|"face"|"vertex"|"edge"){return Err("invalid scene snap mode".into())}
 if !x.is_finite()||!y.is_finite()||!(0.0..=1.0).contains(&x)||!(0.0..=1.0).contains(&y){return Err("invalid scene pick".into())}
 let (objects,center,fit,_)=scene_objects(req)?;
 if let Some(camera)=req.camera{
  let (sx,sy)=camera.projection_aspect(aspect);let screen=[(2.*x-1.)/sx,(1.-2.*y)/sy];let (origin,ray)=if camera.perspective{([0.;3],[screen[0],screen[1],-1.])}else{([screen[0],screen[1],0.],[0.,0.,-1.])};
  let mut closest_depth=f64::INFINITY;let mut result=None;
  for (i,(v,f,_,d,_)) in objects.iter().enumerate(){for (j,&[a,b,c]) in f.iter().enumerate(){
   if req.material&&face_material(d,j).0.opacity<=0.{continue;}
   let e1=sub(v[b],v[a]);let e2=sub(v[c],v[a]);let h=cross(ray,e2);let det=dot(e1,h);if det.abs()<1e-12{continue;}
   let s=sub(origin,v[a]);let u=dot(s,h)/det;if !(0.0..=1.0).contains(&u){continue;}let q=cross(s,e1);let w=dot(ray,q)/det;if w<0.||u+w>1.{continue;}
   let depth=dot(e2,q)/det;if depth<camera.near||depth>camera.far||depth>=closest_depth{continue;}
   let point=std::array::from_fn(|k|origin[k]+ray[k]*depth);let nearest=|q:V|dot(sub(q,point),sub(q,point));
   let mut p=point;if mode=="vertex"{p=[v[a],v[b],v[c]].into_iter().min_by(|a,b|nearest(*a).total_cmp(&nearest(*b))).unwrap();}
   if mode=="edge"{let edge_point=|a:V,b:V|{let d=sub(b,a);let t=(dot(sub(point,a),d)/dot(d,d).max(1e-20)).clamp(0.,1.);std::array::from_fn(|k|a[k]+d[k]*t)};p=[edge_point(v[a],v[b]),edge_point(v[b],v[c]),edge_point(v[c],v[a])].into_iter().min_by(|a,b|nearest(*a).total_cmp(&nearest(*b))).unwrap();}
   let (vertex,edge)=nearest_elements(v,[a,b,c],point);closest_depth=depth;result=Some(SceneHit{object:i,triangle:j,vertex,edge,point:camera.world_point(p)});
  }}return Ok(result);
 }
 let r=RenderSettings{yaw:req.yaw,pitch:req.pitch,..RenderSettings::default()};
 let mut best=f64::NEG_INFINITY;let mut hit=None;
 for (i,(v,f,_,d,_)) in objects.iter().enumerate(){
  let q:Vec<_>=v.iter().map(|p|r.camera(sub(*p,center).map(|a|a*fit))).collect();
  for (j,&[a,b,c]) in f.iter().enumerate(){
   if req.material&&face_material(d,j).0.opacity<=0.{continue;}
   let to_screen=|p:V|[0.5+p[0]*92./WIDTH as f64,0.5-p[1]*92./HEIGHT as f64,p[2]];
   let a0=to_screen(q[a]);let b0=sub(to_screen(q[b]),a0);let c0=sub(to_screen(q[c]),a0);
   let det=b0[0]*c0[1]-b0[1]*c0[0];if det.abs()<1e-12{continue;}
   let dx=x-a0[0];let dy=y-a0[1];let u=(dx*c0[1]-dy*c0[0])/det;let w=(b0[0]*dy-b0[1]*dx)/det;
   if u<0.||w<0.||u+w>1.{continue;}
   let z=a0[2]+u*b0[2]+w*c0[2];if z<=best{continue;}
   let point:[f64;3]=std::array::from_fn(|k|v[a][k]+u*(v[b][k]-v[a][k])+w*(v[c][k]-v[a][k]));let mut p=point;
   let distance=|q:V|dot(sub(q,point),sub(q,point));
   if mode=="vertex"{p=[v[a],v[b],v[c]].into_iter().min_by(|a,b|distance(*a).total_cmp(&distance(*b))).unwrap();}
   if mode=="edge"{let closest=|a:V,b:V|{let d=sub(b,a);let t=(dot(sub(point,a),d)/dot(d,d).max(1e-20)).clamp(0.,1.);std::array::from_fn(|i|a[i]+d[i]*t)};p=[closest(v[a],v[b]),closest(v[b],v[c]),closest(v[c],v[a])].into_iter().min_by(|a,b|distance(*a).total_cmp(&distance(*b))).unwrap();}
   let (vertex,edge)=nearest_elements(v,[a,b,c],point);best=z;hit=Some(SceneHit{object:i,triangle:j,vertex,edge,point:[p[0],-p[2],p[1]]});
  }
 }Ok(hit)
}
/// Pick base topology only. Never use evaluated modifier/skin indices as edit IDs.
pub(crate) fn scene_pick_element(req:&crate::scene_pose::SceneRequest,x:f64,y:f64,mode:&str)->Result<Option<(usize,usize)>,String>{scene_pick_element_aspect(req,x,y,mode,WIDTH as f64/HEIGHT as f64)}
pub(crate) fn scene_pick_element_aspect(req:&crate::scene_pose::SceneRequest,x:f64,y:f64,mode:&str,aspect:f64)->Result<Option<(usize,usize)>,String>{
 if !matches!(mode,"vertex"|"edge"|"face"){return Err("invalid element mode".into())}
 let Some(h)=scene_pick_detail(req,x,y,mode,aspect)? else{return Ok(None)};
 let d=load_base(&req.objects[h.object].path)?;if d.skin.is_some()||d.displacement.is_some()||!d.modifiers.is_empty()||d.curve_recipe.is_some(){return Err("apply modifiers/skin/curve before multi-mesh element editing".into())}
 let primitive=d.primitive;let faces=d.faces.unwrap_or_else(||geometry(primitive).1);
 let element=match mode{"vertex"=>h.vertex,"face"=>h.triangle,_=>{let mut seen=std::collections::HashSet::new();let mut edges=Vec::new();for f in faces{for j in 0..3{let mut e=[f[j],f[(j+1)%3]];e.sort_unstable();if seen.insert(e){edges.push(e);}}}edges.iter().position(|e|*e==h.edge).ok_or("edge missing from base topology")?}};
 Ok(Some((h.object,element)))
}
pub(crate) fn scene_geometry(req:&crate::scene_pose::SceneRequest)->Result<MeshPayload,String>{scene_geometry_aspect(req,WIDTH as f64/HEIGHT as f64)}
pub(crate) fn scene_geometry_aspect(req:&crate::scene_pose::SceneRequest,aspect:f64)->Result<MeshPayload,String>{
 let (objects,center,fit,count)=scene_objects(req)?;
 let mut triangles=Vec::with_capacity(count*INSTANCE_BYTES);
 let mut textures:Vec<PixelMap>=vec![None];let mut orm_maps:Vec<PixelMap>=vec![None];let mut normal_overrides:Vec<PixelMap>=vec![None];let mut normal_strengths=vec![0.];let mut graphs=vec![crate::mesh_shader_graph::GraphProgram::disabled()];
 let mut draws:Vec<(std::ops::Range<u32>,usize)>=Vec::new();let mut transparent=Vec::new();let mut map_bytes=0usize;
 let r=if let Some(c)=&req.camera{RenderSettings{ambient:c.ambient,..RenderSettings::default()}}else{RenderSettings{yaw:req.yaw,pitch:req.pitch,..RenderSettings::default()}};
 let environment=if req.material&&req.camera.as_ref().is_some_and(|c|c.hdr_strength>0.){objects.iter().find_map(|(_,_,_,d,_)|d.environment.as_ref().map(Environment::atlas))}else{None};
 let mut index=0u32;
 for (v,f,normals,d,_selected) in objects{
  // Slot zero is deliberately neutral in a multi-object payload. Each object's
  // base/normal fallback is local to that object, never the preceding object.
  let offset=textures.len();
  if req.material{
   let maps=texture_maps(&d);let (orm,normal,strength)=data_maps(&d);let programs=graph_programs(&d);
   for (slot,((base,data),nmap)) in maps.into_iter().zip(orm).zip(normal).enumerate(){
    let base=base.or_else(||decode_map(d.texture.as_ref()));let nmap=nmap.or_else(||decode_map(d.normal_map.as_ref()));
    let ns=if slot>0&&d.palette.as_ref().is_some_and(|p|p.slots[slot-1].normal_map.is_some()){strength[slot]}else{d.normal_strength as f32};
    for map in [&base,&data,&nmap]{if let Some((bytes,_))=map{map_bytes+=bytes.len();}}normal_strengths.push(ns);textures.push(base);orm_maps.push(data);normal_overrides.push(nmap);
    if map_bytes>128*1024*1024{return Err("scene material map budget exceeded".into())}
   }
   for program in programs{if let Some((bytes,_))=program.image_atlas(){map_bytes+=bytes.len();}if map_bytes>128*1024*1024{return Err("scene material graph budget exceeded".into())}graphs.push(program);}
  }
  for (i,[a,b,c]) in f.into_iter().enumerate(){
   let points=[v[a],v[b],v[c]].map(|p|sub(p,center).map(|x|x*fit));
   for p in points{for x in p{triangles.extend_from_slice(&(x as f32).to_le_bytes());}}
   let (mut material,mut rgb)=face_material(&d,i);let slot=if req.material{offset+texture_slot(&d,i)}else{0};
   if !req.material{material=RenderSettings::default();if req.camera.is_none(){rgb=[172,172,172];}}
   for x in [rgb[0] as f64,rgb[1] as f64,rgb[2] as f64,material.specular,material.roughness,material.emission,if material.unlit{1.}else{0.}]{triangles.extend_from_slice(&(x as f32).to_le_bytes());}
   for n in normals[i]{for x in n{triangles.extend_from_slice(&(x as f32).to_le_bytes());}}
   for j in 0..3{for x in if req.material{d.uv.as_ref().map(|uv|uv[3*i+j]).unwrap_or([0.;2])}else{[0.;2]}{triangles.extend_from_slice(&(x as f32).to_le_bytes());}}
   for x in [material.metallic,material.occlusion,if material.pbr{1.}else{0.},material.opacity,material.ior,material.transmission]{triangles.extend_from_slice(&(x as f32).to_le_bytes());}
   let pass=pass_opacity(material,&graphs[slot]);if pass>=1.{if let Some((range,prev))=draws.last_mut(){if *prev==slot&&range.end==index{range.end=index+1;}else{draws.push((index..index+1,slot));}}else{draws.push((index..index+1,slot));}}else if pass>0.{transparent.push((index,slot,depth_key(points.map(|p|r.camera(p)))));}
   index+=1;
  }
 }
 transparent.sort_by(|a,b|a.2.total_cmp(&b.2).then(a.0.cmp(&b.0)));
 let transparent_draws=transparent.into_iter().map(|(i,slot,_)|(i..i+1,slot)).collect();
 let [lx,ly,lz]=r.light();let mut words=[1.,1.,1.,0.,0.,0.,0.,0.5,req.yaw.to_radians(),req.pitch.to_radians(),r.ambient,0.,lx,ly,lz,0.,168.,168.,168.,0.,0.,0.,0.,0.];
 if let Some(c)=&req.camera{let (x,y)=c.projection_aspect(aspect);let [lx,ly,lz]=c.light();words=[1.,1.,1.,x,0.,0.,0.,y,0.,0.,c.ambient,if c.perspective{3.}else{2.},lx,ly,lz,c.light_strength,c.near,c.far,0.,0.,0.,c.hdr_strength,c.hdr_yaw.to_radians(),if environment.is_some(){1.}else{0.}];}
 // In free orbit, fit/center must remain identical to the pick request. World
 // lights are converted from Blender Z-up to the existing Y-up viewport frame.
 let world=|v:V|r.camera([v[0],v[2],-v[1]]);
 let world_origin=crate::scene_pose::SceneRender{location:[0.;3],rotation:[0.;3],..Default::default()};
 if let Some(c)=&req.lighting{let light_frame=crate::scene_pose::SceneRender{light_rotation:c.light_rotation,..world_origin};let [x,y,z]=world(light_frame.light());words[10]=c.ambient;words[11]=0.25;words[12]=x;words[13]=y;words[14]=z;words[15]=c.light_strength;}
 let mut uniforms=[0u8;MESH_UNIFORM_BYTES];for (dst,x) in uniforms.chunks_exact_mut(4).zip(words){dst.copy_from_slice(&(x as f32).to_le_bytes());}
 // Existing shared shadow pass uses a fixed 24-unit light-space volume.
 if let Some(c)=&req.camera{for (i,l) in c.extra_lights.iter().copied().enumerate(){let dir=c.extra_light_direction(l);let basis=c.extra_light_basis(l);let pos=c.extra_light_position(l);let kind=match l.kind{crate::scene_pose::LightKind::Directional=>0.,crate::scene_pose::LightKind::Area=>1.,crate::scene_pose::LightKind::Point=>2.};let values=[dir[0],dir[1],dir[2],l.strength,l.color[0],l.color[1],l.color[2],kind,pos[0],pos[1],pos[2],l.power,basis[0][0],basis[0][1],basis[0][2],l.size,basis[1][0],basis[1][1],basis[1][2],0.];for (dst,x) in uniforms[96+i*EXTRA_LIGHT_BYTES..96+(i+1)*EXTRA_LIGHT_BYTES].chunks_exact_mut(4).zip(values){dst.copy_from_slice(&(x as f32).to_le_bytes());}}}
 if let Some(c)=&req.lighting{for(i,l)in c.extra_lights.iter().copied().enumerate(){
  let dir=world(world_origin.extra_light_direction(l));let b=world_origin.extra_light_basis(l);let right=world(b[0]);let up=world(b[1]);
  let p=l.location;let pos=r.camera(sub([p[0],p[2],-p[1]],center).map(|v|v*fit));let kind=match l.kind{crate::scene_pose::LightKind::Directional=>0.,crate::scene_pose::LightKind::Area=>1.,crate::scene_pose::LightKind::Point=>2.};
  // Since vertices were scaled by fit, adjust area size and power so the
  // shader's inverse-square attenuation remains in original world units.
  let values=[dir[0],dir[1],dir[2],l.strength,l.color[0],l.color[1],l.color[2],kind,pos[0],pos[1],pos[2],l.power*fit*fit,right[0],right[1],right[2],l.size*fit,up[0],up[1],up[2],0.];
  for(dst,x)in uniforms[96+i*EXTRA_LIGHT_BYTES..96+(i+1)*EXTRA_LIGHT_BYTES].chunks_exact_mut(4).zip(values){dst.copy_from_slice(&(x as f32).to_le_bytes());}
 }}
 let shadow=req.camera.as_ref().map_or(0.,|c|c.shadow_strength as f32);
 Ok(MeshPayload{shadow:[shadow,0.08,0.,0.],triangles,uniforms,normal_map:None,textures,draws,orm_maps,normal_overrides,normal_strengths,environment,transparent_draws,graphs})
}
#[cfg(test)]mod scene_geometry_tests{
 use super::*;use crate::scene_pose::{Pose,RenderObject,SceneRequest};
 #[test]fn shared_scene_payload_contains_both_objects(){
  let path=std::env::temp_dir().join(format!("avs-scene-gpu-{}.avsm",std::process::id()));std::fs::write(&path,serde_json::to_vec(&json!({"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[100,120,130]})).unwrap()).unwrap();
  let req=SceneRequest{view_fit:None,objects:vec![RenderObject{path:path.to_string_lossy().into_owned(),pose:Pose{location:[-3.,0.,0.],..Pose::default()},selected:false,shape_time853:None},RenderObject{path:path.to_string_lossy().into_owned(),pose:Pose{location:[3.,0.,0.],..Pose::default()},selected:true,shape_time853:None}],yaw:0.,pitch:0.,zoom:1.,material:false,lighting:None,camera:None};
  let payload=scene_geometry(&req).unwrap();assert_eq!(payload.triangles.len(),24*INSTANCE_BYTES);assert_eq!(payload.draws,vec![(0..24,0)]);
  let first=f32::from_le_bytes(payload.triangles[0..4].try_into().unwrap());let second=f32::from_le_bytes(payload.triangles[12*INSTANCE_BYTES..12*INSTANCE_BYTES+4].try_into().unwrap());assert!(first<0.&&second>0.);
  // Solid workbench surfaces are neutral; selection is expressed outside the
  // face payload. Both objects must retain the same base RGB (no orange fill).
  for offset in [0,12*INSTANCE_BYTES] {
   for channel in [36,40,44] {
    assert_eq!(f32::from_le_bytes(payload.triangles[offset+channel..offset+channel+4].try_into().unwrap()),172.);
   }
  }
  std::fs::remove_file(path).unwrap();
 }
 #[test]fn frozen_view_fit_retains_world_motion_and_pick(){
  let path=std::env::temp_dir().join(format!("avs-frozen-view-{}.avsm",std::process::id()));std::fs::write(&path,br#"{"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[100,120,130]}"#).unwrap();
  let mut req=SceneRequest{view_fit:None,objects:vec![RenderObject{path:path.to_string_lossy().into_owned(),pose:Pose::default(),selected:true,shape_time853:None}],yaw:0.,pitch:0.,zoom:1.,material:false,lighting:None,camera:None};
  let (center,fit)=scene_view_fit(&req).unwrap();req.view_fit=Some(crate::scene_pose::SceneViewFit{center,fit});let before=scene_geometry(&req).unwrap();let first=|p:&MeshPayload|f32::from_le_bytes(p.triangles[0..4].try_into().unwrap());
  req.objects[0].pose.location[0]+=1.;let after=scene_geometry(&req).unwrap();assert!(((first(&after)-first(&before))as f64-fit).abs()<1e-5);assert_eq!(scene_pick(&req,0.5+fit*92./WIDTH as f64,0.5).unwrap().unwrap().0,0);
  req.view_fit=None;assert!((first(&scene_geometry(&req).unwrap())-first(&before)).abs()<1e-5);std::fs::remove_file(path).unwrap();
 }
 #[test]fn orbit_scene_lighting_preserves_pick_projection(){
  let path=std::env::temp_dir().join(format!("avs-orbit-light-{}.avsm",std::process::id()));std::fs::write(&path,br#"{"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[100,120,130]}"#).unwrap();
  let mut req=SceneRequest{view_fit:None,objects:vec![RenderObject{path:path.to_string_lossy().into_owned(),pose:Pose::default(),selected:false,shape_time853:None}],yaw:35.,pitch:25.,zoom:0.8,material:true,lighting:None,camera:None};let base=scene_geometry(&req).unwrap();let before=scene_pick(&req,0.5,0.5).unwrap();
  let mut lights=crate::scene_pose::SceneRender::default();lights.light_strength=0.;lights.ambient=0.4;lights.extra_lights[0].kind=crate::scene_pose::LightKind::Point;lights.extra_lights[0].strength=1.;lights.extra_lights[0].location=[3.,2.,4.];req.lighting=Some(lights);let lit=scene_geometry(&req).unwrap();let word=|i:usize|f32::from_le_bytes(lit.uniforms[i*4..i*4+4].try_into().unwrap());assert_eq!(word(11),0.25);assert_eq!(word(15),0.);assert_eq!(word(27),1.);assert_eq!(word(31),2.);assert_eq!(lit.triangles,base.triangles);assert_eq!(scene_pick(&req,0.5,0.5).unwrap(),before);assert_eq!(lit.shadow[0],0.);std::fs::remove_file(path).unwrap();
 }
 #[test]fn scene_material_slots_do_not_leak_and_transparency_is_global(){
  let dir=std::env::temp_dir().join(format!("avs-scene-material-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let a=dir.join("red.avsm");let b=dir.join("green.avsm");
  let material=|rgb:&str|json!({"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[255,255,255],"uv":vec![[0.25,0.75];36],"texture":{"width":1,"height":1,"rgb_hex":rgb},"render":{"perspective":false,"yaw":0,"pitch":0,"lightYaw":0,"lightPitch":30,"ambient":0.25,"pbr":true,"opacity":0.5}});
  std::fs::write(&a,serde_json::to_vec(&material("ff0000")).unwrap()).unwrap();std::fs::write(&b,serde_json::to_vec(&material("00ff00")).unwrap()).unwrap();
  let req=SceneRequest{view_fit:None,objects:vec![RenderObject{path:a.to_string_lossy().into_owned(),pose:Pose{location:[0.,-4.,0.],..Pose::default()},selected:true,shape_time853:None},RenderObject{path:b.to_string_lossy().into_owned(),pose:Pose{location:[0.,4.,0.],..Pose::default()},selected:false,shape_time853:None}],yaw:0.,pitch:0.,zoom:1.,material:true,lighting:None,camera:None};
  let p=scene_geometry(&req).unwrap();assert_eq!(p.textures[0],None);assert_eq!(p.textures[1].as_ref().unwrap().0,vec![255,0,0,255]);assert_eq!(p.textures[2].as_ref().unwrap().0,vec![0,255,0,255]);assert!(p.draws.is_empty());assert_eq!(p.transparent_draws.len(),24);assert_eq!(p.transparent_draws[0].1,2);assert_eq!(p.transparent_draws[23].1,1);assert_eq!(f32::from_le_bytes(p.triangles[132..136].try_into().unwrap()),1.);std::fs::remove_dir_all(dir).unwrap();
 }

}

#[cfg(test)]mod scene_pick_tests{
 use super::*;use crate::scene_pose::{Pose,RenderObject,SceneRequest};
 #[test]fn saved_camera_ray_pick_and_clip(){
  let path=std::env::temp_dir().join(format!("avs-camera-pick-{}.avsm",std::process::id()));std::fs::write(&path,br#"{"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[100,120,130]}"#).unwrap();
  let mut camera=crate::scene_pose::SceneRender{location:[0.,0.,8.],rotation:[0.;3],..Default::default()};
  let mut req=SceneRequest{view_fit:None,objects:vec![RenderObject{path:path.to_string_lossy().into_owned(),pose:Pose::default(),selected:false,shape_time853:None}],yaw:0.,pitch:0.,zoom:1.,material:true,lighting:None,camera:Some(camera)};
  for perspective in [true,false]{camera.perspective=perspective;req.camera=Some(camera);let(i,p)=scene_pick(&req,0.5,0.5).unwrap().unwrap();assert_eq!(i,0);assert!(p[0].abs()<1e-9&&p[1].abs()<1e-9&&p[2]>0.);}
  camera.near=10.;req.camera=Some(camera);assert!(scene_pick(&req,0.5,0.5).unwrap().is_none());std::fs::remove_file(path).unwrap();
 }
 #[test]fn nearest_surface_pick_uses_same_fit_as_gpu(){
  let dir=std::env::temp_dir().join(format!("avs-pick-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let path=dir.join("cube.avsm");std::fs::write(&path,br#"{"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":[100,120,130]}"#).unwrap();
  let mut req=SceneRequest{view_fit:None,objects:[-3.,3.].into_iter().map(|y|RenderObject{path:path.to_string_lossy().into_owned(),pose:Pose{location:[0.,y,0.],..Pose::default()},selected:false,shape_time853:None}).collect(),yaw:0.,pitch:0.,zoom:1.,material:false,lighting:None,camera:None};
  for (mode,count) in [("vertex",8),("edge",18),("face",12)]{let (index,element)=scene_pick_element(&req,0.5,0.5,mode).unwrap().unwrap();assert_eq!(index,0);assert!(element<count);}
  let (id,p)=scene_pick(&req,0.5,0.5).unwrap().unwrap();assert_eq!(id,0);assert!(p[1] < -3.);assert!(p[0].abs()<1e-8&&p[2].abs()<1e-8);assert!(scene_pick(&req,0.,0.).unwrap().is_none());req.objects.reverse();assert_eq!(scene_pick(&req,0.5,0.5).unwrap().unwrap().0,1);assert!(scene_pick(&req,f64::NAN,0.5).is_err());std::fs::remove_dir_all(dir).unwrap();
 }
}
