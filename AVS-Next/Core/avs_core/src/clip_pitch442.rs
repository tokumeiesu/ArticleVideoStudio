//! Bounded stereo-linked WSOLA for timeline audio/video speed controls.
//! Same overlap/search strategy as the offline DAW stretch, but paged input.
const HOP:usize=480;
const SEARCH:usize=240;
const WINDOW:usize=2*HOP+2*SEARCH;
#[derive(Debug)]
pub(crate) struct Pitch442{grain:Option<i64>,tail:[[f32;2];HOP],out:[[f32;2];HOP],input:[[f32;2];WINDOW]}
impl Default for Pitch442{fn default()->Self{Self{grain:None,tail:[[0.;2];HOP],out:[[0.;2];HOP],input:[[0.;2];WINDOW]}}}
impl Pitch442{
 fn render_grain(&mut self,grain:i64,expected:i64,source_start:i64,source_end:i64,read:&impl Fn(usize,usize)->f32,continuous:bool){
  let low=expected.saturating_sub(SEARCH as i64);let center=SEARCH;
  // Load once in ascending order, avoiding a PCM page read on every correlation tap.
  for (k,pair) in self.input.iter_mut().enumerate(){let t=low+k as i64;*pair=if t>=source_start&&t<source_end&&t>=0{[read(t as usize,0),read(t as usize,1)]}else{[0.;2]};}
  let mut best=center;
  if continuous {let mut best_score=f64::NEG_INFINITY;
   for candidate in (0..=2*SEARCH).step_by(4){let at=low+candidate as i64;if at<source_start||at>=source_end{continue;}
    let (mut dot,mut a2,mut b2)=(0.,0.,0.);
    for k in (0..HOP).step_by(8){for ch in 0..2{let a=self.tail[k][ch] as f64;let b=self.input[candidate+k][ch] as f64;dot+=a*b;a2+=a*a;b2+=b*b;}}
    let score=dot/(a2*b2).max(1e-20).sqrt()-0.002*(candidate as f64-center as f64).abs()/SEARCH as f64;
    if score>best_score{best_score=score;best=candidate;}
   }
  }
  for k in 0..HOP{let f=if continuous{k as f32/HOP as f32}else{1.};for ch in 0..2{self.out[k][ch]=self.tail[k][ch]*(1.-f)+self.input[best+k][ch]*f;}}
  for k in 0..HOP{self.tail[k]=self.input[best+HOP+k];}self.grain=Some(grain);
 }
 pub(crate) fn sample(&mut self,local:i64,base:i64,end:i64,duration:f64,speed:(f64,f64),read:impl Fn(usize,usize)->f32)->[f32;2]{
  if local<0||local as f64>=duration||end<=base{return [0.;2]}
  let grain=local.div_euclid(HOP as i64)*HOP as i64;
  if self.grain!=Some(grain){let expected=|g:i64|base.saturating_add(crate::clip_media430::map(g as f64,duration,speed).round() as i64);
   let continuous=self.grain==Some(grain-HOP as i64);
   if !continuous&&grain>0{let previous=grain-HOP as i64;self.render_grain(previous,expected(previous),base,end,&read,false);}
   self.render_grain(grain,expected(grain),base,end,&read,continuous||grain>0);
  }
  self.out[(local-grain) as usize]
 }
}
#[cfg(test)]mod tests{use super::*;
 #[test]fn stereo_pitch_speed_and_seek(){for speed in [0.5,0.75,1.5,2.] {let mut p=Pitch442::default();let duration=48000.;let end=(duration*speed) as i64;let read=|i:usize,c:usize|{let v=(std::f64::consts::TAU*400.*i as f64/48000.).sin() as f32;if c==0{v}else{-v*0.5}};let mut prev=0.;let mut crosses=0;for i in 0..48000{let v=p.sample(i,0,end,duration,(speed,speed),read);assert!((v[0]*0.5+v[1]).abs()<1e-6);if i>2000&&i<46000&&prev<=0.&&v[0]>0.{crosses+=1;}prev=v[0];}assert!((crosses as f64*48000./43999.-400.).abs()<30.);assert_eq!(p.sample(48000,0,end,duration,(speed,speed),read),[0.;2]);assert!(p.sample(1234,0,end,duration,(speed,speed),read).iter().all(|x|x.is_finite()));}}
 #[test]fn no_reads_outside_trim(){let mut p=Pitch442::default();for i in 0..4800{p.sample(i,1000,8200,4800.,(1.,2.),|j,_|{assert!((1000..8200).contains(&j));0.25});}}
}
