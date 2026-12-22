//! Port of StudioMidiScoreR136m and StudioMidiRenderR137. Preserve SMF
//! non-note events, track boundaries and tempo; audition uses the legacy additive synth.
use crate::{require,R,Asset};
use serde::{Deserialize,Serialize};
use serde_json::{json,Value};
use std::{collections::{BTreeMap,HashMap,HashSet,VecDeque},fs,io::{Read,Write}};
const MAX_FILE:usize=16*1024*1024;
const MAX_TICK:u64=100_000_000;
const MAX_NOTES:usize=4096; // bounded project snapshots / synth
const RATE:usize=48000;
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
pub struct Note{pub id:u32,pub track:usize,pub channel:u8,pub pitch:u8,pub velocity:u8,pub start:u64,pub length:u64,#[serde(default)]pub lyric:String}
#[derive(Clone,Debug,PartialEq)]
struct Event{tick:u64,order:usize,bytes:Vec<u8>}
#[derive(Clone,Debug)]
pub struct Score{format:u16,ppq:u16,pub notes:Vec<Note>,tracks:Vec<Vec<Event>>,ends:Vec<u64>}
struct Reader<'a>{b:&'a[u8],p:usize}
impl<'a> Reader<'a>{
 fn take(&mut self,n:usize)->R<&'a[u8]>{let end=self.p.checked_add(n).ok_or("MIDI size")?;let b=self.b.get(self.p..end).ok_or("truncated MIDI")?;self.p=end;Ok(b)}
 fn byte(&mut self)->R<u8>{Ok(self.take(1)?[0])}
 fn u16(&mut self)->R<u16>{Ok(u16::from_be_bytes(self.take(2)?.try_into().unwrap()))}
 fn u32(&mut self)->R<u32>{Ok(u32::from_be_bytes(self.take(4)?.try_into().unwrap()))}
 fn vlq(&mut self)->R<u64>{let mut v=0;for _ in 0..4{let b=self.byte()?;v=v*128+(b&127) as u64;if b<128{return Ok(v)}}Err("invalid MIDI VLQ".into())}
 fn done(&self)->bool{self.p==self.b.len()}
}
fn vlq(b:&mut Vec<u8>,mut v:u64){let mut x=[0;4];let mut i=3;x[i]=(v&127) as u8;v>>=7;while v>0{i-=1;x[i]=(v&127) as u8|128;v>>=7;}b.extend_from_slice(&x[i..]);}
fn meta(t:u8,p:&[u8])->Vec<u8>{let mut b=vec![255,t];vlq(&mut b,p.len() as u64);b.extend_from_slice(p);b}
fn lyric_valid(s:&str)->bool{s.chars().count()<=128&&s.len()<=512&&!s.chars().any(char::is_control)}
fn is_lyric(e:&Event)->bool{e.bytes.starts_with(&[255,5])}
impl Score{
 pub fn empty(bpm:f64)->Self{let us=(60_000_000./bpm).round() as u32;Self{format:0,ppq:480,notes:vec![],tracks:vec![vec![Event{tick:0,order:0,bytes:meta(0x51,&us.to_be_bytes()[1..])},Event{tick:0,order:1,bytes:meta(0x58,&[4,2,24,8])}]],ends:vec![7680]}}
 /// A bounded original phrase from the local LLM. Grid units are 1/16 notes.
 pub fn generated463(bpm:u16,bars:u8,program:u8,rows:&[[u64;4]])->R<Self>{
  require((40..=240).contains(&bpm)&&matches!(bars,1|2|4)&&program<128&&(1..=32).contains(&rows.len()),"generated MIDI parameters")?;
  let limit=bars as u64*16;let mut s=Self::empty(bpm as f64);s.ends[0]=limit*120;s.set_program(0,program)?;
  for [start,length,pitch,velocity] in rows.iter().copied(){
   require(start<limit&&length>0&&length<=limit-start&&(24..=96).contains(&pitch)&&(1..=127).contains(&velocity),"generated MIDI note range")?;
   s.notes.push(Note{id:s.notes.len() as u32+1,track:0,channel:0,pitch:pitch as u8,velocity:velocity as u8,start:start*120,length:length*120,lyric:String::new()});
  }
  s.validate()?;Ok(s)
 }
 /// SMF format 1: tempo track, melody, bass and optional GM percussion.
 pub fn generated464(bpm:u16,bars:u8,program:u8,parts:&[Vec<[u64;4]>])->R<Self>{
  require((40..=240).contains(&bpm)&&matches!(bars,1|2|4)&&program<128&&matches!(parts.len(),2|3),"generated arrangement parameters")?;
  let limit=bars as u64*16;let mut s=Self::empty(bpm as f64);s.format=1;s.ends[0]=limit*120;
  for (i,rows) in parts.iter().enumerate(){
   require((1..=16).contains(&rows.len()),"generated arrangement note count")?;
   let track=i+1;let channel:u8=[0,1,9][i];let mut events=vec![Event{tick:0,order:0,bytes:meta(3,["Melody","Bass","Drums"][i].as_bytes())}];
   if i<2{events.push(Event{tick:0,order:1,bytes:vec![0xc0|channel,if i==0{program}else{32} ]});}
   s.tracks.push(events);s.ends.push(limit*120);
   let range=match i{0=>24..=96,1=>24..=60,_=>35..=81};
   let mut ends=[0u64;128];
   let mut ordered=rows.clone();ordered.sort_unstable_by_key(|n|n[0]);
   for [start,length,pitch,velocity] in ordered{
    require(start<limit&&length>0&&length<=limit-start&&range.contains(&pitch)&&(1..=127).contains(&velocity),"generated arrangement note range")?;
    // SMF note-off is keyed by channel and pitch, not by an individual
    // note ID. An overlap in a generated part is ambiguous on playback.
    let end=&mut ends[pitch as usize];
    require(start>=*end,"overlapping generated arrangement notes")?;
    *end=start+length;
    s.notes.push(Note{id:s.notes.len() as u32+1,track,channel,pitch:pitch as u8,velocity:velocity as u8,start:start*120,length:length*120,lyric:String::new()});
   }
  }
  s.validate()?;Ok(s)
 }
 /// Split only a validated generated arrangement into ordinary SMF format 0 scores.
 pub fn generated_parts465(bpm:u16,bars:u8,program:u8,parts:&[Vec<[u64;4]>])->R<Vec<Self>>{
  let combined=Self::generated464(bpm,bars,program,parts)?;
  let mut scores=Vec::with_capacity(parts.len());
  for track in 1..combined.tracks.len(){
   let mut events=combined.tracks[0].clone();events.extend(combined.tracks[track].iter().cloned());
   let notes=combined.notes.iter().filter(|n|n.track==track).enumerate().map(|(i,n)|{let mut n=n.clone();n.track=0;n.id=i as u32+1;n}).collect();
   let score=Self{format:0,ppq:combined.ppq,notes,tracks:vec![events],ends:vec![combined.ends[track]]};
   score.validate()?;scores.push(score);
  }Ok(scores)
 }
 pub fn read(path:&str)->R<Self>{let f=fs::File::open(path).map_err(|e|e.to_string())?;let mut b=vec![];f.take((MAX_FILE+1) as u64).read_to_end(&mut b).map_err(|e|e.to_string())?;Self::parse(&b)}
 pub fn parse(b:&[u8])->R<Self>{
  require(b.len()<=MAX_FILE,"MIDI file limit")?;let mut r=Reader{b,p:0};require(r.take(4)?==b"MThd","MIDI header")?;let h=r.u32()? as usize;require(h>=6,"MIDI header size")?;let mut header=Reader{b:r.take(h)?,p:0};let format=header.u16()?;let count=header.u16()? as usize;let ppq=header.u16()?;require(format<=1&&(1..=128).contains(&count)&&(format!=0||count==1)&&(1..32768).contains(&ppq),"SMF format 0/1 PPQ only")?;
  let mut s=Self{format,ppq,notes:vec![],tracks:vec![],ends:vec![]};let mut order=0;
  for tr in 0..count{require(r.take(4)?==b"MTrk","MIDI track")?;let size=r.u32()? as usize;let mut q=Reader{b:r.take(size)?,p:0};let(mut tick,mut running,mut ended)=(0u64,0u8,false);let mut events=vec![];let mut active:HashMap<(u8,u8),VecDeque<(u64,u8)>>=HashMap::new();
   while !q.done(){order+=1;require(order<=200000,"MIDI event limit")?;tick+=q.vlq()?;require(tick<=MAX_TICK,"MIDI time limit")?;let mut status=q.byte()?;if status<128{require(running>=128,"MIDI running status")?;q.p-=1;status=running;}
    let bytes=if status==255{running=0;let t=q.byte()?;let len=q.vlq()? as usize;let p=q.take(len)?;if t==0x2f{require(len==0&&q.done(),"MIDI end event")?;ended=true;break}if t==0x51{require(len==3&&p.iter().any(|&x|x!=0),"MIDI tempo event")?;}meta(t,p)}else if status==0xf0||status==0xf7{running=0;let len=q.vlq()? as usize;let mut v=vec![status];vlq(&mut v,len as u64);v.extend_from_slice(q.take(len)?);v}else{require((0x80..0xf0).contains(&status),"MIDI status")?;running=status;let k=status&0xf0;let ch=status&15;let a=q.byte()?;let b=if matches!(k,0xc0|0xd0){None}else{Some(q.byte()?)};require(a<128&&b.map_or(true,|x|x<128),"MIDI data byte")?;
     if k==0x90&&b.unwrap_or(0)>0{active.entry((ch,a)).or_default().push_back((tick,b.unwrap()));continue}
     if k==0x80||k==0x90{let (start,velocity)=active.get_mut(&(ch,a)).and_then(VecDeque::pop_front).ok_or("unpaired MIDI note")?;require(tick>start&&s.notes.len()<MAX_NOTES,"MIDI note duration/count")?;s.notes.push(Note{id:s.notes.len() as u32+1,track:tr,channel:ch,pitch:a,velocity,start,length:tick-start,lyric:String::new()});continue}
     let mut v=vec![status,a];if let Some(b)=b{v.push(b)}v};events.push(Event{tick,order,bytes});
   }require(ended&&active.values().all(VecDeque::is_empty),"MIDI missing end / note off")?;s.tracks.push(events);s.ends.push(tick);
  }require(r.done(),"extra MIDI chunks")?;
  // Bind only one valid UTF-8 lyric to one note; leave ambiguous/raw data intact.
  let mut index:HashMap<(usize,u64),Vec<usize>>=HashMap::new();for(i,n)in s.notes.iter().enumerate(){index.entry((n.track,n.start)).or_default().push(i);}
  for(tr,events)in s.tracks.iter_mut().enumerate(){let mut counts=HashMap::new();for e in events.iter().filter(|e|is_lyric(e)){*counts.entry(e.tick).or_insert(0usize)+=1;}
   events.retain(|e|{if !is_lyric(e)||counts.get(&e.tick)!=Some(&1){return true}let Some(ids)=index.get(&(tr,e.tick))else{return true};if ids.len()!=1{return true}let mut r=Reader{b:&e.bytes[2..],p:0};let Ok(len)=r.vlq()else{return true};let Ok(b)=r.take(len as usize)else{return true};let Ok(text)=std::str::from_utf8(b)else{return true};if text.is_empty()||!lyric_valid(text){return true}s.notes[ids[0]].lyric=text.to_owned();false});
  }s.validate()?;Ok(s)
 }
 fn validate(&self)->R<()>{require(self.notes.len()<=MAX_NOTES,"MIDI note limit")?;let mut ids=HashSet::new();let mut counts=HashMap::new();let mut raw=HashSet::new();for (i,t) in self.tracks.iter().enumerate(){for e in t.iter().filter(|e|is_lyric(e)){raw.insert((i,e.tick));}}
  let mut groups:HashMap<(usize,u8,u8),Vec<&Note>>=HashMap::new();for n in &self.notes{require(n.id>0&&ids.insert(n.id)&&n.track<self.tracks.len()&&n.channel<16&&n.pitch<128&&(1..=127).contains(&n.velocity)&&n.start<=MAX_TICK&&n.length>0&&n.length<=MAX_TICK-n.start&&lyric_valid(&n.lyric),"invalid MIDI note")?;*counts.entry((n.track,n.start)).or_insert(0usize)+=1;groups.entry((n.track,n.channel,n.pitch)).or_default().push(n);}
  for n in &self.notes{require(n.lyric.is_empty()||counts[&(n.track,n.start)]==1&&!raw.contains(&(n.track,n.start)),"ambiguous MIDI lyric")?;}
  for g in groups.values_mut(){g.sort_by_key(|n|(n.start,n.id));require(g.windows(2).all(|p|p[0].start+p[0].length<=p[1].start+p[1].length),"nested same-pitch notes")?;}Ok(())
 }
 /// A legacy mobile Teto draft is one 480-PPQ / 120 BPM monophonic score.
 pub(crate) fn validate_teto_draft(&self)->R<()> {
  require(self.format==0&&self.ppq==480&&self.tracks.len()==1&&self.tempos()==BTreeMap::from([(0,500000)]),"Teto draft clock")?;
  require((1..=128).contains(&self.notes.len())&&self.end()<=28800,"Teto draft bounds")?;
  let mut notes:Vec<_>=self.notes.iter().collect();notes.sort_by_key(|n|n.start);
  require(notes.iter().all(|n|n.track==0&&n.channel==0&&(24..=96).contains(&n.pitch)&&n.length>=10&&n.length<=7680&&!n.lyric.trim().is_empty()&&n.lyric==n.lyric.trim()&&n.lyric.encode_utf16().count()<=32&&!n.lyric.eq_ignore_ascii_case("R")),"Teto draft lyric/note")?;
  require(notes.windows(2).all(|p|p[0].start+p[0].length<=p[1].start),"Teto draft must be monophonic")
 }
 pub fn end(&self)->u64{self.ends.iter().copied().chain(self.notes.iter().map(|n|n.start+n.length)).max().unwrap_or(0)}
 fn events(&self)->Vec<&Event>{let mut v:Vec<_>=self.tracks.iter().flatten().collect();v.sort_by_key(|e|(e.tick,e.order));v}
 fn tempos(&self)->BTreeMap<u64,u32>{let mut map=BTreeMap::from([(0,500000)]);for e in self.events(){if e.bytes.len()==6&&e.bytes.starts_with(&[255,0x51,3]){map.insert(e.tick,u32::from_be_bytes([0,e.bytes[3],e.bytes[4],e.bytes[5]]));}}map}
 pub(crate) fn clock(&self)->Vec<(u64,u32,f64)>{let(mut prev,mut us,mut sec)=(0,500000,0.);let mut out=vec![];for(t,v)in self.tempos(){sec+=(t-prev)as f64*us as f64/1e6/self.ppq as f64;out.push((t,v,sec));prev=t;us=v;}out}
 fn seconds_at(clock:&[(u64,u32,f64)],ppq:u16,t:u64)->f64{let i=clock.partition_point(|e|e.0<=t).saturating_sub(1);let (at,us,sec)=clock[i];sec+(t-at)as f64*us as f64/1e6/ppq as f64}
 pub(crate) fn at(&self,clock:&[(u64,u32,f64)],t:u64)->f64{Self::seconds_at(clock,self.ppq,t)}
 pub fn seconds(&self,t:u64)->f64{Self::seconds_at(&self.clock(),self.ppq,t)}
 pub fn duration(&self,rate:i64)->i64{(self.seconds(self.end())*rate as f64).ceil().clamp(1.,crate::MAX_TIME as f64) as i64}
 fn programs(&self)->Vec<Vec<(u64,u8)>>{let mut v=vec![vec![(0,0)];16];for e in self.events(){if e.bytes.len()==2&&e.bytes[0]&0xf0==0xc0{v[(e.bytes[0]&15)as usize].push((e.tick,e.bytes[1]));}}v}
 pub fn set_program(&mut self,ch:u8,program:u8)->R<()>{require(ch<16&&program<128&&ch!=9,"invalid MIDI program")?;for t in &mut self.tracks{t.retain(|e|!(e.tick==0&&e.bytes.len()==2&&e.bytes[0]==(0xc0|ch)));}self.tracks[0].push(Event{tick:0,order:0,bytes:vec![0xc0|ch,program]});Ok(())}
 pub fn metadata(&self)->Value{let programs=self.programs();json!({"midi_score":{"ppq":self.ppq,"tracks":self.tracks.len(),"end":self.end(),"seconds":self.seconds(self.end()),"tempos":self.tempos().iter().map(|(tick,us)|json!({"tick":tick,"us":us})).collect::<Vec<_>>(),"programs":programs.iter().map(|p|p.iter().rev().find(|x|x.0==0).unwrap().1).collect::<Vec<_>>(),"notes":self.notes}})}
 pub fn bytes(&self)->R<Vec<u8>>{self.validate()?;let mut out=b"MThd".to_vec();out.extend(6u32.to_be_bytes());out.extend(self.format.to_be_bytes());out.extend((self.tracks.len() as u16).to_be_bytes());out.extend(self.ppq.to_be_bytes());
  for(i,track)in self.tracks.iter().enumerate(){let mut ev:Vec<(u64,u8,usize,Vec<u8>)>=track.iter().map(|e|(e.tick,1,e.order,e.bytes.clone())).collect();for n in self.notes.iter().filter(|n|n.track==i){let id=n.id as usize;if !n.lyric.is_empty(){ev.push((n.start,1,id,meta(5,n.lyric.as_bytes())));}ev.push((n.start,2,id,vec![0x90|n.channel,n.pitch,n.velocity]));ev.push((n.start+n.length,0,id,vec![0x80|n.channel,n.pitch,0]));}
   ev.sort_by_key(|e|(e.0,e.1,e.2));let mut body=vec![];let mut last=0;for(t,_,_,b)in ev{vlq(&mut body,t-last);body.extend(b);last=t;}vlq(&mut body,self.ends[i].max(last)-last);body.extend([255,47,0]);require(out.len()+body.len()+8<=MAX_FILE,"MIDI output size")?;out.extend(b"MTrk");out.extend((body.len()as u32).to_be_bytes());out.extend(body);
  }Ok(out)
 }
 pub fn write_new(&self,path:&str)->R<()>{let bytes=self.bytes()?;let mut f=fs::OpenOptions::new().write(true).create_new(true).open(path).map_err(|e|e.to_string())?;if let Err(e)=f.write_all(&bytes).and_then(|_|f.sync_all()){drop(f);let _=fs::remove_file(path);return Err(e.to_string())}Ok(())}
}
// StudioDaw357.Chord / ChordScore. A normal SMF score, including explicit rests.
#[derive(Clone,Debug,Serialize,Deserialize)]
pub struct Chord {pub root:u8,pub kind:u8,pub bass:u8,pub ext:Vec<u8>}
impl Chord {
 pub fn pitches(&self)->R<Vec<u8>>{
  require(self.root<12&&self.bass<12&&self.kind<7&&self.ext.len()<=10&&self.ext.iter().all(|x|*x<10),"invalid chord")?;
  let basic:&[u8]=match self.kind{1=>&[0,3,7],2=>&[0,3,6],3=>&[0,4,8],4=>&[0,2,7],5=>&[0,5,7],6=>&[0,7],_=>&[0,4,7]};let ext=[9,10,11,13,14,15,17,18,20,21];
  let mut pitches:Vec<u8>=basic.iter().copied().chain(self.ext.iter().map(|i|ext[*i as usize])).map(|i|60+self.root+i).collect();pitches.push(48+self.bass);pitches.sort_unstable();pitches.dedup();Ok(pitches)
 }
}
pub fn chord_score(chords:&[Option<Chord>],bpm:f64)->R<Score>{
 require(bpm.is_finite()&&(20.0..=300.0).contains(&bpm)&&!chords.is_empty()&&chords.len()<=64&&chords.iter().any(Option::is_some),"invalid chord progression")?;
 let mut s=Score::empty(bpm);let step=s.ppq as u64*4;s.ends[0]=step*chords.len() as u64;
 for (i,c) in chords.iter().enumerate(){if let Some(c)=c{for pitch in c.pitches()?{s.notes.push(Note{id:s.notes.len() as u32+1,track:0,channel:0,pitch,velocity:90,start:i as u64*step,length:step,lyric:String::new()});}}}s.validate()?;Ok(s)
}
#[cfg(test)]mod chord_port_tests{use super::*;#[test]fn legacy_voicing_and_rest(){let c=Chord{root:11,kind:0,bass:11,ext:vec![4]};assert_eq!(c.pitches().unwrap(),vec![59,71,75,78,85]);let s=chord_score(&[Some(c),None,Some(Chord{root:0,kind:1,bass:7,ext:vec![]})],120.).unwrap();let read=Score::parse(&s.bytes().unwrap()).unwrap();assert_eq!(read.notes.len(),9);assert!(read.notes.iter().any(|n|n.start==3840&&n.pitch==55));assert_eq!(read.end(),5760);}}
pub fn metadata(path:&str)->Value{match Score::read(path){Ok(s)=>s.metadata(),Err(e)=>json!({"midi_error":e})}}
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
#[serde(default,deny_unknown_fields)]
pub struct DawSettings {pub soundfont:Option<String>,pub soundfont_sha256:Option<String>,pub transpose:i8,pub attack_ms:f64,pub release_ms:f64,pub drum_map:BTreeMap<u8,u8>,pub gain:f64,pub chord_track:bool,pub decay_ms:f64,pub sustain:f64,pub cutoff:f64,pub resonance:f64,pub drive:f64,pub lfo_rate:f64,pub lfo_depth:f64,pub lfo_delay_ms:f64,pub reverb:f64,pub chorus:f64,pub delay:f64,pub delay_a_ms:u16,pub delay_b_ms:u16,pub mono:bool,pub glide_ms:f64}
impl Default for DawSettings{fn default()->Self{Self{soundfont:None,soundfont_sha256:None,transpose:0,attack_ms:10.,release_ms:50.,drum_map:BTreeMap::new(),gain:1.,chord_track:false,decay_ms:100.,sustain:1.,cutoff:20000.,resonance:0.,drive:0.,lfo_rate:5.,lfo_depth:0.,lfo_delay_ms:0.,reverb:0.,chorus:0.,delay:0.,delay_a_ms:41,delay_b_ms:73,mono:false,glide_ms:0.}}}
impl DawSettings{pub fn valid(&self)->bool{self.soundfont.as_ref().map_or(true,|p|!p.is_empty()&&p.len()<=32768&&std::path::Path::new(p).is_absolute())&&(match (&self.soundfont,&self.soundfont_sha256){(None,None)=>true,(Some(_),Some(h))=>h.len()==64&&h.bytes().all(|c|c.is_ascii_hexdigit()&&!c.is_ascii_uppercase()),_=>false})&&(-24..=24).contains(&self.transpose)&&self.attack_ms.is_finite()&&(1. ..=500.).contains(&self.attack_ms)&&self.release_ms.is_finite()&&(1. ..=500.).contains(&self.release_ms)&&self.drum_map.len()<=128&&self.drum_map.iter().all(|(&a,&b)|a<128&&b<128)&&self.gain.is_finite()&&(0. ..=2.).contains(&self.gain)&&(1. ..=2000.).contains(&self.decay_ms)&&(0. ..=1.).contains(&self.sustain)&&(20. ..=20000.).contains(&self.cutoff)&&(0. ..=0.9).contains(&self.resonance)&&(0. ..=1.).contains(&self.drive)&&(0.1 ..=20.).contains(&self.lfo_rate)&&(0. ..=100.).contains(&self.lfo_depth)&&(0. ..=2000.).contains(&self.lfo_delay_ms)&&(0. ..=1.).contains(&self.reverb)&&(0. ..=1.).contains(&self.chorus)&&(0. ..=1.).contains(&self.delay)&&(1..=500).contains(&self.delay_a_ms)&&(1..=500).contains(&self.delay_b_ms)&&(0. ..=500.).contains(&self.glide_ms)}}
fn load_soundfont(path:&str,expected:Option<&str>)->R<(std::sync::Arc<rustysynth::SoundFont>,String)>{
 let mut f=fs::File::open(path).map_err(|e|e.to_string())?;let size=f.metadata().map_err(|e|e.to_string())?.len();require((12..=256*1024*1024).contains(&size),"SF2 file size")?;
 let mut header=[0;12];f.read_exact(&mut header).map_err(|e|e.to_string())?;require(&header[..4]==b"RIFF"&&&header[8..]==b"sfbk"&&u32::from_le_bytes(header[4..8].try_into().unwrap())as u64+8==size,"SF2 RIFF header")?;
 use std::io::Seek;use sha2::{Digest,Sha256};f.rewind().map_err(|e|e.to_string())?;
 let mut hash=Sha256::new();let mut buf=[0u8;65536];let mut total=0u64;loop{let n=f.read(&mut buf).map_err(|e|e.to_string())?;if n==0{break}total+=n as u64;require(total<=size,"SF2 file changed")?;hash.update(&buf[..n]);}require(total==size,"SF2 file changed")?;let hash=format!("{:x}",hash.finalize());require(expected.map_or(true,|h|h==hash),"SF2 SHA-256 mismatch")?;f.rewind().map_err(|e|e.to_string())?;
 Ok((std::sync::Arc::new(rustysynth::SoundFont::new(&mut f).map_err(|e|e.to_string())?),hash))
}
// Small process-wide verification receipts shared by the worker and UI FFI engines.
// Playback still reads, hashes and parses the actual file; never cache decoded audio.
type SfReceipt585=(String,u64,std::time::SystemTime,String);
static SF_RECEIPTS585:std::sync::Mutex<Vec<SfReceipt585>>=std::sync::Mutex::new(Vec::new());
fn sf_stamp585(path:&str)->R<(u64,std::time::SystemTime)>{let m=fs::metadata(path).map_err(|e|e.to_string())?;require(m.is_file(),"SF2 not a file")?;Ok((m.len(),m.modified().map_err(|e|e.to_string())?))}
fn sf_remember585(path:&str,stamp:(u64,std::time::SystemTime),hash:&str){if let Ok(mut cache)=SF_RECEIPTS585.lock(){cache.retain(|v|v.0!=path);if cache.len()>=32{cache.remove(0);}cache.push((path.into(),stamp.0,stamp.1,hash.into()));}}
pub fn inspect_soundfont(path:&str)->R<String>{let before=sf_stamp585(path)?;let (_,h)=load_soundfont(path,None)?;require(before==sf_stamp585(path)?,"SF2 changed during inspection")?;sf_remember585(path,before,&h);Ok(h)}
pub fn validate_soundfont(path:&str,hash:&str)->R<()>{let stamp=sf_stamp585(path)?;let hit=SF_RECEIPTS585.lock().map(|c|c.iter().any(|v|v.0==path&&v.1==stamp.0&&v.2==stamp.1&&v.3==hash)).unwrap_or(false);if hit{return Ok(())}let (_,h)=load_soundfont(path,Some(hash))?;require(stamp==sf_stamp585(path)?,"SF2 changed during inspection")?;sf_remember585(path,stamp,&h);Ok(())}
// Bounded source DSP; reverb taps translated from StudioDawDsp362.
fn tone_fx(mix:&mut [f32],channels:usize,d:&DawSettings){
 if d.cutoff==20000.&&d.resonance==0.&&d.drive==0.&&d.reverb==0.&&d.chorus==0.&&d.delay==0.{return}
 let w=std::f64::consts::TAU*d.cutoff/RATE as f64;let q=0.707+8.*d.resonance;let a=w.sin()/(2.*q);let a0=1.+a;let b0=(1.-w.cos())/(2.*a0);let b1=2.*b0;let a1=-2.*w.cos()/a0;let a2=(1.-a)/a0;
 let(mut z1,mut z2)=([0f64;2],[0f64;2]);
 for frame in mix.chunks_exact_mut(channels){for (ch,v) in frame.iter_mut().enumerate(){let mut x=*v as f64;if d.cutoff!=20000.||d.resonance!=0.{let y=b0*x+z1[ch];z1[ch]=b1*x-a1*y+z2[ch];z2[ch]=b0*x-a2*y;x=y;}if d.drive>0.{let k=1.+9.*d.drive;x=(k*x).tanh()/k.tanh();}*v=x as f32;}}
 if d.reverb>0.{let delays=[1427usize,2111,3163,4513];let weights=[0.35,0.23,0.16,0.11];let ring_frames=4514;let mut dry=vec![0f32;ring_frames*channels];for i in 0..mix.len()/channels{for ch in 0..channels{dry[(i%ring_frames)*channels+ch]=mix[i*channels+ch];}for ch in 0..channels{let mut wet=0.;for j in 0..4{if i>=delays[j]{wet+=dry[((i-delays[j])%ring_frames)*channels+(ch+j)%channels]as f64*weights[j];}}let at=i*channels+ch;mix[at]=(dry[(i%ring_frames)*channels+ch]as f64*(1.-0.22*d.reverb)+wet*d.reverb)as f32;}}}
 // StudioDawBus379.Resolve: two dry-source taps, no feedback or length extension.
 if d.delay>0.{
  let taps=[usize::from(d.delay_a_ms)*48,usize::from(d.delay_b_ms)*48];let size=taps[0].max(taps[1])+1;let mut dry=vec![0f32;size*channels];
  for i in 0..mix.len()/channels{for ch in 0..channels{let at=i*channels+ch;let x=mix[at];dry[(i%size)*channels+ch]=x;let mut wet=0.;for (tap,w) in taps.into_iter().zip([0.45,0.30]){if i>=tap{wet+=dry[((i-tap)%size)*channels+ch] as f64*w;}}mix[at]=(x as f64+wet*d.delay)as f32;}}
 }
 // New optional modulated delay (not a legacy algorithm). Fractional taps avoid zipper noise.
 if d.chorus>0.{
  let size=1024usize;let mut dry=vec![0f32;size*channels];
  for i in 0..mix.len()/channels{for ch in 0..channels{let at=i*channels+ch;let x=mix[at];dry[(i%size)*channels+ch]=x;let phase=std::f64::consts::TAU*0.35*i as f64/RATE as f64+ch as f64*std::f64::consts::PI;let delay=576.+144.*phase.sin();let a=delay.floor()as usize;let frac=delay-a as f64;let read=|n:usize|if i>=n{dry[((i-n)%size)*channels+ch]as f64}else{0.};let wet=read(a)*(1.-frac)+read(a+1)*frac;mix[at]=(x as f64*(1.-0.35*d.chorus)+0.35*d.chorus*wet)as f32;}}
 }

}
fn soundfont_pcm(s:&Score,settings:&DawSettings,limit:usize,stereo:bool)->R<Vec<u8>>{
 use rustysynth::{MidiFile,MidiFileSequencer,Synthesizer,SynthesizerSettings};use std::{io::Cursor,sync::Arc};
 let (font,_)=load_soundfont(settings.soundfont.as_ref().ok_or("missing SF2")?,settings.soundfont_sha256.as_deref())?;
 let mut mapped=s.clone();for n in &mut mapped.notes{if n.channel==9{n.pitch=*settings.drum_map.get(&n.pitch).unwrap_or(&n.pitch);}else{n.pitch=(i16::from(n.pitch)+i16::from(settings.transpose)).clamp(0,127) as u8;}}
 let midi=Arc::new(MidiFile::new(&mut Cursor::new(mapped.bytes()?)).map_err(|e|e.to_string())?);
 let count=(s.seconds(s.end())*RATE as f64).ceil() as usize;let channels=if stereo{2}else{1};require(count>0&&count<=180*RATE&&count<=limit/(4*channels),"SF2 PCM cache limit")?;
 let synth=Synthesizer::new(&font,&SynthesizerSettings::new(RATE as i32)).map_err(|e|e.to_string())?;let mut seq=MidiFileSequencer::new(synth);seq.play(&midi,false);
 let mut mix=Vec::with_capacity(count*channels);let mut l=[0f32;1024];let mut r=[0f32;1024];while mix.len()/channels<count{let n=(count-mix.len()/channels).min(l.len());seq.render(&mut l[..n],&mut r[..n]);let gain=settings.gain as f32;for (&a,&b) in l[..n].iter().zip(&r[..n]){if stereo{mix.extend([a*gain,b*gain]);}else{mix.push((a+b)*0.5*gain);}}}
 tone_fx(&mut mix,channels,settings);require(mix.iter().all(|v|v.is_finite()),"invalid SF2 output")?;let peak=mix.iter().fold(0f32,|a,b|a.max(b.abs()));let gain=if peak>0.7079458{0.7079458/peak}else{1.};Ok(mix.into_iter().flat_map(|v|(v*gain).to_le_bytes()).collect())
}
pub fn pcm(asset:&Asset,limit:usize)->R<Vec<u8>>{let s=Score::read(&asset.path)?;pcm_with_score(asset,&s,limit)}
pub(crate) fn pcm_for_placement(p:&crate::Project,n:&crate::Node,asset:&Asset,regions:Option<&crate::daw_chord_follow::Regions>,limit:usize)->R<Vec<u8>>{if !crate::daw_chord_follow::enabled(n){return pcm(asset,limit)}let mut s=Score::read(&asset.path)?;regions.ok_or("missing chord regions")?.align(p,n,asset,&mut s)?;pcm_with_score(asset,&s,limit)}
fn pcm_with_score(asset:&Asset,s:&Score,limit:usize)->R<Vec<u8>>{
 // A vocal instrument without a verified render is pending, not a piano.
 if asset.legacy.get("midi_voice_provider").and_then(Value::as_str).is_some_and(|v|matches!(v,"OpenUtau"|"VOICEVOX"|"AivisSpeech")){
  let frames=(s.seconds(s.end())*RATE as f64).ceil();require(frames.is_finite()&&frames>0.&&frames<=180.*RATE as f64,"vocal MIDI duration limit")?;
  let bytes=(frames as usize).checked_mul(4*pcm_channels(asset)).ok_or("vocal PCM size")?;require(bytes<=limit,"vocal PCM cache limit")?;return Ok(vec![0;bytes]);
 }
 let settings=asset.legacy.get("midi_daw_settings").map(|v|serde_json::from_value::<DawSettings>(v.clone())).transpose().map_err(|e|e.to_string())?.unwrap_or_default();require(settings.valid(),"invalid DAW settings")?;if settings.soundfont.is_some(){soundfont_pcm(s,&settings,limit,true)}else{pcm_score(s,&settings,limit)}
}
pub fn pcm_channels(asset:&Asset)->usize{if asset.legacy.get("midi_daw_settings").and_then(|v|v.get("soundfont")).and_then(Value::as_str).is_some(){2}else{1}}
// Optional new last-note-priority mode; no mutation of the MIDI score.
fn mono_schedule(s:&Score,ranges:&mut [(usize,usize)])->Vec<Option<u8>>{
 let mut previous=[None::<usize>;16];let mut from=vec![None;s.notes.len()];let mut order:Vec<usize>=(0..s.notes.len()).collect();order.sort_by_key(|&i|(s.notes[i].start,s.notes[i].id,i));
 for i in order{let n=&s.notes[i];if n.channel==9||ranges[i].0>=ranges[i].1{continue}let slot=&mut previous[n.channel as usize];if let Some(j)=*slot{let a=ranges[i].0;if ranges[j].1>=a&&ranges[j].0<a{from[i]=Some(s.notes[j].pitch);}ranges[j].1=ranges[j].1.min(a);}*slot=Some(i);}
 from
}
fn pcm_score(s:&Score,settings:&DawSettings,limit:usize)->R<Vec<u8>>{if settings.soundfont.is_some(){return soundfont_pcm(s,settings,limit,false)}let clock=s.clock();let programs=s.programs();let sec=Score::seconds_at(&clock,s.ppq,s.end());require(sec.is_finite()&&sec>0.&&sec<=180.,"MIDI synth duration limit (180s)")?;let count=(sec*RATE as f64).ceil()as usize;require(count<=limit/4,"MIDI PCM cache limit")?;let mut work=0usize;let mut ranges=vec![];for n in &s.notes{let a=(Score::seconds_at(&clock,s.ppq,n.start)*RATE as f64).round()as usize;let b=(Score::seconds_at(&clock,s.ppq,n.start+n.length)*RATE as f64).round()as usize;work=work.saturating_add(b.saturating_sub(a));require(work<=60*RATE*32,"MIDI synth work limit")?;ranges.push((a.min(count),b.min(count)));}
 let from=if settings.mono{mono_schedule(s,&mut ranges)}else{vec![None;s.notes.len()]};let mut mix=vec![0f32;count];for((n,(a,b)),from_pitch)in s.notes.iter().zip(ranges).zip(from){let len=b-a;if len==0{continue}let pitch=if n.channel==9{n.pitch}else{(i16::from(n.pitch)+i16::from(settings.transpose)).clamp(0,127) as u8};let hz=440.*2f64.powf((pitch as f64-69.)/12.);let omega=std::f64::consts::TAU*hz/RATE as f64;let program=programs[n.channel as usize].iter().rev().find(|p|p.0<=n.start).unwrap().1;let tone=if (16..=23).contains(&program){1}else if (24..=39).contains(&program){2}else{0};let attack=((RATE as f64*settings.attack_ms/1000.).round()as usize).min(len/3).max(1);let release=((RATE as f64*settings.release_ms/1000.).round()as usize).min(len/3).max(1);
  let start_pitch=from_pitch.map(|p|(i16::from(p)+i16::from(settings.transpose)).clamp(0,127) as u8).unwrap_or(pitch);let glide=if settings.mono&&start_pitch!=pitch{settings.glide_ms*RATE as f64/1000.}else{0.};let mut vibrato_phase=0.;for(i,v)in mix[a..b].iter_mut().enumerate(){let t=i as f64/RATE as f64;let instantaneous_hz=if glide>0.&&(i as f64)<glide{440.*2f64.powf((start_pitch as f64+(pitch as f64-start_pitch as f64)*i as f64/glide-69.)/12.)}else{hz};let phase=if settings.lfo_depth==0.&&glide==0.{i as f64*omega}else{let p=vibrato_phase;let cents=if t*1000.>=settings.lfo_delay_ms{settings.lfo_depth*(std::f64::consts::TAU*settings.lfo_rate*t).sin()}else{0.};vibrato_phase+=(if glide==0.{omega}else{std::f64::consts::TAU*instantaneous_hz/RATE as f64})*2f64.powf(cents/1200.);p};let mut env=1f64.min(i as f64/attack as f64).min((len-1-i)as f64/release as f64);let harmonic=|k:f64|if instantaneous_hz*k<RATE as f64*0.5{(phase*k).sin()*((RATE as f64*0.5-instantaneous_hz*k)/(RATE as f64*0.05)).clamp(0.,1.)}else{0.};let mut wave=phase.sin();if n.channel==9{wave=drum(*settings.drum_map.get(&n.pitch).unwrap_or(&n.pitch),i);*v+=(wave*n.velocity as f64/127.*0.27)as f32;continue}if settings.sustain!=1.&&i>attack{env*=1.-(1.-settings.sustain)*((i-attack)as f64/(RATE as f64*settings.decay_ms/1000.)).clamp(0.,1.);}match tone{0=>{wave+=0.32*harmonic(2.)*(-3.*t).exp()+0.15*harmonic(3.)*(-5.*t).exp();env*=0.72*(-2.*t).exp()+0.28;},1=>wave+=0.25*harmonic(2.)+0.12*harmonic(3.),_=>{wave+=0.22*harmonic(2.);env*=0.4+0.6*(-5.*t).exp();}}*v+=(wave*env*n.velocity as f64/127.*0.22)as f32;}
 }if settings.gain!=1.{for v in &mut mix{*v*=settings.gain as f32;}}tone_fx(&mut mix,1,settings);require(mix.iter().all(|x|x.is_finite()),"invalid tone output")?;let peak=mix.iter().fold(0f32,|m,x|m.max(x.abs()));let gain=if peak>0.7079458{0.7079458/peak}else{1.};let mut bytes=Vec::with_capacity(count*4);for v in mix{bytes.extend((v*gain).to_le_bytes());}Ok(bytes)
}
pub fn audition(settings:&DawSettings,pitch:u8,channel:u8,program:u8)->R<Vec<f32>>{require(settings.valid()&&pitch<128&&channel<16&&program<128,"invalid audition")?;let mut s=Score::empty(120.);s.ends[0]=384;if channel!=9{s.set_program(channel,program)?;}s.notes.push(Note{id:1,track:0,channel,pitch,velocity:100,start:0,length:288,lyric:String::new()});Ok(pcm_score(&s,settings,48000*4)?.chunks_exact(4).map(|v|f32::from_le_bytes(v.try_into().unwrap())).collect())}
fn drum(pitch:u8,i:usize)->f64{let t=i as f64/RATE as f64;let mut noise=(i as u32+1).wrapping_mul(747796405).wrapping_add((pitch as u32).wrapping_mul(2891336453));noise^=noise>>16;noise=noise.wrapping_mul(2246822519);noise^=noise>>13;let n=(noise&65535)as f64/32767.5-1.;let tau=std::f64::consts::TAU;match pitch{35|36=>(tau*(48.*t+3.*(1.-(-35.*t).exp()))).sin()*(-18.*t).exp(),38|40=>(0.75*n+0.25*(tau*180.*t).sin())*(-24.*t).exp(),42|44|46=>n*(tau*6800.*t).sin()*(-(if pitch==46{12.}else{65.})*t).exp(),49|51|57|59=>n*(tau*4200.*t).sin()*(-9.*t).exp(),_=>(tau*(85.+(pitch as f64-41.)*7.)*t).sin()*(-18.*t).exp()}}
#[cfg(test)]mod tests{use super::*;
 fn note()->Note{Note{id:1,track:0,channel:0,pitch:69,velocity:100,start:0,length:480,lyric:"あ".into()}}
 #[test]fn roundtrip_preserves_events(){let mut s=Score::empty(120.);s.notes.push(note());s.tracks[0].push(Event{tick:240,order:2,bytes:vec![0xb0,64,127]});let b=s.bytes().unwrap();let r=Score::parse(&b).unwrap();assert_eq!(r.notes,s.notes);assert!(r.tracks[0].iter().any(|e|e.bytes==[0xb0,64,127]));assert!((r.seconds(480)-0.5).abs()<1e-9);assert_eq!(r.end(),7680);assert!(Score::parse(&b[..b.len()-1]).is_err());}
 #[test]fn reject_ambiguous_lyrics(){let mut s=Score::empty(120.);s.notes.push(note());let mut n=note();n.id=2;n.pitch=70;n.lyric.clear();s.notes.push(n);assert!(s.bytes().is_err());}
}
#[cfg(test)]mod integration{
 use super::*;use crate::{Engine,Command,wave::PcmStream};
 #[test]fn create_edit_mix_undo(){
  let dir=std::env::temp_dir().join(format!("avs-midi-{}-{:?}",std::process::id(),std::thread::current().id()));fs::create_dir_all(&dir).unwrap();let original=dir.join("original.mid");let changed=dir.join("changed.mid");
  let mut e=Engine::default();e.run(Command::CreateMidiPlacement{new_lane_bottom:false,name:"Score".into(),path:original.to_string_lossy().into_owned(),parent:None,start:0,bpm:120.,program:None,lane:None,voice:None,chords:None,expected_revision:0,expected_tick:0}).unwrap();let id=e.project.nodes[0].id.clone();let old=e.project.nodes[0].asset.clone();
  e.run(Command::EditMidiPlacement{id,path:changed.to_string_lossy().into_owned(),notes:vec![Note{id:1,track:0,channel:0,pitch:69,velocity:100,start:0,length:480,lyric:"あ".into()}],program:Some((0,16)),expected_revision:1}).unwrap();assert_eq!(e.project.nodes[0].asset,old);assert_eq!(e.project.assets.len(),1);assert!(Score::read(original.to_str().unwrap()).unwrap().notes.is_empty());assert_eq!(Score::read(changed.to_str().unwrap()).unwrap().notes.len(),1);
  // A second edit of the same placement must not register another asset.
  let id=e.project.nodes[0].id.clone();let next=dir.join("second.mid");let mut second=Score::read(changed.to_str().unwrap()).unwrap().notes;second[0].pitch=72;
  e.run(Command::EditMidiPlacement{id:id.clone(),path:next.to_string_lossy().into_owned(),notes:second.clone(),program:None,expected_revision:2}).unwrap();assert_eq!(e.project.assets.len(),1);assert_eq!(e.project.nodes[0].asset,old);assert_eq!(Score::read(next.to_str().unwrap()).unwrap().notes[0].pitch,72);
  e.run(Command::Undo).unwrap();assert_eq!(e.project.assets[0].path,changed.to_string_lossy().into_owned());e.run(Command::Redo).unwrap();assert_eq!(e.project.assets[0].path,next.to_string_lossy().into_owned());
  let mut stream=PcmStream::open(&e.project,0,1000).unwrap();let mut samples=vec![0.;4096*2];stream.pull(&mut samples).unwrap();assert!(samples.iter().any(|s|s.abs()>0.01));drop(stream);e.run(Command::Undo).unwrap();assert_eq!(e.project.nodes[0].asset,old);e.run(Command::Redo).unwrap();assert_eq!(e.project.nodes[0].asset,old);assert_eq!(e.project.assets.len(),1);fs::remove_dir_all(dir).unwrap();
 }
 #[test]fn shared_midi_forks_once_and_pool_edit_keeps_id(){
  let dir=std::env::temp_dir().join(format!("avs-midi-shared-{}-{:?}",std::process::id(),std::thread::current().id()));fs::create_dir_all(&dir).unwrap();
  let path=|n:&str|dir.join(n).to_string_lossy().into_owned();let mut e=Engine::default();
  e.run(Command::CreateMidiPlacement{new_lane_bottom:false,name:"Instrument".into(),path:path("a.mid"),parent:None,start:0,bpm:120.,program:Some((0,24)),lane:None,voice:None,chords:None,expected_revision:0,expected_tick:0}).unwrap();
  let id=e.project.nodes[0].id.clone();let asset=e.project.assets[0].id.clone();let duration=e.project.nodes[0].duration;let lane=e.project.nodes[0].lane.clone();
  e.run(Command::Place{asset:asset.clone(),parent:None,lane,start:duration,duration,expected_revision:None,overwrite:false}).unwrap();
  let notes=vec![Note{id:1,track:0,channel:0,pitch:64,velocity:100,start:0,length:480,lyric:String::new()}];
  e.run(Command::EditMidiPlacement{id:id.clone(),path:path("b.mid"),notes:notes.clone(),program:None,expected_revision:2}).unwrap();let fork=e.project.nodes[0].asset.clone().unwrap();assert_ne!(fork,asset);assert_eq!(e.project.assets.len(),2);
  e.run(Command::EditMidiPlacement{id,path:path("c.mid"),notes:notes.clone(),program:None,expected_revision:3}).unwrap();assert_eq!(e.project.assets.len(),2);assert_eq!(e.project.nodes[0].asset.as_deref(),Some(fork.as_str()));
  e.run(Command::EditMidiAsset{id:asset.clone(),path:path("d.mid"),notes,program:None,expected_revision:4}).unwrap();assert_eq!(e.project.assets.len(),2);assert_eq!(e.project.nodes[1].asset.as_deref(),Some(asset.as_str()));assert_eq!(e.project.assets.iter().find(|a|a.id==asset).unwrap().path,path("d.mid"));
  fs::remove_dir_all(dir).unwrap();
 }

}

#[cfg(test)]mod daw195_tests{use super::*;
 #[test]fn defaults_and_remapping_are_real_pcm(){let d=DawSettings::default();assert!(d.valid());let a=audition(&d,36,9,0).unwrap();let mut mapped=d.clone();mapped.drum_map.insert(36,38);assert_eq!(audition(&mapped,36,9,0).unwrap(),audition(&d,38,9,0).unwrap());assert_ne!(a,audition(&mapped,36,9,0).unwrap());mapped.gain=0.;assert!(audition(&mapped,36,9,0).unwrap().iter().all(|v|*v==0.));}
 #[test]fn settings_survive_midi_edit_and_undo(){let dir=std::env::temp_dir().join(format!("avs-daw195-{}-{:?}",std::process::id(),std::thread::current().id()));fs::create_dir_all(&dir).unwrap();let path=|n:&str|dir.join(n).to_string_lossy().into_owned();let mut e=crate::Engine::default();e.run(crate::Command::CreateMidiPlacement{new_lane_bottom:false,name:"Drums".into(),path:path("a.mid"),parent:None,start:0,bpm:120.,program:Some((9,0)),lane:None,voice:None,chords:None,expected_revision:0,expected_tick:0}).unwrap();let a=e.project.assets[0].id.clone();let id=e.project.nodes[0].id.clone();let mut d=DawSettings::default();d.drum_map.insert(36,38);e.run(crate::Command::SetMidiDawSettings{id:a.clone(),settings:d.clone(),expected_revision:1}).unwrap();e.run(crate::Command::EditMidiPlacement{id,path:path("b.mid"),notes:vec![Note{id:1,track:0,channel:9,pitch:36,velocity:100,start:0,length:480,lyric:String::new()}],program:None,expected_revision:2}).unwrap();assert_eq!(e.project.assets.len(),1);assert_eq!(e.project.assets[0].legacy["midi_default_channel"],9);assert_eq!(e.project.assets[0].legacy["midi_daw_settings"],serde_json::to_value(d).unwrap());e.run(crate::Command::Undo).unwrap();assert_eq!(e.project.assets[0].id,a);fs::remove_dir_all(dir).unwrap();}
 #[test]fn bad_sf2_is_rejected(){let dir=std::env::temp_dir().join(format!("avs-badsf2-{}-{:?}",std::process::id(),std::thread::current().id()));fs::create_dir_all(&dir).unwrap();let p=dir.join("bad.sf2");fs::write(&p,b"RIFF\x04\x00\x00\x00sfbk").unwrap();assert!(inspect_soundfont(p.to_str().unwrap()).is_err());fs::remove_dir_all(dir).unwrap();}
}

#[cfg(test)]mod daw196_tests{use super::*;
 #[test]fn neutral_and_effects(){let d=DawSettings::default();let old=audition(&d,69,0,0).unwrap();let mut v=d.clone();v.cutoff=400.;assert_ne!(old,audition(&v,69,0,0).unwrap());v.sustain=0.2;v.lfo_depth=30.;v.reverb=0.5;let pcm=audition(&v,69,0,0).unwrap();assert_eq!(pcm.len(),old.len());assert!(pcm.iter().all(|x|x.is_finite()&&x.abs()<=0.708));v.resonance=f64::NAN;assert!(!v.valid());}
 #[test]fn old_settings_migrate(){let d:DawSettings=serde_json::from_str(r#"{"gain":1.0}"#).unwrap();assert_eq!(d,DawSettings::default());}
}

#[cfg(test)]mod daw211_tests{use super::*;
 #[test]fn backward_settings_and_impulse(){let d:DawSettings=serde_json::from_str("{}").unwrap();assert_eq!(d,DawSettings::default());let mut x=vec![0f32;5000];x[0]=1.;let mut y=x.clone();tone_fx(&mut y,1,&d);assert_eq!(x,y);let mut e=d.clone();e.delay=1.;tone_fx(&mut y,1,&e);assert!((y[1968]-0.45).abs()<1e-6);assert!((y[3504]-0.30).abs()<1e-6);assert_eq!(y[3936],0.);e.delay=0.;e.chorus=1.;tone_fx(&mut x,1,&e);assert!(x[432..722].iter().any(|v|v.abs()>0.));assert!(x.iter().all(|v|v.is_finite()));e.delay_a_ms=0;assert!(!e.valid());}
 #[test]fn mono_last_note_priority(){let mut s=Score::empty(120.);for (i,(channel,pitch,start)) in [(0,60,0),(0,64,240),(1,67,240),(9,36,240),(0,69,480)].into_iter().enumerate(){s.notes.push(Note{id:i as u32+1,track:0,channel,pitch,velocity:100,start,length:480,lyric:String::new()});}let mut ranges=vec![(0,480),(240,720),(240,720),(240,720),(480,960)];let from=mono_schedule(&s,&mut ranges);assert_eq!(ranges,vec![(0,240),(240,480),(240,720),(240,720),(480,960)]);assert_eq!(from,vec![None,Some(60),None,None,Some(64)]);let mut settings=DawSettings::default();let old=pcm_score(&s,&settings,2_000_000).unwrap();settings.mono=true;settings.glide_ms=100.;let new=pcm_score(&s,&settings,2_000_000).unwrap();assert_eq!(old.len(),new.len());assert_ne!(old,new);}
}

#[cfg(test)] mod arrangement464_tests {
 use super::*;
 #[test] fn format1_channels_and_roundtrip(){
  let parts=vec![vec![[0,4,60,90],[4,4,64,80]],vec![[0,8,48,70]],vec![[0,1,36,100],[4,1,38,90]]];
  let s=Score::generated464(120,2,24,&parts).unwrap();let b=s.bytes().unwrap();assert_eq!(&b[8..14],&[0,1,0,4,1,224]);
  let p=Score::parse(&b).unwrap();assert_eq!(p.end(),3840);assert_eq!(p.notes.len(),5);assert_eq!(p.tracks.len(),4);
  assert_eq!(p.metadata()["midi_score"]["programs"][0],json!(24));assert_eq!(p.metadata()["midi_score"]["programs"][1],json!(32));
  assert!(p.notes.iter().any(|n|n.track==3&&n.channel==9&&n.pitch==36));assert_eq!(p.seconds(p.end()),4.);
 }
 #[test] fn reject_invalid_parts(){
  let melody=vec![[0,4,60,90]];let bass=vec![[0,4,48,70]];
  assert!(Score::generated464(120,1,0,&[melody.clone()]).is_err());
  assert!(Score::generated464(120,1,0,&[melody.clone(),vec![[0,4,61,70]]]).is_err());
  assert!(Score::generated464(120,1,0,&[melody.clone(),bass.clone(),vec![[0,1,34,90]]]).is_err());
  assert!(Score::generated464(120,1,0,&[vec![[0,4,60,90],[3,4,60,80]],bass.clone()]).is_err());
  assert!(Score::generated464(120,1,0,&[melody,vec![[15,2,48,80]]]).is_err());
 }
}

#[cfg(test)] mod split465_tests{
 use super::*;
 #[test] fn split_retains_tempo_program_channel_and_phrase_end(){
  let parts=vec![vec![[0,4,60,90],[8,1,72,80]],vec![[4,4,48,70]],vec![[0,1,36,100],[4,1,38,90]]];
  for bpm in [40,100,120,240]{for count in [2,3]{let combined=Score::generated464(bpm,4,24,&parts[..count]).unwrap();let scores=Score::generated_parts465(bpm,4,24,&parts[..count]).unwrap();assert_eq!(scores.len(),count);for (i,s) in scores.iter().enumerate(){let b=s.bytes().unwrap();assert_eq!(&b[8..14],&[0,0,0,1,1,224]);let parsed=Score::parse(&b).unwrap();assert_eq!(parsed.end(),combined.end());assert_eq!(parsed.tempos(),combined.tempos());assert_eq!(parsed.duration(1000),combined.duration(1000));let ch=[0,1,9][i];assert!(parsed.notes.iter().all(|n|n.track==0&&n.channel==ch));assert_eq!(parsed.notes.len(),parts[i].len());assert_eq!(parsed.metadata()["midi_score"]["programs"][ch as usize],json!([24,32,0][i]));}}}
 }
}

#[cfg(test)]mod vocal585_tests{
 use super::*;
 #[test]fn assign_vocal_preserves_smf_and_pending_is_silent(){
  let dir=std::env::temp_dir().join(format!("avs-vocal585-{}-{:?}",std::process::id(),std::thread::current().id()));fs::create_dir_all(&dir).unwrap();
  let path=|n:&str|dir.join(n).to_string_lossy().into_owned();let mut e=crate::Engine::default();
  e.run(crate::Command::CreateMidiPlacement{new_lane_bottom:false,name:"Voice".into(),path:path("a.mid"),parent:None,start:0,bpm:120.,program:Some((0,0)),lane:None,voice:None,chords:None,expected_revision:0,expected_tick:0}).unwrap();let id=e.project.nodes[0].id.clone();
  e.run(crate::Command::EditMidiPlacement{id:id.clone(),path:path("b.mid"),notes:vec![Note{id:1,track:0,channel:0,pitch:60,velocity:90,start:0,length:480,lyric:"あ".into()}],program:None,expected_revision:1}).unwrap();
  let before=e.project.assets[0].clone();let score=fs::read(&before.path).unwrap();
  e.run(crate::Command::SetMidiVoice585{id,voice:"VOICEVOX".into(),expected_revision:2}).unwrap();let a=&e.project.assets[0];assert_eq!(a.legacy["midi_voice_provider"],"VOICEVOX");assert_eq!(fs::read(&a.path).unwrap(),score);assert_eq!(a.legacy["midi_score"],before.legacy["midi_score"]);assert!(pcm(a,4*48000*16).unwrap().iter().all(|v|*v==0));
  e.run(crate::Command::Undo).unwrap();assert_eq!(e.project.assets[0].legacy,before.legacy);fs::remove_dir_all(dir).unwrap();
 }
}
