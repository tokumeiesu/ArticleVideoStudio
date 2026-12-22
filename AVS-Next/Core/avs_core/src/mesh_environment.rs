//! Portable RGBE lat-long environment. Bounded RGBE base, transmission mips, diffuse/GGX IBL and packed BRDF LUT.
use serde::Deserialize;
use std::f64::consts::PI;
pub(crate) const W:usize=128;
pub(crate) const H:usize=64;
pub(crate) const ATLAS_H:usize=416;
const MAX:f64=65504.;
type V=[f64;3];
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct Environment { pub rgbe_hex:String }
impl Environment {
 pub fn valid(&self)->bool{self.rgbe_hex.len()==W*H*8&&self.rgbe_hex.bytes().all(|b|b.is_ascii_digit()||(b'a'..=b'f').contains(&b))}
 pub fn atlas(&self)->Vec<u8>{
  static CACHE:std::sync::Mutex<Option<(String,Vec<u8>)>>=std::sync::Mutex::new(None);
  let mut cache=CACHE.lock().unwrap_or_else(|e|e.into_inner());
  if let Some((key,atlas))=&*cache{if key==&self.rgbe_hex{return atlas.clone()}}
  let atlas=self.build_atlas();*cache=Some((self.rgbe_hex.clone(),atlas.clone()));atlas
 }
 fn build_atlas(&self)->Vec<u8>{
  let hex=|b:u8|if b<=b'9'{b-b'0'}else{b-b'a'+10};
  let mut level:Vec<V>=self.rgbe_hex.as_bytes().chunks_exact(8).map(|p|decode(std::array::from_fn(|i|hex(p[2*i])*16+hex(p[2*i+1])))).collect();
  let mut atlas=vec![0;W*ATLAS_H*4];let(mut w,mut h,mut offset)=(W,H,0);
  loop {
   for y in 0..h{for x in 0..w{let i=((offset+y)*W+x)*4;atlas[i..i+4].copy_from_slice(&encode(level[y*w+x]));}}
   if w==1&&h==1{break}
   let(nw,nh)=((w/2).max(1),(h/2).max(1));let mut next=vec![[0.;3];nw*nh];
   for y in 0..nh{for x in 0..nw{let mut total=0.;let mut sum=[0.;3];for dy in 0..(h/nh){let sy=y*(h/nh)+dy;let weight=(PI*(sy as f64+0.5)/h as f64).sin();for dx in 0..(w/nw){let p=level[sy*w+x*(w/nw)+dx];for c in 0..3{sum[c]+=p[c]*weight;}total+=weight;}}next[y*nw+x]=sum.map(|v|v/total);}}
   offset+=h;w=nw;h=nh;level=next;
  }
  build_ibl(&mut atlas);
  atlas
 }
}
fn decode(p:[u8;4])->V{if p[3]==0{return [0.;3]}let scale=2f64.powi(p[3] as i32-136);std::array::from_fn(|i|(p[i] as f64*scale).min(MAX))}
fn encode(p:V)->[u8;4]{let p=p.map(|v|v.clamp(0.,MAX));let m=p.into_iter().fold(0.,f64::max);if m<2f64.powi(-120){return [0;4]}let e=m.log2().floor() as i32+1;let scale=2f64.powi(8-e);[ (p[0]*scale).floor().min(255.) as u8,(p[1]*scale).floor().min(255.) as u8,(p[2]*scale).floor().min(255.) as u8,(e+128) as u8 ]}
fn sample_level(atlas:&[u8],u:f64,v:f64,l:usize)->V{
 let w=(W>>l).max(1);let h=(H>>l).max(1);let offset:usize=(0..l).map(|i|(H>>i).max(1)).sum();
 sample_region(atlas,u,v,w,h,offset)
}
fn sample_region(atlas:&[u8],u:f64,v:f64,w:usize,h:usize,offset:usize)->V{
 let x=u*w as f64-0.5;let y=(v*h as f64-0.5).clamp(0.,(h-1) as f64);let ix=x.floor() as isize;let iy=y.floor() as usize;let tx=x-x.floor();let ty=y-y.floor();
 let p=|x:isize,y:usize|{let i=((offset+y)*W+x.rem_euclid(w as isize) as usize)*4;decode(atlas[i..i+4].try_into().unwrap())};
 let(a,b,c,d)=(p(ix,iy),p(ix+1,iy),p(ix,(iy+1).min(h-1)),p(ix+1,(iy+1).min(h-1)));
 std::array::from_fn(|i|(a[i]*(1.-tx)+b[i]*tx)*(1.-ty)+(c[i]*(1.-tx)+d[i]*tx)*ty)
}
fn lookup_uv(direction:V,yaw:f64,pitch:f64,env_yaw:f64)->[f64;2]{
 // Undo camera rotation, then rotate lookup around world Y. +Y is the north pole.
 let(s,c)=(-pitch).sin_cos();let p=[direction[0],c*direction[1]-s*direction[2],s*direction[1]+c*direction[2]];
 let(s,c)=(env_yaw-yaw).sin_cos();let d=[c*p[0]+s*p[2],p[1],-s*p[0]+c*p[2]];
 let u=if d[0].abs()+d[2].abs()>1e-8{0.5+d[0].atan2(d[2])/(2.*PI)}else{0.5};let v=d[1].clamp(-1.,1.).acos()/PI;
 [u,v]
}
pub(crate) fn sample(atlas:&[u8],direction:V,lod:f64,yaw:f64,pitch:f64,env_yaw:f64)->V{
 let [u,v]=lookup_uv(direction,yaw,pitch,env_yaw);
 let l=lod.clamp(0.,7.);let a=l.floor() as usize;let t=l-a as f64;let p=sample_level(atlas,u,v,a);let q=sample_level(atlas,u,v,(a+1).min(7));std::array::from_fn(|i|p[i]*(1.-t)+q[i]*t)
}
// 6 GGX bands (roughness 1/6..1), diffuse E/pi, and 64x64 BRDF.
const SPEC_Y:usize=128;const DIFF_Y:usize=320;const LUT_Y:usize=352;
fn cross(a:V,b:V)->V{[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]}
fn basis(n:V)->(V,V){let up=if n[1].abs()>0.99{[1.,0.,0.]}else{[0.,1.,0.]};let mut x=cross(up,n);let l=x.iter().map(|v|v*v).sum::<f64>().sqrt();x=x.map(|v|v/l);(x,cross(n,x))}
fn build_ibl(atlas:&mut [u8]){
 for band in 0..=6{let diffuse=band==6;let rough=(band+1) as f64/6.;let a2=rough.powi(4);let samples=if diffuse{128u32}else{64};let w=if diffuse{32}else{64};let h=w/2;let offset=if diffuse{DIFF_Y}else{SPEC_Y+band*32};
  let directions:Vec<(V,f64)>= (0..samples).filter_map(|i|{let u=(i as f64+0.5)/samples as f64;let phi=2.*PI*(i.reverse_bits() as f64/4294967296.);let(s,c)=phi.sin_cos();
   if diffuse{let r=u.sqrt();Some(([r*c,r*s,(1.-u).sqrt()],1.))}else{let hz=((1.-u)/(1.+(a2-1.)*u)).sqrt();let z=2.*hz*hz-1.;if z<=0.{return None}let r=2.*hz*(1.-hz*hz).sqrt();Some(([r*c,r*s,z],z))}}).collect();
  // Small source mip reduces aliasing of HDR point-like highlights at finite sample counts.
  let lod=if diffuse{1}else{(rough*2.).floor() as usize};
  for y in 0..h{let theta=PI*(y as f64+0.5)/h as f64;let(st,ct)=theta.sin_cos();for x in 0..w{let phi=2.*PI*((x as f64+0.5)/w as f64-0.5);let(sp,cp)=phi.sin_cos();let n=[st*sp,ct,st*cp];let (tx,ty)=basis(n);let mut sum=[0.;3];let mut weight=0.;for (d,k) in &directions{let ray=std::array::from_fn(|j|tx[j]*d[0]+ty[j]*d[1]+n[j]*d[2]);let [u,v]=lookup_uv(ray,0.,0.,0.);let q=sample_level(atlas,u,v,lod);for j in 0..3{sum[j]+=q[j]*k;}weight+=k;}let p=((offset+y)*W+x)*4;atlas[p..p+4].copy_from_slice(&encode(sum.map(|x|x/weight)));}}
 }
 let raw=include_str!("mesh_ibl_lut.hex").trim().as_bytes();let hex=|b:u8|if b<=b'9'{b-b'0'}else{b-b'a'+10};for y in 0..64{for x in 0..64{let i=(y*64+x)*8;let p=((LUT_Y+y)*W+x)*4;for k in 0..4{atlas[p+k]=hex(raw[i+2*k])*16+hex(raw[i+2*k+1]);}}}
}
pub(crate) fn diffuse(atlas:&[u8],direction:V,yaw:f64,pitch:f64,env_yaw:f64)->V{let [u,v]=lookup_uv(direction,yaw,pitch,env_yaw);sample_region(atlas,u,v,32,16,DIFF_Y)}
pub(crate) fn specular(atlas:&[u8],direction:V,rough:f64,yaw:f64,pitch:f64,env_yaw:f64)->V{let [u,v]=lookup_uv(direction,yaw,pitch,env_yaw);let l=rough.clamp(0.,1.)*6.;let i=l.floor() as usize;let t=l-i as f64;let lookup=|i:usize|if i==0{sample_level(atlas,u,v,0)}else{sample_region(atlas,u,v,64,32,SPEC_Y+(i-1)*32)};let a=lookup(i);let b=lookup((i+1).min(6));std::array::from_fn(|j|a[j]*(1.-t)+b[j]*t)}
pub(crate) fn brdf(atlas:&[u8],nv:f64,rough:f64)->[f64;2]{let x=(nv*64.-0.5).clamp(0.,63.);let y=(rough*64.-0.5).clamp(0.,63.);let ix=x.floor() as usize;let iy=y.floor() as usize;let tx=x-ix as f64;let ty=y-iy as f64;let p=|x:usize,y:usize,k:usize|{let i=((LUT_Y+y)*W+x)*4+2*k;u16::from_be_bytes([atlas[i],atlas[i+1]]) as f64/65535.};std::array::from_fn(|k|{let a=p(ix,iy,k)*(1.-tx)+p((ix+1).min(63),iy,k)*tx;let b=p(ix,(iy+1).min(63),k)*(1.-tx)+p((ix+1).min(63),(iy+1).min(63),k)*tx;a*(1.-ty)+b*ty})}
#[cfg(test)] mod tests {use super::*;
 #[test]fn hdr_constant_and_camera(){let e=Environment{rgbe_hex:"80402084".repeat(W*H)};assert!(e.valid());let a=e.atlas();assert_eq!(a.len(),W*ATLAS_H*4);for l in 0..8{for (actual,expected) in sample(&a,[0.,0.,1.],l as f64,1.,0.3,-1.).into_iter().zip([8.,4.,2.]){assert!((actual-expected).abs()<0.08);}}}
 #[test]fn split_sum_constant_and_lut(){let e=Environment{rgbe_hex:"80402084".repeat(W*H)};let a=e.atlas();assert_eq!(a,e.atlas());for rough in [0.,0.17,0.5,0.8,1.]{for v in [diffuse(&a,[0.,1.,0.],0.,0.,0.),specular(&a,[0.,0.,1.],rough,0.,0.,0.)]{for (q,expected) in v.into_iter().zip([8.,4.,2.]){assert!((q-expected).abs()<0.12);}}let [x,y]=brdf(&a,0.5,rough);assert!(x>=0.&&y>=0.&&x+y<=1.01);}let [x,y]=brdf(&a,1.,0.);assert!(x>0.99&&y<0.0001);}
 #[test]fn seam_and_invalid(){let e=Environment{rgbe_hex:"xyz".into()};assert!(!e.valid());let e=Environment{rgbe_hex:(0..W*H).map(|i|if i%W<W/2{"80402084"}else{"20408084"}).collect::<Vec<_>>().concat()};let a=e.atlas();let p=sample(&a,[1e-9,0.,-1.],0.,0.,0.,0.);let q=sample(&a,[-1e-9,0.,-1.],0.,0.,0.,0.);assert!((p[0]-q[0]).abs()<1e-5);}
}
