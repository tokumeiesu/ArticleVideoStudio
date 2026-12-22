//! Derived, disposable source-coordinate caches. Never authoritative media.
use std::{path::{Path,PathBuf},fs,io::{Read,Write},sync::atomic::{AtomicU64,Ordering}};
use sha2::{Digest,Sha256};
static SERIAL:AtomicU64=AtomicU64::new(0);
const BLOCK:usize=256;
const TILE:usize=256;
pub(crate) fn directory(root:Option<&str>,path:&str,kind:&str)->Option<PathBuf>{
 let root=Path::new(root?);let m=fs::metadata(path).ok()?;let stamp=m.modified().ok()?.duration_since(std::time::UNIX_EPOCH).ok()?.as_nanos();
 let key=format!("{:x}",Sha256::digest(format!("strip433-v1\0{kind}\0{path}\0{}\0{stamp}",m.len()).as_bytes()));
 let d=root.join(key);fs::create_dir_all(&d).ok()?;Some(d)
}
pub(crate) fn read(dir:Option<&Path>,name:&str,max:usize)->Option<Vec<u8>>{
 let f=fs::File::open(dir?.join(name)).ok()?;let mut b=Vec::new();f.take((max+33) as u64).read_to_end(&mut b).ok()?;
 if b.len()<32||b.len()>max+32{return None}let (sum,data)=b.split_at(32);if sum!=Sha256::digest(data).as_slice(){return None}Some(data.to_vec())
}
pub(crate) fn write(dir:Option<&Path>,name:&str,data:&[u8]){
 let Some(dir)=dir else{return};let temp=dir.join(format!(".tmp-{}-{}",std::process::id(),SERIAL.fetch_add(1,Ordering::Relaxed)));let dst=dir.join(name);
 let result=(||->std::io::Result<()>{let mut f=fs::OpenOptions::new().create_new(true).write(true).open(&temp)?;f.write_all(&Sha256::digest(data))?;f.write_all(data)?;f.sync_all()?;drop(f);fs::rename(&temp,&dst)})();let _=result;let _=fs::remove_file(temp);
}
type Peak=(f32,f32);
fn merge(a:Peak,b:Peak)->Peak{(a.0.min(b.0),a.1.max(b.1))}
fn scan(a:usize,b:usize,sample:&impl Fn(usize)->Peak)->Peak{let mut v=(1.,-1.);for i in a..b{v=merge(v,sample(i));}v}
/// Tiles store a complete binary tree of 256-sample min/max blocks. Exact raw edges,
/// logarithmic interior queries, no normalization or decimation of transients.
pub(crate) struct Peaks{dir:Option<PathBuf>,tile:usize,tree:Vec<Peak>}
impl Peaks{
 pub(crate) fn new(dir:Option<PathBuf>)->Self{Self{dir,tile:usize::MAX,tree:vec![]}}
 fn load(&mut self,tile:usize,frames:usize,sample:&impl Fn(usize)->Peak,valid:&impl Fn()->bool){
  if self.tile==tile{return}let name=format!("wave-{tile}.bin");let count=TILE*2;
  if let Some(b)=read(self.dir.as_deref(),&name,count*8){if b.len()==count*8{let v:Vec<Peak>=b.chunks_exact(8).map(|x|(f32::from_le_bytes(x[..4].try_into().unwrap()),f32::from_le_bytes(x[4..].try_into().unwrap()))).collect();if v.iter().all(|(a,b)|a.is_finite()&&b.is_finite()&&(-1. ..=1.).contains(a)&&(-1. ..=1.).contains(b)){self.tree=v;self.tile=tile;return}}}
  let mut v=vec![(1.,-1.);count];for i in 0..TILE{let a=(tile*TILE+i)*BLOCK;let b=a.saturating_add(BLOCK).min(frames);if a<b{v[TILE+i]=scan(a,b,sample);}}
  for i in (1..TILE).rev(){v[i]=merge(v[i*2],v[i*2+1]);}
  let mut bytes=Vec::with_capacity(count*8);for (a,b) in &v{bytes.extend(a.to_le_bytes());bytes.extend(b.to_le_bytes());}if valid(){write(self.dir.as_deref(),&name,&bytes);}self.tree=v;self.tile=tile;
 }
 pub(crate) fn range(&mut self,mut a:usize,b:usize,frames:usize,sample:&impl Fn(usize)->Peak,valid:&impl Fn()->bool)->Peak{
  if a>=b{return (0.,0.)}let mut v=(1.,-1.);let head=(a.saturating_add(BLOCK-1)/BLOCK*BLOCK).min(b);v=merge(v,scan(a,head,sample));a=head;
  let end=b/BLOCK*BLOCK;while a<end{let block=a/BLOCK;let tile=block/TILE;self.load(tile,frames,sample,valid);let stop=(end/BLOCK).min((tile+1)*TILE);let mut l=TILE+block%TILE;let mut r=TILE+stop-tile*TILE;while l<r{if l%2==1{v=merge(v,self.tree[l]);l+=1;}if r%2==1{r-=1;v=merge(v,self.tree[r]);}l/=2;r/=2;}a=stop*BLOCK;}
  merge(v,scan(a,b,sample))
 }
}
#[cfg(test)]mod tests{use super::*;#[test]fn exact_ranges(){let f=|i:usize|{let a=(i%97) as f32/97.;(-a,a)};let mut p=Peaks::new(None);for (a,b) in [(0,1),(5,800),(250,70000),(65000,132000),(131000,135000),(100,100)]{assert_eq!(p.range(a,b,135000,&f,&||true),if a==b{(0.,0.)}else{scan(a,b,&f)});}}}
