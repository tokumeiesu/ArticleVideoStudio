//! Normalized canvas transform, stored with placement identity, independent of OS.
use serde::{Deserialize,Serialize};
#[derive(Clone,Copy,Debug,Default,Serialize,Deserialize,PartialEq,Eq)]
#[serde(rename_all="snake_case")]
#[repr(u32)]
pub enum Blend { #[default] Normal=0, Multiply=1, Screen=2, Overlay=3, Darken=4, Lighten=5 }
impl Blend { fn is_normal(&self)->bool { *self==Self::Normal } }
#[derive(Clone,Copy,Debug,Serialize,Deserialize,PartialEq)]
pub struct Transform{
 pub x:f32,pub y:f32,pub scale:f32,pub rotation:f32,pub opacity:f32,
 // Absent axes retain legacy uniform scale and serialize exactly as before.
 #[serde(default,skip_serializing_if="Option::is_none")] pub scale_x:Option<f32>,
 #[serde(default,skip_serializing_if="Option::is_none")] pub scale_y:Option<f32>,
 #[serde(default,skip_serializing_if="Blend::is_normal")] pub blend:Blend,
}
impl Default for Transform{fn default()->Self{Self{x:0.,y:0.,scale:1.,rotation:0.,opacity:1.,scale_x:None,scale_y:None,blend:Blend::Normal}}}
impl Transform{
 pub fn valid_evaluated(&self)->bool{[self.x,self.y,self.rotation].iter().all(|v|v.is_finite()&&v.abs()<=1000000.)&&[self.scale,self.scale_x.unwrap_or(self.scale),self.scale_y.unwrap_or(self.scale)].iter().all(|v|v.is_finite()&&*v>=0.000001&&*v<=160000.)&&(0.0..=1.0).contains(&self.opacity)}
 pub fn valid(&self)->bool{(-4.0..=4.0).contains(&self.x)&&(-4.0..=4.0).contains(&self.y)&&(0.05..=16.0).contains(&self.scale)&&self.scale_x.map_or(true,|v|(0.05..=16.0).contains(&v))&&self.scale_y.map_or(true,|v|(0.05..=16.0).contains(&v))&&(-360.0..=360.0).contains(&self.rotation)&&(0.0..=1.0).contains(&self.opacity)}
}
#[cfg(test)]mod tests{use super::*;#[test]fn legacy_roundtrip_and_axis_bounds(){let v=serde_json::json!({"x":0.,"y":0.,"scale":2.,"rotation":0.,"opacity":1.});let t:Transform=serde_json::from_value(v.clone()).unwrap();assert!(t.valid());assert_eq!(serde_json::to_value(t).unwrap(),v);let mut t=t;t.scale_x=Some(3.);t.scale_y=Some(0.5);assert!(t.valid());assert_eq!(serde_json::to_value(t).unwrap()["scale_y"],0.5);t.scale_x=Some(0.);assert!(!t.valid());t.scale_x=Some(f32::NAN);assert!(!t.valid());}}

#[cfg(test)]mod blend_tests { use super::*; #[test]fn legacy_and_blend_roundtrip(){let mut t=Transform::default();assert!(serde_json::to_value(t).unwrap().get("blend").is_none());for (mode,wire) in [(Blend::Multiply,"multiply"),(Blend::Screen,"screen"),(Blend::Overlay,"overlay"),(Blend::Darken,"darken"),(Blend::Lighten,"lighten")]{t.blend=mode;let v=serde_json::to_value(t).unwrap();assert_eq!(v["blend"],wire);assert_eq!(serde_json::from_value::<Transform>(v).unwrap(),t);}let mut v=serde_json::to_value(t).unwrap();v["blend"]=serde_json::json!("invalid");assert!(serde_json::from_value::<Transform>(v).is_err());}}

/// Source-clock transform snapshots. Hold the end keys, linearly interpolate
/// numeric values in between; compositing blend remains a placement property.
pub const MAX_KEYS:usize=2048;
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
pub struct TransformKey{pub tick:i64,pub transform:Transform,
 // Absent mask means a legacy full transform snapshot (00.151).
 #[serde(default,skip_serializing_if="Option::is_none")] pub channels:Option<Vec<Channel>>,
 #[serde(default,skip_serializing_if="Vec::is_empty")] pub ease_out:Vec<ChannelEase>,
}
#[derive(Clone,Copy,Debug,Serialize,Deserialize,PartialEq,Eq)]
#[serde(rename_all="snake_case")]
pub enum Channel{X,Y,ScaleX,ScaleY,Rotation,Opacity}
impl Channel{
 pub const ALL:[Self;6]=[Self::X,Self::Y,Self::ScaleX,Self::ScaleY,Self::Rotation,Self::Opacity];
 pub fn value(self,t:Transform)->f32{match self{Self::X=>t.x,Self::Y=>t.y,Self::ScaleX=>t.scale_x.unwrap_or(t.scale),Self::ScaleY=>t.scale_y.unwrap_or(t.scale),Self::Rotation=>t.rotation,Self::Opacity=>t.opacity}}
 pub fn set(self,t:&mut Transform,v:f32){match self{Self::X=>t.x=v,Self::Y=>t.y=v,Self::ScaleX=>t.scale_x=Some(v),Self::ScaleY=>t.scale_y=Some(v),Self::Rotation=>t.rotation=v,Self::Opacity=>t.opacity=v}}
}
#[derive(Clone,Copy,Debug,Default,Serialize,Deserialize,PartialEq,Eq)]
#[serde(rename_all="kebab-case")]
pub enum Ease { #[default] Linear, Step, EaseIn, EaseOut, EaseInOut }
#[derive(Clone,Copy,Debug,Serialize,Deserialize,PartialEq,Eq)]
pub struct ChannelEase { pub channel:Channel,pub mode:Ease }
impl Ease {pub fn progress(self,t:f64)->f64 {let t=t.clamp(0.,1.);match self{Self::Linear=>t,Self::Step=>if t>=1.{1.}else{0.},Self::EaseIn=>t*t,Self::EaseOut=>1.-(1.-t)*(1.-t),Self::EaseInOut=>t*t*(3.-2.*t)}}}
impl TransformKey{
 pub fn has(&self,c:Channel)->bool{self.channels.as_ref().map_or(true,|cs|cs.contains(&c))}
 pub fn mode(&self,c:Channel)->Ease{self.ease_out.iter().find(|e|e.channel==c).map_or(Ease::Linear,|e|e.mode)}
 pub fn set_mode(&mut self,c:Channel,mode:Ease){self.ease_out.retain(|e|e.channel!=c);if mode!=Ease::Linear{self.ease_out.push(ChannelEase{channel:c,mode});}}
 pub fn remove_channel(&mut self,c:Channel){let remaining=Channel::ALL.into_iter().filter(|v|*v!=c&&self.has(*v)).collect();self.channels=Some(remaining);self.ease_out.retain(|e|e.channel!=c);}
}
/// Move/copy only the requested channel, merging with other channels at the destination.
/// All checks precede mutation; caller also validates and commits the project transaction.
pub fn retime_channel(keys:&mut Vec<TransformKey>,c:Channel,from:i64,to:i64,copy:bool)->Result<(),String>{
 if from<0||to<0{return Err("negative source key time".into())}
 let i=keys.binary_search_by_key(&from,|k|k.tick).map_err(|_|"missing source key")?;
 if !keys[i].has(c){return Err("missing source channel".into())}
 if from==to&&!copy{return Ok(())}
 if let Ok(j)=keys.binary_search_by_key(&to,|k|k.tick){if keys[j].has(c){return Err("destination already has a channel key".into())}}
 let mut moved=keys[i].clone();let mode=moved.mode(c);moved.tick=to;moved.channels=Some(vec![c]);moved.ease_out.retain(|e|e.channel==c);
 let mut next=keys.clone();if !copy{next[i].remove_channel(c);if next[i].channels.as_ref().is_some_and(|v|v.is_empty()){next.remove(i);}}
 match next.binary_search_by_key(&to,|k|k.tick){Ok(j)=>{let k=&mut next[j];c.set(&mut k.transform,c.value(moved.transform));if let Some(cs)=&mut k.channels{cs.push(c);}k.set_mode(c,mode);},Err(j)=>next.insert(j,moved)}
 if !valid_keys(&next){return Err("invalid retimed keys / limit".into())}*keys=next;Ok(())
}

pub fn valid_keys(keys:&[TransformKey])->bool{
 keys.len()<=MAX_KEYS&&keys.iter().all(|k|k.tick>=0&&k.transform.valid()&&k.channels.as_ref().map_or(true,|cs|!cs.is_empty()&&cs.len()<=6&&cs.iter().enumerate().all(|(i,c)|!cs[..i].contains(c))))&&keys.iter().all(|k|k.ease_out.len()<=6&&k.ease_out.iter().enumerate().all(|(i,e)|k.has(e.channel)&&!k.ease_out[..i].iter().any(|a|a.channel==e.channel)))&&keys.windows(2).all(|w|w[0].tick<w[1].tick)
}
pub fn sample(base:Transform,keys:&[TransformKey],tick:i64)->Transform{
 if keys.is_empty(){return base}
 // A sparse key affects only its own channel; unrelated channels are sampled
 // from their own preceding/following keys, or the unanimated base value.
 if keys.iter().any(|k|k.channels.is_some()||!k.ease_out.is_empty()){
  let mut result=base;
  let i=keys.partition_point(|k|k.tick<=tick);
  for c in Channel::ALL{
   let a=keys[..i].iter().rev().find(|k|k.has(c));let b=keys[i..].iter().find(|k|k.has(c));
   let v=match (a,b){(Some(a),Some(b))=>{let x=c.value(a.transform);let y=c.value(b.transform);x+(y-x)*a.mode(c).progress((tick-a.tick) as f64/(b.tick-a.tick) as f64) as f32},(Some(a),None)=>c.value(a.transform),(None,Some(b))=>c.value(b.transform),(None,None)=>continue};
   c.set(&mut result,v);
  }
  return result
 }
 let i=keys.partition_point(|k|k.tick<=tick);
 let mut result=if i==0{keys[0].transform}else if i==keys.len(){keys[i-1].transform}else{
  let a=&keys[i-1];let b=&keys[i];let t=((tick-a.tick) as f64/(b.tick-a.tick) as f64) as f32;
  let lerp=|x:f32,y:f32|x+(y-x)*t;
  let x=a.transform;let y=b.transform;
  Transform{x:lerp(x.x,y.x),y:lerp(x.y,y.y),scale:lerp(x.scale,y.scale),rotation:lerp(x.rotation,y.rotation),opacity:lerp(x.opacity,y.opacity),scale_x:Some(lerp(x.scale_x.unwrap_or(x.scale),y.scale_x.unwrap_or(y.scale))),scale_y:Some(lerp(x.scale_y.unwrap_or(x.scale),y.scale_y.unwrap_or(y.scale))),blend:base.blend}
 };
 result.blend=base.blend;result
}
#[cfg(test)]mod key_tests{
 use super::*;
 #[test]fn interpolation_and_held_edges(){let a=Transform::default();let mut b=a;b.x=2.;b.opacity=0.;b.scale_x=Some(3.);let keys=vec![TransformKey{tick:100,transform:a,channels:None,ease_out:vec![]},TransformKey{tick:300,transform:b,channels:None,ease_out:vec![]}];assert!(valid_keys(&keys));assert_eq!(sample(a,&keys,0),a);let mid=sample(a,&keys,200);assert_eq!(mid.x,1.);assert_eq!(mid.opacity,0.5);assert_eq!(mid.scale_x,Some(2.));assert_eq!(sample(a,&keys,400),b);assert!(!valid_keys(&[keys[0].clone(),keys[0].clone()]));}
}

#[cfg(test)]mod sparse_tests{use super::*;
 #[test]fn independent_channels_and_legacy_full_keys(){
  let base=Transform::default();let mut a=base;a.x=0.;let mut b=base;b.x=2.;let mut c=base;c.y=3.;
  let keys=vec![TransformKey{tick:100,transform:a,channels:Some(vec![Channel::X]),ease_out:vec![]},TransformKey{tick:200,transform:c,channels:Some(vec![Channel::Y]),ease_out:vec![]},TransformKey{tick:300,transform:b,channels:Some(vec![Channel::X]),ease_out:vec![]}];
  assert!(valid_keys(&keys));let mid=sample(base,&keys,200);assert_eq!(mid.x,1.);assert_eq!(mid.y,3.);assert_eq!(mid.opacity,1.);
  let full:TransformKey=serde_json::from_value(serde_json::json!({"tick":100,"transform":base})).unwrap();assert!(full.has(Channel::Opacity));assert!(serde_json::to_value(full).unwrap().get("channels").is_none());
  let mut bad=keys.clone();bad[0].channels=Some(vec![Channel::X,Channel::X]);assert!(!valid_keys(&bad));
 }
}

/// Legacy ResetPreviewMediaTransformV12356c: only position and scale are reset.
/// Convert old full snapshots to masks so rotation/opacity retain their keys.
pub fn reset_position_scale(base:&mut Transform,keys:&mut Vec<TransformKey>){
 base.x=0.;base.y=0.;base.scale=1.;base.scale_x=None;base.scale_y=None;
 for k in keys.iter_mut(){let remaining:Vec<_>=[Channel::Rotation,Channel::Opacity].into_iter().filter(|c|k.has(*c)).collect();k.channels=Some(remaining);k.ease_out.retain(|e|[Channel::Rotation,Channel::Opacity].contains(&e.channel));}
 keys.retain(|k|k.channels.as_ref().is_some_and(|cs|!cs.is_empty()));
}
#[cfg(test)]mod reset_preview_tests{use super::*;
 #[test]fn reset_retains_other_channels(){let mut t=Transform::default();t.x=2.;t.scale=3.;t.rotation=42.;t.opacity=0.4;let mut k=vec![TransformKey{tick:10,transform:t,channels:None,ease_out:vec![]},TransformKey{tick:20,transform:t,channels:Some(vec![Channel::X]),ease_out:vec![]}];reset_position_scale(&mut t,&mut k);assert_eq!(k.len(),1);assert!(valid_keys(&k));let evaluated=sample(t,&k,10);assert_eq!(evaluated.x,0.);assert_eq!(evaluated.scale,1.);assert_eq!(evaluated.rotation,42.);assert_eq!(evaluated.opacity,0.4);}
}

#[cfg(test)]mod easing_move_tests{use super::*;
 #[test]fn independent_easing_and_retime(){let a=Transform::default();let mut b=a;b.x=2.;b.y=2.;let mut keys=vec![TransformKey{tick:0,transform:a,channels:None,ease_out:vec![]},TransformKey{tick:100,transform:b,channels:None,ease_out:vec![]}];keys[0].set_mode(Channel::X,Ease::EaseIn);assert_eq!(sample(a,&keys,50).x,0.5);assert_eq!(sample(a,&keys,50).y,1.);let before=keys.clone();assert!(retime_channel(&mut keys,Channel::X,0,100,false).is_err());assert_eq!(keys,before);retime_channel(&mut keys,Channel::X,0,20,false).unwrap();assert_eq!(keys[1].mode(Channel::X),Ease::EaseIn);assert!(keys[0].has(Channel::Y));assert!(!keys[0].has(Channel::X));retime_channel(&mut keys,Channel::X,20,40,true).unwrap();assert_eq!(keys.len(),4);assert!(valid_keys(&keys));assert_eq!(serde_json::from_value::<Vec<TransformKey>>(serde_json::to_value(&keys).unwrap()).unwrap(),keys);}
 #[test]fn step_and_endpoints(){for m in [Ease::Linear,Ease::Step,Ease::EaseIn,Ease::EaseOut,Ease::EaseInOut]{assert_eq!(m.progress(0.),0.);assert_eq!(m.progress(1.),1.);}assert_eq!(Ease::Step.progress(0.999),0.);}
}
