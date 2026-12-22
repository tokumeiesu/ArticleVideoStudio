//! Single outstanding raster request in the caller-owned export job. Rust owns
//! timeline sampling, composition and encoders; Flutter owns INP1 rasterization.
use std::{fs,path::PathBuf,time::{Duration,Instant}};
use crate::{export_job::Job,preview::Visual};

pub(crate) const DIR:&str=".puppet649";
pub(crate) fn available(job:&Job)->bool{job.directory().is_some_and(|p|p.join(DIR).is_dir())}
/// Keep memory raster leases alive until the renderer has finished reading them.
pub(crate) struct RasterFrame {dir:PathBuf,pub paths:Vec<String>}
impl Drop for RasterFrame{fn drop(&mut self){let _=fs::remove_file(self.dir.join("request.json"));let _=fs::remove_file(self.dir.join("reply.json"));}}
fn rational([ticks,rate]:[u64;2],index:usize,fps:u32)->[u64;2]{let f=u64::from(fps);[ticks.saturating_mul(f).saturating_add((index as u64*rate)%f),rate*f]}
pub(crate) fn request(job:&Job,visuals:&[Visual<'_>],index:usize,fps:u32,width:u32,height:u32)->Result<Option<RasterFrame>,String>{
 let layers:Vec<_>=visuals.iter().filter_map(|v|v.puppet_time647.map(|time|serde_json::json!({"path":v.path,"puppet_id647":v.id,"puppet_time647":rational(time,index,fps),"puppet_animation648":v.puppet_animation648}))).collect();
 if layers.is_empty(){return Ok(None)}
 let dir=job.directory().ok_or("2D export requires Flutter raster bridge")?.join(DIR);
 if !dir.is_dir()||dir.join("request.json").exists()||dir.join("reply.json").exists(){return Err("2D export bridge unavailable or busy".into())}
 let mut frame=RasterFrame{dir,paths:vec![]};
 let pending=frame.dir.join("request.partial");
 fs::write(&pending,serde_json::to_vec(&serde_json::json!({"index":index,"width":width,"height":height,"layers":layers})).map_err(|e|e.to_string())?).map_err(|e|e.to_string())?;
 fs::rename(pending,frame.dir.join("request.json")).map_err(|e|e.to_string())?;
 let began=Instant::now();let reply=frame.dir.join("reply.json");
 while !reply.is_file(){job.check()?;if frame.dir.join("abort").exists(){return Err("2D raster producer aborted".into())}if began.elapsed()>Duration::from_secs(120){return Err("2D raster producer timeout".into())}std::thread::sleep(Duration::from_millis(5));}
 job.check()?;
 if fs::metadata(&reply).map_err(|e|e.to_string())?.len()>1024*1024{return Err("2D raster response too large".into())}
 let value:serde_json::Value=serde_json::from_slice(&fs::read(&reply).map_err(|e|e.to_string())?).map_err(|e|e.to_string())?;
 if value.get("index").and_then(|v|v.as_u64())!=Some(index as u64){return Err("2D raster response index mismatch".into())}
 if let Some(error)=value.get("error").and_then(|v|v.as_str()){return Err(format!("2D raster: {error}"))}
 let paths=value.get("paths").and_then(|v|v.as_array()).ok_or("2D raster response missing paths")?;
 if paths.len()!=layers.len(){return Err("2D raster response count mismatch".into())}
 let mut seen=std::collections::HashSet::new();
 for p in paths{let path=p.as_str().ok_or("2D raster token")?;if !seen.insert(path){return Err("duplicate 2D raster token".into())}if crate::puppet_mesh653::is_mesh(path){crate::puppet_mesh653::snapshot(path)?;}else{crate::puppet_raster651::snapshot(path)?;}frame.paths.push(path.to_owned());}
 Ok(Some(frame))
}
#[cfg(test)]mod tests{use super::*;#[test]fn fractional_time(){assert_eq!(rational([33,1000],1,30),[1000,30000]);assert_eq!(rational([150,1000],2,30),[4520,30000]);}}
