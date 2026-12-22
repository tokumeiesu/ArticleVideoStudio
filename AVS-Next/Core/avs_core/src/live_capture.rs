//! Process-local live input transport. No device access, no automatic consent.
//! Producers supply monotonic microseconds since their session began and RGBA8.
//! Only the latest complete frame is retained; stale or closed sessions are transparent.
use std::{collections::{HashMap,VecDeque},sync::{Arc,Mutex,OnceLock},time::{Duration,Instant}};
pub const PREFIX:&str="avs-live://";
pub const WIDTH:u32=768;
pub const HEIGHT:u32=432;
pub const BYTES:usize=WIDTH as usize*HEIGHT as usize*4;
const MAX_SESSIONS:usize=4;
const STALE:Duration=Duration::from_secs(2);
#[derive(Clone)]pub struct Frame{pub(crate) token:u64,pub pts_us:u64,pub rgba:Arc<[u8]>,arrived:Instant}
const PCM_CAP:usize=5760; // 120 ms at 48 kHz, stereo
pub const PCM_MAX_BYTES:usize=4096*4;
#[derive(Default)]struct PcmRing{frames:VecDeque<[f32;2]>,end:u64,last_pts:Option<u64>,arrived:Option<Instant>}
impl PcmRing{
 fn push(&mut self,pts:u64,pcm:&[u8])->Result<(),String>{
  if pcm.is_empty()||pcm.len()%4!=0||pcm.len()>PCM_MAX_BYTES||self.last_pts.is_some_and(|p|pts<=p){return Err("invalid or out-of-order capture PCM".into())}
  let n=pcm.len()/4;let end=self.end.checked_add(n as u64).ok_or("capture PCM overflow")?;
  if self.arrived.is_some_and(|a|a.elapsed()>Duration::from_millis(500)){self.frames.clear();}
  for b in pcm.chunks_exact(4){self.frames.push_back([i16::from_le_bytes([b[0],b[1]]) as f32/32768.,i16::from_le_bytes([b[2],b[3]]) as f32/32768.]);}
  while self.frames.len()>PCM_CAP{self.frames.pop_front();}self.end=end;self.last_pts=Some(pts);self.arrived=Some(Instant::now());Ok(())
 }
 fn read(&self,next:&mut Option<u64>,out:&mut[f32]){
  if !self.arrived.is_some_and(|a|a.elapsed()<=Duration::from_millis(500)){*next=Some(self.end);return}
  let oldest=self.end-self.frames.len() as u64;
  // New readers and overrun readers resume at recent samples, not a stale queue.
  let pos=next.unwrap_or(oldest).clamp(oldest,self.end);let n=((self.end-pos) as usize).min(out.len()/2);
  for (dst,src) in out.chunks_exact_mut(2).zip(self.frames.iter().skip((pos-oldest) as usize).take(n)){dst[0]+=src[0];dst[1]+=src[1];}
  *next=Some(pos+n as u64);
 }
}
#[derive(Default)]pub(crate) struct PcmReader{token:u64,next:Option<u64>}
impl PcmReader{
 pub(crate) fn add(&mut self,path:&str,out:&mut[f32]){let Some(id)=path.strip_prefix(PREFIX)else{return};let Ok(r)=registry().lock()else{return};let Some(s)=r.sessions.get(id)else{self.token=0;self.next=None;return};if self.token!=s.token{self.token=s.token;self.next=None;}s.pcm.read(&mut self.next,out);}
}
struct Session{token:u64,frame:Option<Frame>,pcm:PcmRing}
#[derive(Default)]struct Registry{next:u64,sessions:HashMap<String,Session>}
impl Registry{
 fn open(&mut self,id:&str)->Result<u64,String>{
  if !valid_id(id)||self.sessions.contains_key(id)||self.sessions.len()>=MAX_SESSIONS{return Err("invalid, active or too many capture sources".into())}
  self.next=self.next.checked_add(1).ok_or("capture token overflow")?;
  self.sessions.insert(id.to_owned(),Session{token:self.next,frame:None,pcm:PcmRing::default()});Ok(self.next)
 }
 fn push(&mut self,id:&str,token:u64,pts_us:u64,rgba:&[u8])->Result<(),String>{
  let s=self.sessions.get_mut(id).filter(|s|s.token==token).ok_or("capture session closed or replaced")?;
  if rgba.len()!=BYTES||s.frame.as_ref().is_some_and(|f|pts_us<=f.pts_us){return Err("invalid or out-of-order capture frame".into())}
  s.frame=Some(Frame{token,pts_us,rgba:Arc::from(rgba),arrived:Instant::now()});Ok(())
 }
 fn close(&mut self,id:&str,token:u64){if self.sessions.get(id).is_some_and(|s|s.token==token){self.sessions.remove(id);}}
 fn snapshot(&self,id:&str)->Option<Frame>{self.sessions.get(id)?.frame.as_ref().filter(|f|f.arrived.elapsed()<=STALE).cloned()}
}
fn registry()->&'static Mutex<Registry>{static REG:OnceLock<Mutex<Registry>>=OnceLock::new();REG.get_or_init(||Mutex::new(Registry::default()))}
pub fn valid_id(id:&str)->bool{id.len()==32&&id.bytes().all(|b|b.is_ascii_digit()||(b'a'..=b'f').contains(&b))}
pub fn is_live(path:&str)->bool{path.starts_with(PREFIX)}
pub fn open(id:&str)->Result<u64,String>{registry().lock().map_err(|_|"capture registry poisoned")?.open(id)}
pub fn push(id:&str,token:u64,pts_us:u64,rgba:&[u8])->Result<(),String>{registry().lock().map_err(|_|"capture registry poisoned")?.push(id,token,pts_us,rgba)}
pub fn push_pcm(id:&str,token:u64,pts_us:u64,pcm:&[u8])->Result<(),String>{let mut r=registry().lock().map_err(|_|"capture registry poisoned")?;let s=r.sessions.get_mut(id).filter(|s|s.token==token).ok_or("capture session closed or replaced")?;s.pcm.push(pts_us,pcm)}
pub fn close(id:&str,token:u64){if let Ok(mut r)=registry().lock(){r.close(id,token)}}
pub fn snapshot(path:&str)->Option<Frame>{let id=path.strip_prefix(PREFIX)?;registry().lock().ok()?.snapshot(id)}
// Freeze all requested live sources at one render boundary, with at most four
// Arc-backed snapshots. Never return a closed/stale source from this boundary.
pub(crate) fn snapshot_many<'a>(paths:impl IntoIterator<Item=&'a str>)->HashMap<String,Frame>{
 let Ok(reg)=registry().lock()else{return HashMap::new()};
 let mut frames=HashMap::new();
 for path in paths{if let Some(id)=path.strip_prefix(PREFIX){if !frames.contains_key(path){if let Some(frame)=reg.snapshot(id){frames.insert(path.to_owned(),frame);}}}}
 frames
}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn latest_frame_and_session_generation(){let mut r=Registry::default();let id="0123456789abcdef0123456789abcdef";let token=r.open(id).unwrap();let mut rgba=vec![0;BYTES];assert!(r.snapshot(id).is_none());r.push(id,token,1,&rgba).unwrap();let held=r.snapshot(id).unwrap();rgba[0]=9;r.push(id,token,2,&rgba).unwrap();assert_eq!(held.rgba[0],0);assert_eq!(r.snapshot(id).unwrap().rgba[0],9);assert!(r.push(id,token,1,&rgba).is_err());assert!(r.push(id,token,3,&rgba[..4]).is_err());r.close(id,token);assert!(r.snapshot(id).is_none());let next=r.open(id).unwrap();assert_ne!(next,token);assert_eq!(held.token,token);assert!(r.push(id,token,4,&rgba).is_err());r.close(id,token);assert!(r.push(id,next,1,&rgba).is_ok());assert_eq!(r.snapshot(id).unwrap().token,next);r.sessions.get_mut(id).unwrap().frame.as_mut().unwrap().arrived=Instant::now()-STALE-Duration::from_millis(1);assert!(r.snapshot(id).is_none());}
 #[test]fn bounded_sessions(){let mut r=Registry::default();for n in 0..4{r.open(&format!("{n:032x}")).unwrap();}assert!(r.open(&format!("{:032x}",5)).is_err());assert!(r.open("bad").is_err());}
}
#[cfg(test)]mod pcm_tests{
 use super::*;
 fn packet(left:i16,right:i16,n:usize)->Vec<u8>{(0..n).flat_map(|_|left.to_le_bytes().into_iter().chain(right.to_le_bytes())).collect()}
 #[test]fn bounded_pcm_and_independent_readers(){let mut r=PcmRing::default();let b=packet(16384,-8192,960);for i in 0..12{r.push(i,&b).unwrap();}assert_eq!(r.frames.len(),PCM_CAP);assert_eq!(r.end,11520);assert!(r.push(11,&b).is_err());assert!(r.push(12,&[1,2]).is_err());let(mut a,mut c)=(None,None);let mut x=[0.;1920];let mut y=[0.;1920];r.read(&mut a,&mut x);r.read(&mut c,&mut y);assert_eq!(x,y);assert_eq!(x[0],0.5);assert_eq!(x[1],-0.25);r.arrived=Some(Instant::now()-Duration::from_secs(1));x.fill(0.);r.read(&mut a,&mut x);assert!(x.iter().all(|x|*x==0.));r.push(12,&b).unwrap();assert_eq!(r.frames.len(),960);r.read(&mut a,&mut x);assert_eq!(x[0],0.5);}
}
