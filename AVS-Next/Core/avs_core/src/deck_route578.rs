//! Bounded rectilinear routing in the shared 16:9 evaluated world.
use serde::{Deserialize,Serialize};
use std::{cmp::Reverse,collections::BinaryHeap};
type Point=[f64;2];
const ASPECT:f64=16./9.;
const MAX_BOXES:usize=26;
#[derive(Clone,Copy,Debug)]
pub(super) struct Bounds{lo:Point,hi:Point}
impl Bounds{
 pub(super) fn from(t:crate::visual::Transform)->Option<Self>{Self::from_size580(t,[960,540])}
 pub(super) fn from_size580(t:crate::visual::Transform,size:[u32;2])->Option<Self>{if size.contains(&0){return None}let fit=(ASPECT/size[0] as f64).min(1./size[1] as f64);let (s,c)=(t.rotation as f64).to_radians().sin_cos();let w=t.scale_x.unwrap_or(t.scale) as f64*size[0] as f64*fit/2.;let h=t.scale_y.unwrap_or(t.scale) as f64*size[1] as f64*fit/2.;let x=t.x as f64*ASPECT;let y=t.y as f64;let dx=c.abs()*w+s.abs()*h;let dy=s.abs()*w+c.abs()*h;let b=Self{lo:[x-dx,y-dy],hi:[x+dx,y+dy]};b.lo.iter().chain(b.hi.iter()).all(|v|v.is_finite()&&v.abs()<=8.).then_some(b)}
 fn pad(self,m:f64)->Self{Self{lo:[self.lo[0]-m,self.lo[1]-m],hi:[self.hi[0]+m,self.hi[1]+m]}}
 fn ports(self)->[Point;4]{let x=(self.lo[0]+self.hi[0])/2.;let y=(self.lo[1]+self.hi[1])/2.;[[self.lo[0],y],[self.hi[0],y],[x,self.lo[1]],[x,self.hi[1]]]}
 fn inside(self,p:Point)->bool{p[0]>self.lo[0]+1e-10&&p[0]<self.hi[0]-1e-10&&p[1]>self.lo[1]+1e-10&&p[1]<self.hi[1]-1e-10}
 fn crosses(self,a:Point,b:Point)->bool{let axis=if a[0]==b[0]{1}else{0};let other=1-axis;let p=a[other];p>self.lo[other]+1e-10&&p<self.hi[other]-1e-10&&a[axis].max(b[axis])>self.lo[axis]+1e-10&&a[axis].min(b[axis])<self.hi[axis]-1e-10}
}
fn clear(a:Point,b:Point,boxes:&[Bounds],skip:Option<usize>)->bool{(a[0]==b[0]||a[1]==b[1])&&boxes.iter().enumerate().all(|(i,r)|Some(i)==skip||!r.crosses(a,b))}
fn cost(a:Point,b:Point)->u64{(((a[0]-b[0]).abs()+(a[1]-b[1]).abs())*1_000_000.).round().max(1.) as u64}
/// Grid formed by obstacle edges and the eight port coordinates. Search all
/// four sides of both endpoints. Direction state adds a small bend penalty.
fn search(a:Bounds,b:Bounds,obstacles:&[Bounds],margin:f64)->Option<Vec<Point>>{
 if obstacles.len()+2>MAX_BOXES{return None}
 let mut boxes=vec![a.pad(margin),b.pad(margin)];boxes.extend(obstacles.iter().map(|r|r.pad(margin)));
 let (start,end,ap,bp)=(a.ports(),b.ports(),boxes[0].ports(),boxes[1].ports());
 let mut xs=Vec::new();let mut ys=Vec::new();for r in &boxes{xs.extend([r.lo[0],r.hi[0]]);ys.extend([r.lo[1],r.hi[1]]);}
 for p in ap.iter().chain(bp.iter()){xs.push(p[0]);ys.push(p[1]);}xs.sort_by(f64::total_cmp);ys.sort_by(f64::total_cmp);xs.dedup();ys.dedup();
 let nx=xs.len();let ny=ys.len();let at=|i:usize|[xs[i%nx],ys[i/nx]];let idx=|p:Point|->Option<usize>{Some(ys.binary_search_by(|v|v.total_cmp(&p[1])).ok()?*nx+xs.binary_search_by(|v|v.total_cmp(&p[0])).ok()?)};
 let allowed:Vec<_>=(0..nx*ny).map(|i|!boxes.iter().any(|r|r.inside(at(i)))).collect();
 let mut dist=vec![u64::MAX;nx*ny*2];let mut prev=vec![None;dist.len()];let mut origin=vec![usize::MAX;dist.len()];let mut queue=BinaryHeap::new();
 for i in 0..4{let j=idx(ap[i])?;if !allowed[j]||!clear(start[i],ap[i],&boxes,Some(0)){continue}let state=j*2+if i<2{0}else{1};dist[state]=cost(start[i],ap[i]);origin[state]=i;queue.push(Reverse((dist[state],state)));}
 let mut best=None::<(u64,usize,usize)>;
 while let Some(Reverse((d,state)))=queue.pop(){if d!=dist[state]{continue}if best.is_some_and(|(v,_,_)|d>=v){break}let j=state/2;let p=at(j);let axis=state%2;
  for i in 0..4{if p==bp[i]&&clear(p,end[i],&boxes,Some(1)){let total=d+cost(p,end[i])+if axis==(if i<2{0}else{1}){0}else{10_000};if best.map_or(true,|(v,_,_)|total<v){best=Some((total,state,i));}}}
  let x=j%nx;let y=j/nx;
  for (k,dir) in [(if x>0{Some(j-1)}else{None},0),(if x+1<nx{Some(j+1)}else{None},0),(if y>0{Some(j-nx)}else{None},1),(if y+1<ny{Some(j+nx)}else{None},1)]{let Some(k)=k else{continue};if !allowed[k]||!clear(p,at(k),&boxes,None){continue}let next=k*2+dir;let nd=d+cost(p,at(k))+if dir==axis{0}else{10_000};if nd<dist[next]{dist[next]=nd;prev[next]=Some(state);origin[next]=origin[state];queue.push(Reverse((nd,next)));}}
 }
 let (_,mut state,finish)=best?;let first=origin[state];let mut points=vec![end[finish]];loop{points.push(at(state/2));if let Some(pr)=prev[state]{state=pr}else{break}}points.push(start[first]);points.reverse();points.dedup();let mut result:Vec<Point>=Vec::new();for p in points{while result.len()>=2{let a=result[result.len()-2];let b=result[result.len()-1];if (a[0]==b[0]&&b[0]==p[0])||(a[1]==b[1]&&b[1]==p[1]){result.pop();}else{break}}result.push(p);}if result.len()<2||result.len()>128{return None}Some(result)
}
/// One bounded raster layer, rather than one project clip per segment. Coordinates
/// are local to its evaluated bounding box, so slide Push still moves it normally.
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
pub struct Route{pub points:Vec<Point>,pub radius:Point}
impl Route{pub fn valid(&self)->bool{(2..=128).contains(&self.points.len())&&self.radius.iter().all(|v|v.is_finite()&&*v>0.&&*v<=0.5)&&self.points.iter().flatten().all(|v|v.is_finite()&&(0.0..=1.0).contains(v))&&self.points.windows(2).all(|p|p[0]!=p[1]&&(p[0][0]==p[1][0]||p[0][1]==p[1][1]))}}
pub(super) fn evaluate(base:crate::visual::Transform,a:Bounds,b:Bounds,obstacles:&[Bounds])->Option<(crate::visual::Transform,Route)>{
 let half=(base.scale_y.unwrap_or(base.scale) as f64*0.03).clamp(0.0015,0.025);let points=search(a,b,obstacles,half+0.012)?;
 let mut lo=points[0];let mut hi=points[0];for p in &points{for i in 0..2{lo[i]=lo[i].min(p[i]);hi[i]=hi[i].max(p[i]);}}for i in 0..2{lo[i]-=half;hi[i]+=half;}let size=[hi[0]-lo[0],hi[1]-lo[1]];let route=Route{points:points.iter().map(|p|[(p[0]-lo[0])/size[0],(p[1]-lo[1])/size[1]]).collect(),radius:[(half/size[0]).min(0.5),(half/size[1]).min(0.5)]};let mut t=base;t.x=((hi[0]+lo[0])/2./ASPECT) as f32;t.y=((hi[1]+lo[1])/2.) as f32;t.rotation=0.;t.scale_x=Some((size[0]/ASPECT) as f32);t.scale_y=Some(size[1] as f32);(route.valid()&&t.valid_evaluated()).then_some((t,route))
}
/// Fill the union of orthogonal segment rectangles once (no alpha buildup at joints).
pub fn raster(route:&Route,rgba:[u8;4])->Result<image::RgbaImage,String>{if !route.valid(){return Err("invalid connector route".into())}let (w,h)=(crate::vector::WIDTH,crate::vector::HEIGHT);let mut im=image::RgbaImage::new(w,h);for seg in route.points.windows(2){let a=seg[0];let b=seg[1];let x0=((a[0].min(b[0])-route.radius[0])*w as f64).floor().max(0.) as u32;let x1=((a[0].max(b[0])+route.radius[0])*w as f64).ceil().min(w as f64) as u32;let y0=((a[1].min(b[1])-route.radius[1])*h as f64).floor().max(0.) as u32;let y1=((a[1].max(b[1])+route.radius[1])*h as f64).ceil().min(h as f64) as u32;for y in y0..y1{for x in x0..x1{im.put_pixel(x,y,image::Rgba(rgba));}}}Ok(im)}
#[cfg(test)]mod tests{use super::*;fn b(x:f64,y:f64,w:f64,h:f64)->Bounds{Bounds{lo:[x,y],hi:[x+w,y+h]}}#[test]fn routes_around_box(){let a=b(-0.7,-0.1,0.2,0.2);let z=b(0.5,-0.1,0.2,0.2);let o=b(-0.15,-0.2,0.3,0.4);let pts=search(a,z,&[o],0.02).unwrap();assert!(pts.len()>=4);assert!(pts.windows(2).all(|p|!o.pad(0.02).crosses(p[0],p[1])));let(t,r)=evaluate(Default::default(),a,z,&[o]).unwrap();assert!(t.valid_evaluated()&&r.valid());let im=raster(&r,[2,3,4,128]).unwrap();assert!(im.pixels().any(|p|p.0==[2,3,4,128]));assert!(im.pixels().any(|p|p.0==[0,0,0,0]));}#[test]fn overlapping_and_limit(){let a=b(0.,0.,0.2,0.2);assert!(search(a,a,&[],0.02).is_none());assert!(search(a,b(1.,0.,0.2,0.2),&vec![a;25],0.02).is_none());}}

#[cfg(test)]mod image_bounds580_tests{use super::*;#[test]fn fitted_portrait_and_wide_bounds(){let mut t=crate::visual::Transform::default();t.scale=0.4;let portrait=Bounds::from_size580(t,[100,200]).unwrap();assert!((portrait.hi[0]-portrait.lo[0]-0.2).abs()<1e-7);assert!((portrait.hi[1]-portrait.lo[1]-0.4).abs()<1e-7);let wide=Bounds::from_size580(t,[400,100]).unwrap();assert!((wide.hi[0]-wide.lo[0]-ASPECT*0.4).abs()<1e-7);assert!((wide.hi[1]-wide.lo[1]-ASPECT*0.1).abs()<1e-7);t.rotation=90.;let turned=Bounds::from_size580(t,[100,200]).unwrap();assert!((turned.hi[0]-turned.lo[0]-0.4).abs()<1e-7);assert!(Bounds::from_size580(t,[0,200]).is_none());}}
