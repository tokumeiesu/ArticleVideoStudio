//! Bounded GPU raster sequence export. The output directory becomes visible only on success.
use crate::{gpu,preview,export_job::Job,Project,MAX_TIME};
use std::{collections::HashMap,fs,path::{Path,PathBuf},time::SystemTime};

#[derive(serde::Serialize)]
struct Frame {file:String,tick:i64}
#[derive(serde::Serialize)]
struct Manifest {schema:u32,width:u32,height:u32,fps:u32,tick_rate:i64,start:i64,duration:i64,adapter:String,frames:Vec<Frame>}
struct Staging {path:PathBuf, committed:bool}
impl Drop for Staging{fn drop(&mut self){if !self.committed{let _=fs::remove_dir_all(&self.path);}}}
#[derive(Clone,Copy)]struct Ticks{rate:i64,start:i64,fps:u32,count:usize}
impl Ticks{fn len(&self)->usize{self.count}fn iter(self)->impl Iterator<Item=i64>{(0..self.count).map(move |i|self.start+((i as i128*self.rate as i128)/self.fps as i128) as i64)}}
fn ticks(rate:i64,start:i64,duration:i64,fps:u32)->Result<Ticks,String>{
 if !(1..=1_000_000).contains(&rate)||![24,25,30,48,50,60,120].contains(&fps)||rate<i64::from(fps)||start<0||duration<=0||start.checked_add(duration).map_or(true,|end|end>MAX_TIME){return Err("invalid sequence time/rate".into())}
 let count=(duration as i128*fps as i128+rate as i128-1)/rate as i128;
 let count=usize::try_from(count).map_err(|_|"sequence frame count overflow")?;if count==0||count>u32::MAX as usize{return Err("sequence frame count overflow".into())}Ok(Ticks{rate,start,fps,count})
}
fn source_stamp(path:&str)->Result<(u64,SystemTime),String>{
 let m=fs::metadata(path).map_err(|e|e.to_string())?;
 let puppet=Path::new(path).extension().and_then(|v|v.to_str()).is_some_and(|v|v.eq_ignore_ascii_case("inp")||v.eq_ignore_ascii_case("inx"));
 if !m.is_file()||!crate::video::is_indexed(path)&&m.len()>(if puppet{256*1024*1024}else{64*1024*1024}){return Err("invalid raster source file".into())}
 Ok((m.len(),m.modified().map_err(|e|e.to_string())?))
}
fn check_sources(stamps:&HashMap<String,(u64,SystemTime)>)->Result<(),String>{
 for (path,stamp) in stamps{if source_stamp(path)?!=*stamp{return Err(format!("source changed during sequence export: {path}"))}}Ok(())
}
pub(crate) struct Plan { times:Ticks, fps:u32, stamps:HashMap<String,(u64,SystemTime)> }
impl Plan {pub(crate) fn len(&self)->usize{self.times.len()}}
pub(crate) fn prepare(p:&Project,start:i64,duration:i64,fps:u32,width:u32,height:u32,job:&Job)->Result<Plan,String>{
 job.check()?;
 if p.read_only{return Err("Foundation import is read-only".into())}
 p.validate()?;
 if !gpu::valid_output_dimensions(width,height){return Err("sequence dimensions exceed 8K UHD pixel budget".into())}
 let times=ticks(p.tick_rate,start,duration,fps)?;
 // Reject unsupported placed visuals anywhere in the requested interval, even between sampled frames.
 let end=start+duration;
 let assets:HashMap<_,_>=p.assets.iter().map(|a|(a.id.as_str(),a)).collect();
 for n in &p.nodes{if crate::lane_loop::effective_start(p,n)<end&&crate::lane_loop::effective_end(p,n)>start.max(crate::lane_loop::effective_start(p,n)){if let Some(a)=n.asset.as_deref().and_then(|id|assets.get(id)){
  if crate::live_capture::is_live(&a.path){return Err("live capture cannot be used in offline export; record it first".into())}
  if !(a.kind=="puppet"&&crate::puppet_export649::available(job))&&!matches!(a.kind.as_str(),"image"|"audio"|"midi"|crate::photo_adjustment::KIND)&&!(a.kind=="video"&&crate::video::is_indexed(&a.path))&&!(a.kind=="vector"&&crate::vector::is_native(&a.path))&&!(a.kind=="model3d"&&crate::mesh::is_native(&a.path)){return Err(format!("unsupported sequence asset: {} ({})",a.name,a.kind))}
 }}}
 let mut stamps=HashMap::new();let mut has_raster=false;
 for tick in times.iter(){job.check()?;let plan=preview::render_plan(p,tick);let composite=preview::render_composite_plan(p,tick);if composite.len()>32{return Err("sequence exceeds 32 active image layers".into())}crate::photo_group::validate_plan(composite.iter().map(|v|v.group_scopes.as_slice()),width as usize*height as usize*4)?;if composite.iter().any(|v|v.scene.as_ref().is_some_and(|s|!s.valid())){return Err("invalid or oversized scene camera layer".into())}
  for v in &composite{if let Some(path)=v.paint_path{if !stamps.contains_key(path){stamps.insert(path.to_owned(),source_stamp(path)?);}}}
  for v in plan{if !(v.kind=="puppet"&&crate::puppet_export649::available(job))&&v.kind!="image"&&v.source_time.is_none()&&!(v.kind=="vector"&&crate::vector::is_native(v.path))&&!(v.kind=="model3d"&&crate::mesh::is_native(v.path)){return Err("unsupported visual in sequence".into())}has_raster=true;if !stamps.contains_key(v.path){if v.kind=="video"&&v.source_time.is_some(){crate::video::AviSource::open(v.path)?;}stamps.insert(v.path.to_owned(),source_stamp(v.path)?);}}
 }
 if !has_raster{return Err("no active raster image at sampled times".into())}
 Ok(Plan{times,fps,stamps})
}
/// Emit frames directly from the shared renderer. Unchanged frames reuse the same pixel buffer.
pub(crate) fn walk(p:&Project,plan:Plan,width:u32,height:u32,job:&mut Job,mut sink:impl FnMut(usize,i64,&[u8],bool)->Result<(),String>)->Result<String,String>{
 let total=plan.len();job.report(0,total)?;
 let mut pixels=vec![0;width as usize*height as usize*4];let mut previous:Option<Vec<gpu::Layer>>=None;let mut adapter=String::new();
 for (index,tick) in plan.times.iter().enumerate(){
  job.check()?;check_sources(&plan.stamps)?;
  let visuals=preview::render_composite_plan(p,tick);
  let raster=crate::puppet_export649::request(job,&visuals,index,plan.fps,width,height)?;
  let mut puppet_paths=raster.iter().flat_map(|r|r.paths.iter());
  let layers:Vec<_>=visuals.into_iter().map(|v|{
   // Exact rational source time: add the fractional part lost when sampling project ticks.
   let source_time=v.source_time.map(|[ticks,rate]|{if v.kind=="model3d"{return [ticks,rate]}let f=u64::from(plan.fps);let rem=(index as u64*rate)%f;[ticks.saturating_mul(f).saturating_add(rem),rate*f]});
   gpu::Layer{route578:v.route578,path:if v.puppet_time647.is_some(){puppet_paths.next().expect("validated puppet raster count").clone()}else{v.path.to_owned()},transform:v.transform,source_time,stream_id:source_time.map(|_|v.id.to_owned()),scene:v.scene,paint_path:v.paint_path.map(str::to_owned),group_scopes:v.group_scopes}
  }).collect();
  drop(puppet_paths);
  let changed=raster.is_some()||previous.as_ref()!=Some(&layers);
  if changed{if layers.is_empty(){pixels.fill(0);for pixel in pixels.chunks_exact_mut(4){pixel[3]=255;}}else{let info=gpu::render_private_with_lookahead(&gpu::FrameRequest{preview_decode:false,width,height,layers:layers.clone(),scene:None},&mut pixels,false)?;adapter=info.adapter;}}
  drop(raster);
  job.check()?;sink(index,tick,&pixels,changed)?;previous=Some(layers);job.report(index+1,total)?;
 }
 job.check()?;check_sources(&plan.stamps)?;Ok(adapter)
}
/// Mobile bridge: reuse the old continuous frame producer with a bounded,
/// atomic single-slot file handoff. Native codecs own their existing input
/// loops; no PNG compression or full sequence is required. Not zero-copy.
pub(crate) fn export_raw_queue(p:&Project,path:&Path,start:i64,duration:i64,fps:u32,width:u32,height:u32,control:&str)->Result<usize,String>{
 if width>4096||height>4096{return Err("native RGBA queue remains limited to 4096 pixels per axis".into())}
 let dir=Path::new(control);
 if path!=dir.with_file_name(format!("{}-frames",dir.file_name().ok_or("queue name")?.to_string_lossy()))||!path.is_dir()||!path.join(".raw-queue").is_file(){return Err("invalid RGBA queue directory".into())}
 let mut job=Job::open(path,Some(control))?;
 let plan=prepare(p,start,duration,fps,width,height,&job)?;let count=plan.len();
 let abort=path.join("abort");let ready=path.join("ready");
 let wait=|previous:&Path|->Result<(),String>{let started=std::time::Instant::now();while previous.exists(){
  if abort.exists(){return Err("native encoder aborted".into())}if dir.join("cancel").exists(){return Err("export cancelled".into())}
  if started.elapsed()>std::time::Duration::from_secs(120){return Err("native encoder did not consume RGBA frame".into())}
  std::thread::sleep(std::time::Duration::from_millis(5));
 }Ok(())};
 fs::write(&ready,b"").map_err(|e|e.to_string())?;
 let result=walk(p,plan,width,height,&mut job,|index,_,rgba,_|{
  if abort.exists(){return Err("native encoder aborted".into())}
  if index>0{wait(&path.join(format!("frame-{:06}.rgba",index-1)))?;}
  let pending=path.join("frame.partial");let dest=path.join(format!("frame-{index:06}.rgba"));
  {use std::io::Write;let mut f=fs::OpenOptions::new().write(true).create_new(true).open(&pending).map_err(|e|e.to_string())?;f.write_all(rgba).map_err(|e|e.to_string())?;}
  if abort.exists(){return Err("native encoder aborted".into())}
  fs::rename(&pending,&dest).map_err(|e|e.to_string())?;Ok(())
 });
 if result.is_err(){let _=fs::write(&abort,b"");let _=fs::remove_file(path.join("frame.partial"));}
 result.map(|_|count)
}
pub fn export(p:&Project,path:&Path,start:i64,duration:i64,fps:u32,width:u32,height:u32,control:Option<&str>)->Result<usize,String>{
 if path.file_name().is_none()||path.symlink_metadata().is_ok(){return Err("output directory already exists or invalid".into())}
 let mut job=Job::open(path,control)?;let plan=prepare(p,start,duration,fps,width,height,&job)?;
 let parent=path.parent().ok_or("missing output parent")?;
 let stem=path.file_name().ok_or("missing output name")?.to_string_lossy();
 let stage=parent.join(format!(".{stem}.partial"));
 fs::create_dir(&stage).map_err(|e|e.to_string())?;let mut stage=Staging{path:stage,committed:false};
 let mut manifest=Manifest{schema:1,width,height,fps,tick_rate:p.tick_rate,start,duration,adapter:String::new(),frames:Vec::with_capacity(plan.len())};
 let adapter=walk(p,plan,width,height,&mut job,|index,tick,pixels,changed|{
  let name=format!("frame-{index:06}.png");let file=stage.path.join(&name);
  if !changed{let old=format!("frame-{:06}.png",index-1);fs::copy(stage.path.join(old),&file).map_err(|e|e.to_string())?;}
  else{image::save_buffer_with_format(&file,pixels,width,height,image::ColorType::Rgba8,image::ImageFormat::Png).map_err(|e|e.to_string())?;}
  manifest.frames.push(Frame{file:name,tick});Ok(())
 })?;manifest.adapter=adapter;
 let data=serde_json::to_vec_pretty(&manifest).map_err(|e|e.to_string())?;
 fs::write(stage.path.join("sequence.json"),data).map_err(|e|e.to_string())?;
 job.check()?;if path.symlink_metadata().is_ok(){return Err("sequence output appeared during export".into())}
 fs::rename(&stage.path,path).map_err(|e|e.to_string())?;stage.committed=true;
 Ok(manifest.frames.len())
}
#[cfg(test)]mod tests{use super::*;
 #[test]fn rational_ticks_and_bounds(){let t:Vec<_>=ticks(1000,100,1001,30).unwrap().iter().collect();assert_eq!(t.len(),31);assert_eq!(&t[..4],&[100,133,166,200]);assert_eq!(t[30],1100);assert_eq!(ticks(1000,0,30000,60).unwrap().len(),1800);assert_eq!(ticks(1000,0,30001,60).unwrap().len(),1801);assert_eq!(ticks(1000,0,60000,30).unwrap().len(),1800);assert_eq!(ticks(1000,0,75000,24).unwrap().len(),1800);assert_eq!(ticks(1000,0,134,25).unwrap().iter().collect::<Vec<_>>(),vec![0,40,80,120]);assert!(ticks(1000,0,10,23).is_err());assert!(ticks(1000,0,10,0).is_err());assert!(ticks(10,0,100,30).is_err());assert!(ticks(1000,MAX_TIME,1,30).is_err());}
 #[test]fn reject_empty_and_legacy_without_creating_files(){let mut p=Project::default();let dest=PathBuf::from("unused-sequence-test-output");assert!(export(&p,&dest,0,100,30,16,16,None).is_err());p.read_only=true;assert!(export(&p,&dest,0,100,30,16,16,None).is_err());}
 #[test]fn cancellation_at_frame_boundary_without_gpu(){
  let root=std::env::temp_dir().join(format!("avs-walk-{}-{}",std::process::id(),SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));fs::create_dir(&root).unwrap();
  let control=root.join(".export-job-walk");fs::create_dir(&control).unwrap();let mut job=Job::open(&root.join("movie"),control.to_str()).unwrap();
  let plan=Plan{times:Ticks{rate:1000,start:0,fps:30,count:3},fps:30,stamps:HashMap::new()};let mut seen=0;
  let result=walk(&Project::default(),plan,4,4,&mut job,|index,_,pixels,changed|{assert_eq!(index,0);assert!(changed);assert!(pixels.chunks_exact(4).all(|p|p==[0,0,0,255]));seen+=1;fs::write(control.join("cancel"),b"").unwrap();Ok(())});
  assert_eq!(result.unwrap_err(),"export cancelled");assert_eq!(seen,1);assert_eq!(fs::read_to_string(control.join("progress.txt")).unwrap(),"1 3\n");drop(job);fs::remove_dir_all(root).unwrap();
 }

}
