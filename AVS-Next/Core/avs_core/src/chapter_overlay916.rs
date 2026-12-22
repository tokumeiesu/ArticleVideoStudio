
//! Publish short, editable chapter headings with the verified digest placement transaction.
use super::*;
#[derive(Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ChapterOverlay916 {cue_id:String,title:String,path:String,style:String}
struct Prepared916 {source:Node,cue:subtitles436::Cue436,path:String,style:String}

pub(super) fn insert(p:&mut Project,cue_ids:&[String],aliases:&[String],subtitles:&[String],requests:Vec<ChapterOverlay916>,
 markers:&[timeline_marker843::ChapterTitle915])->R<Vec<String>>{
 if requests.is_empty(){return Ok(Vec::new());}
 let count=requests.len();
 require((1..=3).contains(&count)&&cue_ids.len()==count&&aliases.len()==count
     &&(subtitles.is_empty()||subtitles.len()==count)&&(markers.is_empty()||markers.len()==count),
   "chapter headings must match all approved highlight cues")?;
 require(p.lanes.len()<256&&p.nodes.len().checked_add(count).is_some_and(|n|n<=MAX_ITEMS)
     &&p.assets.len().checked_add(count).is_some_and(|n|n<=MAX_ITEMS),
   "chapter headings need room for their lane and PNGs")?;
 let mut paths=HashSet::new();let mut ids=HashSet::new();let mut rows=Vec::with_capacity(count);
 let mut above=p.lanes.len();
 for (i,((row,cue_id),alias)) in requests.into_iter().zip(cue_ids).zip(aliases).enumerate(){
  require(row.cue_id==*cue_id&&ids.insert(row.cue_id),"chapter-heading cue order or duplicate is invalid")?;
  let text=timeline_marker843::validate_title915(&row.title)?;
  if let Some(marker)=markers.get(i){
   require(marker.cue_id==*cue_id&&timeline_marker843::validate_title915(&marker.title)?==text,
     "chapter heading and timeline marker titles must agree")?;
  }
  caption900::style900(&row.style)?;
  require(std::path::Path::new(&row.path).is_absolute()
    &&paths.insert(row.path.clone())&&!p.assets.iter().any(|a|a.path==row.path),"invalid or reused chapter-heading PNG path")?;
  require(raster::validate_png(&row.path)?==[1280,720],"chapter heading canvas size")?;
  let source=p.node(alias)?.clone();
  require(!source.folder()&&source.parent.is_none(),"chapter heading source must be a root highlight excerpt")?;
  let lane=p.lanes.iter().position(|l|l.id==source.lane).ok_or("highlight media lane missing")?;
  above=above.min(lane);
  if let Some(caption)=subtitles.get(i){
   let c=p.node(caption)?;
   require(c.legacy["subtitle_link439"]["source"]==source.id.as_str(),"highlight caption link mismatch")?;
   let lane=p.lanes.iter().position(|l|l.id==c.lane).ok_or("highlight caption lane missing")?;
   above=above.min(lane);
  }
  let duration=source.duration.min(2*p.tick_rate);
  let speed=clip_media430::speed(&source);
  let rate=p.tick_rate as f64;
  let source_start=source.source_in as f64/rate;
  let source_end=(source.source_in as f64+clip_media430::map(duration as f64,source.duration as f64,speed))/rate;
  require(duration>0&&source_end>source_start&&source_end<=3600.1
     &&subtitles436::inverse(&source,source_start*rate).round() as i64==0
     &&subtitles436::inverse(&source,source_end*rate).round() as i64==duration,
   "chapter heading cannot follow the exact source interval")?;
  let cue=subtitles436::Cue436{start:source.start,duration,text,source_start,source_end};
  rows.push(Prepared916{source,cue,path:row.path,style:row.style});
 }
 let lane=p.id("lane")?;
 let name=transcript_extract910::unique_lane_name910(p,"章見出し")?;
 p.lanes.insert(above,Lane{id:lane.clone(),name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});
 let mut result=Vec::with_capacity(count);
 for (i,Prepared916{source,cue,path,style}) in rows.into_iter().enumerate(){
  result.push(subtitles436::append_linked_heading916(p,&source,&lane,cue,path,i,&style)?);
 }
 Ok(result)
}



#[cfg(test)] mod tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).map_err(|e|e.to_string())?)}
 #[test]fn chapter_overlay916_atomic_title_companion_edit_trim_and_dedup(){
  let root=std::env::temp_dir().join(format!("avs-heading916-{}",std::process::id()));
  std::fs::create_dir_all(&root).unwrap();
  let paths=(0..6).map(|i|root.join(format!("row-{i}.png"))).collect::<Vec<_>>();
  for p in &paths{image::RgbaImage::from_pixel(1280,720,image::Rgba([30,100,50,255])).save(p).unwrap();}
  for with_markers in [false,true]{
   let mut e=Engine::default();
   call(&mut e,json!({"op":"add_asset","kind":"audio","name":"saved","path":"heading916-input.wav"})).unwrap();
   let asset=e.project.assets[0].id.clone();let rev=e.revision;
   call(&mut e,json!({"op":"set_media_analysis","id":asset,"path":"heading916-input.wav","analysis":{"duration":9,"peak":0.25,"silence":[],"model":"saved","segments":[{"start":1,"end":2.5,"text":"元の字幕前半。"},{"start":5,"end":8,"text":"元の字幕後半。"}]},"expected_revision":rev})).unwrap();
   call(&mut e,json!({"op":"place","asset":asset,"parent":null,"lane":"lane-1","start":1000,"duration":9000})).unwrap();
   let source=e.selection[0].clone();let rev=e.revision;let tick=e.tick;let orig=e.project.clone();
   let q=call(&mut e,json!({"op":"plan_transcript_highlights909","id":source,"expected_revision":rev,"expected_tick":tick})).unwrap();
   let order=[q["cues"][1]["id"].as_str().unwrap().to_owned(),q["cues"][0]["id"].as_str().unwrap().to_owned()];
   let preview=if with_markers{"preview_transcript_highlight_caption_batch912"}else{"preview_transcript_highlight_batch911"};
   let apply=if with_markers{"apply_transcript_highlight_caption_batch912"}else{"apply_transcript_highlight_batch911"};
   let mut req=json!({"op":preview,"id":source,"cue_ids":order,"expected_revision":rev,"expected_tick":tick});
   if with_markers{req["style"]=json!("mint");}
   let receipt=call(&mut e,req).unwrap();
   let titles=if with_markers{["章二","章一"]}else{["同じ見出し","同じ見出し"]};
   let overlay=[json!({"cue_id":order[0],"title":titles[0],"style":"amber","path":paths[0]}),json!({"cue_id":order[1],"title":titles[1],"style":"paper","path":paths[1]})];
   let mut req=json!({"op":apply,"id":source,"cue_ids":order,"expected_revision":rev,"expected_tick":tick,"chapter_overlays":overlay,"expected_plan":receipt});
   if with_markers{req["chapter_titles"]=json!([{"cue_id":order[0],"title":titles[0]},{"cue_id":order[1],"title":titles[1]}]);req["paths"]=json!([paths[2],paths[3]]);}
   for (key,bad) in [("style",json!("unknown")),("path",json!(paths[0])),("title",json!("タイトル\n改行")),("cue_id",json!(order[0]))]{
    let mut miss=req.clone();miss["chapter_overlays"][1][key]=bad;
    assert!(call(&mut e,miss).is_err());assert_eq!(e.project,orig);assert_eq!(e.revision,rev);
   }
   if with_markers{
    let mut miss=req.clone();miss["chapter_overlays"][1]["title"]=json!("マーカーと異なる名前");
    assert!(call(&mut e,miss).is_err());
    let mut miss=req.clone();miss["chapter_overlays"][1]["path"]=json!(paths[3]);
    assert!(call(&mut e,miss).is_err());
    assert_eq!(e.project,orig);
   }
   let st=call(&mut e,req).unwrap();let heading=st["highlight_overlays916"][1].as_str().unwrap().to_owned();
   let alias=st["highlight_clips911"][1].as_str().unwrap().to_owned();
   let upper=e.project.node(st["highlight_overlays916"][0].as_str().unwrap()).unwrap();
   let h=e.project.node(&heading).unwrap();
   assert_eq!((upper.start,upper.duration,h.start,h.duration),(10000,2000,13000,1500));
   assert_eq!(h.legacy["subtitle_link439"]["source"],alias);
   let digest=e.project.node(&alias).unwrap();let hi=e.project.lanes.iter().position(|l|l.id==h.lane).unwrap();
   assert!(hi<e.project.lanes.iter().position(|l|l.id==digest.lane).unwrap());
   if with_markers{let c=e.project.node(st["highlight_captions912"][0].as_str().unwrap()).unwrap();
    assert!(hi<e.project.lanes.iter().position(|l|l.id==c.lane).unwrap());
    assert_eq!(timeline_marker843::read(&e.project).unwrap().len(),2);
   }else{assert!(timeline_marker843::read(&e.project).unwrap().is_empty());}
   assert_eq!(e.revision,rev+1);
   let state=e.project.clone();e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&orig);
   e.run(Command::Redo).unwrap();assert_eq!(e.project,state);
   e.run(Command::Load{project:serde_json::from_value(serde_json::to_value(&state).unwrap()).unwrap()}).unwrap();assert_eq!(e.project,state);
   if !with_markers{
    call(&mut e,json!({"op":"select","ids":[alias]})).unwrap();
    let rev=e.revision;let tick=e.tick;
    call(&mut e,json!({"op":"publish_transcript_selection904","id":alias,"offset":0,"count":1,"paths":[paths[4]],"style":"mint","expected_revision":rev,"expected_tick":tick})).unwrap();
   }
   call(&mut e,json!({"op":"select","ids":[heading]})).unwrap();
   let rev=e.revision;let tick=e.tick;
   call(&mut e,json!({"op":"edit_caption900","id":heading,"text":"編集後の見出し","path":paths[5],"style":"caution","expected_revision":rev,"expected_tick":tick})).unwrap();
   let h=e.project.node(&heading).unwrap();let a=e.project.assets.iter().find(|x|Some(&x.id)==h.asset.as_ref()).unwrap();
   assert_eq!(a.legacy["subtitle436"]["heading916"],true);assert_eq!(a.legacy["subtitle436"]["style900"],"caution");assert_eq!(a.legacy["subtitle436"]["text"],"編集後の見出し");
   let rev=e.revision;
   call(&mut e,json!({"op":"move","ids":[alias],"delta":600,"expected_revision":rev})).unwrap();
   assert_eq!(e.project.node(&heading).unwrap().start,13600);
   let rev=e.revision;
   call(&mut e,json!({"op":"trim","id":alias,"start":13900,"duration":1200,"expected_revision":rev})).unwrap();
   let h=e.project.node(&heading).unwrap();
   assert_eq!((h.start,h.duration),(13900,1200));
   assert_eq!(h.legacy["subtitle_link439"]["status"],"linked");
  }
  for p in paths{let _=std::fs::remove_file(p);}let _=std::fs::remove_dir(root);
 }
}

