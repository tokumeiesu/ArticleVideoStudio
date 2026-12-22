//! Initial 48 kHz Float32 stereo mixing probe; not connected to a device.
//! One gain/mute per lane; sum without mid-chain clipping. Output sample peak protection.
pub const RATE:u32=48_000;
pub const CEILING:f32=0.89125094;
pub struct PeakGuard{gain:f32}
impl Default for PeakGuard{fn default()->Self{Self{gain:1.}}}
impl PeakGuard{pub fn process(&mut self,pcm:&mut[f32]){let release=1.-(-1./(RATE as f32*0.08)).exp();for frame in pcm.chunks_exact_mut(2){for x in frame.iter_mut(){if !x.is_finite(){*x=0.;}}let peak=frame[0].abs().max(frame[1].abs());let target=if peak>CEILING{CEILING/peak}else{1.};self.gain=(self.gain+(1.-self.gain)*release).min(target);for x in frame{*x*=self.gain;}}}}
pub fn mix_lane(dst:&mut[f32],src:&[f32],gain:f32,muted:bool)->Result<(),&'static str>{if dst.len()!=src.len()||dst.len()%2!=0||!gain.is_finite()||!(0.0..=4.0).contains(&gain){return Err("invalid PCM block")}if !muted{for(d,s)in dst.iter_mut().zip(src){*d+=if s.is_finite(){*s*gain}else{0.};}}Ok(())}
#[cfg(test)]mod tests{use super::*;#[test]fn no_intermediate_clip(){let mut out=[0.;4];mix_lane(&mut out,&[1.,0.5,1.,0.5],1.,false).unwrap();mix_lane(&mut out,&[1.,0.5,1.,0.5],1.,false).unwrap();assert_eq!(out[0],2.);PeakGuard::default().process(&mut out);assert!(out[0]<=CEILING+1e-6);assert!((out[1]/out[0]-0.5).abs()<1e-6);}}

/// Stereo balance: preserve both channels at center; no crossfeed, no gain boost.
pub fn balance(gain:f32,pan:f32)->[f32;2]{[gain*(1.-pan.max(0.)),gain*(1.+pan.min(0.))]}
#[cfg(test)]mod balance_tests{use super::*;#[test]fn center_and_edges(){assert_eq!(balance(1.,0.),[1.,1.]);assert_eq!(balance(1.,-1.),[1.,0.]);assert_eq!(balance(1.,1.),[0.,1.]);assert_eq!(balance(0.5,0.5),[0.25,0.5]);}}

#[cfg(test)] mod block_tests{use super::*;#[test]fn peak_guard_is_block_invariant(){let input:Vec<f32>=(0..6000).flat_map(|i|{let a=if i%1537<300{2.0}else{0.2};[a,-a*0.5]}).collect();let mut whole=input.clone();PeakGuard::default().process(&mut whole);let mut blocks=input;let mut limiter=PeakGuard::default();for block in blocks.chunks_mut(2048){limiter.process(block);}assert_eq!(whole,blocks);}}
