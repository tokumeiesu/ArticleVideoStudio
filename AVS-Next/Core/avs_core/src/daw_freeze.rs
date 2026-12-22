//! Reversible, placement-local render of the existing legacy plugin instrument worker.
//! Project playback never loads a native plugin. The original SMF remains editable.
use super::*;
use sha2::{Digest,Sha256};
use std::{io::Read,path::Path};
pub(crate) const KEY:&str="midi_plugin_render_v1";
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Rendered {pub path:String,pub source_sha256:String,pub audio_sha256:String,pub label:String}
fn hash_valid(s:&str)->bool{s.len()==64&&s.bytes().all(|b|b.is_ascii_hexdigit()&&!b.is_ascii_uppercase())}
fn hash_file(path:&str,limit:usize)->R<String>{
 let f=std::fs::File::open(path).map_err(|e|e.to_string())?;
 let mut bytes=Vec::new();f.take((limit+1)as u64).read_to_end(&mut bytes).map_err(|e|e.to_string())?;
 require(!bytes.is_empty()&&bytes.len()<=limit,"render source file size")?;Ok(hash_bytes(&bytes))
}
pub(crate) fn hash_bytes(bytes:&[u8])->String{format!("{:x}",Sha256::digest(bytes))}
fn validate_render(r:&Rendered)->R<()>{require(r.path.len()<=32768&&Path::new(&r.path).is_absolute()&&Path::new(&r.path).extension().and_then(|x|x.to_str())==Some("opus")&&hash_valid(&r.source_sha256)&&hash_valid(&r.audio_sha256)&&valid_name(&r.label),"invalid MIDI plugin render")}
pub(crate) fn binding(asset:&Asset)->R<Option<Rendered>>{
 let Some(v)=asset.legacy.get(KEY)else{return Ok(None)};
 require(asset.kind=="midi","plugin render requires MIDI")?;
 let r:Rendered=serde_json::from_value(v.clone()).map_err(|e|e.to_string())?;validate_render(&r)?;Ok(Some(r))
}
pub(crate) fn verify_source(asset:&Asset,r:&Rendered)->R<()>{require(hash_file(&asset.path,16*1024*1024)?==r.source_sha256,"MIDI changed since plugin render; re-render or restore built-in source")}
pub(crate) fn set(p:&mut Project,id:&str,render:Option<(String,String,String)>)->R<()> {
 p.editable(id)?;let old=p.node(id)?.asset.clone().ok_or("missing MIDI placement")?;
 let mut a=p.assets.iter().find(|a|a.id==old&&a.kind=="midi").ok_or("missing MIDI asset")?.clone();
 if let Some((path,source_sha256,label))=render{
  require(!daw_chord_follow::enabled(p.node(id)?),"disable chord follow before rendering plugin")?;
  let r=Rendered{audio_sha256:hash_file(&path,64*1024*1024)?,path,source_sha256,label};validate_render(&r)?;verify_source(&a,&r)?;
  let score=midi::Score::read(&a.path)?;require(score.metadata().get("midi_score")==a.legacy.get("midi_score"),"MIDI score metadata changed")?;
  let frames=wave::validate_plugin_render(&r)?;require(media_source::duration_ticks(frames,audio::RATE,p.tick_rate)? >= score.duration(p.tick_rate),"plugin audio shorter than MIDI score")?;
  asset_meta(&mut a).insert(KEY.into(),serde_json::to_value(r).map_err(|e|e.to_string())?);
 }else{require(binding(&a)?.is_some(),"MIDI placement has no rendered plugin")?;asset_meta(&mut a).remove(KEY);}
 // Same copy-on-write contract as EditMidiPlacement: never modify another placement or pool original.
 let fork=a.legacy.get("GeneralPurpose").and_then(Value::as_bool)==Some(true)||p.nodes.iter().any(|n|n.id!=id&&n.asset.as_deref()==Some(old.as_str()));
 if fork{a.id=p.id("asset")?;a.legacy["GeneralPurpose"]=json!(false);p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(a.id.clone());p.assets.push(a);}else{*p.assets.iter_mut().find(|v|v.id==old).unwrap()=a;}
 Ok(())
}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn render_placement_cow_undo_and_mixer(){
  let dir=std::env::temp_dir().join(format!("avs-plugin-render-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir_all(&dir).unwrap();
  let smf=dir.join("score.mid");let opus=dir.join("render.opus");
  let mut score=midi::Score::empty(120.);score.notes.push(midi::Note{id:1,track:0,channel:0,pitch:60,velocity:100,start:0,length:480,lyric:"あ".into()});score.write_new(smf.to_str().unwrap()).unwrap();let score=midi::Score::read(smf.to_str().unwrap()).unwrap();
  let frames=score.duration(48000) as usize+1;opus_audio::encode_file(&opus,2,frames,|_,out|{for (i,v) in out.iter_mut().enumerate(){*v=0.2*(i as f32*0.04).sin();}Ok(())}).unwrap();
  let mut e=Engine::default();let a=Asset{id:"midi-original".into(),name:"Score".into(),kind:"midi".into(),path:smf.to_str().unwrap().into(),legacy:{let mut m=score.metadata();m["midi_voice_provider"]=json!("OpenUtau");m}};e.project.assets.push(a.clone());
  for (i,start) in [0,score.duration(1000)].into_iter().enumerate(){e.project.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:format!("note-{i}"),name:"Score".into(),parent:None,lane:"lane-1".into(),start,duration:score.duration(1000),source_in:0,asset:Some(a.id.clone()),locked:false,visible:true,legacy:Value::Null});}
  let rev=e.revision;let hash=hash_file(&a.path,16*1024*1024).unwrap();let bad=e.project.clone();
  assert!(e.run(Command::SetMidiPluginRender{id:"note-0".into(),path:Some(opus.to_str().unwrap().into()),source_sha256:Some("0".repeat(64)),label:Some("test".into()),expected_revision:rev}).is_err());assert_eq!(e.project,bad);
  e.run(Command::SetMidiPluginRender{id:"note-0".into(),path:Some(opus.to_str().unwrap().into()),source_sha256:Some(hash),label:Some("test".into()),expected_revision:rev}).unwrap();
  assert_eq!(e.project.nodes[1].asset.as_deref(),Some("midi-original"));assert_ne!(e.project.nodes[0].asset,e.project.nodes[1].asset);let bound=e.project.clone();
  // Playback opens a separate Core from serialized project data. Exercise that exact load path.
  let mut reopened=Engine::default();reopened.run(Command::Load{project:bound.clone()}).unwrap();
  assert_eq!(reopened.project,bound);
  let mut stream=wave::PcmStream::open(&reopened.project,0,100).unwrap();assert_eq!(stream.meters()["warnings"],json!([]));let mut samples=[0.;1024];assert_eq!(stream.pull(&mut samples).unwrap(),512);assert!(samples.iter().any(|v|v.abs()>0.05));
  let rev=e.revision;e.run(Command::SetMidiPluginRender{id:"note-0".into(),path:None,source_sha256:None,label:None,expected_revision:rev}).unwrap();assert!(binding(e.project.assets.iter().find(|a|Some(&a.id)==e.project.nodes[0].asset.as_ref()).unwrap()).unwrap().is_none());
  e.run(Command::Undo).unwrap();assert_eq!(e.project,bound);drop(stream);
  let mut offline=wave::PcmStream::open_export(&reopened.project,0,100).unwrap();offline.pull(&mut samples).unwrap();assert!(samples.iter().any(|v|v.abs()>0.05));drop(offline);
  std::fs::remove_file(&opus).unwrap();let mut lost=Engine::default();lost.run(Command::Load{project:bound}).unwrap();
  let singer=lost.project.assets.iter().find(|a|Some(&a.id)==lost.project.nodes[0].asset.as_ref()).unwrap();assert!(binding(singer).unwrap().is_none());assert!(singer.legacy["midi_render_recovery601"].as_str().unwrap().contains("render file missing"));
  let mut silent=wave::PcmStream::open(&lost.project,0,100).unwrap();silent.pull(&mut samples).unwrap();assert!(samples.iter().all(|v|*v==0.));assert!(!silent.meters()["warnings"].as_array().unwrap().is_empty());drop(silent);std::fs::remove_dir_all(dir).unwrap();
 }
}
