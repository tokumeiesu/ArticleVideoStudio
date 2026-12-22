
//! Open a confirmed digest with a measured app-generated narration WAV and no timeline overwrite.
use super::*;
use transcript_extract910::BatchReceipt911;
use transcript_digest_captions912::{CaptionReceipt912,DigestCaptionReceipt912};

#[derive(Clone,Debug,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Narration913{path:String,text:String,provider:String,style_id:u32}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Intro913{
 start:i64,duration:i64,end:i64,lane:String,lane_name:String,text:String,provider:String,style_id:u32,source_sha256:String,
}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
struct CaptionOverlay913{caption_lane_name:String,style:String,captions:Vec<CaptionReceipt912>}
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Receipt913 {intro:Intro913,digest:BatchReceipt911,captions:Option<CaptionOverlay913>}

struct Checked913 {receipt:Receipt913,base_digest:BatchReceipt911,base_captions:Option<DigestCaptionReceipt912>}

fn check(p:&Project,id:&str,cue_ids:&[String],style:Option<&str>,n:&Narration913)->R<Checked913>{
 require(!n.text.trim().is_empty()&&n.text.len()<=2048&&n.text.chars().count()<=512&&!n.text.contains('\0')
   &&matches!(n.provider.as_str(),"VOICEVOX"|"AivisSpeech"|"重音テト（話し声風）")
   &&n.path.len()<=32768,"invalid opening narration text, engine or path")?;
 let base_captions=style.map(|s|transcript_digest_captions912::preview(p,id,cue_ids,s)).transpose()?;
 let base_digest=match &base_captions{
  Some(c)=>c.digest.clone(),
  None=>transcript_extract910::preview_batch911(p,id,cue_ids)?,
 };
 let k=base_digest.clips.len();
 let subtitle_count=base_captions.as_ref().map_or(0,|c|c.captions.len());
 let new_lanes=2+usize::from(base_captions.is_some());
 require(p.lanes.len().checked_add(new_lanes).is_some_and(|n|n<=256)
   &&p.nodes.len().checked_add(k+subtitle_count+1).is_some_and(|n|n<=MAX_ITEMS)
   &&p.assets.len().checked_add(subtitle_count+1).is_some_and(|n|n<=MAX_ITEMS),
   "opening narration needs room for all new lanes and placements")?;
 let (duration,source_sha256)=wave::measure_intro_wav913(std::path::Path::new(&n.path),p.tick_rate)?;
 let start=base_digest.start;
 let end=start.checked_add(duration).filter(|&at|at<=MAX_TIME).ok_or("opening narration exceeds timeline")?;
 let lane_name=transcript_extract910::unique_lane_name910(p,"冒頭ナレーション")?;
 let intro=Intro913{start,duration,end,lane:"new".into(),lane_name,text:n.text.clone(),provider:n.provider.clone(),
  style_id:n.style_id,source_sha256};
 let mut digest=base_digest.clone();
 transcript_extract910::shift_batch913(&mut digest,duration)?;
 let captions=base_captions.as_ref().map(|base|{
  let mut captions=base.captions.clone();
  transcript_digest_captions912::shift_rows913(&mut captions,duration)?;
  Ok::<_,String>(CaptionOverlay913{caption_lane_name:base.caption_lane_name.clone(),style:base.style.clone(),captions})
 }).transpose()?;
 Ok(Checked913{receipt:Receipt913{intro,digest,captions},base_digest,base_captions})
}

pub(super) fn preview(p:&Project,id:&str,cue_ids:&[String],style:Option<&str>,n:&Narration913)->R<Receipt913>{
 Ok(check(p,id,cue_ids,style,n)?.receipt)
}

pub(super) fn apply(p:&mut Project,id:&str,cue_ids:&[String],n:Narration913,expected:Receipt913,paths:Vec<String>)->R<(Vec<String>,Vec<String>,String)>{
 let style=expected.captions.as_ref().map(|v|v.style.as_str());
 let Checked913{receipt,base_digest,base_captions}=check(p,id,cue_ids,style,&n)?;
 require(receipt==expected,"opening narration or approved highlight proposal changed; review again")?;
 let (aliases,captions)=match base_captions{
  Some(base)=>transcript_digest_captions912::apply_shifted913(p,id,cue_ids,base,paths,receipt.intro.duration)?,
  None=>{
   require(paths.is_empty(),"caption images require a captioned proposal")?;
   (transcript_extract910::apply_batch_shifted913(p,id,cue_ids,base_digest,receipt.intro.duration)?,vec![])
  }
 };
 let intro=receipt.intro;
 let lane=p.id("lane")?;let asset=p.id("asset")?;let node=p.id("placement")?;
 let name="冒頭ナレーション".to_owned();
 p.lanes.push(Lane{id:lane.clone(),name:intro.lane_name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});
 p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"audio".into(),path:n.path,
  legacy:json!({"speech":{"provider":n.provider,"style_id":n.style_id,"text":n.text},"audio_seconds":intro.duration as f64/p.tick_rate as f64})});
 p.nodes.push(Node{id:node.clone(),name,parent:None,lane,start:intro.start,duration:intro.duration,source_in:0,
  asset:Some(asset),locked:false,visible:true,time_locked:false,folder_kind:None,transform:visual::Transform::default(),transform_keys:vec![],legacy:Value::Null});
 Ok((aliases,captions,node))
}



#[cfg(test)] mod tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).map_err(|e|e.to_string())?)}
 fn wav(path:&std::path::Path,sample:i16){
  let data=sample.to_le_bytes().repeat(6000);
  let mut f=Vec::new();f.extend_from_slice(b"RIFF");f.extend_from_slice(&(36u32+data.len() as u32).to_le_bytes());
  f.extend_from_slice(b"WAVEfmt ");f.extend_from_slice(&16u32.to_le_bytes());f.extend_from_slice(&1u16.to_le_bytes());
  f.extend_from_slice(&1u16.to_le_bytes());f.extend_from_slice(&24000u32.to_le_bytes());f.extend_from_slice(&48000u32.to_le_bytes());
  f.extend_from_slice(&2u16.to_le_bytes());f.extend_from_slice(&16u16.to_le_bytes());f.extend_from_slice(b"data");
  f.extend_from_slice(&(data.len() as u32).to_le_bytes());f.extend_from_slice(&data);
  std::fs::write(path,f).unwrap();
 }
 #[test] fn intro913_wav_receipt_caption_and_plain_atomic_follow(){
  let dir=std::env::temp_dir().join(format!("avs-intro913-{}",std::process::id()));
  std::fs::create_dir_all(&dir).unwrap();
  let wav_file=dir.join("intro.wav");wav(&wav_file,120);
  let a=dir.join("a.png");let b=dir.join("b.png");
  for file in [&a,&b]{image::RgbaImage::from_pixel(1280,720,image::Rgba([110,70,180,255])).save(file).unwrap();}
  let mut e=Engine::default();
  call(&mut e,json!({"op":"add_asset","name":"existing.wav","kind":"audio","path":"existing-913-qa.wav"})).unwrap();
  let asset=e.project.assets[0].id.clone();let rev=e.revision;
  call(&mut e,json!({"op":"set_media_analysis","id":asset,"path":"existing-913-qa.wav","analysis":{"duration":12,"peak":0.2,"silence":[],"model":"saved","segments":[{"start":1,"end":5,"text":"前半"},{"start":5,"end":9,"text":"後半"}]},"expected_revision":rev})).unwrap();
  call(&mut e,json!({"op":"place","asset":asset,"parent":null,"lane":"lane-1","start":1000,"duration":12000})).unwrap();
  let source=e.selection[0].clone();let rev=e.revision;
  call(&mut e,json!({"op":"trim","id":source,"start":3000,"duration":8000,"expected_revision":rev})).unwrap();
  let rev=e.revision;
  call(&mut e,json!({"op":"set_clip_media","id":source,"speed_start":2,"speed_end":2,"fade_in":0,"fade_out":0,"expected_revision":rev})).unwrap();
  let rev=e.revision;let tick=e.tick;let before=e.project.clone();let undone=e.undo.len();
  let p=call(&mut e,json!({"op":"plan_transcript_highlights909","id":source,"expected_revision":rev,"expected_tick":tick})).unwrap();
  let ids=[p["cues"][1]["id"].clone(),p["cues"][0]["id"].clone()];
  let n=json!({"path":wav_file,"provider":"VOICEVOX","style_id":3,"text":"見どころを紹介します。"});
  let get=|caption_style:Value,rev|json!({"op":"preview_transcript_highlight_intro913","id":source,"cue_ids":ids,"caption_style":caption_style,"narration":n,"expected_revision":rev,"expected_tick":tick});
  let apply=|receipt:Value,paths:Value,rev|json!({"op":"apply_transcript_highlight_intro913","id":source,"cue_ids":ids,"narration":n,"expected_plan":receipt,"paths":paths,"expected_revision":rev,"expected_tick":tick});
  let draft=call(&mut e,get(json!("mint"),rev)).unwrap();
  assert_eq!((&draft["intro"]["start"],&draft["intro"]["duration"],&draft["intro"]["end"]),(&json!(7000),&json!(250),&json!(7250)));
  assert_eq!(draft["digest"]["start"],7250);assert_eq!(draft["digest"]["clips"][1]["start"],9250);
  assert_eq!(draft["captions"]["captions"][0]["start"],7250);assert_eq!(draft["captions"]["captions"][1]["start"],9250);
  let mut tamper=draft.clone();tamper["intro"]["duration"]=json!(251);
  assert!(call(&mut e,apply(tamper,json!([a,b]),rev)).is_err());
  assert!(call(&mut e,apply(draft.clone(),json!([a]),rev)).is_err());
  wav(&wav_file,130);
  let same_duration=call(&mut e,get(json!("mint"),rev)).unwrap();
  assert_eq!(same_duration["intro"]["duration"],draft["intro"]["duration"]);
  assert_ne!(same_duration["intro"]["source_sha256"],draft["intro"]["source_sha256"]);
  assert!(call(&mut e,apply(draft.clone(),json!([a,b]),rev)).is_err());
  wav(&wav_file,0);assert!(call(&mut e,get(json!("mint"),rev)).is_err());
  wav(&wav_file,120);assert_eq!((e.project.clone(),e.revision,e.undo.len()),(before.clone(),rev,undone));
  let used=call(&mut e,apply(draft,json!([a,b]),rev)).unwrap();
  let intro=e.project.node(used["highlight_intro913"].as_str().unwrap()).unwrap();
  assert_eq!((intro.start,intro.duration),(7000,250));
  assert_eq!(e.project.lanes.len(),before.lanes.len()+3);
  assert_eq!(e.project.nodes[..before.nodes.len()],before.nodes);
  assert_eq!(e.project.assets[..before.assets.len()],before.assets);
  let aa=used["highlight_clips911"].as_array().unwrap();let cc=used["highlight_captions912"].as_array().unwrap();
  for i in 0..2{
   let alias=e.project.node(aa[i].as_str().unwrap()).unwrap();let cap=e.project.node(cc[i].as_str().unwrap()).unwrap();
   assert_eq!((alias.start,alias.duration),(cap.start,cap.duration));assert_eq!(cap.legacy["subtitle_link439"]["source"],alias.id);
  }
  assert_eq!((e.revision,e.undo.len()),(rev+1,undone+1));
  let after=e.project.clone();e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
  e.run(Command::Load{project:serde_json::from_value(serde_json::to_value(&after).unwrap()).unwrap()}).unwrap();
  assert_eq!(e.project,after);
  e.run(Command::Load{project:before}).unwrap();
  call(&mut e,json!({"op":"select","ids":[source]})).unwrap();
  call(&mut e,json!({"op":"seek","tick":tick})).unwrap();
  let rev=e.revision;let plain=call(&mut e,get(Value::Null,rev)).unwrap();assert!(plain["captions"].is_null());
  assert!(call(&mut e,apply(plain.clone(),json!([a]),rev)).is_err());
  let out=call(&mut e,apply(plain,json!([]),rev)).unwrap();
  assert_eq!(out["highlight_captions912"],json!([]));
  assert_eq!(out["highlight_clips911"].as_array().unwrap().len(),2);
  assert_eq!(e.project.lanes.len(),3);
  for file in [&a,&b,&wav_file]{let _=std::fs::remove_file(file);}
  let _=std::fs::remove_dir(&dir);
 }
}

