//! Shared offline band-limited resampler. 32 taps, 256 fractional phases.
const TAPS: usize=32;
const PHASES: usize=256;
pub struct Sinc { rate:u32, table:Vec<[f32;TAPS]> }
impl Sinc {
 pub fn new(rate:u32)->Self {
  let cutoff=(48000.0/rate as f64).min(1.0)*0.94;
  let table=(0..PHASES).map(|phase| {
   let frac=phase as f64/PHASES as f64;
   let mut taps=[0f32;TAPS];let mut sum=0.0;
   for (i,v) in taps.iter_mut().enumerate(){let x=i as f64-15.0-frac;let z=std::f64::consts::PI*x*cutoff;let sinc=if z.abs()<1e-12{1.0}else{z.sin()/z};let win=if x.abs()<16.0{0.42+0.5*(std::f64::consts::PI*x/16.0).cos()+0.08*(2.0*std::f64::consts::PI*x/16.0).cos()}else{0.0};*v=(cutoff*sinc*win) as f32;sum+=*v as f64;}
   for v in &mut taps{*v/=sum as f32;}taps
  }).collect();Self{rate,table}
 }
 pub fn sample(&self,output_frame:usize,mut read:impl FnMut(i64)->f32)->f32{
  let pos=output_frame as u128*self.rate as u128;
  let base=(pos/48000) as i64;let phase=((pos%48000)*PHASES as u128/48000) as usize;
  self.table[phase].iter().enumerate().map(|(i,w)|read(base+i as i64-15)*w).sum()
 }
}
#[cfg(test)]mod tests{use super::*;#[test]fn dc(){for rate in [8000,44100,96000,192000]{let s=Sinc::new(rate);assert!((s.sample(100,|_|0.5)-0.5).abs()<1e-5);}}#[test]fn suppress_alias(){let s=Sinc::new(96000);let peak=(100..200).map(|i|s.sample(i,|j|(std::f64::consts::TAU*36000.0*j as f64/96000.0).sin() as f32).abs()).fold(0f32,f32::max);assert!(peak<0.01);}}
