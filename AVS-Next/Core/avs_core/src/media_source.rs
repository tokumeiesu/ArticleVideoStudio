//! OBS-inspired file source, represented only by the existing asset, lane and placement.
//! No device capture, encoder, broadcast session or second scene graph is implied.
use super::*;
use std::path::Path;

pub(crate) fn duration_ticks(frames:usize,rate:u32,tick_rate:i64)->R<i64>{
    require(frames>0&&rate>0&&(1..=1_000_000).contains(&tick_rate),"invalid media duration")?;
    let ticks=(frames as u128*tick_rate as u128).div_ceil(rate as u128);
    require(ticks<=MAX_TIME as u128,"media duration exceeds timeline")?;Ok(ticks as i64)
}
// The import worker, compatibility check and GUI registration share one
// process-local validation receipt. Never store a live decoder in this cache.
use std::{collections::VecDeque,sync::{Mutex,OnceLock},time::SystemTime};
type ProbeStamp=(String,u64,SystemTime);
static VIDEO_PROBES:OnceLock<Mutex<VecDeque<ProbeStamp>>>=OnceLock::new();
fn probe_receipt(stamp:&ProbeStamp,insert:bool)->bool{
 let Ok(mut receipts)=VIDEO_PROBES.get_or_init(||Mutex::new(VecDeque::new())).lock()else{return false};
 if let Some(i)=receipts.iter().position(|p|p==stamp){let entry=receipts.remove(i).unwrap();receipts.push_back(entry);return true}
 if insert{receipts.retain(|p|p.0!=stamp.0);while receipts.len()>=32{receipts.pop_front();}receipts.push_back(stamp.clone());}false
}
/// Validate a supported file and derive source duration using the common decoders.
pub(crate) fn probe(path:&str,tick_rate:i64)->R<(&'static str,i64,Value)>{
    require(!path.is_empty()&&path.len()<=32768,"invalid media source path")?;
    let file=Path::new(path);let ext=file.extension().and_then(|v|v.to_str()).unwrap_or("").to_ascii_lowercase();
    let meta=std::fs::metadata(file).map_err(|e|e.to_string())?;
    require(meta.is_file()&&meta.len()>0,"media source requires a regular file")?;
    match ext.as_str(){
        "avi"|"avv"|"avd"=>{let v=video::AviSource::open(path)?;if v.is_direct(){
            // Always re-open and verify the descriptor and its linked original.
            // Only expensive first-frame decode can be reused for an unchanged stamp.
            let receipt=(path.to_owned(),meta.len(),meta.modified().map_err(|e|e.to_string())?);
            v.verify_original()?;
            if !probe_receipt(&receipt,false){v.rgba(path,0)?;v.suspend_direct();v.verify_original()?;let after=std::fs::metadata(file).map_err(|e|e.to_string())?;require(after.len()==receipt.1&&after.modified().map_err(|e|e.to_string())?==receipt.2,"video descriptor changed during validation")?;probe_receipt(&receipt,true);}
        }else{for i in [0,v.frame_count()-1]{v.rgba(path,i)?;}}Ok(("video",{let ticks=v.duration_ticks(tick_rate as u64);require(ticks>0&&ticks<=MAX_TIME as u128,"media duration exceeds timeline")?;ticks as i64},v.metadata()))},
        "wav"|"opus"|"ogg"=>{let (duration,meta)=wave::media_info(file,tick_rate)?;Ok(("audio",duration,meta))},
        "png"=>{let _=raster::validate_png(path)?;Ok(("image",tick_rate*5,Value::Null))},
        _=>Err("media source currently accepts AVS AVI/AVV/AVD, WAV, Ogg Opus and PNG".into()),
    }
}
fn check_placement(p:&Project,name:&str,start:i64,duration:i64)->R<()> {
    require(valid_name(name),"invalid media source name")?;
    require((0..MAX_TIME).contains(&start)&&p.lanes.len()<256&&p.nodes.len()<MAX_ITEMS,"media source exceeds project bounds")?;
    require(start.checked_add(duration).is_some_and(|end|end<=MAX_TIME),"media source exceeds timeline")
}
/// A source is a normal placement on a normal lane with loop enabled, not a parallel graph.
fn place(p:&mut Project,asset:String,name:String,start:i64,duration:i64,loop_enabled:bool)->R<String>{
    check_placement(p,&name,start,duration)?;
    let lane=p.id("lane")?;let id=p.id("placement")?;
    p.lanes.insert(0,Lane{id:lane.clone(),name:name.clone(),gain:1.,muted:false,pan:0.,solo:false,loop_enabled,locked:false,legacy:Value::Null});
    p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name,parent:None,lane,start,duration,source_in:0,asset:Some(asset),locked:false,visible:true,legacy:json!({"next_media_source":true})});
    Ok(id)
}
/// Mutates only the Engine's candidate; commit validates it and records one undo entry.
pub(super) fn add(p:&mut Project,name:String,path:String,start:i64,loop_enabled:bool)->R<String>{
    require(p.assets.len()<MAX_ITEMS,"media source exceeds asset bounds")?;
    check_placement(p,&name,start,1)?;
    let (kind,duration,legacy)=probe(&path,p.tick_rate)?;
    check_placement(p,&name,start,duration)?;
    let asset=p.id("asset")?;
    p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:kind.into(),path,legacy});
    place(p,asset,name,start,duration,loop_enabled)
}
/// Persist only source intent. The runtime registry is never serialized or auto-started.
pub(super) fn add_capture(p:&mut Project,name:String,source_id:String,start:i64)->R<String>{
    require(live_capture::valid_id(&source_id)&&p.assets.len()<MAX_ITEMS,"invalid capture source")?;
    let path=format!("{}{source_id}",live_capture::PREFIX);
    require(!p.assets.iter().any(|a|a.path==path),"duplicate capture source")?;
    let duration=p.tick_rate*5;check_placement(p,&name,start,duration)?;
    let asset=p.id("asset")?;
    p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"image".into(),path,legacy:json!({"live_capture_v1":"display","width":live_capture::WIDTH,"height":live_capture::HEIGHT})});
    place(p,asset,name,start,duration,true)
}
/// Recorded SMF: validate first, then register asset and ordinary lane in one journal entry.
pub(super) fn add_midi_recording(p:&mut Project,name:String,path:String,start:i64)->R<String>{
    require(p.assets.len()<MAX_ITEMS&&Path::new(&path).is_absolute()&&Path::new(&path).extension().and_then(|x|x.to_str())==Some("mid"),"managed MIDI recording required")?;
    let score=midi::Score::read(&path)?;
    require(!score.notes.is_empty()&&score.seconds(score.end())<=121.,"empty or overlong MIDI recording")?;
    let duration=score.duration(p.tick_rate);check_placement(p,&name,start,duration)?;
    let asset=p.id("asset")?;let mut legacy=score.metadata();legacy["daw_midi_recording"]=json!(true);
    p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"midi".into(),path,legacy});
    let id=place(p,asset,name,start,duration,false)?;
    p.nodes.iter_mut().find(|n|n.id==id).unwrap().legacy=json!({"daw_midi_recording":true});Ok(id)
}
/// Reuse an existing pool asset without copying bytes or replacing its provenance.
pub(super) fn add_from_pool(p:&mut Project,asset:&str,start:i64)->R<String>{
    let a=p.assets.iter().find(|a|a.id==asset).ok_or("missing pool asset")?;
    check_placement(p,&a.name,start,1)?;
    let (kind,duration,_)=probe(&a.path,p.tick_rate)?;
    require(kind==a.kind.as_str(),"pool asset kind does not match media")?;
    let name=a.name.clone();
    place(p,asset.to_owned(),name,start,duration,true)
}
/// Order the existing ordinary lanes, not a parallel source list. Lower index is front.
pub(super) fn reorder_lane(p:&mut Project,id:&str,delta:i32)->R<()> {
    require(matches!(delta,-1|1),"lane reorder requires one step")?;
    let from=p.lanes.iter().position(|l|l.id==id).ok_or("missing lane")?;
    let to=from as i64+i64::from(delta);
    require(to>=0&&to<p.lanes.len() as i64,"lane reorder outside timeline")?;
    let to=to as usize;
    require(!p.lanes[from].locked&&!p.lanes[to].locked,"locked lane")?;
    p.lanes.swap(from,to);Ok(())
}
#[cfg(test)]mod tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn overdub_recording_distinct_cursor_and_start(){
  let mut e=Engine::default();let rev=e.revision;
  let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/tone4801.opus");
  call(&mut e,json!({"op":"seek","tick":800})).unwrap();let before=e.project.clone();
  let cmd=|tick,r|json!({"op":"publish_daw_recording","name":"Overdub","path":path,"start":240,"expected_revision":r,"expected_tick":tick});
  assert!(call(&mut e,cmd(799,rev)).is_err());assert!(call(&mut e,cmd(800,rev+1)).is_err());
  assert!(call(&mut e,json!({"op":"publish_daw_recording","name":"Old","path":path,"start":240,"expected_revision":rev})).is_err());
  assert_eq!(e.project,before);assert_eq!(e.tick,800);
  call(&mut e,cmd(800,rev)).unwrap();assert_eq!(e.project.nodes[0].start,240);assert_eq!(e.tick,800);assert_eq!(e.project.assets[0].kind,"audio");
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.assets,before.assets);
 }
 #[test]fn overdub_midi_distinct_cursor_and_start(){
  let mut e=Engine::default();let rev=e.revision;
  let tmp=std::env::temp_dir().join(format!("avs-midi-overdub-{}.mid",std::process::id()));let path=tmp.to_str().unwrap();let _=std::fs::remove_file(path);
  let mut score=midi::Score::empty(120.);score.notes.push(midi::Note{id:1,track:0,channel:0,pitch:60,velocity:100,start:0,length:480,lyric:String::new()});score.write_new(path).unwrap();
  call(&mut e,json!({"op":"seek","tick":800})).unwrap();let before=e.project.clone();
  let cmd=|tick,r|json!({"op":"publish_daw_midi_recording","name":"Overdub MIDI","path":path,"start":240,"expected_revision":r,"expected_tick":tick});
  assert!(call(&mut e,cmd(799,rev)).is_err());assert!(call(&mut e,cmd(800,rev+1)).is_err());
  assert!(call(&mut e,json!({"op":"publish_daw_midi_recording","name":"Old","path":path,"start":240,"expected_revision":rev})).is_err());
  assert_eq!(e.project,before);assert_eq!(e.tick,800);
  call(&mut e,cmd(800,rev)).unwrap();let after=e.project.clone();assert_eq!(after.nodes[0].start,240);assert_eq!(e.tick,800);assert_eq!(after.assets[0].kind,"midi");
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.assets,before.assets);
  call(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,after);std::fs::remove_file(path).unwrap();
 }
 #[test]fn recorded_midi_atomic_undo(){
  let mut e=Engine::default();let before=e.project.clone();let rev=e.revision;
  let path=std::env::temp_dir().join(format!("avs-midi-recording-{}.mid",std::process::id()));let path=path.to_str().unwrap();let _=std::fs::remove_file(path);
  let mut score=midi::Score::empty(120.);score.notes.push(midi::Note{id:1,track:0,channel:0,pitch:60,velocity:100,start:0,length:480,lyric:String::new()});score.write_new(path).unwrap();
  let cmd=|r|json!({"op":"publish_daw_midi_recording","name":"Take","path":path,"start":0,"expected_revision":r});
  assert!(call(&mut e,cmd(rev+1)).is_err());assert_eq!(e.project,before);
  call(&mut e,cmd(rev)).unwrap();let after=e.project.clone();assert_eq!(after.assets[0].kind,"midi");assert_eq!(after.nodes[0].legacy["daw_midi_recording"],true);assert!(!after.lanes[0].loop_enabled);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.assets,before.assets);
  call(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,after);std::fs::remove_file(path).unwrap();
 }
 #[test]fn media_source_atomic_loop_preview_history(){
  let mut e=Engine::default();let before=e.project.clone();let rev=e.revision;
  let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");
  for (path,start,r) in [("missing.avi",0,rev),(path,MAX_TIME,rev),(path,0,rev+1)]{
   assert!(call(&mut e,json!({"op":"add_media_source","name":"Movie","path":path,"start":start,"loop_enabled":true,"expected_revision":r})).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  }
  call(&mut e,json!({"op":"add_media_source","name":"Movie","path":path,"start":10,"loop_enabled":true,"expected_revision":rev})).unwrap();
  let added=e.project.clone();let n=&added.nodes[0];let id=n.id.clone();let lane=n.lane.clone();assert_eq!(e.selection,vec![id.clone()]);assert_eq!(added.lanes[0].id,lane);assert!(added.lanes[0].loop_enabled);assert_eq!(n.legacy["next_media_source"],true);
  assert_eq!(preview::plan(&added,10+n.duration)[0].source_time,Some([0,1000]));
  call(&mut e,json!({"op":"undo"})).unwrap();let mut expected=before;expected.next_id=added.next_id;assert_eq!(e.project,expected);
  call(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,added);
  let r=e.revision;call(&mut e,json!({"op":"reorder_lane","id":lane,"delta":1,"expected_revision":r})).unwrap();assert_eq!(e.project.lanes[1].id,lane);assert_eq!(e.project.nodes,added.nodes);
  let ordered=e.project.clone();let r=e.revision;assert!(call(&mut e,json!({"op":"reorder_lane","id":lane,"delta":1,"expected_revision":r})).is_err());assert_eq!(e.project,ordered);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,added);
  let r=e.revision;call(&mut e,json!({"op":"set_node_visibility","id":id,"visible":false,"expected_revision":r})).unwrap();assert!(preview::plan(&e.project,10).is_empty());
  let saved=serde_json::to_value(&e.project).unwrap();let old=e.project.clone();call(&mut e,json!({"op":"load","project":saved})).unwrap();assert_eq!(e.project,old);
 }
 #[test]fn reordering_updates_real_preview_stack_and_rejects_locked_neighbor(){
  let mut e=Engine::default();let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");
  for name in ["Back","Front"]{let r=e.revision;call(&mut e,json!({"op":"add_media_source","name":name,"path":path,"start":0,"loop_enabled":true,"expected_revision":r})).unwrap();}
  assert_eq!(preview::plan(&e.project,0).iter().map(|v|v.name).collect::<Vec<_>>(),vec!["Back","Front"]);
  let lane=e.project.lanes[0].id.clone();let r=e.revision;call(&mut e,json!({"op":"reorder_lane","id":lane,"delta":1,"expected_revision":r})).unwrap();
  assert_eq!(preview::plan(&e.project,0).iter().map(|v|v.name).collect::<Vec<_>>(),vec!["Front","Back"]);
  let r=e.revision;let before=e.project.clone();assert!(call(&mut e,json!({"op":"reorder_lane","id":lane,"delta":-1,"expected_revision":r-1})).is_err());assert_eq!(e.project,before);
  e.project.lanes[0].locked=true;let before=e.project.clone();assert!(call(&mut e,json!({"op":"reorder_lane","id":lane,"delta":-1,"expected_revision":r})).is_err());assert_eq!(e.project,before);
 }
 #[test]fn pool_source_reuses_asset_and_one_undo_preserves_metadata(){
  let mut e=Engine::default();let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");
  call(&mut e,json!({"op":"add_asset","name":"Pool movie","kind":"video","path":path})).unwrap();
  let asset=e.project.assets[0].id.clone();e.project.assets[0].legacy["Description"]=json!("keep provenance");
  let before=e.project.clone();let rev=e.revision;
  for (id,r,t) in [("missing",rev,0),(asset.as_str(),rev-1,0),(asset.as_str(),rev,1)]{
   assert!(call(&mut e,json!({"op":"add_pool_media_source","asset":id,"start":t,"expected_revision":r,"expected_tick":t})).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  }
  call(&mut e,json!({"op":"add_pool_media_source","asset":asset,"start":0,"expected_revision":rev,"expected_tick":0})).unwrap();
  let after=e.project.clone();assert_eq!(after.assets,before.assets);assert_eq!(after.nodes.len(),1);assert_eq!(after.nodes[0].asset.as_deref(),Some(asset.as_str()));assert!(after.lanes[0].loop_enabled);assert_eq!(e.selection,vec![after.nodes[0].id.clone()]);
  assert_eq!(preview::plan(&after,after.nodes[0].duration).len(),1);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.assets,before.assets);assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.lanes,before.lanes);
  call(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,after);
  let id=after.nodes[0].id.clone();call(&mut e,json!({"op":"delete","ids":[id]})).unwrap();assert_eq!(e.project.assets,before.assets);assert_eq!(e.project.lanes,after.lanes);
 }
 #[test]fn media_duration_uses_actual_opus_sample_count(){
  let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/tone4801.opus");
  let mut e=Engine::default();let r=e.revision;call(&mut e,json!({"op":"add_media_source","name":"Tone","path":path,"start":0,"loop_enabled":false,"expected_revision":r})).unwrap();
  assert_eq!(e.project.nodes[0].duration,101);assert_eq!(e.project.assets[0].kind,"audio");
  assert_eq!(duration_ticks(1,48000,1000).unwrap(),1);assert!(duration_ticks(0,48000,1000).is_err());
  assert!(duration_ticks(usize::MAX,1,1_000_000).is_err());
 }
}

#[cfg(test)]mod compat_media_tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn normalized_avi_and_silent_probe(){
  let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/normalized-media.avi");
  let (kind,duration,meta)=probe(path,1000).unwrap();assert_eq!(kind,"video");assert_eq!(duration,1367);assert_eq!(meta["frame_count"],41);assert_eq!(meta["has_audio"],true);
  let v=video::AviSource::open(path).unwrap();assert!(v.pcm(path,64*1024*1024).unwrap().len()>48000*4);assert_ne!(v.jpeg(path,0).unwrap(),v.jpeg(path,20).unwrap());
  let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/normalized-silent.avi");let (_,duration,meta)=probe(path,1000).unwrap();assert_eq!(duration,1000);assert_eq!(meta["has_audio"],false);assert!(video::AviSource::open(path).unwrap().pcm(path,0).unwrap().is_empty());
 }
 #[test]fn repair_keeps_placement_and_undo(){
  let mut e=Engine::default();let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/normalized-media.avi");
  call(&mut e,json!({"op":"add_asset","name":"Old MP4","kind":"video","path":"old.mp4"})).unwrap();let asset=e.project.assets[0].id.clone();let lane=e.project.lanes[0].id.clone();
  call(&mut e,json!({"op":"place","asset":asset,"parent":null,"lane":lane,"start":100,"duration":500})).unwrap();let rev=e.revision;let before=e.project.clone();
  assert!(call(&mut e,json!({"op":"repair_playable_media","id":asset,"old_path":"wrong.mp4","path":path,"expected_revision":rev})).is_err());assert_eq!(e.project,before);
  call(&mut e,json!({"op":"repair_playable_media","id":asset,"old_path":"old.mp4","path":path,"expected_revision":rev})).unwrap();assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.assets[0].id,before.assets[0].id);assert_eq!(e.project.assets[0].legacy["media_original_path"],"old.mp4");assert_eq!(preview::plan(&e.project,100)[0].source_time,Some([0,1000]));
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.assets,before.assets);assert_eq!(e.project.nodes,before.nodes);
  let rev=e.revision;assert!(call(&mut e,json!({"op":"add_playable_media","name":"bad","kind":"video","path":"broken.mp4","original_path":"broken.mp4","expected_revision":rev})).is_err());
 }
}

#[cfg(test)]mod live_capture_placement_tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn source_intent_is_an_ordinary_loop_placement(){
  let mut e=Engine::default();let rev=e.revision;let before=e.project.clone();let id="abcdef0123456789abcdef0123456789";
  let cmd=|r,start|json!({"op":"add_capture_source","name":"Screen","source_id":id,"start":start,"expected_revision":r});
  assert!(call(&mut e,cmd(rev+1,0)).is_err());assert!(call(&mut e,cmd(rev,1)).is_err());assert_eq!(e.project,before);
  call(&mut e,cmd(rev,0)).unwrap();let a=&e.project.assets[0];assert_eq!(a.path,format!("avs-live://{id}"));assert!(e.project.lanes[0].loop_enabled);assert_eq!(e.project.nodes[0].asset.as_deref(),Some(a.id.as_str()));assert!(live_capture::snapshot(&a.path).is_none());
  let plan=preview::plan(&e.project,0);assert_eq!(plan[0].source_size,Some([768,432]));assert_eq!(plan[0].source_time,None);
  let saved:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();saved.validate().unwrap();assert!(live_capture::snapshot(&saved.assets[0].path).is_none());
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.assets,before.assets);assert_eq!(e.project.nodes,before.nodes);
 }
}

#[cfg(test)]mod probe431_tests{use super::*;
 #[test]fn receipt_never_matches_changed_descriptor(){let stamp=(format!("receipt-test-{:?}",SystemTime::now()),123,SystemTime::now());assert!(!probe_receipt(&stamp,false));probe_receipt(&stamp,true);assert!(probe_receipt(&stamp,false));let changed=(stamp.0.clone(),124,stamp.2);assert!(!probe_receipt(&changed,false));}
}
