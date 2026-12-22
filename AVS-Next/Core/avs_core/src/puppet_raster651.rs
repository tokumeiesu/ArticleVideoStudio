//! Immutable, process-local, single-use raster leases. No live capture expiry,
//! no persistent project references and no filesystem image decoding.
use std::{collections::HashMap,sync::{Arc,Mutex,OnceLock}};
pub const PREFIX:&str="avs-puppet-raster://";
pub const WIDTH:u32=768;
pub const HEIGHT:u32=432;
pub const BYTES:usize=WIDTH as usize*HEIGHT as usize*4;
const LIMIT:usize=32;
const BYTE_LIMIT:usize=128*1024*1024;
/// Exact 16:9 raster dimensions; model framing remains canonical in Flutter.
pub fn dimensions(width:u32,height:u32)->Option<usize>{
 if width<320||width>1920||width%16!=0||height!=width/16*9{return None}
 Some(width as usize*height as usize*4)
}
#[derive(Clone)]pub struct Raster{pub width:u32,pub height:u32,pub rgba:Arc<[u8]>}

#[derive(Default)]struct Registry{next:u64,frames:HashMap<u64,Raster>}
impl Registry{
 fn insert(&mut self,rgba:&[u8])->Result<u64,String>{
  self.insert_sized(WIDTH,HEIGHT,rgba)
 }
 fn insert_sized(&mut self,width:u32,height:u32,rgba:&[u8])->Result<u64,String>{
  if dimensions(width,height)!=Some(rgba.len())||self.frames.len()>=LIMIT||self.frames.values().map(|f|f.rgba.len()).sum::<usize>()+rgba.len()>BYTE_LIMIT{return Err("invalid puppet RGBA dimensions or raster lease budget".into())}
  self.next=self.next.checked_add(1).filter(|n|*n<=i64::MAX as u64).ok_or("puppet raster token exhausted")?;
  self.frames.insert(self.next,Raster{width,height,rgba:Arc::from(rgba)});Ok(self.next)
 }
}
fn registry()->&'static Mutex<Registry>{static REG:OnceLock<Mutex<Registry>>=OnceLock::new();REG.get_or_init(||Mutex::new(Registry::default()))}
pub fn is_raster(path:&str)->bool{path.starts_with(PREFIX)}
fn token(path:&str)->Result<u64,String>{let s=path.strip_prefix(PREFIX).ok_or("not a puppet raster")?;let id=s.parse::<u64>().map_err(|_|"invalid puppet raster token")?;if id==0||id.to_string()!=s{return Err("invalid puppet raster token".into())}Ok(id)}
pub fn insert(rgba:&[u8])->Result<u64,String>{registry().lock().map_err(|_|"puppet raster registry poisoned")?.insert(rgba)}
pub fn insert_sized(width:u32,height:u32,rgba:&[u8])->Result<u64,String>{registry().lock().map_err(|_|"puppet raster registry poisoned")?.insert_sized(width,height,rgba)}
pub fn release(id:u64){if let Ok(mut r)=registry().lock(){r.frames.remove(&id);}}
pub fn snapshot(path:&str)->Result<Raster,String>{let id=token(path)?;registry().lock().map_err(|_|"puppet raster registry poisoned")?.frames.get(&id).cloned().ok_or_else(||"missing or released puppet raster".into())}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn immutable_unique_bounded(){let mut r=Registry::default();let mut pixels=vec![0;BYTES];let a=r.insert(&pixels).unwrap();pixels[0]=17;let b=r.insert(&pixels).unwrap();assert_ne!(a,b);assert_eq!(r.frames[&a].rgba[0],0);assert_eq!(r.frames[&b].rgba[0],17);for _ in 2..LIMIT{r.insert(&pixels).unwrap();}assert!(r.insert(&pixels).is_err());r.frames.remove(&a);assert!(r.insert(&pixels).unwrap()>b);assert!(r.insert(&[0;4]).is_err());}
 #[test]fn sized_budget(){let mut r=Registry::default();let pixels=vec![3;1920*1080*4];let id=r.insert_sized(1920,1080,&pixels).unwrap();assert_eq!((r.frames[&id].width,r.frames[&id].height),(1920,1080));for _ in 1..16{r.insert_sized(1920,1080,&pixels).unwrap();}assert!(r.insert_sized(1920,1080,&pixels).is_err());r.frames.remove(&id);assert!(r.insert_sized(1920,1080,&pixels).is_ok());assert!(r.insert_sized(1920,1079,&pixels).is_err());}
 #[test]fn lease_lifetime(){let id=insert(&vec![7;BYTES]).unwrap();let path=format!("{PREFIX}{id}");let held=snapshot(&path).unwrap();release(id);assert!(snapshot(&path).is_err());assert_eq!(held.rgba[0],7);assert!(token("avs-puppet-raster://01").is_err());assert!(token("avs-puppet-raster://0").is_err());}
}
