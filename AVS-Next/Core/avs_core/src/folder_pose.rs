//! Shared folder transform evaluation, ported from StudioHierarchyFix58.Pose / WorldPose.
//! The logical AVS canvas is 16:9. Stored placement X is normalized by width,
//! Y by height; legacy rotation is performed in canvas-height units.
use crate::visual::{Transform,Blend};
const ASPECT:f64=16.0/9.0;
#[derive(Clone,Copy,Debug)]
pub struct Pose{pub x:f64,pub y:f64,pub angle:f64,pub scale:f64,pub opacity:f64}
impl Default for Pose{fn default()->Self{Self{x:0.,y:0.,angle:0.,scale:1.,opacity:1.}}}
impl Pose{
 pub fn from_transform(t:Transform)->Self{Self{x:t.x as f64*ASPECT,y:t.y as f64,angle:t.rotation as f64,scale:t.scale as f64,opacity:t.opacity as f64}}
 pub fn identity(self)->bool{self.x==0.&&self.y==0.&&self.angle==0.&&self.scale==1.&&self.opacity==1.}
 pub fn valid_local(t:Transform)->bool{t.valid()&&t.scale_x.is_none()&&t.scale_y.is_none()&&t.blend==Blend::Normal&&(0.1..=10.).contains(&t.scale)}
 pub fn valid_world(self)->bool{self.x.is_finite()&&self.y.is_finite()&&self.x.abs()<=1000.&&self.y.abs()<=1000.&&(0.0001..=10000.).contains(&self.scale)&&self.angle.is_finite()&&(0.0..=1.).contains(&self.opacity)}
 pub fn compose(self,child:Self)->Self{let (s,c)=self.angle.to_radians().sin_cos();Self{x:self.x+self.scale*(child.x*c-child.y*s),y:self.y+self.scale*(child.x*s+child.y*c),angle:(self.angle+child.angle+180.).rem_euclid(360.)-180.,scale:self.scale*child.scale,opacity:self.opacity*child.opacity}}
 pub fn apply(self,mut t:Transform)->Transform{
  if self.identity(){return t}
  let v=self.compose(Self::from_transform(t));t.x=(v.x/ASPECT) as f32;t.y=v.y as f32;t.rotation=v.angle as f32;t.opacity=v.opacity as f32;
  t.scale_x=t.scale_x.map(|s|(s as f64*self.scale) as f32);t.scale_y=t.scale_y.map(|s|(s as f64*self.scale) as f32);t.scale=v.scale as f32;t
 }
 pub fn inverse(self,mut t:Transform)->Option<Transform>{
  if self.identity(){return Some(t)}
  if self.opacity==0.||self.scale<=0.{return None}
  let x=(t.x as f64*ASPECT-self.x)/self.scale;let y=(t.y as f64-self.y)/self.scale;let (s,c)=self.angle.to_radians().sin_cos();
  t.x=((x*c+y*s)/ASPECT) as f32;t.y=(-x*s+y*c) as f32;t.rotation=((t.rotation as f64-self.angle+180.).rem_euclid(360.)-180.) as f32;
  t.scale=(t.scale as f64/self.scale) as f32;t.scale_x=t.scale_x.map(|v|(v as f64/self.scale) as f32);t.scale_y=t.scale_y.map(|v|(v as f64/self.scale) as f32);t.opacity=(t.opacity as f64/self.opacity) as f32;
  t.valid().then_some(t)
 }
}
/// Back-to-front ancestor chain, rejecting missing/cyclic parents in callers.
pub fn ancestors(project:&crate::Project,node:&crate::Node)->Option<Pose>{
 let mut chain=Vec::new();let mut parent=node.parent.as_deref();
 while let Some(id)=parent{if chain.len()>=32{return None}let f=project.nodes.iter().find(|n|n.id==id&&n.folder())?;chain.push(f);parent=f.parent.as_deref();}
 let pose=chain.into_iter().rev().fold(Pose::default(),|p,n|p.compose(Pose::from_transform(n.transform)));
 pose.valid_world().then_some(pose)
}
/// Sample the leaf's existing source clock, then apply ancestor pose. Used by the
/// shared presentation plan for preview and export; never mutate stored keys.
pub fn evaluate(node:&crate::Node,pose:Pose,local:i64)->Transform{
 pose.apply(crate::visual::sample(node.transform,&node.transform_keys,node.source_in.saturating_add(local)))
}
#[cfg(test)]mod tests{use super::*;
 #[test]fn legacy_compose_and_inverse(){let p=Pose{x:0.2,y:0.1,angle:90.,scale:2.,opacity:0.5};let mut t=Transform::default();t.x=0.25;t.y=0.2;t.scale_x=Some(0.75);t.opacity=0.8;let w=p.apply(t);assert!((w.x-((0.2-0.4)/ASPECT) as f32).abs()<1e-6);assert!((w.y-(0.1+0.5*ASPECT) as f32).abs()<1e-6);assert!((w.opacity-0.4).abs()<1e-6);assert_eq!(w.scale_x,Some(1.5));let back=p.inverse(w).unwrap();assert!((back.x-t.x).abs()<1e-6);assert!((back.y-t.y).abs()<1e-6);assert!((back.opacity-t.opacity).abs()<1e-6);assert_eq!(back.scale_x,t.scale_x);}
 #[test]fn nested_order_and_zero_opacity(){let p=Pose{x:0.,y:0.,angle:90.,scale:2.,opacity:0.};let q=Pose{x:0.1,y:0.,..Pose::default()};let r=p.compose(q);assert!(r.x.abs()<1e-8&&(r.y-0.2).abs()<1e-8);assert_eq!(r.opacity,0.);assert!(r.inverse(Transform::default()).is_none());}
}
