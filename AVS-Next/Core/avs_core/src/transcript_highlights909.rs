
//! A local model can rank validated quotes, but it cannot send timestamps or edit commands.
use super::*;
const MAX_QUOTES:usize=12;
const MAX_QUOTE_CHARS:usize=180;

#[derive(Debug,Serialize)]
pub(super) struct Quote {pub(super) id:String,start:i64,duration:i64,text:String}
#[derive(Debug,Serialize)]
pub(super) struct Plan {pub(super) cues:Vec<Quote>,total:usize}

pub(super) fn cue_id909(c:&subtitles436::Cue436)->String{format!("cue-{:016x}-{:016x}",c.source_start.to_bits(),c.source_end.to_bits())}

pub(super) fn plan(p:&Project,id:&str)->R<Plan>{
 let n=p.node(id)?;
 require(n.visible,"select a visible clip with a saved transcript")?;
 let all=subtitles436::plan(p,id)?;
 let mut eligible=Vec::new();
 for c in all{
  if c.duration<p.tick_rate||c.duration>30*p.tick_rate{continue;}
  let text:String=c.text.chars().take(MAX_QUOTE_CHARS).collect();
  if text.trim().is_empty(){continue;}
  // An opaque receipt for the exact saved source interval, scoped to the selected
  // placement and guarded by project revision. Moving a clip does not rename its cues.
  let id=cue_id909(&c);
  eligible.push(Quote{id,start:c.start,duration:c.duration,text});
 }
 let total=eligible.len();
 let cues=if total<=MAX_QUOTES{eligible}else{
  let indices:HashSet<_>=(0..MAX_QUOTES).map(|i|i*(total-1)/(MAX_QUOTES-1)).collect();
  eligible.into_iter().enumerate().filter_map(|(i,c)|indices.contains(&i).then_some(c)).collect()
 };
 Ok(Plan{cues,total})
}

pub(super) fn cue_timing909(p:&Project,id:&str,cue_id:&str)->R<(i64,i64)>{
 require(cue_id.len()==37,"invalid highlight cue receipt")?;
 let quote=plan(p,id)?.cues.into_iter().find(|c|c.id==cue_id)
  .ok_or("highlight cue is no longer available for the selected clip")?;
 Ok((quote.start,quote.duration))
}

pub(super) fn add_marker(p:&mut Project,id:&str,cue_id:&str,name:String)->R<String>{
 let (tick,_)=cue_timing909(p,id,cue_id)?;
 // Existing commit refreshes other timelines. Refuse unexpected normalization so
 // confirming a marker can never indirectly move media, subtitles or bus metadata.
 let mut check=p.clone();
 subtitle_link439::refresh(&mut check);
 scene_pose::detach_invalid(&mut check);
 daw_saved_instruments::prune(&mut check);
 require(&check==p,"other timeline metadata needs review before adding a highlight")?;
 timeline_marker843::insert_named909(p,tick,name)
}



#[cfg(test)]
mod tests {
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).map_err(|e|e.to_string())?)}
 fn fixture(segments:Value,seconds:i64)->(Engine,String) {
  let mut e=Engine::default();
  call(&mut e,json!({"op":"add_asset","name":"Saved speech","kind":"audio","path":"qa909.wav"})).unwrap();
  let aid=e.project.assets[0].id.clone();let rev=e.revision;
  call(&mut e,json!({"op":"set_media_analysis","id":aid,"path":"qa909.wav","analysis":{"duration":seconds,"peak":0.15,"silence":[],"segments":segments,"model":"saved QA"},"expected_revision":rev})).unwrap();
  call(&mut e,json!({"op":"place","asset":aid,"parent":null,"lane":"lane-1","start":1000,"duration":seconds*1000})).unwrap();
  let id=e.selection[0].clone();(e,id)
 }
 #[test] fn transcript_highlights909_trim_speed_stable_receipt_marker_only(){
  let (mut e,id)=fixture(json!([
   {"start":0.0,"end":0.8,"text":"untouched outside"},
   {"start":1.0,"end":5.0,"text":"概要と準備"},
   {"start":5.0,"end":9.0,"text":"重要な見どころ"},
   {"start":9.0,"end":9.5,"text":"short"}
  ]),12);
  let get=|e:&mut Engine|{let rev=e.revision;let tick=e.tick;call(e,json!({"op":"plan_transcript_highlights909","id":id,"expected_revision":rev,"expected_tick":tick})).unwrap()};
  let raw=get(&mut e);let stable=raw["cues"][1]["id"].as_str().unwrap().to_owned();
  let rev=e.revision;
  call(&mut e,json!({"op":"trim","id":id,"start":3000,"duration":8000,"expected_revision":rev})).unwrap();
  let rev=e.revision;
  call(&mut e,json!({"op":"set_clip_media","id":id,"speed_start":2.0,"speed_end":2.0,"fade_in":0,"fade_out":0,"expected_revision":rev})).unwrap();
  let p=get(&mut e);
  assert_eq!(p["total"],2);assert_eq!(p["cues"][0]["start"],3000);assert_eq!(p["cues"][0]["duration"],1500);
  assert_eq!(p["cues"][1],json!({"id":stable,"start":4500,"duration":2000,"text":"重要な見どころ"}));
  let rev=e.revision;let before=e.project.clone();let undo=e.undo.len();
  call(&mut e,json!({"op":"seek","tick":4500})).unwrap();
  let save=|cue:&str,name:&str,at|json!({"op":"apply_transcript_highlight_marker909","id":id,"cue_id":cue,"name":name,"expected_revision":rev,"expected_tick":at,"tick":99999});
  assert!(call(&mut e,save(&stable,"QA",0)).is_err());
  assert!(call(&mut e,save(&"x".repeat(37),"QA",4500)).is_err());
  assert!(call(&mut e,save(&stable,"Unsafe\nname",4500)).is_err());
  assert_eq!(e.project,before);
  let v=call(&mut e,save(&stable," 見どころ ",4500)).unwrap();
  let markers=timeline_marker843::read(&e.project).unwrap();
  assert_eq!(markers.len(),1);
  assert_eq!(v["highlight_marker909"],markers[0].id);
  assert_eq!((markers[0].tick,markers[0].name.as_str()),(4500,"見どころ"));
  assert_eq!((e.revision,e.undo.len(),e.tick),(rev+1,undo+1,4500));
  assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.assets,before.assets);assert_eq!(e.project.lanes,before.lanes);
  assert!(call(&mut e,save(&stable,"QA",4500)).is_err());
  let mut duplicate=save(&stable,"見どころ",4500);duplicate["expected_revision"]=json!(e.revision);
  assert!(call(&mut e,duplicate).is_err());
  let after=e.project.clone();
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
  e.run(Command::Load{project:serde_json::from_str(&serde_json::to_string(&after).unwrap()).unwrap()}).unwrap();assert_eq!(e.project,after);
 }
 #[test] fn transcript_highlights909_bounded_sampling(){
  let rows:Vec<_>=(0..20).map(|k|json!({"start":2*k,"end":2*k+2,"text":"あ".repeat(250)})).collect();
  let (e,id)=fixture(json!(rows),40);let plan=plan(&e.project,&id).unwrap();
  assert_eq!((plan.total,plan.cues.len()),(20,12));
  assert_eq!((plan.cues[0].start,plan.cues[11].start),(1000,39000));
  assert!(plan.cues.windows(2).all(|w|w[0].start<w[1].start&&w[0].id!=w[1].id));
  assert!(plan.cues.iter().all(|cue|cue.text.chars().count()==180));
 }
}

