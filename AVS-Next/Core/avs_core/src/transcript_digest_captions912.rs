
//! Publish a confirmed digest and its saved-transcript captions as one transaction.
use super::*;
use transcript_extract910::BatchReceipt911;

#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CaptionReceipt912 {
 cue_id:String,pub(super) start:i64,duration:i64,text:String,source_start:f64,source_end:f64,
}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct DigestCaptionReceipt912 {
 pub(super) digest:BatchReceipt911, pub(super) caption_lane_name:String, pub(super) style:String, pub(super) captions:Vec<CaptionReceipt912>,
}

pub(super) fn preview(p:&Project,id:&str,cue_ids:&[String],style:&str)->R<DigestCaptionReceipt912>{
 caption900::style900(style)?;
 let digest=transcript_extract910::preview_batch911(p,id,cue_ids)?;
 let k=digest.clips.len();
 require(p.lanes.len().checked_add(2).is_some_and(|n|n<=256)
   &&p.nodes.len().checked_add(2*k).is_some_and(|n|n<=MAX_ITEMS)
   &&p.assets.len().checked_add(k).is_some_and(|n|n<=MAX_ITEMS),"highlight captions need room for two lanes and all media")?;
 let all=subtitles436::plan(p,id)?;
 let mut captions=Vec::with_capacity(k);
 for row in &digest.clips{
  let origin=all.iter().find(|cue|transcript_highlights909::cue_id909(cue)==row.cue_id)
   .ok_or("saved highlight caption is no longer available")?;
  require(origin.text.len()<=2048&&origin.text.chars().count()<=512,"saved highlight caption exceeds 512 characters")?;
  require(origin.duration==row.duration,"saved highlight caption duration no longer matches its excerpt")?;
  captions.push(CaptionReceipt912{cue_id:row.cue_id.clone(),start:row.start,duration:row.duration,
    text:origin.text.clone(),source_start:origin.source_start,source_end:origin.source_end});
 }
 let caption_lane_name=transcript_extract910::unique_lane_name910(p,"見どころ字幕")?;
 Ok(DigestCaptionReceipt912{digest,caption_lane_name,style:style.to_owned(),captions})
}

pub(super) fn shift_rows913(rows:&mut [CaptionReceipt912],shift:i64)->R<()>{
 require(shift>=0,"negative opening narration duration")?;
 for row in rows{row.start=row.start.checked_add(shift).ok_or("shifted caption time overflow")?;
  require(row.start.checked_add(row.duration).is_some_and(|end|end<=MAX_TIME),"opening narration shifts a caption outside timeline")?;}
 Ok(())
}
pub(super) fn apply(p:&mut Project,id:&str,cue_ids:&[String],expected:DigestCaptionReceipt912,paths:Vec<String>)->R<(Vec<String>,Vec<String>)>{
 apply_shifted913(p,id,cue_ids,expected,paths,0)
}
pub(super) fn apply_shifted913(p:&mut Project,id:&str,cue_ids:&[String],expected:DigestCaptionReceipt912,paths:Vec<String>,shift:i64)->R<(Vec<String>,Vec<String>)>{
 let mut receipt=preview(p,id,cue_ids,&expected.style)?;
 require(receipt==expected,"highlight captions, dates, style or order changed; review the preview again")?;
 require(receipt.captions.len()==paths.len(),"highlight captions need one rendered image per excerpt")?;
 let mut seen=HashSet::new();
 for path in &paths{
  require(std::path::Path::new(path).is_absolute()&&seen.insert(path),"invalid or duplicate highlight caption PNG path")?;
  require(raster::validate_png(path)?==[1280,720],"highlight caption canvas size")?;
 }
 // First commit remains outside this helper. Cloned engine candidate receives every
 // alias only after the caption receipts and PNGs have been validated.
 shift_rows913(&mut receipt.captions,shift)?;
 let aliases=transcript_extract910::apply_batch_shifted913(p,id,cue_ids,receipt.digest,shift)?;
 let lane=p.id("lane")?;
 let alias_lane=p.node(&aliases[0])?.lane.clone();
 let at=p.lanes.iter().position(|l|l.id==alias_lane).ok_or("highlight digest lane missing")?;
 p.lanes.insert(at,Lane{id:lane.clone(),name:receipt.caption_lane_name,gain:1.,muted:false,pan:0.,solo:false,
  loop_enabled:false,locked:false,legacy:Value::Null});
 let mut captions=Vec::with_capacity(aliases.len());
 for (i,((row,path),source_id)) in receipt.captions.into_iter().zip(paths).zip(aliases.iter()).enumerate(){
  let source=p.node(source_id)?.clone();
  let cue=subtitles436::Cue436{start:row.start,duration:row.duration,text:row.text,
    source_start:row.source_start,source_end:row.source_end};
  require(source.start==cue.start&&source.duration==cue.duration,"highlight caption clock mismatch")?;
  let convert=|seconds:f64|subtitles436::inverse(&source,seconds*p.tick_rate as f64).round() as i64;
  require(convert(cue.source_start)==0&&convert(cue.source_end)==cue.duration,"highlight caption interval no longer matches its excerpt")?;
  captions.push(subtitles436::append_linked_caption912(p,&source,&lane,cue,path,i,&receipt.style)?);
 }
 Ok((aliases,captions))
}




#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
struct CaptionRow921{id:String,cue_id:String,start:i64,duration:i64,text:String,source_start:f64,source_end:f64}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Receipt921{
 digest:transcript_extract910::Receipt920,caption_lane_name:String,style:String,captions:Vec<CaptionRow921>,
}
pub(super) fn preview921(p:&Project,items:&[transcript_extract910::Item920],selection:&[String],style:&str)->R<Receipt921>{
 caption900::style900(style)?;
 let digest=transcript_extract910::preview920(p,items,selection)?;
 let count=digest.clips.len();
 require(p.lanes.len().checked_add(2).is_some_and(|n|n<=256)
   &&p.nodes.len().checked_add(2*count).is_some_and(|n|n<=MAX_ITEMS)
   &&p.assets.len().checked_add(count).is_some_and(|n|n<=MAX_ITEMS),"mixed digest captions need room for two lanes and all media")?;
 let mut captions=Vec::with_capacity(count);
 let mut originals=HashMap::new();
 for row in &digest.clips{
  if !originals.contains_key(row.id.as_str()){originals.insert(row.id.as_str(),subtitles436::plan(p,&row.id)?);}
  let cue=originals[row.id.as_str()].iter().find(|cue|transcript_highlights909::cue_id909(cue)==row.cue_id)
   .ok_or("source transcript caption is no longer available")?;
  require(cue.text.len()<=2048&&cue.text.chars().count()<=512,"saved highlight caption exceeds 512 characters")?;
  require(cue.duration==row.duration,"saved highlight caption duration no longer matches its excerpt")?;
  captions.push(CaptionRow921{id:row.id.clone(),cue_id:row.cue_id.clone(),start:row.start,duration:row.duration,text:cue.text.clone(),
   source_start:cue.source_start,source_end:cue.source_end});
 }
 let caption_lane_name=transcript_extract910::unique_lane_name910(p,"\u{898b}\u{3069}\u{3053}\u{308d}\u{5b57}\u{5e55}")?;
 Ok(Receipt921{digest,caption_lane_name,style:style.to_owned(),captions})
}
pub(super) fn apply921(p:&mut Project,items:&[transcript_extract910::Item920],selection:&[String],expected:Receipt921,paths:Vec<String>)->R<(Vec<String>,Vec<String>)>{
 let receipt=preview921(p,items,selection,&expected.style)?;
 require(receipt==expected,"mixed digest caption sources, dates, text, style or order changed; review again")?;
 require(paths.len()==receipt.captions.len(),"mixed digest needs one rendered PNG per caption")?;
 let mut seen=HashSet::new();
 for path in &paths{
  require(std::path::Path::new(path).is_absolute()&&std::fs::metadata(path).is_ok_and(|m|m.is_file()&&m.len()>0),
   "mixed digest caption image is unavailable")?;
  require(seen.insert(std::fs::canonicalize(path).map_err(|e|e.to_string())?)
   &&!p.assets.iter().any(|a|a.path==*path||cfg!(windows)&&a.path.eq_ignore_ascii_case(path)),"invalid or reused mixed digest caption PNG path")?;
  require(raster::validate_png(path)?==[1280,720],"mixed digest caption canvas size")?;
 }
 // All work is scoped to the Engine's detached candidate until it commits once.
 let aliases=transcript_extract910::apply920(p,items,selection,receipt.digest)?;
 let media_lane=p.node(&aliases[0])?.lane.clone();
 let at=p.lanes.iter().position(|l|l.id==media_lane).ok_or("mixed digest media lane missing")?;
 let lane=p.id("lane")?;
 p.lanes.insert(at,Lane{id:lane.clone(),name:receipt.caption_lane_name,gain:1.,muted:false,pan:0.,solo:false,
   loop_enabled:false,locked:false,legacy:Value::Null});
 let mut captions=Vec::with_capacity(aliases.len());
 for (i,((row,path),alias)) in receipt.captions.into_iter().zip(paths).zip(&aliases).enumerate(){
  let source=p.node(alias)?.clone();
  let origin=p.node(&row.id)?;
  require(source.asset==origin.asset&&source.start==row.start&&source.duration==row.duration,"mixed caption source or destination mismatch")?;
  let convert=|seconds:f64|subtitles436::inverse(&source,seconds*p.tick_rate as f64).round() as i64;
  require(convert(row.source_start)==0&&convert(row.source_end)==row.duration,"mixed digest caption does not cover the exact excerpt")?;
  let cue=subtitles436::Cue436{start:row.start,duration:row.duration,text:row.text,source_start:row.source_start,source_end:row.source_end};
  captions.push(subtitles436::append_linked_caption912(p,&source,&lane,cue,path,i,&receipt.style)?);
 }
 digest_export917::attach(p,&aliases,None,&captions,&[],&[])?;
 Ok((aliases,captions))
}


#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MultiTitle922{id:String,cue_id:String,title:String}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
struct MultiChapter922{id:String,cue_id:String,tick:i64,title:String}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Receipt922{
 digest:transcript_extract910::Receipt920,captions:Option<Receipt921>,chapters:Vec<MultiChapter922>,
}
pub(super) fn preview922(p:&Project,items:&[transcript_extract910::Item920],selection:&[String],titles:&[MultiTitle922],style:Option<&str>)->R<Receipt922>{
 let captions=style.map(|style|preview921(p,items,selection,style)).transpose()?;
 let digest=match &captions{Some(v)=>v.digest.clone(),None=>transcript_extract910::preview920(p,items,selection)?};
 require(titles.len()==digest.clips.len(),"choose one chapter title for each selected excerpt")?;
 let mut names=HashSet::new();
 let mut chapters=Vec::with_capacity(titles.len());
 for (raw,row) in titles.iter().zip(&digest.clips){
  require(raw.id==row.id&&raw.cue_id==row.cue_id,"chapter title order or source identity changed")?;
  let title=timeline_marker843::validate_title915(&raw.title)?;
  require(names.insert(title.to_lowercase()),"duplicate digest chapter title")?;
  chapters.push(MultiChapter922{id:row.id.clone(),cue_id:row.cue_id.clone(),tick:row.start,title});
 }
 timeline_marker843::check_chapter_slots922(p,&chapters.iter().map(|c|c.tick).collect::<Vec<_>>())?;
 Ok(Receipt922{digest,captions,chapters})
}
pub(super) fn apply922(p:&mut Project,items:&[transcript_extract910::Item920],selection:&[String],titles:&[MultiTitle922],expected:Receipt922,paths:Vec<String>)->R<(Vec<String>,Vec<String>,Vec<String>)>{
 let receipt=preview922(p,items,selection,titles,expected.captions.as_ref().map(|c|c.style.as_str()))?;
 require(receipt==expected,"mixed digest chapter approval changed; review again")?;
 let (aliases,captions)=if let Some(captions)=receipt.captions{apply921(p,items,selection,captions,paths)?}else{
  require(paths.is_empty(),"uncaptioned digest does not accept rendered images")?;
  (transcript_extract910::apply920(p,items,selection,receipt.digest)?,vec![])
 };
 // Use the newly allocated placement IDs as transaction-private unique keys.
 // Different input sources can legitimately have the same transcript cue ID.
 let mut marker_rows=Vec::with_capacity(aliases.len());
 for (label,alias) in receipt.chapters.into_iter().zip(&aliases){
  require(p.node(alias)?.start==label.tick,"chapter no longer aligns with its excerpt")?;
  marker_rows.push(timeline_marker843::ChapterTitle915{cue_id:alias.clone(),title:label.title});
 }
 let markers=timeline_marker843::insert_chapters915(p,&aliases,&aliases,marker_rows)?;
 digest_export917::attach(p,&aliases,None,&captions,&[],&markers)?;
 Ok((aliases,captions,markers))
}

#[cfg(test)]
mod tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).map_err(|e|e.to_string())?)}

 #[test]fn mixed_caption921_full_order_link_guards_and_retime(){
  let root=std::env::temp_dir().join(format!("avs-captions921-{}",std::process::id()));
  std::fs::create_dir_all(&root).unwrap();
  let paths=(0..3).map(|i|root.join(format!("caption-{i}.png"))).collect::<Vec<_>>();
  for p in &paths{image::RgbaImage::from_pixel(1280,720,image::Rgba([20,130,190,255])).save(p).unwrap();}
  let media=(0..2).map(|i|root.join(format!("media-{i}.local"))).collect::<Vec<_>>();
  for path in &media{std::fs::write(path,b"fixture media metadata guard").unwrap();}
  let mut e=Engine::default();
  let long="\u{65e5}".repeat(215);
  let mut originals=Vec::new();
  for (idx,path) in media.iter().enumerate(){
   call(&mut e,json!({"op":"add_asset","kind":"audio","name":format!("Source {idx}"),"path":path})).unwrap();
   let a=e.project.assets.last_mut().unwrap();if idx==1{a.kind="video".to_owned();}let asset=a.id.clone();
   let rev=e.revision;
   call(&mut e,json!({"op":"set_media_analysis","id":asset,"path":path,
    "analysis":{"duration":12,"peak":0.2,"silence":[],"model":"saved","segments":[{"start":1,"end":5,"text":long},{"start":5,"end":9,"text":"Other sentence"}]},"expected_revision":rev})).unwrap();
   call(&mut e,json!({"op":"place","asset":asset,"parent":null,"lane":"lane-1","start":1000+idx*14000,"duration":12000})).unwrap();
   originals.push(e.selection[0].clone());
  }
  let rev=e.revision;call(&mut e,json!({"op":"trim","id":originals[0],"start":3000,"duration":8000,"expected_revision":rev})).unwrap();
  let rev=e.revision;call(&mut e,json!({"op":"set_clip_media","id":originals[0],"speed_start":2,"speed_end":2,"expected_revision":rev})).unwrap();
  call(&mut e,json!({"op":"select","ids":originals})).unwrap();
  let rev=e.revision;let tick=e.tick;let before=e.project.clone();let undo=e.undo.len();
  let q=call(&mut e,json!({"op":"plan_multi_digest_cues920","ids":originals,"expected_revision":rev,"expected_tick":tick})).unwrap();
  let items=json!([{"id":originals[0],"cue_id":q["sources"][0]["cues"][1]["id"]},{"id":originals[1],"cue_id":q["sources"][1]["cues"][0]["id"]},{"id":originals[0],"cue_id":q["sources"][0]["cues"][0]["id"]}]);

  assert_eq!(items[1]["cue_id"],items[2]["cue_id"]); // equal ASR clocks on different sources are legitimate
  for with_captions in [false,true]{
   let mut c=Engine::default();
   c.run(Command::Load{project:before.clone()}).unwrap();
   call(&mut c,json!({"op":"select","ids":originals})).unwrap();
   let rev=c.revision;let tick=c.tick;let baseline=c.project.clone();let depth=c.undo.len();
   let titles=json!([{"id":items[0]["id"],"cue_id":items[0]["cue_id"],"title":" Part A "},
    {"id":items[1]["id"],"cue_id":items[1]["cue_id"],"title":"Video"},
    {"id":items[2]["id"],"cue_id":items[2]["cue_id"],"title":"Part B"}]);
   let mut preview=json!({"op":"preview_multi_digest_chapters922","items":items,"chapter_titles":titles,"expected_revision":rev,"expected_tick":tick});
   if with_captions{preview["style"]=json!("white");}
   let receipt=call(&mut c,preview.clone()).unwrap();
   assert_eq!(receipt["chapters"][0]["title"],"Part A");
   assert_eq!(receipt["chapters"][0]["tick"],receipt["digest"]["start"]);
   assert_eq!(receipt["captions"].is_object(),with_captions);
   let at=receipt["chapters"][1]["tick"].as_i64().unwrap();
   timeline_marker843::apply(&mut c.project,timeline_marker843::Edit::Add{tick:at}).unwrap();
   let with_collision=c.project.clone();
   assert!(call(&mut c,preview.clone()).is_err());assert_eq!(c.project,with_collision);c.project=baseline.clone();
   let mut bad=preview.clone();bad["chapter_titles"][2]["title"]=json!("part a");
   assert!(call(&mut c,bad).is_err());
   let mut bad=preview;bad["chapter_titles"].as_array_mut().unwrap().swap(1,2);assert!(call(&mut c,bad).is_err());
   let mut apply=json!({"op":"apply_multi_digest_chapters922","items":items,"chapter_titles":titles,"expected_plan":receipt,
     "paths":if with_captions{json!(paths)}else{json!([])},"expected_revision":rev,"expected_tick":tick});
   let mut bad=apply.clone();bad["expected_plan"]["chapters"][1]["tick"]=json!(at+1);
   assert!(call(&mut c,bad).is_err());assert_eq!(c.project,baseline);assert_eq!(c.undo.len(),depth);
   if with_captions{
    let mut bad=apply.clone();bad["paths"][2]=json!(root.join("missing-mixed-chapter.png"));
    assert!(call(&mut c,bad).is_err());assert_eq!(c.project,baseline);assert_eq!(c.undo.len(),depth);
   }else{
    let mut bad=apply.clone();bad["paths"]=json!(paths);
    assert!(call(&mut c,bad).is_err());assert_eq!(c.project,baseline);
   }
   let made=call(&mut c,std::mem::take(&mut apply)).unwrap();
   let links=made["highlight_chapters915"].as_array().unwrap();assert_eq!(links.len(),3);
   let new=made["highlight_clips911"][0].as_str().unwrap().to_owned();
   let marker=links[1].as_str().unwrap().to_owned();
   let rev=c.revision;
   let side=call(&mut c,json!({"op":"prepare_digest_sidecars919","id":new,"expected_revision":rev,"expected_tick":tick})).unwrap();
   assert_eq!(side["chapters"][1],json!({"tick":at,"title":"Video"}));
   assert_eq!(side["cues"].as_array().unwrap().len(),if with_captions{3}else{0});
   call(&mut c,json!({"op":"edit_timeline_marker843","edit":{"action":"rename","id":marker,"name":"New label"},"expected_revision":rev})).unwrap();
   let rev=c.revision;
   let changed=call(&mut c,json!({"op":"prepare_digest_sidecars919","id":new,"expected_revision":rev,"expected_tick":tick})).unwrap();
   assert_eq!(changed["chapters"][1]["title"],"New label");
   c.run(Command::Undo).unwrap();c.run(Command::Undo).unwrap();crate::assert_restored_project(&c.project,&baseline);
  }

  let plan=call(&mut e,json!({"op":"preview_multi_digest_captions921","items":items,"style":"white","expected_revision":rev,"expected_tick":tick})).unwrap();
  assert_eq!(plan["captions"][1]["text"],long);assert_eq!(plan["captions"][2]["text"],long);
  assert_eq!(plan["captions"][2]["source_start"],1.0);assert_eq!(plan["digest"]["clips"][2]["source_in"],2000);
  let apply=json!({"op":"apply_multi_digest_captions921","items":items,"expected_plan":plan,"paths":paths,"expected_revision":rev,"expected_tick":tick});
  for mut bad in [apply.clone(),apply.clone(),apply.clone(),apply.clone()].into_iter().enumerate().map(|(i,mut op)|{
   match i{0=>op["expected_plan"]["captions"][2]["id"]=json!(originals[1]),1=>op["expected_plan"]["captions"][1]["text"]=json!("wrong"),2=>op["paths"][2]=json!(paths[0]),_=>op["paths"][2]=json!(root.join("missing.png"))};op
  }){
   assert!(call(&mut e,std::mem::take(&mut bad)).is_err());
   assert_eq!(e.project,before);assert_eq!(e.undo.len(),undo);assert_eq!(e.revision,rev);
  }
  let result=call(&mut e,apply).unwrap();
  let ids:Vec<String>=serde_json::from_value(result["highlight_clips911"].clone()).unwrap();
  let captions:Vec<String>=serde_json::from_value(result["highlight_captions912"].clone()).unwrap();
  assert_eq!(e.undo.len(),undo+1);assert_eq!(e.project.lanes.len(),before.lanes.len()+2);
  assert_eq!(&e.project.nodes[..before.nodes.len()],&before.nodes);
  let rev=e.revision;
  let srt=call(&mut e,json!({"op":"prepare_digest_sidecars919","id":ids[1],"expected_revision":rev,"expected_tick":tick})).unwrap();
  assert_eq!(srt["cues"].as_array().unwrap().len(),3);assert_eq!(srt["plan"]["captions"],json!(captions));
  let isolated=call(&mut e,json!({"op":"prepare_digest_export918","id":ids[1],"expected_revision":rev,"expected_tick":tick})).unwrap();
  assert_eq!(isolated["project"]["nodes"].as_array().unwrap().len(),6);
  let saved=e.project.clone();e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  e.run(Command::Redo).unwrap();assert_eq!(e.project,saved);
  e.run(Command::Load{project:serde_json::from_value(json!(saved)).unwrap()}).unwrap();
  let at=e.project.node(&captions[1]).unwrap().start;let rev=e.revision;
  call(&mut e,json!({"op":"move","ids":ids,"delta":500,"expected_revision":rev})).unwrap();
  let c=e.project.node(&captions[1]).unwrap();assert_eq!(c.start,at+500);assert_eq!(c.legacy["subtitle_link439"]["source"],ids[1]);
  let rev=e.revision;let duration=c.duration;
  call(&mut e,json!({"op":"trim","id":ids[1],"start":at+750,"duration":duration-250,"expected_revision":rev})).unwrap();
  let c=e.project.node(&captions[1]).unwrap();assert_eq!((c.start,c.duration),(at+750,duration-250));
  for path in paths.iter().chain(&media){std::fs::remove_file(path).unwrap();}
  std::fs::remove_dir(root).unwrap();
 }

 #[test] fn digest_captions912_atomic_order_trim_and_follow(){
  let root=std::env::temp_dir().join(format!("avs-digest-captions912-{}",std::process::id()));
  std::fs::create_dir_all(&root).unwrap();
  let a_png=root.join("a.png");let b_png=root.join("b.png");let wrong=root.join("wrong.png");
  image::RgbaImage::from_pixel(1280,720,image::Rgba([10,200,30,255])).save(&a_png).unwrap();
  image::RgbaImage::from_pixel(1280,720,image::Rgba([40,20,230,255])).save(&b_png).unwrap();
  image::RgbaImage::from_pixel(8,8,image::Rgba([0,0,0,0])).save(&wrong).unwrap();
  let mut e=Engine::default();
  call(&mut e,json!({"op":"add_asset","name":"Existing speech","kind":"audio","path":"captions912-qa.wav"})).unwrap();
  let media=e.project.assets[0].id.clone();let rev=e.revision;let full="あ".repeat(205);
  call(&mut e,json!({"op":"set_media_analysis","id":media,"path":"captions912-qa.wav","analysis":{"duration":12,"peak":0.2,"silence":[],"model":"saved QA","segments":[{"start":1,"end":5,"text":full},{"start":5,"end":9,"text":"候補二"}]},"expected_revision":rev})).unwrap();
  call(&mut e,json!({"op":"place","asset":media,"parent":null,"lane":"lane-1","start":1000,"duration":12000})).unwrap();
  let id=e.selection[0].clone();let rev=e.revision;
  call(&mut e,json!({"op":"trim","id":id,"start":3000,"duration":8000,"expected_revision":rev})).unwrap();
  let rev=e.revision;
  call(&mut e,json!({"op":"set_clip_media","id":id,"speed_start":2,"speed_end":2,"fade_in":0,"fade_out":0,"expected_revision":rev})).unwrap();
  let rev=e.revision;let tick=e.tick;let before=e.project.clone();let undos=e.undo.len();
  let quotes=call(&mut e,json!({"op":"plan_transcript_highlights909","id":id,"expected_revision":rev,"expected_tick":tick})).unwrap();
  assert_eq!(quotes["cues"][0]["text"].as_str().unwrap().chars().count(),180);
  let ids=[quotes["cues"][1]["id"].clone(),quotes["cues"][0]["id"].clone()];
  let preview=|style|json!({"op":"preview_transcript_highlight_caption_batch912","id":id,"cue_ids":ids,"style":style,"expected_revision":rev,"expected_tick":tick});
  assert!(call(&mut e,preview("invalid")).is_err());
  let receipt=call(&mut e,preview("mint")).unwrap();
  assert_eq!((&receipt["captions"][0]["start"],&receipt["captions"][0]["duration"]),(&json!(7000),&json!(2000)));
  assert_eq!(receipt["captions"][1],json!({"cue_id":ids[1],"start":9000,"duration":1500,"source_start":1.0,"source_end":5.0,"text":full}));
  let apply=|preview:Value,paths:Value|json!({"op":"apply_transcript_highlight_caption_batch912","id":id,"cue_ids":ids,"expected_plan":preview,"paths":paths,"expected_revision":rev,"expected_tick":tick});
  let mut changed=receipt.clone();changed["captions"][1]["text"]=json!("altered");
  for bad in [apply(changed,json!([a_png,b_png])),apply(receipt.clone(),json!([a_png,wrong])),apply(receipt.clone(),json!([a_png,a_png])),apply(receipt.clone(),json!([a_png]))]{
   assert!(call(&mut e,bad).is_err());assert_eq!((e.revision,e.undo.len(),e.project.clone()),(rev,undos,before.clone()));
  }
  let st=call(&mut e,apply(receipt,json!([a_png,b_png]))).unwrap();
  let aliases=st["highlight_clips911"].as_array().unwrap();let captions=st["highlight_captions912"].as_array().unwrap();
  assert_eq!(e.project.lanes.len(),before.lanes.len()+2);
  assert_eq!(e.project.nodes[..before.nodes.len()],before.nodes);
  assert_eq!(e.project.assets[..before.assets.len()],before.assets);
  for i in 0..2{
   let n=e.project.node(aliases[i].as_str().unwrap()).unwrap();
   let c=e.project.node(captions[i].as_str().unwrap()).unwrap();
   assert_eq!((c.start,c.duration),(n.start,n.duration));
   assert_eq!(c.legacy["subtitle_link439"]["source"],n.id);assert_eq!(c.legacy["subtitle_link439"]["status"],"linked");
   let a=e.project.assets.iter().find(|a|Some(&a.id)==c.asset.as_ref()).unwrap();
   assert_eq!(a.legacy["subtitle436"]["source_placement"],n.id);assert_eq!(a.legacy["subtitle436"]["style900"],"mint");
  }
  assert_eq!((e.revision,e.undo.len()),(rev+1,undos+1));
  let saved=e.project.clone();e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  e.run(Command::Redo).unwrap();assert_eq!(e.project,saved);
  e.run(Command::Load{project:serde_json::from_value(serde_json::to_value(&saved).unwrap()).unwrap()}).unwrap();assert_eq!(e.project,saved);
  let rev=e.revision;
  call(&mut e,json!({"op":"move","ids":[aliases[1]],"delta":250,"expected_revision":rev})).unwrap();
  let c=e.project.node(captions[1].as_str().unwrap()).unwrap();
  assert_eq!((c.start,c.duration),(9250,1500));assert_eq!(c.legacy["subtitle_link439"]["source"],aliases[1]);
  assert_eq!(e.project.nodes[0],before.nodes[0]);
  for file in [&a_png,&b_png,&wrong]{let _=std::fs::remove_file(file);}
  let _=std::fs::remove_dir(&root);
 }
}

