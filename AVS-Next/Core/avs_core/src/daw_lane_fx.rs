//! Translation of AudioDspFix33.Equalizer and StudioDawDsp362.Process.
//! Lane insert: sum sources -> EQ -> linked compressor -> four-tap reverb -> fader.
//! Float32 output, no intermediate quantization or peak limiter; MAIN owns limiting.
use super::*;
const KEY:&str="daw_lane_fx_v1";
const HZ:[f64;5]=[80.,250.,1000.,4000.,12000.];
const TAPS:[usize;4]=[1427,2111,3163,4513];
const WEIGHTS:[f64;4]=[0.35,0.23,0.16,0.11];
#[derive(Clone,Debug,Default,Serialize,Deserialize,PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Settings{pub eq:[f64;5],pub compressor:f64,pub reverb:f64,pub bypass:bool}
impl Settings{
 pub fn valid(&self)->bool{self.eq.iter().all(|x|(-12.0..=12.0).contains(x))&&(0.0..=1.0).contains(&self.compressor)&&(0.0..=1.0).contains(&self.reverb)}
 pub(crate) fn active(&self)->bool{!self.bypass&&(self.eq.iter().any(|x|x.abs()>0.001)||self.compressor>0.||self.reverb>0.)}
}
pub fn read(l:&Lane)->R<Settings>{let Some(v)=l.legacy.get(KEY)else{return Ok(Settings::default())};let s:Settings=serde_json::from_value(v.clone()).map_err(|e|e.to_string())?;require(s.valid(),"invalid lane FX")?;Ok(s)}
pub fn set(l:&mut Lane,s:Settings)->R<()>{require(!l.locked&&s.valid(),"locked lane or invalid FX")?;if !l.legacy.is_object(){l.legacy=json!({});}l.legacy[KEY]=serde_json::to_value(s).map_err(|e|e.to_string())?;Ok(())}
#[derive(Clone,Debug)]
struct Band{b0:f64,b1:f64,b2:f64,a2:f64,z1:[f64;2],z2:[f64;2]}
impl Band{
 fn new(hz:f64,db:f64)->Self{let a=10f64.powf(db/40.);let w=2.*std::f64::consts::PI*hz/48000.;let alpha=w.sin()/2.;let a0=1.+alpha/a;Self{b0:(1.+alpha*a)/a0,b1:-2.*w.cos()/a0,b2:(1.-alpha*a)/a0,a2:(1.-alpha/a)/a0,z1:[0.;2],z2:[0.;2]}}
 fn process(&mut self,x:f64,ch:usize)->f64{let y=self.b0*x+self.z1[ch];self.z1[ch]=self.b1*x-self.b1*y+self.z2[ch];self.z2[ch]=self.b2*x-self.a2*y;y}
}
#[derive(Clone,Debug)]
pub struct Insert{settings:Settings,bands:Vec<Band>,ring:Vec<[f64;2]>,cursor:usize,envelope:f64,attack:f64,release:f64,threshold:f64}
impl Insert{
 pub fn new(settings:Settings)->Option<Self>{if !settings.active(){return None}let bands=HZ.into_iter().zip(settings.eq).filter(|(_,db)|db.abs()>0.001).map(|(hz,db)|Band::new(hz,db)).collect();let ring=if settings.reverb>0.{vec![[0.;2];TAPS[3]+1]}else{vec![]};Some(Self{settings,bands,ring,cursor:0,envelope:0.,attack:(-1f64/(0.008*48000.)).exp(),release:(-1f64/(0.12*48000.)).exp(),threshold:10f64.powf(-18./20.)})}
 pub fn process(&mut self,block:&mut[f32]){for f in block.chunks_exact_mut(2){let mut x=[f[0] as f64,f[1] as f64];for ch in 0..2{for b in &mut self.bands{x[ch]=b.process(x[ch],ch);}}let peak=x[0].abs().max(x[1].abs());let k=if peak>self.envelope{self.attack}else{self.release};self.envelope=k*self.envelope+(1.-k)*peak;let gain=if self.envelope>self.threshold{(self.threshold/self.envelope).powf(self.settings.compressor*0.75)}else{1.};let mut wet=[0.;2];let r=self.settings.reverb;if r>0.{let len=self.ring.len();for (j,delay) in TAPS.iter().enumerate(){let s=self.ring[(self.cursor+len-*delay)%len];wet[0]+=s[j%2]*WEIGHTS[j];wet[1]+=s[1-j%2]*WEIGHTS[j];}self.ring[self.cursor]=x;self.cursor=(self.cursor+1)%len;}for ch in 0..2{f[ch]=(x[ch]*gain*(1.-0.22*r)+wet[ch]*r) as f32;}}}
}
#[cfg(test)]mod tests{use super::*;
 #[test]fn identity_and_blocks(){assert!(Insert::new(Settings::default()).is_none());let s=Settings{eq:[3.,-2.,1.,0.,4.],compressor:0.7,reverb:0.6,bypass:false};let mut a:Vec<f32>=(0..16000).map(|i|(i as f32*0.043).sin()*0.5).collect();let mut b=a.clone();Insert::new(s.clone()).unwrap().process(&mut a);let mut fx=Insert::new(s).unwrap();for block in b.chunks_mut(514){fx.process(block);}assert_eq!(a,b);assert!(a.iter().all(|v|v.is_finite()));}
 #[test]fn impulse_and_linked_compressor(){let mut a=vec![0.;10000];a[0]=1.;let mut fx=Insert::new(Settings{reverb:1.,..Settings::default()}).unwrap();fx.process(&mut a);assert!((a[0]-0.78).abs()<1e-6);assert!((a[1427*2]-0.35).abs()<1e-6);assert!((a[2111*2+1]-0.23).abs()<1e-6);let mut b=vec![0.5;4800*2];Insert::new(Settings{compressor:1.,..Settings::default()}).unwrap().process(&mut b);assert!(b[9598]<0.3);assert_eq!(b[9598],b[9599]);}
 #[test]fn journal_lock_revision(){let mut e=Engine::default();let s=Settings{compressor:0.5,..Settings::default()};let original=e.project.clone();assert!(e.run(Command::SetDawLaneFx{id:"lane-1".into(),settings:s.clone(),expected_revision:1}).is_err());e.run(Command::SetDawLaneFx{id:"lane-1".into(),settings:s.clone(),expected_revision:0}).unwrap();assert_eq!(read(&e.project.lanes[0]).unwrap(),s);e.run(Command::Undo).unwrap();assert_eq!(e.project,original);e.run(Command::Redo).unwrap();assert_eq!(read(&e.project.lanes[0]).unwrap(),s);let rev=e.revision;e.run(Command::SetLaneLock{id:"lane-1".into(),locked:true,expected_revision:rev}).unwrap();let before=e.project.clone();let rev=e.revision;assert!(e.run(Command::SetDawLaneFx{id:"lane-1".into(),settings:Settings::default(),expected_revision:rev}).is_err());assert_eq!(e.project,before);}
}
