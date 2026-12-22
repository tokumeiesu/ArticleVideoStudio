//! Port of AudioDspFix33.MixSource415 / PreviewStretch377: stereo-linked WSOLA.
//! A two-segment piecewise-linear source-time map; no platform dependencies.
use crate::{R,require};
const HOP:usize=480;const SEARCH:usize=240;
#[derive(Clone,Copy,Debug,serde::Deserialize,serde::Serialize)]
pub struct Warp {pub source_anchor:usize,pub output_anchor:usize,pub output_frames:usize}
impl Warp {
 pub fn validate(self,n:usize)->R<()> {
  require(n>=960&&n<=60*48000&&self.output_frames<=120*48000&&self.source_anchor>0&&self.source_anchor<n&&self.output_anchor>0&&self.output_anchor<self.output_frames,"invalid warp anchors/duration")?;
  for (a,b) in [(self.source_anchor,self.output_anchor),(n-self.source_anchor,self.output_frames-self.output_anchor)]{require(a>=480&&b>=480&&a<=2*b&&b<=2*a,"warp segment must be 0.5–2x duration and >=10ms")?;}
  Ok(())
 }
 fn source(self,i:usize,n:usize)->f64 {if i<=self.output_anchor{i as f64*self.source_anchor as f64/self.output_anchor as f64}else{self.source_anchor as f64+(i-self.output_anchor) as f64*(n-self.source_anchor) as f64/(self.output_frames-self.output_anchor) as f64}}
}
pub fn render(src:&[f32],channels:usize,map:Warp,preserve:bool)->R<Vec<f32>> {
 require(matches!(channels,1|2)&&src.len()%channels==0,"invalid warp PCM")?;let n=src.len()/channels;map.validate(n)?;
 require(src.iter().all(|v|v.is_finite()),"nonfinite warp PCM")?;
 if n==map.output_frames&&map.source_anchor==map.output_anchor{return Ok(src.to_vec())}
 let sample=|i:usize,c:usize|src.get(i*channels+c).copied().unwrap_or(0.);
 let mut out=vec![0.;map.output_frames*channels];
 if !preserve {for i in 0..map.output_frames{let pos=map.source(i,n);let a=pos.floor() as usize;let f=(pos-a as f64) as f32;for c in 0..channels{out[i*channels+c]=sample(a,c)*(1.-f)+sample(a+1,c)*f;}}return Ok(out)}
 let mut tail=vec![0f32;HOP*channels];
 for i in (0..map.output_frames).step_by(HOP){let expected=map.source(i,n);let mut best=expected.round().clamp(0.,n as f64) as usize;
  if i>0&&expected<n as f64 {let mut score=f64::NEG_INFINITY;let low=best.saturating_sub(SEARCH);let high=(best+SEARCH).min(n-1);
   for candidate in (low..=high).step_by(4){let(mut dot,mut a2,mut b2)=(0f64,0f64,0f64);for k in (0..HOP).step_by(8){for c in 0..channels{let a=tail[k*channels+c] as f64;let b=sample(candidate+k,c) as f64;dot+=a*b;a2+=a*a;b2+=b*b;}}let similarity=dot/(a2*b2).max(1e-20).sqrt()-0.002*(candidate as f64-expected).abs()/SEARCH as f64;if similarity>score{score=similarity;best=candidate;}}
  }
  for k in 0..HOP.min(map.output_frames-i){let f=if i==0{1.}else{k as f32/HOP as f32};for c in 0..channels{out[(i+k)*channels+c]=tail[k*channels+c]*(1.-f)+sample(best+k,c)*f;}}
  for k in 0..HOP{for c in 0..channels{tail[k*channels+c]=sample(best+HOP+k,c);}}
 }
 Ok(out)
}
#[cfg(test)]mod tests{use super::*;
 #[test]fn legacy_stereo_and_pitch(){let src:Vec<f32>=(0..48000).flat_map(|i|{let x=(std::f64::consts::TAU*400.*i as f64/48000.).sin() as f32;[x,-x*0.5]}).collect();for n in [24000,72000,96000]{let w=Warp{source_anchor:24000,output_anchor:n/2,output_frames:n};let v=render(&src,2,w,true).unwrap();assert_eq!(v.len(),2*n);assert!(v.chunks_exact(2).all(|p|(p[0]*0.5+p[1]).abs()<1e-6));let crosses=(1001..n-2000).filter(|&i|v[(i-1)*2]<=0.&&v[i*2]>0.).count();assert!((crosses as f64*48000./(n-3001) as f64-400.).abs()<30.);}let w=Warp{source_anchor:24000,output_anchor:24000,output_frames:48000};assert_eq!(render(&src,2,w,true).unwrap(),src);assert!(Warp{output_anchor:1,..w}.validate(48000).is_err());}
 #[test]fn two_segments_and_resampling(){let src:Vec<f32>=(0..48000).map(|i|i as f32/48000.).collect();let w=Warp{source_anchor:24000,output_anchor:16000,output_frames:48000};let out=render(&src,1,w,false).unwrap();assert_eq!(out[16000],src[24000]);assert_eq!(out.len(),48000);}
}
