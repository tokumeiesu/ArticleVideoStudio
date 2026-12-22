
//! Durable, explicit membership for exports of a confirmed highlight digest.
use super::*;
pub(super) const KEY:&str="digest_export917";

#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
struct Digest917 {
 id:String,members:Vec<String>,intro:Option<String>,captions:Vec<String>,headings:Vec<String>,
 durations:Vec<i64>,intro_duration:Option<i64>,
 #[serde(default,skip_serializing_if="Vec::is_empty")] chapter_markers:Vec<String>,
}
#[derive(Debug,Serialize)]
pub(super) struct Plan917 {
 id:String,start:i64,duration:i64,end:i64,members:Vec<String>,intro:Option<String>,
 captions:Vec<String>,headings:Vec<String>,unrelated_overlap_count:usize,
}

pub(super) fn attach(p:&mut Project,members:&[String],intro:Option<&str>,captions:&[String],headings:&[String],chapter_markers:&[String])->R<()>{
 require((1..=3).contains(&members.len()),"invalid digest membership")?;
 let durations=members.iter().map(|id|p.node(id).map(|n|n.duration)).collect::<R<Vec<_>>>()?;
 let intro_duration=intro.map(|id|p.node(id).map(|n|n.duration)).transpose()?;
 let receipt=json!(Digest917{id:members[0].clone(),members:members.to_owned(),intro:intro.map(str::to_owned),
  captions:captions.to_owned(),headings:headings.to_owned(),durations,intro_duration,chapter_markers:chapter_markers.to_owned()});
 for id in members.iter().map(String::as_str).chain(intro){
  let n=p.nodes.iter_mut().find(|n|n.id==id).ok_or("digest placement missing")?;
  if n.legacy.is_null(){n.legacy=json!({});}
  n.legacy.as_object_mut().ok_or("invalid digest placement metadata")?.insert(KEY.to_owned(),receipt.clone());
 }
 Ok(())
}

fn read(n:&Node)->R<Digest917>{
 let value=n.legacy.get(KEY).ok_or("this material has no registered highlight digest")?;
 serde_json::from_value(value.clone()).map_err(|_|"invalid digest membership metadata".into())
}
fn real_root<'p>(p:&'p Project,id:&str,kinds:&[&str])->R<&'p Node>{
 let n=p.node(id)?;
 let a=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).ok_or("digest asset missing")?;
 require(n.parent.is_none()&&kinds.contains(&a.kind.as_str())
  &&p.lanes.iter().any(|l|l.id==n.lane&&!l.loop_enabled),"digest placement no longer belongs to a normal timeline lane")?;
 Ok(n)
}
pub(super) fn plan(p:&Project,id:&str,selection:&[String])->R<Plan917>{
 require(!p.read_only,"read-only project cannot export a digest")?;
 let d=read(p.node(id)?)?;
 let k=d.members.len();
 let belongs=|id:&str|d.members.iter().any(|v|v==id)||d.intro.as_deref()==Some(id);
 require((1..=3).contains(&k)&&d.id==d.members[0]&&d.durations.len()==k&&d.intro.is_some()==d.intro_duration.is_some()
   &&(d.captions.is_empty()||d.captions.len()==k)&&(d.headings.is_empty()||d.headings.len()==k)
   &&(d.chapter_markers.is_empty()||d.chapter_markers.len()==k&&d.chapter_markers.iter().all(|m|m.starts_with("marker-"))&&d.chapter_markers.iter().collect::<HashSet<_>>().len()==k),
   "invalid digest membership metadata")?;
 require(belongs(id)&&selection.iter().any(|v|v==id)&&selection.iter().all(|v|belongs(v)),
   "select only clips from one registered highlight digest")?;
 let mut known=HashSet::new();
 require(d.members.iter().chain(d.intro.iter()).chain(d.captions.iter()).chain(d.headings.iter())
   .all(|item|known.insert(item.as_str())),"duplicate placement in registered digest")?;
 let mut lane=None;let mut start=None;let mut end=None;
 if let Some(intro)=&d.intro{
  let intro=real_root(p,intro,&["audio"])?;
  require(read(intro)?==d&&Some(intro.duration)==d.intro_duration,"digest narration was split or shortened; export a manual range instead")?;
  start=Some(intro.start);end=Some(intro.end()?);
 }
 for (i,id) in d.members.iter().enumerate(){
  let n=real_root(p,id,&["audio","video"])?;
  require(read(n)?==d&&n.duration==d.durations[i]&&lane.is_none_or(|v|v==n.lane.as_str())&&end.is_none_or(|v|v==n.start),
   "digest excerpts were split, reordered or moved apart; export a manual range instead")?;
  lane=Some(n.lane.as_str());start.get_or_insert(n.start);end=Some(n.end()?);
  for decoration in [&d.captions,&d.headings].into_iter().filter_map(|rows|rows.get(i)){
   let v=real_root(p,decoration,&["image"])?;
   require(v.legacy["subtitle_link439"]["source"].as_str()==Some(n.id.as_str())
      &&(!v.visible||v.start>=n.start&&v.end()?<=n.end()?),"a digest subtitle or heading no longer fits its excerpt")?;
  }
 }
 let start=start.ok_or("digest start missing")?;let end=end.ok_or("digest end missing")?;
 require(start>=0&&end>start&&end<=MAX_TIME,"invalid digest output interval")?;
 // Exactly the existing timeline/render behavior; give callers a conservative
 // overlap warning instead of silently filtering or exporting a second composition.
 let unrelated_overlap_count=p.nodes.iter().filter(|n|{
  if n.asset.is_none()||known.contains(n.id.as_str()){return false;}
  let a=lane_loop::effective_start(p,n);let b=lane_loop::effective_end(p,n);
  a<end&&b>a.max(start)
 }).count();
 Ok(Plan917{id:d.id,start,duration:end-start,end,members:d.members,intro:d.intro,
  captions:d.captions,headings:d.headings,unrelated_overlap_count})
}




fn plain_kv(value:&Value,keys:&[&str])->bool{
 value.is_null()||value.as_object().is_some_and(|m|m.keys().all(|k|keys.contains(&k.as_str())))
}

/// The exporter loads this detached document, never the active editing session.
/// Keep original clocks and ordering: slicing uses the same range as timeline export.
pub(super) fn prepare_isolated918(p:&Project,id:&str,selection:&[String])->R<Value>{
 let receipt=plan(p,id,selection)?;
 require(p.daw_saved_fx.is_empty()&&p.daw_saved_instruments.is_empty()&&p.daw_bus==daw_bus::Settings::default()
   &&p.lanes.iter().all(|l|!l.solo),"digest-only export requires no solo, saved instruments/effects or custom bus routing")?;
 let ids:HashSet<&str>=receipt.members.iter().chain(receipt.intro.iter()).chain(receipt.captions.iter()).chain(receipt.headings.iter()).map(String::as_str).collect();
 let keep:Vec<&Node>=p.nodes.iter().filter(|n|ids.contains(n.id.as_str())).collect();
 require(keep.len()==ids.len(),"invalid digest placement membership")?;
 let lanes:HashSet<&str>=keep.iter().map(|n|n.lane.as_str()).collect();
 let assets:HashSet<&str>=keep.iter().filter_map(|n|n.asset.as_deref()).collect();
 for l in p.lanes.iter().filter(|l|lanes.contains(l.id.as_str())){
  require(plain_kv(&l.legacy,&["daw_lane_fx_v1"])&&!daw_lane_fx::read(l)?.active(),
    "digest-only export does not support special digest lane state or active lane effects")?;
 }
 for n in &keep{
  let a=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).ok_or("digest asset missing")?;
  require(!live_capture::is_live(&a.path)&&daw_freeze::binding(a)?.is_none()
    &&a.legacy["separated_video_audio"]!=true,"digest-only export needs independent local media without a frozen or separated audio link")?;
  if a.kind=="image"{
   let link=&n.legacy["subtitle_link439"];
   let source=link["source"].as_str().and_then(|s|keep.iter().find(|v|v.id==s)).ok_or("digest caption source unavailable")?;
   require(plain_kv(&n.legacy,&["subtitle_link439"])&&link["owner"]==n.id&&link["asset"].as_str()==source.asset.as_deref()
      &&a.legacy["subtitle436"]["source_placement"].as_str()==Some(source.id.as_str())
      &&matches!(link["status"].as_str(),Some("linked"|"outside")),
      "digest-only export requires intact linked captions and chapter headings")?;
  }else{
   require(plain_kv(&n.legacy,&[KEY,"media430"]),"digest-only export does not support cross-linked excerpt effects")?;
  }
 }
 let mut project=Project{
  nodes:keep.iter().map(|n|(**n).clone()).collect(),
  lanes:p.lanes.iter().filter(|l|lanes.contains(l.id.as_str())).cloned().collect(),
  assets:p.assets.iter().filter(|a|assets.contains(a.id.as_str())).cloned().collect(),
  tempo_points:p.tempo_points.clone(),tick_rate:p.tick_rate,schema:p.schema,
  next_id:p.next_id,name:p.name.clone(),..Project::default()
 };
 // Analysis and editing-only labels are not required by the audio/video decoders.
 for a in &mut project.assets{
  if let Some(m)=a.legacy.as_object_mut(){m.remove("MediaAnalysis");}
 }
 project.validate()?;
 Ok(json!({"plan":receipt,"project":project}))
}


fn sidecar_text919(p:&Project,decor:&str,source:&Node,heading:bool)->R<Option<(i64,i64,String)>>{
 let n=p.node(decor)?;
 let link=&n.legacy["subtitle_link439"];
 if !n.visible||link["status"]!="linked"{return Ok(None);}
 let a=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).ok_or("digest decoration asset missing")?;
 let sub=&a.legacy["subtitle436"];
 require(a.kind=="image"&&link["owner"]==n.id&&link["source"]==source.id&&link["asset"].as_str()==source.asset.as_deref()
  &&sub["source_placement"]==source.id&&(sub["heading916"]==true)==heading,"invalid digest subtitle or chapter link")?;
 let text=sub["text"].as_str().ok_or("digest subtitle text missing")?;
 require(!text.trim().is_empty()&&text.len()<=16000&&!text.contains('\0'),"invalid digest subtitle text")?;
 Ok(Some((n.start,n.end()?,text.to_owned())))
}

pub(super) fn sidecars919(p:&Project,id:&str,selection:&[String])->R<Value>{
 let receipt=plan(p,id,selection)?;
 let meta=read(p.node(id)?)?;
 let markers=timeline_marker843::read(p)?;
 let mut cues=Vec::new();
 let mut chapters=Vec::new();
 if receipt.intro.is_some(){
  chapters.push(json!({"tick":receipt.start,"title":"\u{5192}\u{982d}\u{30ca}\u{30ec}\u{30fc}\u{30b7}\u{30e7}\u{30f3}"}));
 }
 for (i,id) in receipt.members.iter().enumerate(){
  let source=p.node(id)?;
  if let Some(sub)=receipt.captions.get(i){
   if let Some((start,end,text))=sidecar_text919(p,sub,source,false)?{
    require(start>=receipt.start&&end>start&&end<=receipt.end,"invalid digest subtitle interval")?;
    cues.push(json!({"start":start,"end":end,"text":text}));
   }
  }
  let heading=if let Some(decor)=receipt.headings.get(i){
   sidecar_text919(p,decor,source,true)?.map(|(_,_,text)|text)
  }else{None};
  let marker=meta.chapter_markers.get(i).and_then(|id|markers.iter().find(|m|m.id==*id&&m.tick==source.start));
  let title=heading.as_deref().and_then(|t|timeline_marker843::validate_title915(t).ok())
   .or_else(||marker.and_then(|m|timeline_marker843::validate_title915(&m.name).ok()))
   .unwrap_or_else(||format!("\u{30c1}\u{30e3}\u{30d7}\u{30bf}\u{30fc} {}",i+1));
  chapters.push(json!({"tick":source.start,"title":title}));
 }
 Ok(json!({"plan":receipt,"cues":cues,"chapters":chapters}))
}

#[cfg(test)] mod tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).map_err(|e|e.to_string())?)}
 fn apply_preview(e:&mut Engine,id:&str)->R<Value>{
  let rev=e.revision;let tick=e.tick;
  call(e,json!({"op":"plan_digest_export917","id":id,"expected_revision":rev,"expected_tick":tick}))
 }
 #[test] fn digest_export917_persist_selection_copy_overlap_move_and_split(){
  let mut e=Engine::default();
  call(&mut e,json!({"op":"add_asset","kind":"audio","name":"saved","path":"digest-export917-test.wav"})).unwrap();
  let asset=e.project.assets[0].id.clone();let rev=e.revision;
  call(&mut e,json!({"op":"set_media_analysis","id":asset,"path":"digest-export917-test.wav","analysis":{"duration":9,"peak":0.25,"silence":[],"model":"saved","segments":[{"start":1,"end":3,"text":"前半です。"},{"start":5,"end":8,"text":"後半です。"}]},"expected_revision":rev})).unwrap();
  call(&mut e,json!({"op":"place","asset":asset,"parent":null,"lane":"lane-1","start":1000,"duration":9000})).unwrap();
  let source=e.selection[0].clone();let rev=e.revision;let tick=e.tick;let before=e.project.clone();
  assert!(apply_preview(&mut e,&source).is_err()); // do not guess from legacy lanes
  let q=call(&mut e,json!({"op":"plan_transcript_highlights909","id":source,"expected_revision":rev,"expected_tick":tick})).unwrap();
  let cue_ids=[q["cues"][1]["id"].clone(),q["cues"][0]["id"].clone()];
  let draft=call(&mut e,json!({"op":"preview_transcript_highlight_batch911","id":source,"cue_ids":cue_ids,"expected_revision":rev,"expected_tick":tick})).unwrap();
  let made=call(&mut e,json!({"op":"apply_transcript_highlight_batch911","id":source,"cue_ids":cue_ids,"expected_plan":draft,"expected_revision":rev,"expected_tick":tick})).unwrap();
  let members:Vec<String>=serde_json::from_value(made["highlight_clips911"].clone()).unwrap();
  let d=e.project.node(&members[0]).unwrap().legacy[KEY].clone();
  assert_eq!(d["members"],json!(members));assert_eq!(d["durations"],json!([3000,2000]));
  assert_eq!(e.project.node(&members[1]).unwrap().legacy[KEY],d);
  assert_eq!(e.project.node(&source).unwrap(),before.node(&source).unwrap());
  let post=e.project.clone();let unchanged=apply_preview(&mut e,&members[1]).unwrap();
  assert_eq!(unchanged,json!({"id":members[0],"start":10000,"duration":5000,"end":15000,"members":members,
    "intro":null,"captions":[],"headings":[],"unrelated_overlap_count":0}));
  assert_eq!(e.project,post);
  let rev=e.revision;
  assert!(call(&mut e,json!({"op":"plan_digest_export917","id":members[0],"expected_revision":rev,"expected_tick":1})).is_err());
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  e.run(Command::Redo).unwrap();assert_eq!(e.project,post);
  e.run(Command::Load{project:serde_json::from_value(serde_json::to_value(&post).unwrap()).unwrap()}).unwrap();
  call(&mut e,json!({"op":"select","ids":[members[0],source]})).unwrap();
  assert!(apply_preview(&mut e,&members[0]).is_err());
  call(&mut e,json!({"op":"select","ids":[members[0]]})).unwrap();
  let rev=e.revision;
  call(&mut e,json!({"op":"duplicate_clips","ids":[members[0]],"tick":18000,"expected_revision":rev})).unwrap();
  let copy=e.selection[0].clone();assert_ne!(copy,members[0]);assert!(apply_preview(&mut e,&copy).is_err());
  call(&mut e,json!({"op":"place","asset":asset,"parent":null,"lane":"lane-1","start":10400,"duration":500})).unwrap();
  call(&mut e,json!({"op":"select","ids":members})).unwrap();
  assert_eq!(apply_preview(&mut e,&members[0]).unwrap()["unrelated_overlap_count"],1);

  let rev=e.revision;let tick=e.tick;
  let before_detached=e.project.clone();
  let snapshot=call(&mut e,json!({"op":"prepare_digest_export918","id":members[0],"expected_revision":rev,"expected_tick":tick})).unwrap();
  assert_eq!(e.project,before_detached);assert_eq!(e.revision,rev);assert_eq!(e.tick,tick);
  assert_eq!(snapshot["plan"],apply_preview(&mut e,&members[0]).unwrap());
  let detached:Project=serde_json::from_value(snapshot["project"].clone()).unwrap();detached.validate().unwrap();
  let retained=before_detached.nodes.iter().filter(|n|members.contains(&n.id)).cloned().collect::<Vec<_>>();
  assert_eq!(detached.nodes,retained);assert_eq!(detached.lanes,vec![before_detached.lanes[1].clone()]);
  assert_eq!(detached.assets.len(),1);assert!(detached.assets[0].legacy.get("MediaAnalysis").is_none());
  let side_req=json!({"op":"prepare_digest_sidecars919","id":members[0],"expected_revision":rev,"expected_tick":tick});
  assert_eq!(call(&mut e,side_req.clone()).unwrap(),json!({
    "plan":snapshot["plan"],"cues":[],"chapters":[{"tick":10000,"title":"\u{30c1}\u{30e3}\u{30d7}\u{30bf}\u{30fc} 1"},
      {"tick":13000,"title":"\u{30c1}\u{30e3}\u{30d7}\u{30bf}\u{30fc} 2"}]}));
  let marker=timeline_marker843::insert_named909(&mut e.project,10000,"At same tick but unrelated".into()).unwrap();
  assert_ne!(call(&mut e,side_req.clone()).unwrap()["chapters"][0]["title"],"At same tick but unrelated");
  let marker2=timeline_marker843::insert_named909(&mut e.project,13000,"Real chapter 2".into()).unwrap();
  attach(&mut e.project,&members,None,&[],&[],&[marker.clone(),marker2.clone()]).unwrap();
  timeline_marker843::apply(&mut e.project,timeline_marker843::Edit::Rename{id:marker,name:"Renamed bound chapter".into()}).unwrap();
  timeline_marker843::apply(&mut e.project,timeline_marker843::Edit::Move{id:marker2,tick:13001}).unwrap();
  let saved=e.project.clone();let sidecars=call(&mut e,side_req.clone()).unwrap();
  assert_eq!(e.project,saved);assert_eq!((e.revision,e.tick),(rev,tick));
  assert_eq!(sidecars["chapters"][0]["title"],"Renamed bound chapter");
  assert_eq!(sidecars["chapters"][1]["title"],"\u{30c1}\u{30e3}\u{30d7}\u{30bf}\u{30fc} 2");
  e.project=serde_json::from_value(json!(saved)).unwrap();
  assert_eq!(call(&mut e,side_req.clone()).unwrap(),sidecars);
  let mut stale=side_req;stale["expected_tick"]=json!(tick+10);assert!(call(&mut e,stale).is_err());
  e.project=before_detached.clone();
  assert!(call(&mut e,json!({"op":"prepare_digest_export918","id":members[0],"expected_revision":rev,"expected_tick":tick+1})).is_err());
  e.project.lanes[0].solo=true;
  assert!(call(&mut e,json!({"op":"prepare_digest_export918","id":members[0],"expected_revision":rev,"expected_tick":tick})).is_err());
  e.project=before_detached.clone();
  e.project.daw_bus.groups.push(daw_bus::Group{gain:1.,output:0,fx:None});
  assert!(call(&mut e,json!({"op":"prepare_digest_export918","id":members[0],"expected_revision":rev,"expected_tick":tick})).is_err());
  e.project=before_detached.clone();

  let rev=e.revision;
  call(&mut e,json!({"op":"move","ids":members,"delta":1000,"expected_revision":rev})).unwrap();
  let after_move=apply_preview(&mut e,&members[0]).unwrap();
  assert_eq!((&after_move["start"],&after_move["duration"],&after_move["unrelated_overlap_count"]),(&json!(11000),&json!(5000),&json!(0)));
  let rev=e.revision;
  call(&mut e,json!({"op":"split","ids":[members[1]],"tick":15000,"expected_revision":rev})).unwrap();
  assert!(apply_preview(&mut e,&members[0]).is_err());
 }
}

