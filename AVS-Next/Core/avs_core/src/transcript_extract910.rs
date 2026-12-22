
//! Place an independent reference to a confirmed transcript cue; never render or rewrite source files.
use super::*;
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Receipt910 {
 start:i64,duration:i64,source_in:i64,source_end:i64,
 speed_start:f64,speed_end:f64,lane:String,lane_name:String,
}
struct Checked { receipt:Receipt910, alias:Node, gain:f32, pan:f32 }

fn check(p:&Project,id:&str,cue_id:&str)->R<Checked>{
 let (cue_start,duration)=transcript_highlights909::cue_timing909(p,id,cue_id)?;
 p.time_movable(id)?;
 let old=p.node(id)?;
 let lane=p.lanes.iter().find(|l|l.id==old.lane).ok_or("highlight source lane is missing")?;
 require(p.lanes.len()<256&&p.nodes.len()<MAX_ITEMS,"highlight needs room for one new lane and clip")?;
 require(!lane.muted&&!p.lanes.iter().any(|l|l.solo)&&!p.daw_bus.routes.contains_key(&lane.id)
   &&!p.daw_saved_fx.iter().any(|fx|fx.bus.is_none()&&(fx.lane.is_none()||fx.lane.as_deref()==Some(lane.id.as_str()))),
   "highlight requires an audible lane without solo, custom routing or saved lane/master effects")?;
 let asset=p.assets.iter().find(|a|Some(&a.id)==old.asset.as_ref()).ok_or("highlight source asset is missing")?;
 require(!old.folder()&&!live_capture::is_live(&asset.path)&&asset.legacy["separated_video_audio"].as_bool()!=Some(true)
   &&old.transform==visual::Transform::default()&&old.transform_keys.is_empty()
   &&(old.legacy.is_null()||old.legacy.as_object().is_some_and(|m|m.keys().all(|k|k=="media430"||k==digest_export917::KEY)))
   &&clip_media430::fades(old)==(0,0)&&!clip_media430::preserve_pitch(old),
   "highlight requires ordinary media without transforms, fades, separate audio or pitch processing")?;
 let speeds=clip_media430::speed(old);
 require(speeds.0==speeds.1,"highlight does not support variable playback speed")?;
 let cue_end=cue_start.checked_add(duration).ok_or("highlight cue time overflow")?;
 require(old.start<=cue_start&&cue_start<cue_end&&cue_end<=old.end()?,"highlight cue is outside the selected clip")?;
 let source=|tick:i64|->R<i64>{
  let offset=(tick-old.start) as f64*speeds.0;
  require(offset.is_finite()&&offset>=0.&&offset.fract()==0.,"highlight media boundary is not an exact source tick")?;
  old.source_in.checked_add(offset as i64).ok_or("highlight source time overflow".into())
 };
 let source_in=source(cue_start)?;let source_end=source(cue_end)?;
 require(source_end>source_in,"highlight source duration is invalid")?;
 // Media extent, when provided by the playable-media probe, is authoritative.
 if let Some(extent)=clip_media430::source_extent(asset,p.tick_rate){
  require(source_end<=extent,"highlight exceeds the original media duration")?;
 }
 let start=p.nodes.iter().filter(|n|n.parent.is_none()).try_fold(0i64,|tail,n|n.end().map(|end|tail.max(end)))?;
 require(start.checked_add(duration).is_some_and(|end|end<=MAX_TIME),"not enough timeline space for highlight")?;
 let lane_name=unique_lane_name910(p,"見どころ")?;
 let mut alias=old.clone();
 if let Some(m)=alias.legacy.as_object_mut(){m.remove(digest_export917::KEY);}
 clip_media430::segment(&mut alias,old,cue_start,cue_end)?;
 require(alias.source_in==source_in,"highlight segment would change the source time")?;
 alias.start=start;
 Ok(Checked{receipt:Receipt910{start,duration,source_in,source_end,speed_start:speeds.0,speed_end:speeds.1,lane:"new".into(),lane_name},alias,gain:lane.gain,pan:lane.pan})
}


pub(super) fn unique_lane_name910(p:&Project,caption:&str)->R<String>{
 if p.lanes.iter().any(|l|l.name==caption){
  (2..=257).map(|i|format!("{caption} {i}")).find(|name|p.lanes.iter().all(|l|l.name!=*name))
   .ok_or("no unique highlight lane name".into())
 }else{Ok(caption.to_owned())}
}

pub(super) fn preview(p:&Project,id:&str,cue_id:&str)->R<Receipt910>{Ok(check(p,id,cue_id)?.receipt)}

pub(super) fn apply(p:&mut Project,id:&str,cue_id:&str,expected:Receipt910)->R<String>{
 let Checked{receipt,mut alias,gain,pan}=check(p,id,cue_id)?;
 require(receipt==expected,"highlight destination or source changed; review the preview again")?;
 confirm_unrelated910(p)?;
 let lane=p.id("lane")?;alias.id=p.id("placement")?;alias.lane=lane.clone();
 let id=alias.id.clone();
 p.lanes.push(Lane{id:lane,name:receipt.lane_name,gain,muted:false,pan,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});
 p.nodes.push(alias);
 Ok(id)
}



fn confirm_unrelated910(p:&Project)->R<()>{
 // Engine commit performs these same normalizations. Don't allow a side effect
 // on an unrelated object/linked subtitle as part of a highlight publication.
 let mut probe=p.clone();
 subtitle_link439::refresh(&mut probe);
 scene_pose::detach_invalid(&mut probe);
 daw_saved_instruments::prune(&mut probe);
 require(&probe==p,"other timeline metadata needs review before extracting a highlight")
}


#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ClipReceipt911{
 pub(super) cue_id:String,pub(super) start:i64,pub(super) duration:i64,source_in:i64,source_end:i64,speed_start:f64,speed_end:f64,
}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct BatchReceipt911{
 pub(super) start:i64,pub(super) duration:i64,lane:String,lane_name:String,pub(super) clips:Vec<ClipReceipt911>,
}
struct BatchCheck911{receipt:BatchReceipt911,aliases:Vec<Node>,gain:f32,pan:f32}

fn check_batch911(p:&Project,id:&str,cue_ids:&[String])->R<BatchCheck911>{
 require((1..=3).contains(&cue_ids.len()),"select one to three highlight candidates")?;
 let mut seen=HashSet::new();
 require(cue_ids.iter().all(|c|c.len()==37&&seen.insert(c.as_str())),"invalid or duplicate highlight cue receipt")?;
 require(p.nodes.len().checked_add(cue_ids.len()).is_some_and(|n|n<=MAX_ITEMS),"highlight batch clip limit")?;
 let first=check(p,id,&cue_ids[0])?;
 let start=first.receipt.start;
 let gain=first.gain;let pan=first.pan;
 let lane_name=unique_lane_name910(p,"見どころダイジェスト")?;
 let mut cursor=start;
 let mut clips=Vec::with_capacity(cue_ids.len());
 let mut aliases=Vec::with_capacity(cue_ids.len());
 // Keep the user-approved order; later source cues may intentionally come first.
 let ordered=std::iter::once(Ok(first)).chain(cue_ids[1..].iter().map(|cue|check(p,id,cue)));
 for (cue,checked) in cue_ids.iter().zip(ordered){
  let Checked{receipt,mut alias,..}=checked?;
  alias.start=cursor;
  clips.push(ClipReceipt911{cue_id:cue.clone(),start:cursor,duration:receipt.duration,source_in:receipt.source_in,source_end:receipt.source_end,
    speed_start:receipt.speed_start,speed_end:receipt.speed_end});
  cursor=cursor.checked_add(receipt.duration).filter(|&end|end<=MAX_TIME).ok_or("not enough timeline space for highlight batch")?;
  aliases.push(alias);
 }
 let mut by_source:Vec<_>=clips.iter().map(|r|(r.source_in,r.source_end)).collect();
 by_source.sort_unstable();
 require(by_source.windows(2).all(|w|w[0].1<=w[1].0),"highlight source intervals overlap")?;
 Ok(BatchCheck911{receipt:BatchReceipt911{start,duration:cursor-start,lane:"new".into(),lane_name,clips},aliases,gain,pan})
}

pub(super) fn preview_batch911(p:&Project,id:&str,cue_ids:&[String])->R<BatchReceipt911>{Ok(check_batch911(p,id,cue_ids)?.receipt)}
pub(super) fn shift_batch913(plan:&mut BatchReceipt911,shift:i64)->R<()>{
 require(shift>=0,"negative opening narration duration")?;
 plan.start=plan.start.checked_add(shift).ok_or("opening narration shifts digest outside timeline")?;
 require(plan.start.checked_add(plan.duration).is_some_and(|end|end<=MAX_TIME),"opening narration shifts digest outside timeline")?;
 for clip in &mut plan.clips{clip.start=clip.start.checked_add(shift).ok_or("shifted digest clip time overflow")?;}
 Ok(())
}

pub(super) fn apply_batch911(p:&mut Project,id:&str,cue_ids:&[String],expected:BatchReceipt911)->R<Vec<String>>{
 apply_batch_shifted913(p,id,cue_ids,expected,0)
}
pub(super) fn apply_batch_shifted913(p:&mut Project,id:&str,cue_ids:&[String],expected:BatchReceipt911,shift:i64)->R<Vec<String>>{
 let BatchCheck911{receipt,mut aliases,gain,pan}=check_batch911(p,id,cue_ids)?;
 require(receipt==expected,"highlight batch destination, source or order changed; review the preview again")?;
 let mut placed=receipt.clone();shift_batch913(&mut placed,shift)?;
 confirm_unrelated910(p)?;
 // All clips were checked above on one original project. Allocate a single lane only
 // after validating the complete ordered receipt, then publish the aliases together.
 let lane=p.id("lane")?;
 let mut ids=Vec::with_capacity(aliases.len());
 for (alias,row) in aliases.iter_mut().zip(placed.clips){
  alias.start=row.start;
  alias.id=p.id("placement")?;
  alias.lane=lane.clone();
  ids.push(alias.id.clone());
 }
 p.lanes.push(Lane{id:lane,name:receipt.lane_name,gain,muted:false,pan,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});
 p.nodes.extend(aliases);
 Ok(ids)
}



#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Item920{pub(super) id:String,cue_id:String}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub(super) struct Row920{pub(super) id:String,pub(super) cue_id:String,pub(super) start:i64,pub(super) duration:i64,source_in:i64,source_end:i64,speed_start:f64,speed_end:f64}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Receipt920{start:i64,duration:i64,end:i64,lane:String,lane_name:String,pub(super) clips:Vec<Row920>}
#[derive(Serialize)]
pub(super) struct Source920{id:String,name:String,cues:Vec<transcript_highlights909::Quote>,total:usize}
#[derive(Serialize)]
pub(super) struct Sources920{sources:Vec<Source920>}

fn scope920(p:&Project,ids:&HashSet<&str>,selection:&[String])->R<(f32,f32)>{
 let selected:HashSet<&str>=selection.iter().map(String::as_str).collect();
 require(!p.read_only&&(2..=3).contains(&ids.len())&&selection.len()==selected.len()&&ids==&selected,
    "select exactly the two or three originals included in this digest")?;
 require(p.daw_saved_fx.is_empty()&&p.daw_saved_instruments.is_empty()&&p.daw_bus==daw_bus::Settings::default()
   &&p.lanes.iter().all(|l|!l.solo),"multi-source digest requires no solo, saved effects/instruments or custom audio routes")?;
 let mut mix=None;
 for id in ids{
  let n=p.node(id)?;
  let lane=p.lanes.iter().find(|l|l.id==n.lane).ok_or("missing digest source lane")?;
  let asset=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).ok_or("missing digest source asset")?;
  require(n.parent.is_none()&&n.visible&&!lane.loop_enabled&&!lane.muted&&!daw_lane_fx::read(lane)?.active()
    &&!live_capture::is_live(&asset.path)&&daw_freeze::binding(asset)?.is_none()
    &&lane.legacy.as_object().is_none_or(|m|m.keys().all(|k|k=="daw_lane_fx_v1"))
    &&(lane.legacy.is_object()||lane.legacy.is_null())
    &&matches!(asset.kind.as_str(),"audio"|"video"),"multi-source digest requires visible independent audio/video on ordinary dry lanes")?;
  require(std::fs::metadata(&asset.path).is_ok_and(|m|m.is_file()&&m.len()>0),
   "a selected digest media file is missing, not a regular file or empty")?;
  let set=(lane.gain,lane.pan);
  require(mix.is_none_or(|m|m==set),"the source lanes must use the same gain and pan for a single digest lane")?;
  mix=Some(set);
 }
 mix.ok_or("missing digest source lanes".into())
}
pub(super) fn sources920(p:&Project,ids:&[String],selection:&[String])->R<Sources920>{
 let set:HashSet<_>=ids.iter().map(String::as_str).collect();
 require(ids.len()==set.len(),"duplicate selected source")?;
 scope920(p,&set,selection)?;
 let mut sources=Vec::new();
 for id in ids{
  let seen=transcript_highlights909::plan(p,id)?;
  let cues:Vec<_>=seen.cues.into_iter().filter(|cue|check(p,id,&cue.id).is_ok()).collect();
  require(!cues.is_empty(),"a selected source has no supported saved excerpt")?;
  sources.push(Source920{id:id.clone(),name:p.node(id)?.name.clone(),total:cues.len(),cues});
 }
 Ok(Sources920{sources})
}

fn batch920(p:&Project,items:&[Item920],selection:&[String])->R<(Receipt920,Vec<Node>,f32,f32)>{
 require((2..=3).contains(&items.len()),"choose two or three ordered excerpts")?;
 let mut requested=HashSet::new();
 require(items.iter().all(|v|requested.insert((v.id.as_str(),v.cue_id.as_str()))),"a digest candidate was selected twice")?;
 let ids=items.iter().map(|i|i.id.as_str()).collect();
 let (gain,pan)=scope920(p,&ids,selection)?;
 require(p.nodes.len().checked_add(items.len()).is_some_and(|n|n<=MAX_ITEMS),"highlight batch clip limit")?;
 let start=p.nodes.iter().filter(|n|n.parent.is_none()).try_fold(0i64,|tail,n|n.end().map(|end|tail.max(end)))?;
 let lane_name=unique_lane_name910(p,"\u{898b}\u{3069}\u{3053}\u{308d}\u{30c0}\u{30a4}\u{30b8}\u{30a7}\u{30b9}\u{30c8}")?;
 let mut cursor=start;let mut clips=Vec::new();let mut aliases=Vec::new();
 for item in items{
  let Checked{receipt,mut alias,..}=check(p,&item.id,&item.cue_id)?;
  alias.start=cursor;
  clips.push(Row920{id:item.id.clone(),cue_id:item.cue_id.clone(),start:cursor,duration:receipt.duration,
   source_in:receipt.source_in,source_end:receipt.source_end,speed_start:receipt.speed_start,speed_end:receipt.speed_end});
  cursor=cursor.checked_add(receipt.duration).filter(|&end|end<=MAX_TIME).ok_or("not enough timeline space for multi-source digest")?;
  aliases.push(alias);
 }
 let mut order:Vec<_>=clips.iter().map(|r|(r.id.as_str(),r.source_in,r.source_end)).collect();
 order.sort_unstable();
 require(order.windows(2).all(|w|w[0].0!=w[1].0||w[0].2<=w[1].1),"excerpts of a source clip overlap")?;
 Ok((Receipt920{start,duration:cursor-start,end:cursor,lane:"new".into(),lane_name,clips},aliases,gain,pan))
}
pub(super) fn preview920(p:&Project,items:&[Item920],selection:&[String])->R<Receipt920>{Ok(batch920(p,items,selection)?.0)}
pub(super) fn apply920(p:&mut Project,items:&[Item920],selection:&[String],expected:Receipt920)->R<Vec<String>>{
 let (receipt,mut aliases,gain,pan)=batch920(p,items,selection)?;
 require(receipt==expected,"multi-source digest destination, source or order changed; review again")?;
 confirm_unrelated910(p)?;
 let lane=p.id("lane")?;
 let mut ids=Vec::new();
 for alias in &mut aliases{
  alias.id=p.id("placement")?;alias.lane=lane.clone();ids.push(alias.id.clone());
 }
 p.lanes.push(Lane{id:lane,name:receipt.lane_name,gain,muted:false,pan,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});
 p.nodes.extend(aliases);
 digest_export917::attach(p,&ids,None,&[],&[],&[])?;
 Ok(ids)
}

#[cfg(test)]
mod tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).map_err(|e|e.to_string())?)}

 #[test]fn multi_digest920_atomic_mixed_sources_guards_and_export_receipts(){
  let mut e=Engine::default();
  let add=|e:&mut Engine,path:&str,kind:&str,name:&str,at:i64,duration:i64,rows:Value|->String{
   // Unit test supplies abstract media metadata; Windows FFI exercises the real decoder probe.
   call(e,json!({"op":"add_asset","kind":"audio","name":name,"path":path})).unwrap();
   e.project.assets.last_mut().unwrap().kind=kind.into();
   let asset=e.project.assets.last().unwrap().id.clone();
   let rev=e.revision;
   call(e,json!({"op":"set_media_analysis","id":asset,"path":path,"analysis":{"duration":duration as f64/1000.,"peak":0.2,"silence":[],"model":"saved","segments":rows},"expected_revision":rev})).unwrap();
   call(e,json!({"op":"place","asset":asset,"parent":null,"lane":"lane-1","start":at,"duration":duration})).unwrap();
   e.selection[0].clone()
  };
  let root=std::env::temp_dir().join(format!("avs-digest920-{}",std::process::id()));
  std::fs::create_dir_all(&root).unwrap();
  let file_a=root.join("audio.test");let file_b=root.join("video.test");let parked=root.join("parked.test");
  std::fs::write(&file_a,b"nonempty audio fixture").unwrap();
  std::fs::write(&file_b,b"nonempty video fixture").unwrap();
  let a=add(&mut e,file_a.to_str().unwrap(),"audio","Speech A",1000,12000,json!([{"start":1,"end":5,"text":"A first"},{"start":5,"end":9,"text":"A second"}]));
  let b=add(&mut e,file_b.to_str().unwrap(),"video","Video B",16000,5200,json!([{"start":1,"end":3,"text":"B first"},{"start":3,"end":5,"text":"B second"}]));
  let rev=e.revision;call(&mut e,json!({"op":"trim","id":a,"start":3000,"duration":8000,"expected_revision":rev})).unwrap();
  let rev=e.revision;call(&mut e,json!({"op":"set_clip_media","id":a,"speed_start":2,"speed_end":2,"expected_revision":rev})).unwrap();
  call(&mut e,json!({"op":"select","ids":[a,b]})).unwrap();
  let rev=e.revision;let tick=e.tick;let before=e.project.clone();let undo=e.undo.len();
  let q=call(&mut e,json!({"op":"plan_multi_digest_cues920","ids":[b,a],"expected_revision":rev,"expected_tick":tick})).unwrap();
  assert_eq!(q["sources"][0]["name"],"Video B");assert_eq!(q["sources"][1]["name"],"Speech A");assert_eq!(q["sources"][1]["total"],2);
  let items=json!([{"id":a,"cue_id":q["sources"][1]["cues"][1]["id"]},{"id":b,"cue_id":q["sources"][0]["cues"][0]["id"]},{"id":a,"cue_id":q["sources"][1]["cues"][0]["id"]}]);
  let request=json!({"op":"preview_multi_digest920","items":items,"expected_revision":rev,"expected_tick":tick});
  let plan=call(&mut e,request.clone()).unwrap();
  assert_eq!((&plan["start"],&plan["duration"],&plan["end"]),(&json!(21200),&json!(5500),&json!(26700)));
  assert_eq!(plan["clips"][0]["source_in"],5000);assert_eq!(plan["clips"][0]["source_end"],9000);
  assert_eq!(plan["clips"][1]["source_in"],1000);assert_eq!(plan["clips"][2]["source_in"],2000);
  let mut invalid=request.clone();invalid["items"][2]=invalid["items"][0].clone();
  assert!(call(&mut e,invalid).is_err());
  let mut invalid=request.clone();invalid["items"][1]=invalid["items"][0].clone();invalid["items"].as_array_mut().unwrap().remove(0);
  assert!(call(&mut e,invalid).is_err());
  e.project.lanes[0].legacy=json!({"daw_lane_fx_v1":{"eq":[1,0,0,0,0],"compressor":0,"reverb":0,"bypass":false}});
  assert!(call(&mut e,request).is_err());e.project=before.clone();
  let apply=json!({"op":"apply_multi_digest920","items":items,"expected_plan":plan,"expected_revision":rev,"expected_tick":tick});
  let mut bad=apply.clone();bad["items"].as_array_mut().unwrap().swap(0,1);assert!(call(&mut e,bad).is_err());
  std::fs::rename(&file_b,&parked).unwrap();assert!(call(&mut e,apply.clone()).unwrap_err().contains("missing"));
  std::fs::rename(&parked,&file_b).unwrap();
  assert_eq!(e.project,before);assert_eq!(e.undo.len(),undo);
  let out=call(&mut e,apply.clone()).unwrap();
  let aliases:Vec<String>=serde_json::from_value(out["highlight_clips911"].clone()).unwrap();
  assert!(call(&mut e,apply).is_err());
  assert_eq!(e.undo.len(),undo+1);assert_eq!(e.project.assets,before.assets);
  assert_eq!(&e.project.nodes[..before.nodes.len()],&before.nodes);
  assert_eq!(&e.project.lanes[..before.lanes.len()],&before.lanes);
  assert_eq!(e.project.lanes.len(),before.lanes.len()+1);
  let rev=e.revision;
  let export=call(&mut e,json!({"op":"prepare_digest_export918","id":aliases[0],"expected_revision":rev,"expected_tick":tick})).unwrap();
  assert_eq!(export["plan"]["members"],json!(aliases));assert_eq!(export["project"]["nodes"].as_array().unwrap().len(),3);
  let side=call(&mut e,json!({"op":"prepare_digest_sidecars919","id":aliases[0],"expected_revision":rev,"expected_tick":tick})).unwrap();
  assert_eq!(side["chapters"][1]["tick"],23200);assert_eq!(side["cues"],json!([]));
  assert_eq!(e.project.node(&aliases[1]).unwrap().asset,e.project.node(&b).unwrap().asset);
  let completed=e.project.clone();e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  e.run(Command::Redo).unwrap();assert_eq!(e.project,completed);
  e.run(Command::Load{project:serde_json::from_value(json!(completed)).unwrap()}).unwrap();
  assert_eq!(e.project,completed);
  std::fs::remove_file(file_a).unwrap();std::fs::remove_file(file_b).unwrap();std::fs::remove_dir(root).unwrap();
 }

 #[test] fn transcript_extract910_non_destructive_tail_alias_and_strict_receipt(){
  let mut e=Engine::default();
  call(&mut e,json!({"op":"add_asset","name":"Existing speech","kind":"audio","path":"extract910-qa.wav"})).unwrap();
  let asset=e.project.assets[0].id.clone();let rev=e.revision;
  call(&mut e,json!({"op":"set_media_analysis","id":asset,"path":"extract910-qa.wav","analysis":{"duration":12,"peak":0.2,"silence":[],"model":"saved QA","segments":[{"start":1,"end":5,"text":"前"},{"start":5,"end":9,"text":"見どころ"}]},"expected_revision":rev})).unwrap();
  call(&mut e,json!({"op":"place","asset":asset,"parent":null,"lane":"lane-1","start":1000,"duration":12000})).unwrap();
  let id=e.selection[0].clone();let rev=e.revision;
  call(&mut e,json!({"op":"trim","id":id,"start":3000,"duration":8000,"expected_revision":rev})).unwrap();
  let rev=e.revision;
  call(&mut e,json!({"op":"set_clip_media","id":id,"speed_start":2,"speed_end":2,"fade_in":0,"fade_out":0,"expected_revision":rev})).unwrap();
  call(&mut e,json!({"op":"place","asset":asset,"parent":null,"lane":"lane-1","start":18000,"duration":3000})).unwrap();
  call(&mut e,json!({"op":"select","ids":[id]})).unwrap();
  e.project.lanes[0].gain=0.7;e.project.lanes[0].pan=0.2;
  let rev=e.revision;let tick=e.tick;let before=e.project.clone();
  let base=json!({"id":id,"expected_revision":rev,"expected_tick":tick});
  let mut req=base.clone();req["op"]=json!("plan_transcript_highlights909");
  let plan=call(&mut e,req).unwrap();let cue=plan["cues"][1]["id"].clone();
  let mut preview_req=base.clone();preview_req["op"]=json!("preview_transcript_highlight_extract910");preview_req["cue_id"]=cue.clone();
  let receipt=call(&mut e,preview_req.clone()).unwrap();
  assert_eq!(receipt,json!({"start":21000,"duration":2000,"source_in":5000,"source_end":9000,
    "speed_start":2.,"speed_end":2.,"lane":"new","lane_name":"見どころ"}));
  assert_eq!(e.project,before);
  let mut apply=base;apply["op"]=json!("apply_transcript_highlight_extract910");apply["cue_id"]=cue;apply["expected_plan"]=receipt;
  let mut mismatched=apply.clone();mismatched["expected_plan"]["source_end"]=json!(9001);
  assert!(call(&mut e,mismatched).is_err());
  let mut wrong_lane=apply.clone();wrong_lane["expected_plan"]["lane"]=json!("existing");
  assert!(call(&mut e,wrong_lane).is_err());
  e.project.lanes[0].muted=true;assert!(call(&mut e,preview_req.clone()).is_err());e.project=before.clone();
  e.project.lanes[0].solo=true;assert!(call(&mut e,preview_req.clone()).is_err());e.project=before.clone();
  e.project.nodes[0].legacy["media430"]["preserve_pitch"]=json!(true);
  assert!(call(&mut e,preview_req.clone()).is_err());e.project=before.clone();
  e.project.nodes[0].legacy["media430"]["speed_end"]=json!(2.1);
  assert!(call(&mut e,preview_req).is_err());e.project=before.clone();
  assert_eq!(e.project,before);
  let out=call(&mut e,apply.clone()).unwrap();let alias=out["highlight_clip910"].as_str().unwrap();let n=e.project.node(alias).unwrap();
  assert_eq!((n.start,n.duration,n.source_in,n.asset.as_deref(),clip_media430::speed(n)),(21000,2000,5000,Some(asset.as_str()),(2.,2.)));
  assert_eq!(e.selection,vec![alias.to_owned()]);
  assert_eq!(e.project.nodes[..before.nodes.len()],before.nodes);
  assert_eq!(e.project.lanes[..before.lanes.len()],before.lanes);
  assert_eq!(e.project.assets,before.assets);
  assert_eq!((e.project.lanes[1].gain,e.project.lanes[1].pan),(0.7,0.2));
  assert!(call(&mut e,apply).is_err());
  let saved=e.project.clone();
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  e.run(Command::Redo).unwrap();assert_eq!(e.project,saved);
  e.run(Command::Load{project:serde_json::from_value(serde_json::to_value(&saved).unwrap()).unwrap()}).unwrap();
  assert_eq!(e.project,saved);
 }

 #[test] fn highlight_batch911_ordered_atomic_single_lane_no_source_changes(){
  let mut e=Engine::default();
  call(&mut e,json!({"op":"add_asset","name":"Recorded QA","kind":"audio","path":"batch911-qa.wav"})).unwrap();
  let a=e.project.assets[0].id.clone();let rev=e.revision;
  call(&mut e,json!({"op":"set_media_analysis","id":a,"path":"batch911-qa.wav","analysis":{"duration":12,"peak":0.2,"silence":[],"model":"saved QA","segments":[{"start":1,"end":3,"text":"一"},{"start":3,"end":5,"text":"二"},{"start":7,"end":10,"text":"三"}]},"expected_revision":rev})).unwrap();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":1000,"duration":12000})).unwrap();
  let id=e.selection[0].clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":18000,"duration":3000})).unwrap();
  call(&mut e,json!({"op":"select","ids":[id]})).unwrap();
  let rev=e.revision;let tick=e.tick;let before=e.project.clone();let undo=e.undo.len();
  let plan=call(&mut e,json!({"op":"plan_transcript_highlights909","id":id,"expected_revision":rev,"expected_tick":tick})).unwrap();
  let ids:Vec<_>=[2,0,1].iter().map(|&i|plan["cues"][i]["id"].clone()).collect();
  let preview=|ids:Value|json!({"op":"preview_transcript_highlight_batch911","id":id,"cue_ids":ids,"expected_revision":rev,"expected_tick":tick});
  let receipt=call(&mut e,preview(json!(ids))).unwrap();
  assert_eq!((&receipt["lane"],&receipt["lane_name"],&receipt["start"],&receipt["duration"]),(&json!("new"),&json!("見どころダイジェスト"),&json!(21000),&json!(7000)));
  let spans:Vec<_>=receipt["clips"].as_array().unwrap().iter().map(|v|(v["start"].as_i64().unwrap(),v["duration"].as_i64().unwrap(),v["source_in"].as_i64().unwrap())).collect();
  assert_eq!(spans,[(21000,3000,7000),(24000,2000,1000),(26000,2000,3000)]);
  assert_eq!((e.project.clone(),e.revision,e.undo.len()),(before.clone(),rev,undo));
  let apply=|ids:Value,approved:Value|json!({"op":"apply_transcript_highlight_batch911","id":id,"cue_ids":ids,"expected_plan":approved,"expected_revision":rev,"expected_tick":tick});
  let mut swapped=receipt.clone();swapped["clips"].as_array_mut().unwrap().swap(1,2);
  let mut bad=receipt.clone();bad["clips"][2]["source_end"]=json!(5900);
  let other=json!([ids[0].clone(),ids[1].clone(),"x".repeat(37)]);
  for v in [apply(json!(ids),swapped),apply(json!(ids),bad),apply(other,receipt.clone()),
       preview(json!([ids[0],ids[0]])),preview(json!([])),preview(json!([ids[0],ids[1],ids[2],ids[1]]))]{
   assert!(call(&mut e,v).is_err());
   assert_eq!((e.project.clone(),e.revision,e.undo.len()),(before.clone(),rev,undo));
  }
  // All individually short enough, but the entire digest would exceed the project limit.
  e.project.nodes[1].start=MAX_TIME-7500;
  assert!(call(&mut e,preview(json!(ids))).is_err());
  e.project=before.clone();
  let out=call(&mut e,apply(json!(ids),receipt)).unwrap();
  let aliases:Vec<_>=out["highlight_clips911"].as_array().unwrap().iter().map(|v|v.as_str().unwrap().to_owned()).collect();
  assert_eq!(aliases.len(),3);assert_eq!(e.selection,aliases);
  assert_eq!(e.project.lanes.len(),before.lanes.len()+1);
  let lane=&e.project.lanes.last().unwrap().id;
  for (new,span) in aliases.iter().zip(spans){
   let n=e.project.node(new).unwrap();assert_eq!((n.start,n.duration,n.source_in),span);
   assert_eq!((&n.lane,n.asset.as_deref()),(lane,Some(a.as_str())));
  }
  assert_eq!(e.project.nodes[..before.nodes.len()],before.nodes);
  assert_eq!(e.project.assets,before.assets);assert_eq!(e.project.lanes[..before.lanes.len()],before.lanes);
  assert_eq!((e.revision,e.undo.len()),(rev+1,undo+1));
  let after=e.project.clone();
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
  e.run(Command::Load{project:serde_json::from_value(serde_json::to_value(&after).unwrap()).unwrap()}).unwrap();assert_eq!(e.project,after);
 }

}

