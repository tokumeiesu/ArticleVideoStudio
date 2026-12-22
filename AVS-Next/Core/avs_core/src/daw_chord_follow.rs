//! Translation of legacy AlignChords362 / ToggleChordFollow364. Placement-local,
//! non-destructive, evaluated from the current project snapshot for playback/export.
use super::*;
use std::collections::BTreeMap;
pub(crate) const KEY:&str="daw_chord_follow_v1";
pub(crate) fn enabled(n:&Node)->bool{n.legacy.get(KEY).and_then(Value::as_bool)==Some(true)}
fn chord(a:&Asset)->bool{a.legacy.get("Usage").and_then(Value::as_str)==Some("コード")||a.legacy.pointer("/midi_daw_settings/chord_track").and_then(Value::as_bool)==Some(true)}
fn looped(p:&Project,n:&Node)->bool{p.lanes.iter().any(|l|l.id==n.lane&&l.loop_enabled)}
fn eligible(p:&Project,n:&Node,a:&Asset)->R<()> {
 require(a.kind=="midi"&&!chord(a)&&a.legacy.get("midi_voice_provider").is_none()&&!matches!(a.legacy.get("Usage").and_then(Value::as_str),Some("ドラム"|"歌声"))&&a.legacy.get("midi_default_channel").and_then(Value::as_u64)!=Some(9),"chord follow requires an instrument MIDI")?;
 require(n.parent.is_none()&&n.source_in==0&&!looped(p,n),"chord follow requires root, untrimmed, non-looping MIDI")?;
 require(daw_freeze::binding(a)?.is_none(),"remove rendered plugin assignment before chord follow")
}
pub(crate) fn validate(n:&Node)->R<()> {require(n.legacy.get(KEY).map_or(true,Value::is_boolean),"invalid chord follow flag")}
pub(crate) fn set(p:&mut Project,id:&str,on:bool)->R<()> {
 p.editable(id)?;let n=p.node(id)?;
 if on{let a=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).ok_or("missing MIDI asset")?;eligible(p,n,a)?;let s=midi::Score::read(&a.path)?;require(s.notes.iter().any(|n|n.channel!=9),"chord follow requires pitched notes")?;}
 let n=p.nodes.iter_mut().find(|n|n.id==id).ok_or("missing placement")?;
 if on{if !n.legacy.is_object(){n.legacy=json!({});}n.legacy[KEY]=json!(true);}else if let Some(m)=n.legacy.as_object_mut(){m.remove(KEY);}Ok(())
}
// Store only endpoints; sweep all active pitch classes, including overlapping chords.
#[derive(Default)]pub(crate) struct Regions{edges:Vec<(f64,u8,i32)>}
impl Regions{
 pub(crate) fn build(p:&Project)->R<Self>{
  let mut r=Self::default();let rate=p.tick_rate as f64;let mut count=0usize;
  for n in &p.nodes{if n.parent.is_some()||!n.visible||looped(p,n){continue}
   let Some(a)=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref())else{continue};if a.kind!="midi"||!chord(a){continue}
   count+=1;require(count<=128,"chord source placement limit")?;
   let s=midi::Score::read(&a.path)?;let clock=s.clock();let source=n.source_in as f64/rate;let origin=n.start as f64/rate;let duration=n.duration as f64/rate;
   for note in &s.notes{if note.channel==9{continue}let start=(s.at(&clock,note.start)-source).max(0.);let end=(s.at(&clock,note.start+note.length)-source).min(duration);if end>start{require(r.edges.len()<32768,"chord region limit")?;r.edges.push((origin+start,note.pitch%12,1));r.edges.push((origin+end,note.pitch%12,-1));}}
  }r.edges.sort_by(|a,b|a.0.total_cmp(&b.0));Ok(r)
 }
 fn masks(&self,starts:&[(f64,usize)])->Vec<u16>{let mut result=vec![0;starts.len()];let mut counts=[0i32;12];let mut pos=0;for &(time,i) in starts{while pos<self.edges.len()&&self.edges[pos].0<=time{let (_,pc,d)=self.edges[pos];counts[pc as usize]+=d;pos+=1;}result[i]=counts.iter().enumerate().fold(0,|m,(pc,&n)|if n>0{m|(1u16<<pc)}else{m});}result}
 pub(crate) fn align(&self,p:&Project,n:&Node,a:&Asset,score:&mut midi::Score)->R<()> {
  eligible(p,n,a)?;let clock=score.clock();let origin=n.start as f64/p.tick_rate as f64;
  let mut starts:Vec<_>=score.notes.iter().enumerate().map(|(i,n)|(origin+score.at(&clock,n.start),i)).collect();starts.sort_by(|a,b|a.0.total_cmp(&b.0));let masks=self.masks(&starts);apply_masks(&mut score.notes,&masks);score.bytes()?;Ok(())
 }
}
fn apply_masks(notes:&mut [midi::Note],masks:&[u16]){
 // Index current pitches. Match legacy sequential mutation and lower-note tie break.
 let mut groups:BTreeMap<(usize,u8,u8),Vec<usize>>=BTreeMap::new();for(i,n)in notes.iter().enumerate(){groups.entry((n.track,n.channel,n.pitch)).or_default().push(i);}
 for i in 0..notes.len(){let n=&notes[i];let mask=masks[i];if n.channel==9||mask==0{continue}
  let (track,ch,old,start,end)=(n.track,n.channel,n.pitch,n.start,n.start+n.length);
  let mut candidates:Vec<u8>=(0..=127).filter(|p|mask&(1u16<<(p%12))!=0).collect();candidates.sort_by_key(|&p|(p.abs_diff(old),p));
  let next=candidates.into_iter().find(|&p|!groups.get(&(track,ch,p)).is_some_and(|ids|ids.iter().any(|&j|j!=i&&notes[j].start<end&&notes[j].start+notes[j].length>start)));
  if let Some(p)=next.filter(|&p|p!=old){if let Some(ids)=groups.get_mut(&(track,ch,old)){ids.retain(|&j|j!=i);}groups.entry((track,ch,p)).or_default().push(i);notes[i].pitch=p;}
 }
}
#[cfg(test)]mod tests{
 use super::*;
 fn note(id:u32,pitch:u8,start:u64,length:u64,channel:u8)->midi::Note{midi::Note{id,track:0,channel,pitch,start,length,velocity:100,lyric:String::new()}}
 #[test]fn nearest_tie_collision_drum_and_gap(){let mut n=vec![note(1,61,0,480,0),note(2,60,0,480,0),note(3,61,480,480,0),note(4,61,960,480,9),note(5,61,1440,480,0)];apply_masks(&mut n,&[5,5,5,5,0]);assert_eq!(n.iter().map(|n|n.pitch).collect::<Vec<_>>(),vec![62,60,60,61,61]);}
 #[test]fn active_half_open_and_overlap(){let mut r=Regions{edges:vec![(0.,0,1),(1.,0,1),(2.,0,-1),(2.,4,1),(3.,0,-1),(4.,4,-1)]};r.edges.sort_by(|a,b|a.0.total_cmp(&b.0));assert_eq!(r.masks(&[(0.,0),(1.,1),(2.,2),(3.,3),(4.,4)]),vec![1,1,17,16,0]);}
 #[test]fn placement_undo_and_pcm(){let d=std::env::temp_dir().join(format!("avs-chord-follow-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir_all(&d).unwrap();let mut e=Engine::default();let call=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  for (i,start) in [0,0,2000].into_iter().enumerate(){let mut s=midi::Score::empty(120.);s.notes=vec![note(1,if i==0{60}else{61},0,1920,0)];let path=d.join(format!("{i}.mid"));s.write_new(path.to_str().unwrap()).unwrap();call(&mut e,json!({"op":"add_asset","name":format!("m{i}"),"kind":"midi","path":path})).unwrap();let a=e.project.assets.last_mut().unwrap();if i==0{a.legacy["Usage"]=json!("コード");}let id=a.id.clone();call(&mut e,json!({"op":"place","asset":id,"parent":null,"lane":"lane-1","start":start,"duration":2000})).unwrap();}
  let id=e.project.nodes[1].id.clone();let rev=e.revision;call(&mut e,json!({"op":"set_daw_chord_follow","id":id,"enabled":true,"expected_revision":rev})).unwrap();let p=&e.project;let n=&p.nodes[1];let a=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).unwrap();let original=midi::Score::read(&a.path).unwrap();let r=Regions::build(p).unwrap();let mut adjusted=original.clone();r.align(p,n,a,&mut adjusted).unwrap();assert_eq!(adjusted.notes[0].pitch,60);assert_eq!(original.notes[0].pitch,61);assert_ne!(midi::pcm(a,4*1024*1024).unwrap(),midi::pcm_for_placement(p,n,a,Some(&r),4*1024*1024).unwrap());call(&mut e,json!({"op":"undo"})).unwrap();assert!(!enabled(&e.project.nodes[1]));std::fs::remove_dir_all(d).unwrap();}
}
