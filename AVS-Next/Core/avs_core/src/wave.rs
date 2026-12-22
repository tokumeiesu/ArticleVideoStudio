//! Bounded Float32 timeline mix, WAV and Ogg Opus sources.
//! Accepts 8–192 kHz PCM8/16/24/32 or IEEE float32 WAV. Explicit surround layouts mix to stereo.
use super::*;
use std::{fs::{File,OpenOptions},io::{Read,Write,Seek,SeekFrom},path::Path};
const MAX_INPUT: usize=64*1024*1024;
const MAX_TOTAL: usize=128*1024*1024;
struct Wave{pcm:Vec<u8>,paged:Option<std::cell::RefCell<PagedPcm>>,channels:usize,bits:usize,format:u16,rate:u32,layout:u32,padding_bits:u16,downmix:[[f32;2];8],resampler:Option<resample::Sinc>}
// Legacy StudioCompressedPcm379 range-read contract: one persistent reader,
// fixed-size PCM page, absolute source offsets. WAV/RF64 and AVI never allocate
// their complete decoded audio. The existing resampler consumes this same view.
const PCM_PAGE:usize=64*1024;
enum PcmLocation{Contiguous(u64),Avi(video::AviSource),Opus(opus_audio::OpusPages)}
struct PagedPcm{file:File,path:std::path::PathBuf,stamp:(u64,std::time::SystemTime),location:PcmLocation,len:u64,page:Vec<u8>,base:Option<u64>,failed:Option<String>}
impl PagedPcm{
 fn new(file:File,path:&Path,location:PcmLocation,len:u64)->R<Self>{let m=file.metadata().map_err(|e|e.to_string())?;let stamp=(m.len(),m.modified().map_err(|e|e.to_string())?);let source=Self{file,path:path.to_owned(),stamp,location,len,page:vec![0;PCM_PAGE],base:None,failed:None};source.verify()?;Ok(source)}
 fn verify(&self)->R<()>{let m=std::fs::metadata(&self.path).map_err(|e|e.to_string())?;require(m.is_file()&&(m.len(),m.modified().map_err(|e|e.to_string())?)==self.stamp,"PCM source changed; reopen media")?;match &self.location{PcmLocation::Opus(source)=>source.verify(),PcmLocation::Avi(source)=>source.verify_original(),PcmLocation::Contiguous(_)=>Ok(())}}
 fn sample_bytes(&mut self,at:u64,size:usize)->Option<[u8;4]>{
  if at.checked_add(size as u64)? > self.len||self.failed.is_some(){return None}
  let base=at/PCM_PAGE as u64*PCM_PAGE as u64;
  if self.base!=Some(base){let count=(self.len-base).min(PCM_PAGE as u64) as usize;
   let result=self.verify().and_then(|_|match &mut self.location{PcmLocation::Contiguous(offset)=>self.file.seek(SeekFrom::Start(*offset+base)).and_then(|_|self.file.read_exact(&mut self.page[..count])).map_err(|e|e.to_string()),PcmLocation::Avi(source)=>source.pcm_page(&mut self.file,base,&mut self.page[..count]).and_then(|n|if n==count{Ok(())}else{Err("truncated AVI PCM".into())}),PcmLocation::Opus(source)=>source.read(base,&mut self.page[..count])});
   if let Err(e)=result{self.failed=Some(e);return None}self.base=Some(base);
  }
  let i=(at-base) as usize;let mut out=[0u8;4];
  if i+size<=PCM_PAGE{out[..size].copy_from_slice(&self.page[i..i+size]);}else{let n=PCM_PAGE-i;out[..n].copy_from_slice(&self.page[i..]);let tail=self.sample_bytes(at+n as u64,size-n)?;out[n..size].copy_from_slice(&tail[..size-n]);}Some(out)
 }
}
fn u16le(b:&[u8])->u16{u16::from_le_bytes([b[0],b[1]])}
fn u32le(b:&[u8])->u32{u32::from_le_bytes([b[0],b[1],b[2],b[3]])}
// Foundation StudioCompressedPcm379.DecodeDesktop385 converts compressed inputs
// to stereo before the mixer. Preserve that stereo contract, but for WAV/RF64
// read the original channels directly using the existing paged source.
// Known WAVE speaker masks only: never silently infer an unknown channel order.
fn surround_mask(channels:u16,mask:u32)->bool{
 matches!(mask,0x7|0xb|0x33|0x107|0x37|0x607|0x3f|0x60f|0x70f|0x63f)&&mask.count_ones()==u32::from(channels)
}
// Speaker order in WAVE_FORMAT_EXTENSIBLE is ascending mask bit order.
// Equal-power center/surround fold-down, LFE excluded, normalize headroom per side.
fn downmix_weights(mask:u32,ch:usize)->[f32;2]{
 const C:f32=std::f32::consts::FRAC_1_SQRT_2;
 let speaker=(0..32).filter(|&i|mask&(1u32<<i)!=0).nth(ch).map(|i|1u32<<i).unwrap_or(0);
 match speaker{1=>[1.,0.],2=>[0.,1.],4|0x100=>[C,C],0x10|0x200=>[C,0.],0x20|0x400=>[0.,C],_=>[0.,0.]}
}
fn downmix_matrix(mask:u32)->[[f32;2];8]{
 let mut matrix=std::array::from_fn(|i|downmix_weights(mask,i));
 for side in 0..2{let sum=matrix.iter().map(|v|v[side]).sum::<f32>().max(1.);for v in &mut matrix{v[side]/=sum;}}
 matrix
}
// Extensible PCM valid bits are left-aligned in the sample container.
// Ignore unused low bits. Float PCM must use the full 32 bits.
fn parse_fmt(chunk:&[u8])->R<(u16,u16,u32,u16,u16,u32,u16)>{
 require(chunk.len()>=16,"invalid WAV fmt")?;
 let mut format=u16le(chunk);let channels=u16le(&chunk[2..]);let rate=u32le(&chunk[4..]);let align=u16le(&chunk[12..]);let bits=u16le(&chunk[14..]);let mut layout=0;let mut padding=0;
 if format==0xfffe{
  require(chunk.len()>=40,"truncated extensible WAV fmt")?;
  let cb=u16le(&chunk[16..]) as usize;require(cb>=22&&18+cb<=chunk.len(),"invalid extensible WAV extension")?;
  let valid=u16le(&chunk[18..]);let mask=u32le(&chunk[20..]);
  require(chunk[26..40]==[0,0,0,0,0x10,0,0x80,0,0,0xaa,0,0x38,0x9b,0x71],"unsupported extensible WAV subtype GUID")?;
  format=u16le(&chunk[24..]);require(matches!(format,1|3),"unsupported extensible WAV subtype")?;
  require(valid==bits||(format==1&&matches!(bits,16|24|32)&&(1..bits).contains(&valid)),"invalid extensible WAV valid bits")?;
  require((channels==1&&(mask==0||mask==4))||(channels==2&&(mask==0||mask==3))||surround_mask(channels,mask),"unsupported extensible WAV channel mask")?;
  layout=mask;padding=bits-valid;
 }
 require(matches!(channels,1|2)||surround_mask(channels,layout),"WAV surround requires a known explicit speaker mask")?;
 Ok((format,channels,rate,align,bits,layout,padding))
}
impl Wave{
 fn parse(bytes:&[u8])->R<Self>{
  require(bytes.len()>=12&&&bytes[..4]==b"RIFF"&&&bytes[8..12]==b"WAVE","not RIFF WAVE")?;
  let limit=(u32le(&bytes[4..8]) as usize).checked_add(8).ok_or("RIFF size")?;require(limit>=12&&limit<=bytes.len(),"truncated RIFF")?;
  let mut pos=12;let mut fmt=None;let mut data=None;
  while pos+8<=limit{let n=u32le(&bytes[pos+4..pos+8]) as usize;let end=(pos+8).checked_add(n).ok_or("WAV chunk overflow")?;require(end<=limit,"truncated WAV chunk")?;let chunk=&bytes[pos+8..end];match &bytes[pos..pos+4]{b"fmt "=>{require(fmt.is_none()&&n>=16,"invalid WAV fmt")?;fmt=Some(parse_fmt(chunk)?);},b"data"=>{require(data.is_none(),"duplicate data")?;data=Some(chunk);},_=>{}}pos=end+(n&1);require(pos<=limit,"missing WAV padding")?;}
  let (format,channels,rate,align,bits,layout,padding_bits)=fmt.ok_or("missing WAV fmt")?;let data=data.ok_or("missing WAV data")?;
  require((8000..=192000).contains(&rate)&&matches!((format,bits),(1,8|16|24|32)|(3,32))&&align==channels*(bits/8)&&data.len()%align as usize==0,"WAV requires 8–192kHz PCM8/16/24/32 or Float32")?;
  Ok(Self{pcm:data.to_vec(),paged:None,channels:channels as usize,bits:bits as usize,format,rate,layout,padding_bits,downmix:downmix_matrix(layout),resampler:if rate==audio::RATE{None}else{Some(resample::Sinc::new(rate))}})
 }
 fn open_avi(path:&str)->R<Self>{let v=video::AviSource::open(path)?;let len=v.pcm_len();let file=File::open(path).map_err(|e|e.to_string())?;Ok(Self{pcm:Vec::new(),paged:Some(std::cell::RefCell::new(PagedPcm::new(file,Path::new(path),PcmLocation::Avi(v),len)?)),channels:2,bits:16,format:1,rate:audio::RATE,layout:0,padding_bits:0,downmix:[[0.;2];8],resampler:None})}
 fn open_opus(path:&Path)->R<Self>{
  let source=opus_audio::OpusPages::open(path)?;let len=source.len;let channels=source.channels;
  let file=File::open(path).map_err(|e|e.to_string())?;
  let paged=PagedPcm::new(file,path,PcmLocation::Opus(source),len)?;
  Ok(Self{pcm:Vec::new(),paged:Some(std::cell::RefCell::new(paged)),channels,bits:32,format:3,rate:audio::RATE,layout:0,padding_bits:0,downmix:[[0.;2];8],resampler:None})
 }
 fn open_wav(path:&Path)->R<Self>{
  let mut file=File::open(path).map_err(|e|e.to_string())?;let len=file.metadata().map_err(|e|e.to_string())?.len();
  let mut h=[0u8;12];file.read_exact(&mut h).map_err(|e|e.to_string())?;let rf64=&h[..4]==b"RF64";require((rf64||&h[..4]==b"RIFF")&&&h[8..]==b"WAVE","not RIFF/RF64 WAVE")?;
  let mut end=if rf64{len}else{u64::from(u32le(&h[4..]))+8};require(end<=len&&end>=12,"truncated WAV")?;
  let mut pos=12u64;let mut ds64=None;let mut fmt=None;let mut data=None;
  while pos+8<=end{file.seek(SeekFrom::Start(pos)).map_err(|e|e.to_string())?;let mut ch=[0u8;8];file.read_exact(&mut ch).map_err(|e|e.to_string())?;let mut n=u64::from(u32le(&ch[4..]));let offset=pos+8;
   if &ch[..4]==b"ds64"&&rf64{require(n>=28&&n<=end-offset&&ds64.is_none(),"invalid RF64 ds64")?;let mut b=[0u8;28];file.read_exact(&mut b).map_err(|e|e.to_string())?;end=u64::from_le_bytes(b[..8].try_into().unwrap()).checked_add(8).ok_or("RF64 overflow")?;require(end<=len&&end>=offset+n,"RF64 size")?;ds64=Some(u64::from_le_bytes(b[8..16].try_into().unwrap()));}
   if n==u32::MAX as u64&&rf64&&&ch[..4]==b"data"{n=ds64.ok_or("missing RF64 ds64")?;}
   pos=offset.checked_add(n).and_then(|v|v.checked_add(n&1)).ok_or("WAV chunk overflow")?;require(pos<=end,"truncated WAV chunk")?;
   match &ch[..4]{b"fmt "=>{require(fmt.is_none()&&(16..=65536).contains(&n),"invalid WAV fmt")?;let mut b=vec![0;n as usize];file.read_exact(&mut b).map_err(|e|e.to_string())?;fmt=Some(parse_fmt(&b)?);},b"data"=>{require(data.is_none(),"duplicate WAV data")?;data=Some((offset,n));},_=>{}}
  }
  let (format,channels,rate,align,bits,layout,padding_bits)=fmt.ok_or("missing WAV fmt")?;let (offset,n)=data.ok_or("missing WAV data")?;
  require((8000..=192000).contains(&rate)&&matches!((format,bits),(1,8|16|24|32)|(3,32))&&align==channels*(bits/8)&&n%u64::from(align)==0,"unsupported WAV PCM")?;
  Ok(Self{pcm:Vec::new(),paged:Some(std::cell::RefCell::new(PagedPcm::new(file,path,PcmLocation::Contiguous(offset),n)?)),channels:channels as usize,bits:bits as usize,format,rate,layout,padding_bits,downmix:downmix_matrix(layout),resampler:if rate==audio::RATE{None}else{Some(resample::Sinc::new(rate))}})
 }
 fn byte_len(&self)->u64{self.paged.as_ref().map(|p|p.borrow().len).unwrap_or(self.pcm.len() as u64)}
 fn check_io(&self)->R<()>{if let Some(p)=&self.paged{let p=p.borrow();if let Some(e)=&p.failed{return Err(e.clone())}p.verify()?;}Ok(())}
 fn mix_channels(&self)->usize{self.channels.min(2)}
 fn sample(&self,frame:usize,ch:usize)->f32{if let Some(r)=&self.resampler{r.sample(frame,|i|if i<0{0.}else{self.mix_raw(i as usize,ch)})}else{self.mix_raw(frame,ch)}}
 fn mix_raw(&self,frame:usize,ch:usize)->f32{
  if self.channels<=2{return self.raw(frame,ch)}
  let side=ch.min(1);let mut sum=0.;
  for c in 0..self.channels{let gain=self.downmix[c][side];if gain!=0.{sum+=self.raw(frame,c)*gain;}}
  sum
 }
 fn raw(&self,frame:usize,ch:usize)->f32{
  let b=self.bits/8;let index=match frame.checked_mul(self.channels).and_then(|v|v.checked_add(ch.min(self.channels-1))).and_then(|v|v.checked_mul(b)){Some(v)=>v,None=>return 0.};
  let mut bytes=if let Some(p)=&self.paged{let Some(bytes)=p.borrow_mut().sample_bytes(index as u64,b)else{return 0.};bytes}else{let Some(s)=self.pcm.get(index..index.saturating_add(b))else{return 0.};let mut bytes=[0;4];bytes[..b].copy_from_slice(s);bytes};
  if self.padding_bits>0{bytes=(u32::from_le_bytes(bytes)&!((1u32<<self.padding_bits)-1)).to_le_bytes();}
  let v=decode_sample(self.format,self.bits,&bytes);if v.is_finite(){v.clamp(-16.,16.)}else{0.}
 }
}
// WAV PCM8 is unsigned; PCM24 needs explicit sign extension before normalization.
fn decode_sample(format:u16,bits:usize,s:&[u8])->f32{
 match (format,bits){
  (1,8)=>(s[0] as f32-128.)/128.,
  (1,16)=>i16::from_le_bytes([s[0],s[1]]) as f32/32768.,
  (1,24)=>(i32::from_le_bytes([0,s[0],s[1],s[2]])>>8) as f32/8388608.,
  (1,32)=>i32::from_le_bytes([s[0],s[1],s[2],s[3]]) as f32/2147483648.,
  (3,32)=>f32::from_le_bytes([s[0],s[1],s[2],s[3]]),
  _=>0.,
 }
}
fn frame_at(tick:i64,rate:i64)->i64{((tick as i128*audio::RATE as i128+rate as i128-1).div_euclid(rate as i128)) as i64}
// Convert the invariant source-to-timeline offset once, rather than rounding both endpoints.
// A split/left-trim adds the same ticks to source_in and start; the sample phase stays identical.
fn source_offset(start:i64,source_in:i64,rate:i64)->i64{frame_at(source_in-start,rate)}
struct Clip{asset:String,from:i64,to:i64,origin:i64,source:i64,lane:usize,repeat:Option<(i64,i64,i64,i64)>,fade:(f64,f64,f64),speed:(f64,f64),pitch:Option<Box<std::cell::RefCell<clip_pitch442::Pitch442>>>}
#[derive(Clone,Debug,Deserialize)]
pub struct LiveLane {pub id:String,pub gain:f32,pub pan:f32,pub muted:bool,pub solo:bool}
impl From<&Lane> for LiveLane{fn from(l:&Lane)->Self{Self{id:l.id.clone(),gain:l.gain,pan:l.pan,muted:l.muted,solo:l.solo}}}
const RAMP_FRAMES:u32=240; // 5ms, continuous across pulls
#[derive(Clone,Debug)]
struct LaneMix{settings:LiveLane,current:[f32;2],target:[f32;2],remaining:u32,peak:[f32;2],unsupported:bool,route:daw_bus::Route,fx:Option<daw_lane_fx::Insert>}
impl LaneMix{
 fn advance(&mut self)->[f32;2]{if self.remaining>0{for ch in 0..2{self.current[ch]+=(self.target[ch]-self.current[ch])/self.remaining as f32;}self.remaining-=1;if self.remaining==0{self.current=self.target;}}self.current}
}
fn effective(l:&LiveLane,solo:bool)->[f32;2]{if l.muted||(solo&&!l.solo){[0.;2]}else{audio::balance(l.gain,l.pan)}}
struct BusTransaction{frames:usize,step:usize,prepared:Option<usize>,out:Vec<f32>}
struct LiveClip{path:String,from:i64,to:i64,lane:usize,reader:live_capture::PcmReader}
struct BlockMix{warnings:Vec<String>,live_clips:Vec<LiveClip>,cache:HashMap<String,Wave>,clips:Vec<Clip>,lanes:Vec<LaneMix>,guard:audio::PeakGuard,master_peak:[f32;2],delay:Option<daw_bus::Delay>,bus_graph:Option<daw_bus::Graph>,bus_settings:daw_bus::Settings,bus_mode:bool,normal_started:bool,bus_tx:Option<BusTransaction>}
const BLOCK_FRAMES:usize=1024;
impl BlockMix{
 fn prepare(p:&Project,a:i64,b:i64,live:bool)->R<Self>{
  let mut warnings=Vec::new();let mut failed=std::collections::HashSet::<String>::new();let mut live_clips=Vec::new();let mut cache=HashMap::new();let mut clips=Vec::new();let mut total=0usize;let mut chord_regions=None;
  let has_solo=p.lanes.iter().any(|l|l.solo);
  let mut lanes:Vec<LaneMix>=p.lanes.iter().map(|l|{let settings=LiveLane::from(l);let g=effective(&settings,has_solo);Ok(LaneMix{settings,current:g,target:g,remaining:0,peak:[0.;2],unsupported:false,route:p.daw_bus.resolve(&l.id),fx:daw_lane_fx::Insert::new(daw_lane_fx::read(l)?)})}).collect::<R<Vec<_>>>()?;
  for n in &p.nodes{
   let Some(asset)=n.asset.as_deref().and_then(|id|p.assets.iter().find(|a|a.id==id)) else{continue};
   if live_capture::is_live(&asset.path){
    let li=p.lanes.iter().position(|l|l.id==n.lane).ok_or("missing lane")?;
    let from=a.max(frame_at(lane_loop::effective_start(p,n),p.tick_rate));let to=b.min(frame_at(lane_loop::effective_end(p,n),p.tick_rate));
    if from<to&&live{require(live_clips.len()<256,"too many live audio placements")?;live_clips.push(LiveClip{path:asset.path.clone(),from,to,lane:li,reader:Default::default()});}
    continue // offline audio never reads a live source
   }
   if !matches!(asset.kind.as_str(),"audio"|"video"|"midi")||asset.kind=="video"&&crate::clip_media430::audio_disabled(n){continue}
   let li=p.lanes.iter().position(|l|l.id==n.lane).ok_or("missing lane")?;
   let lane=&p.lanes[li];let audible=!lane.muted&&(!has_solo||lane.solo);
   if !live&&!audible{continue}
   let origin=frame_at(n.start,p.tick_rate);let from=a.max(frame_at(lane_loop::effective_start(p,n),p.tick_rate));let to=b.min(frame_at(lane_loop::effective_end(p,n),p.tick_rate));if from>=to{continue}
   let avi=matches!(asset.kind.as_str(),"audio"|"video")&&video::is_indexed(&asset.path);
   let follows=asset.kind=="midi"&&daw_chord_follow::enabled(n);
   let cache_key=if follows{n.id.clone()}else{asset.id.clone()};
   if failed.contains(&cache_key){continue}
   // Isolate decoder/synth failures to the affected clip, never to the whole lane.
   // Offline export retains the strict contract; preview keeps its clock and other clips.
   let result=(||->R<()>{
    require(clips.len()<256,"too many active audio placements")?;
    require(asset.kind=="audio"||asset.kind=="midi"||avi,"active video audio is not yet decoded")?;
    if follows&&chord_regions.is_none(){chord_regions=Some(daw_chord_follow::Regions::build(p)?);}
    if follows{require(daw_freeze::binding(asset)?.is_none(),"chord follow cannot use a rendered plugin")?;}
    if !cache.contains_key(cache_key.as_str()){
     let limit=MAX_INPUT.min(MAX_TOTAL.saturating_sub(total));
     let wave=if let Some(render)=daw_freeze::binding(asset)?{daw_freeze::verify_source(asset,&render)?;if live{preview_plugin_wave602(&render,limit)?}else{plugin_render_wave(&render,limit)?}}
     else if asset.kind=="midi"{
      // A pending singer needs no large zero-filled allocation during preview.
      let pending=asset.legacy.get("midi_voice_provider").and_then(Value::as_str).is_some_and(|v|matches!(v,"OpenUtau"|"VOICEVOX"|"AivisSpeech"));
      if live&&pending{return Err(asset.legacy.get("midi_render_recovery601").and_then(Value::as_str).unwrap_or("歌唱音声が未生成または参照が失われました").to_string())}
      let pcm=crate::midi::pcm_for_placement(p,n,asset,chord_regions.as_ref(),limit)?;
      Wave{pcm,paged:None,channels:crate::midi::pcm_channels(asset),bits:32,format:3,rate:audio::RATE,layout:0,padding_bits:0,downmix:[[0.;2];8],resampler:None}
     }else if avi{Wave::open_avi(&asset.path)?}else{let path=Path::new(&asset.path);let mut h=[0;4];File::open(path).and_then(|mut f|f.read_exact(&mut h)).map_err(|e|e.to_string())?;if &h==b"RIFF"||&h==b"RF64"{Wave::open_wav(path)?}else{Wave::open_opus(path)?}};
     total+=wave.pcm.len();cache.insert(cache_key.clone(),wave);
    }
    Ok(())
   })();
   if let Err(e)=result{
    if !live&&audible{return Err(e)}
    if audible&&warnings.len()<256{warnings.push(format!("{} [{}]: {}",asset.name,n.id,e));}
    failed.insert(cache_key.clone());continue
   }
   if n.source_in>MAX_TIME{if !live{return Err("source offset too large".into())}if warnings.len()<256{warnings.push(format!("{} [{}]: source offset too large",asset.name,n.id));}continue}
   clips.push(Clip{asset:cache_key,from,to,origin,source:origin+source_offset(n.start,n.source_in,p.tick_rate),lane:li,repeat:lane.loop_enabled.then_some((n.start,n.duration,n.source_in,p.tick_rate)),fade:{let (fi,fo)=crate::clip_media430::fades(n);let factor=audio::RATE as f64/p.tick_rate as f64;(n.duration as f64*factor,fi as f64*factor,fo as f64*factor)},speed:crate::clip_media430::speed(n),pitch:(crate::clip_media430::preserve_pitch(n)&&crate::clip_media430::speed(n)!=(1.,1.)).then(||Box::new(std::cell::RefCell::new(clip_pitch442::Pitch442::default())))});
  }
  let bus_graph=daw_bus::Graph::new(p,MAX_PULL_FRAMES);
  let delay=(bus_graph.is_none()&&lanes.iter().any(|l|!l.route.taps.is_empty())).then(||daw_bus::Delay::new(MAX_PULL_FRAMES));
  Ok(Self{warnings,live_clips,cache,clips,lanes,guard:audio::PeakGuard::default(),master_peak:[0.;2],delay,bus_graph,bus_settings:p.daw_bus.clone(),bus_mode:false,normal_started:false,bus_tx:None})
 }
 // Validate the complete snapshot before changing any target. No file IO on control changes.
 fn update(&mut self,settings:Vec<LiveLane>)->R<()>{
  require(settings.len()==self.lanes.len(),"live lane count changed")?;
  let by_id:HashMap<&str,&LiveLane>=settings.iter().map(|l|(l.id.as_str(),l)).collect();
  require(by_id.len()==settings.len(),"duplicate live lane")?;
  let solo=settings.iter().any(|l|l.solo);
  for l in &self.lanes{let s=by_id.get(l.settings.id.as_str()).ok_or("unknown live lane")?;require(s.gain.is_finite()&&(0.0..=4.0).contains(&s.gain)&&s.pan.is_finite()&&(-1.0..=1.0).contains(&s.pan),"invalid live gain/pan")?;require(!l.unsupported||s.muted||(solo&&!s.solo),"live lane contains unsupported video/MIDI audio")?;}
  for l in &mut self.lanes{let s=*by_id.get(l.settings.id.as_str()).unwrap();let target=effective(s,solo);if target!=l.target{l.target=target;l.remaining=RAMP_FRAMES;}l.settings=s.clone();}
  Ok(())
 }
 // StudioDawRouting375 / InsertBlock385: sum a lane once, before its route.
 fn lane_samples(cache:&HashMap<String,Wave>,clips:&[Clip],live_clips:&mut[LiveClip],li:usize,lane:&mut LaneMix,start:i64,block:&mut[f32]){
  block.fill(0.);let end=start+(block.len()/2) as i64;
  if lane.current!=[0.;2]||lane.target!=[0.;2]{for c in clips.iter().filter(|c|c.lane==li){let wave=&cache[&c.asset];for t in start.max(c.from)..end.min(c.to){let i=(t-start) as usize*2;let sample=if let Some((s,d,src,rate))=c.repeat{lane_loop::audio_source_frame(t,s,d,src,rate)}else{c.source+t-c.origin};let local=if let Some((s,d,_,rate))=c.repeat{((t as i128*rate as i128-s as i128*audio::RATE as i128).rem_euclid(d as i128*audio::RATE as i128)) as f64/rate as f64}else{(t-c.origin) as f64};let gain=crate::clip_media430::gain(local,c.fade.0,c.fade.1,c.fade.2);if let Some(pitch)=&c.pitch{let base=c.source;let last=base.saturating_add(crate::clip_media430::map(c.fade.0,c.fade.0,c.speed).ceil() as i64);let v=pitch.borrow_mut().sample(local.floor() as i64,base,last,c.fade.0,c.speed,|j,ch|wave.sample(j,ch));for ch in 0..2{block[i+ch]+=gain*v[ch];}continue;}let mapped=if c.speed==(1.,1.){sample as f64}else{sample as f64-local+crate::clip_media430::map(local,c.fade.0,c.speed)};if mapped<0.{continue;}let j=mapped.floor() as usize;let frac=(mapped-j as f64) as f32;for ch in 0..2{let value=wave.sample(j,ch);block[i+ch]+=gain*(if frac==0.{value}else{value+(wave.sample(j.saturating_add(1),ch)-value)*frac});}}}}
  for c in live_clips.iter_mut().filter(|c|c.lane==li){let a=start.max(c.from);let b=end.min(c.to);if a<b{c.reader.add(&c.path,&mut block[(a-start) as usize*2..(b-start) as usize*2]);}}
  if let Some(fx)=&mut lane.fx{fx.process(block);}
 }
 fn check_io(&self)->R<()>{for w in self.cache.values(){w.check_io()?;}Ok(())}
 fn fill(&mut self,start:i64,out:&mut[f32]){self.fill_external(start,out,&[]);}
 fn fill_external(&mut self,start:i64,out:&mut[f32],external:&[(usize,Vec<f32>)]){
  self.normal_started=true;
  self.accumulate_external(start,out,external);
  if let Some(graph)=&mut self.bus_graph{graph.finish(out);}
  self.finish_master(out);
 }
 fn accumulate_external(&mut self,start:i64,out:&mut[f32],external:&[(usize,Vec<f32>)]){
  out.fill(0.);
  if let Some(graph)=&mut self.bus_graph{graph.begin(out.len());}
  // Reuse a fixed stack block for each lane. The external block already contains the built-in insert.
  let mut scratch=[0f32;MAX_PULL_FRAMES*2];
  for (li,lane) in self.lanes.iter_mut().enumerate(){
   let block=&mut scratch[..out.len()];lane.peak=[0.;2];
   if let Some((_,wet))=external.iter().find(|(i,_)|*i==li){block.copy_from_slice(wet);}else{Self::lane_samples(&self.cache,&self.clips,&mut self.live_clips,li,lane,start,block);}
   for (offset,frame) in block.chunks_exact(2).enumerate(){let g=lane.advance();let wet=[frame[0]*g[0],frame[1]*g[1]];if let Some(graph)=&mut self.bus_graph{for ch in 0..2{lane.peak[ch]=lane.peak[ch].max(wet[ch].abs());}graph.add_lane(li,offset,wet,out);}else{let dst=&mut out[offset*2..offset*2+2];for ch in 0..2{let v=wet[ch]*lane.route.dry;lane.peak[ch]=lane.peak[ch].max(v.abs());dst[ch]+=v;}if let Some(delay)=&mut self.delay{for &(frames,gain) in &lane.route.taps{delay.add(offset,frames,gain,wet);}}}}
  }
  if let Some(delay)=&mut self.delay{delay.drain(out);}
 }
 fn finish_master(&mut self,out:&mut[f32]){
  self.guard.process(out);self.master_peak=[0.;2];for f in out.chunks_exact(2){for ch in 0..2{self.master_peak[ch]=self.master_peak[ch].max(f[ch].abs());}}
 }
 fn meters(&self)->Value{json!({"master":self.master_peak,"warnings":self.warnings,"lanes":self.lanes.iter().map(|l|(&l.settings.id,l.peak)).collect::<HashMap<_,_>>()})}
}
/// Pull-based Float32 stereo snapshot. Owns decoded inputs; no file output or UI Engine borrow.
/// Creation performs disk IO and allocations, so open outside the audio callback.
/// One consumer owns a stream; pull reads bounded PCM pages on the existing worker, never a device callback. Device rate is fixed at 48 kHz.
pub struct PcmStream {mix:BlockMix,cursor:i64,end:i64,repeat_floor:i64,repeat:bool,pending_lane:Option<(usize,usize)>,staged_lanes:Vec<(usize,Vec<f32>)>}
pub const MAX_PULL_FRAMES:usize=4096;
impl PcmStream{
 pub fn open(p:&Project,start:i64,duration:i64)->R<Self>{Self::open_mode(p,start,duration,true)}
 pub(crate) fn open_export(p:&Project,start:i64,duration:i64)->R<Self>{Self::open_mode(p,start,duration,false)}
 fn open_mode(p:&Project,start:i64,duration:i64,live:bool)->R<Self>{
  p.validate()?;require(!p.read_only&&start>=0&&duration>0&&start.checked_add(duration).is_some_and(|e|e<=MAX_TIME),"invalid PCM stream range")?;
  let a=frame_at(start,p.tick_rate);let b=frame_at(start+duration,p.tick_rate);require(b>a,"empty PCM stream range")?;
  Ok(Self{mix:BlockMix::prepare(p,a,b,live)?,cursor:a,end:b,repeat_floor:0,repeat:false,pending_lane:None,staged_lanes:Vec::new()})
 }
 /// Repeating preview only: retain decoded cache, limiter and mixer ramps across the wrap.
 /// Minimum 100 ms ensures a pull can cross at most one cycle boundary.
 pub fn open_repeat(p:&Project,start:i64,end:i64)->R<Self>{
  Self::open_range_repeat_848(p,start,0,end)
 }
 pub fn open_range_repeat_848(p:&Project,start:i64,floor:i64,end:i64)->R<Self>{
  p.validate()?;require(!p.read_only&&floor>=0&&start>=floor&&start<end&&end<=MAX_TIME&&(end-floor)*1000>=p.tick_rate*100,"invalid repeat preview range (minimum 100 ms)")?;
  let b=frame_at(end,p.tick_rate);let a=frame_at(start,p.tick_rate);let low=frame_at(floor,p.tick_rate);
  require(b-low>=4800&&a<=b,"empty repeat sample range")?;
  let cursor=if a==b{low}else{a};
  Ok(Self{mix:BlockMix::prepare(p,low,b,true)?,cursor,end:b,repeat_floor:low,repeat:true,pending_lane:None,staged_lanes:Vec::new()})
 }
 pub fn update_mix(&mut self,settings:Vec<LiveLane>)->R<()>{require(self.pending_lane.is_none()&&self.staged_lanes.is_empty()&&self.mix.bus_tx.is_none(),"external lane block pending")?;self.mix.update(settings)}
 pub fn meters(&self)->Value{self.mix.meters()}
 /// Two-phase external lane insert. Only one owner and one outstanding block.
 /// A failed external processor retires the stream; never repeat the stateful built-in DSP.
 pub fn prepare_lane(&mut self,id:&str,out:&mut[f32])->R<usize>{
  require(!self.repeat&&self.mix.bus_tx.is_none()&&self.pending_lane.is_none()&&!out.is_empty()&&out.len()%2==0&&out.len()/2<=MAX_PULL_FRAMES&&self.staged_lanes.len()<8,"external lane preview state/range")?;
  let li=self.mix.lanes.iter().position(|l|l.settings.id==id).ok_or("external insert lane missing")?;
  let frames=((self.end-self.cursor) as u64).min((out.len()/2) as u64) as usize;
  require(!self.staged_lanes.iter().any(|(i,_)|*i==li)&&self.staged_lanes.iter().all(|(_,v)|v.len()==frames*2),"external lane duplicate or frame count changed")?;
  out.fill(0.);if frames==0{self.mix.master_peak=[0.;2];for l in &mut self.mix.lanes{l.peak=[0.;2];}return Ok(0)}
  BlockMix::lane_samples(&self.mix.cache,&self.mix.clips,&mut self.mix.live_clips,li,&mut self.mix.lanes[li],self.cursor,&mut out[..frames*2]);
  self.mix.check_io()?;self.pending_lane=Some((li,frames));Ok(frames)
 }
 /// Stage one wet lane without advancing the sample cursor or the mix graph.
 pub fn stage_lane(&mut self,wet:&[f32])->R<usize>{
  let (li,frames)=self.pending_lane.ok_or("no prepared external lane block")?;
  require(wet.len()==frames*2&&wet.iter().all(|v|v.is_finite()&&v.abs()<=1.00001),"invalid external lane PCM")?;
  self.staged_lanes.push((li,wet.to_vec()));self.pending_lane=None;Ok(frames)
 }
 pub fn finish_lane(&mut self,wet:&[f32],out:&mut[f32])->R<usize>{
  require(!self.mix.bus_mode&&out.len()==wet.len(),"invalid external mix capacity")?;
  let frames=self.stage_lane(wet)?;
  self.mix.fill_external(self.cursor,out,&self.staged_lanes);self.mix.check_io()?;self.cursor+=frames as i64;self.staged_lanes.clear();Ok(frames)
 }
 /// Explicit staged-bus mode, selected before the first ordinary pull. Any
 /// staged lanes are consumed once; all upstream stages must commit before MAIN.
 pub fn begin_bus_block(&mut self,capacity:usize)->R<usize>{
  require(!self.repeat&&!self.mix.normal_started&&self.mix.bus_tx.is_none()&&self.pending_lane.is_none()&&(1..=MAX_PULL_FRAMES).contains(&capacity),"external bus block state/range")?;
  let frames=((self.end-self.cursor) as usize).min(capacity);
  require(self.staged_lanes.iter().all(|(_,v)|v.len()==frames*2),"external bus lane frame mismatch")?;
  if frames==0{return Ok(0)}
  if self.mix.bus_graph.is_none(){
   require(!self.mix.bus_settings.groups.is_empty()||!self.mix.bus_settings.returns.is_empty(),"no bus stages configured")?;
   self.mix.bus_graph=Some(daw_bus::Graph::forced(&self.mix.bus_settings,self.mix.lanes.iter().map(|l|l.settings.id.as_str()),MAX_PULL_FRAMES));self.mix.delay=None;
  }
  self.mix.bus_mode=true;
  let mut out=vec![0.;frames*2];self.mix.accumulate_external(self.cursor,&mut out,&self.staged_lanes);self.mix.check_io()?;self.staged_lanes.clear();
  self.mix.bus_tx=Some(BusTransaction{frames,step:0,prepared:None,out});Ok(frames)
 }
 pub fn prepare_bus_stage(&mut self,out:&mut[f32])->R<usize>{
  let tx=self.mix.bus_tx.as_mut().ok_or("no external bus block")?;
  require(tx.prepared.is_none()&&out.len()==tx.frames*2,"external bus prepare state/range")?;
  let graph=self.mix.bus_graph.as_mut().ok_or("missing bus graph")?;
  let Some(id)=graph.stage_id(tx.step) else{return Ok(0)};
  graph.prepare_stage(id,out);tx.prepared=Some(id);Ok(id)
 }
 pub fn commit_bus_stage(&mut self,id:usize,wet:&[f32])->R<usize>{
  let tx=self.mix.bus_tx.as_mut().ok_or("no external bus block")?;
  require(tx.prepared==Some(id)&&wet.len()==tx.frames*2&&wet.iter().all(|v|v.is_finite()&&v.abs()<=4096.),"invalid external bus PCM or stage")?;
  self.mix.bus_graph.as_mut().ok_or("missing bus graph")?.commit_stage(id,wet,&mut tx.out);
  tx.prepared=None;tx.step+=1;Ok(tx.frames)
 }
 pub fn finish_bus_block(&mut self,out:&mut[f32])->R<usize>{
  let tx=self.mix.bus_tx.as_ref().ok_or("no external bus block")?;
  require(tx.prepared.is_none()&&out.len()==tx.frames*2&&self.mix.bus_graph.as_ref().ok_or("missing bus graph")?.stage_id(tx.step).is_none(),"external bus block incomplete")?;
  let tx=self.mix.bus_tx.take().unwrap();out.copy_from_slice(&tx.out);self.mix.finish_master(out);self.cursor+=tx.frames as i64;Ok(tx.frames)
 }
 pub fn pull(&mut self,out:&mut[f32])->R<usize>{
  require(!self.mix.bus_mode,"external bus mode requires staged pull")?;
  require(self.pending_lane.is_none()&&self.staged_lanes.is_empty()&&self.mix.bus_tx.is_none(),"external lane block pending")?;
  require(out.len()%2==0&&out.len()/2<=MAX_PULL_FRAMES,"PCM pull capacity")?;
  if self.repeat{
   let frames=out.len()/2;if frames==0{return Ok(0)}
   let first=frames.min((self.end-self.cursor) as usize);
   self.mix.fill(self.cursor,&mut out[..first*2]);self.mix.check_io()?;self.cursor+=first as i64;
   if self.cursor==self.end{self.cursor=self.repeat_floor;}
   if first<frames{
    let master=self.mix.master_peak;
    // Meter the entire pull, including both sides of the wrap. Fixed upper bound: 256 lanes.
    let mut peaks=[[0f32;2];256];for (i,l) in self.mix.lanes.iter().enumerate(){peaks[i]=l.peak;}
    self.mix.fill(self.repeat_floor,&mut out[first*2..]);self.mix.check_io()?;self.cursor=self.repeat_floor+(frames-first) as i64;
    for ch in 0..2{self.mix.master_peak[ch]=self.mix.master_peak[ch].max(master[ch]);}
    for (i,l) in self.mix.lanes.iter_mut().enumerate(){for ch in 0..2{l.peak[ch]=l.peak[ch].max(peaks[i][ch]);}}
   }
   return Ok(frames)
  }
  let frames=((self.end-self.cursor) as u64).min((out.len()/2) as u64) as usize;
  out.fill(0.);if frames>0{self.mix.fill(self.cursor,&mut out[..frames*2]);self.mix.check_io()?;self.cursor+=frames as i64;}else{self.mix.master_peak=[0.;2];for l in &mut self.mix.lanes{l.peak=[0.;2];}}
  Ok(frames)
 }
}
pub fn render(p:&Project,path:&Path,start:i64,duration:i64,preview_pcm16:bool)->R<usize>{
 p.validate()?;require(!p.read_only&&start>=0&&duration>0&&start.checked_add(duration).is_some_and(|e|e<=MAX_TIME),"invalid WAV export range")?;
 let a=frame_at(start,p.tick_rate);let b=frame_at(start+duration,p.tick_rate);let frames=(b-a) as usize;require(frames>0,"empty sample range")?;
 let mut mix=BlockMix::prepare(p,a,b,false)?;require(!mix.clips.is_empty()||preview_pcm16,"no supported audible audio placements in range")?;
 let mut f=OpenOptions::new().write(true).create_new(true).open(path).map_err(|e|e.to_string())?;
 let result=(||->std::io::Result<()>{
  let sample_bytes=if preview_pcm16{2u32}else{4};let size=frames as u64*2*u64::from(sample_bytes);let overhead=if preview_pcm16{36u64}else{48};let rf64=size+overhead>u32::MAX as u64;
  if rf64{f.write_all(b"RF64")?;f.write_all(&u32::MAX.to_le_bytes())?;f.write_all(b"WAVEds64")?;f.write_all(&28u32.to_le_bytes())?;f.write_all(&(size+overhead+36).to_le_bytes())?;f.write_all(&size.to_le_bytes())?;f.write_all(&(frames as u64).to_le_bytes())?;f.write_all(&0u32.to_le_bytes())?;f.write_all(b"fmt ")?;}
  else{f.write_all(b"RIFF")?;f.write_all(&((overhead+size) as u32).to_le_bytes())?;f.write_all(b"WAVEfmt ")?;}
  f.write_all(&16u32.to_le_bytes())?;f.write_all(&(if preview_pcm16{1u16}else{3u16}).to_le_bytes())?;f.write_all(&2u16.to_le_bytes())?;
  f.write_all(&audio::RATE.to_le_bytes())?;f.write_all(&(audio::RATE*sample_bytes*2).to_le_bytes())?;f.write_all(&((sample_bytes*2) as u16).to_le_bytes())?;f.write_all(&((sample_bytes*8) as u16).to_le_bytes())?;
  if !preview_pcm16{f.write_all(b"fact")?;f.write_all(&4u32.to_le_bytes())?;f.write_all(&(u32::try_from(frames).unwrap_or(u32::MAX)).to_le_bytes())?;}
  f.write_all(b"data")?;f.write_all(&(if rf64{u32::MAX}else{size as u32}).to_le_bytes())?;
  let mut w=std::io::BufWriter::new(&mut f);let mut rng=0x8a7f31cdu32;
  let mut block=[0f32;BLOCK_FRAMES*2];let mut offset=0;
  while offset<frames{let count=(frames-offset).min(BLOCK_FRAMES);let samples=&mut block[..count*2];mix.fill(a+offset as i64,samples);mix.check_io().map_err(std::io::Error::other)?;
   for &s in samples.iter(){if preview_pcm16{w.write_all(&quantize(s,&mut rng).to_le_bytes())?;}else{w.write_all(&s.to_le_bytes())?;}}offset+=count;
  }w.flush()?;Ok(())})();drop(f);if let Err(e)=result{let _=std::fs::remove_file(path);return Err(e.to_string())}Ok(frames)
}
// TPDF dither at the final PCM16 boundary; exact digital silence stays silent.
pub(crate) fn quantize(s:f32,rng:&mut u32)->i16{
 fn uniform(r:&mut u32)->f32{*r^=*r<<13;*r^=*r>>17;*r^=*r<<5;(*r>>8) as f32/16777216.0}
 if s==0.||!s.is_finite(){return 0}let d=uniform(rng)-uniform(rng);(s*32768.+d).round().clamp(-32768.,32767.) as i16
}
#[cfg(test)]mod tests{use super::*;#[test]fn frame_bounds(){assert_eq!(frame_at(1000,1000),48000);assert_eq!(frame_at(1,44100),2);}#[test]fn rejects_invalid(){assert!(Wave::parse(b"RIFF").is_err());}#[test]fn pcm16_boundary(){let mut rng=0x8a7f31cd;assert_eq!(quantize(0.,&mut rng),0);assert_eq!(quantize(f32::NAN,&mut rng),0);for _ in 0..4096{let s=quantize(audio::CEILING,&mut rng);assert!((29202..=29206).contains(&s));}}}

#[cfg(test)]mod pcm_tests{use super::*;
 #[test]fn integer_pcm_signedness(){assert_eq!(decode_sample(1,8,&[0]),-1.);assert_eq!(decode_sample(1,8,&[128]),0.);assert_eq!(decode_sample(1,24,&[0,0,128]),-1.);assert_eq!(decode_sample(1,24,&[0,0,64]),0.5);assert_eq!(decode_sample(1,24,&[255,255,255]),-1./8388608.);assert_eq!(decode_sample(1,32,&[0,0,0,128]),-1.);assert_eq!(decode_sample(1,32,&[0,0,0,64]),0.5);}
 #[test]fn parse_padded_pcm24(){let mut b=Vec::new();b.extend_from_slice(b"RIFF");b.extend_from_slice(&40u32.to_le_bytes());b.extend_from_slice(b"WAVEfmt ");b.extend_from_slice(&16u32.to_le_bytes());b.extend_from_slice(&1u16.to_le_bytes());b.extend_from_slice(&1u16.to_le_bytes());b.extend_from_slice(&48000u32.to_le_bytes());b.extend_from_slice(&144000u32.to_le_bytes());b.extend_from_slice(&3u16.to_le_bytes());b.extend_from_slice(&24u16.to_le_bytes());b.extend_from_slice(b"data");b.extend_from_slice(&3u32.to_le_bytes());b.extend_from_slice(&[0,0,192,0]);let w=Wave::parse(&b).unwrap();assert_eq!(w.sample(0,0),-0.5);assert_eq!(w.sample(0,1),-0.5);assert_eq!(w.sample(1,0),0.);}
}

#[cfg(test)] mod extensible_tests {use super::*;
 fn fmt(sub:u16,bits:u16,valid:u16,mask:u32)->Vec<u8>{let mut x=vec![];for n in [0xfffeu16,2]{x.extend(n.to_le_bytes());}x.extend(48000u32.to_le_bytes());x.extend((48000u32*2*(bits as u32/8)).to_le_bytes());for n in [2*(bits/8),bits,22,valid]{x.extend(n.to_le_bytes());}x.extend(mask.to_le_bytes());x.extend(sub.to_le_bytes());x.extend([0,0,0,0,0x10,0,0x80,0,0,0xaa,0,0x38,0x9b,0x71]);x}
 #[test]fn extensible_subtype_and_mask(){assert_eq!(parse_fmt(&fmt(1,24,24,3)).unwrap(),(1,2,48000,6,24,3,0));assert_eq!(parse_fmt(&fmt(3,32,32,3)).unwrap(),(3,2,48000,8,32,3,0));assert_eq!(parse_fmt(&fmt(1,32,24,3)).unwrap(),(1,2,48000,8,32,3,8));assert!(parse_fmt(&fmt(1,24,24,0x30)).is_err());assert!(parse_fmt(&fmt(6,24,24,3)).is_err());let mut bad=fmt(1,24,24,3);bad[39]=0;assert!(parse_fmt(&bad).is_err());assert!(parse_fmt(&bad[..39]).is_err());}
}

#[cfg(test)] mod live_tests{use super::*;
 #[test] fn ramp_crosses_block_boundary(){let mut l=LaneMix{settings:LiveLane::from(&Project::default().lanes[0]),current:[0.;2],target:[1.,0.5],remaining:RAMP_FRAMES,peak:[0.;2],unsupported:false,route:daw_bus::Settings::default().resolve("lane-1"),fx:None};for _ in 0..100{l.advance();}assert_eq!(l.remaining,140);assert!((l.current[0]-100./240.).abs()<1e-5);for _ in 0..140{l.advance();}assert_eq!(l.current,[1.,0.5]);assert_eq!(l.advance(),[1.,0.5]);}
 #[test] fn invalid_snapshot_atomic_and_solo(){let mut p=Project::default();let mut second=p.lanes[0].clone();second.id="lane-2".into();p.lanes.push(second);let mut m=BlockMix::prepare(&p,0,4800,true).unwrap();let mut cfg:Vec<_>=p.lanes.iter().map(LiveLane::from).collect();cfg[0].solo=true;cfg[1].pan=2.;assert!(m.update(cfg.clone()).is_err());assert_eq!(m.lanes[0].target,[1.,1.]);assert_eq!(m.lanes[1].target,[1.,1.]);cfg[1].pan=0.;m.update(cfg).unwrap();assert_eq!(m.lanes[0].target,[1.,1.]);assert_eq!(m.lanes[1].target,[0.,0.]);}
}

fn read_input(path:&Path)->R<Vec<u8>>{let f=File::open(path).map_err(|e|e.to_string())?;require(f.metadata().map_err(|e|e.to_string())?.len()<=MAX_INPUT as u64,"audio input file exceeds 64 MiB")?;let mut bytes=Vec::new();f.take((MAX_INPUT+1) as u64).read_to_end(&mut bytes).map_err(|e|e.to_string())?;require(bytes.len()<=MAX_INPUT,"audio input file exceeds 64 MiB")?;Ok(bytes)}
fn plugin_render_wave(render:&daw_freeze::Rendered,limit:usize)->R<Wave>{
 let bytes=read_input(Path::new(&render.path))?;require(daw_freeze::hash_bytes(&bytes)==render.audio_sha256,"plugin audio SHA-256 mismatch")?;
 let (pcm,channels)=opus_audio::decode(&bytes,limit)?;require(channels==2,"plugin render must be stereo")?;
 Ok(Wave{pcm,paged:None,channels,bits:32,format:3,rate:audio::RATE,layout:0,padding_bits:0,downmix:[[0.;2];8],resampler:None})
}
// A small process-wide LRU shared by the isolated audio jobs and playback
// workers. Always hash the actual compressed file BEFORE lookup; a missing or
// modified file is never masked by a warm cache. Offline export decodes anew.
const PREVIEW_PLUGIN_CACHE602:usize=32*1024*1024;
type PluginCache602=std::collections::VecDeque<(String,Vec<u8>)>;
static PLUGIN_CACHE602:std::sync::OnceLock<std::sync::Mutex<PluginCache602>>=std::sync::OnceLock::new();
fn plugin_cache602()->&'static std::sync::Mutex<PluginCache602>{PLUGIN_CACHE602.get_or_init(||std::sync::Mutex::new(PluginCache602::new()))}
fn cached_plugin_pcm602(bytes:&[u8],hash:&str,limit:usize)->R<Vec<u8>>{
 if let Ok(mut cache)=plugin_cache602().lock(){if let Some(i)=cache.iter().position(|(key,_)|key==hash){let entry=cache.remove(i).unwrap();let fits=entry.1.len()<=limit;let result=if fits{Some(entry.1.clone())}else{None};cache.push_back(entry);return result.ok_or_else(||"decoded Opus exceeds PCM cache limit".into());}}
 let (pcm,channels)=opus_audio::decode(bytes,limit)?;require(channels==2,"plugin render must be stereo")?;
 if pcm.len()<=PREVIEW_PLUGIN_CACHE602{if let Ok(mut cache)=plugin_cache602().lock(){cache.retain(|(key,_)|key!=hash);while cache.iter().map(|(_,v)|v.len()).sum::<usize>()+pcm.len()>PREVIEW_PLUGIN_CACHE602{cache.pop_front();}cache.push_back((hash.to_string(),pcm.clone()));}}
 Ok(pcm)
}
fn preview_plugin_wave602(render:&daw_freeze::Rendered,limit:usize)->R<Wave>{
 let bytes=read_input(Path::new(&render.path))?;require(daw_freeze::hash_bytes(&bytes)==render.audio_sha256,"plugin audio SHA-256 mismatch")?;
 let pcm=cached_plugin_pcm602(&bytes,&render.audio_sha256,limit)?;
 Ok(Wave{pcm,paged:None,channels:2,bits:32,format:3,rate:audio::RATE,layout:0,padding_bits:0,downmix:[[0.;2];8],resampler:None})
}
// Called by the existing detached conversion job, never by the audio device.
// Large renders keep the existing decode-on-demand path without cache growth.
pub(crate) fn warm_plugin_preview602(path:&Path,frames:usize)->R<()> {
 if frames>PREVIEW_PLUGIN_CACHE602/8{return Ok(())}
 let bytes=read_input(path)?;let hash=daw_freeze::hash_bytes(&bytes);
 let pcm=cached_plugin_pcm602(&bytes,&hash,PREVIEW_PLUGIN_CACHE602)?;
 require(pcm.len()/8==frames,"plugin preview frame count mismatch")
}
pub(crate) fn validate_plugin_render(render:&daw_freeze::Rendered)->R<usize>{Ok(preview_plugin_wave602(render,MAX_INPUT)?.pcm.len()/8)}
#[cfg(test)]
mod plugin_preview602_tests {
 use super::*;
 #[test] fn cached_preview_matches_fresh_decode_and_checks_actual_file(){
  let dir=std::env::temp_dir().join(format!("avs-plugin602-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));
  std::fs::create_dir(&dir).unwrap();let path=dir.join("song.opus");
  opus_audio::encode_file(&path,2,8192,|at,out|{for (i,v) in out.iter_mut().enumerate(){*v=((at+i/2) as f32*0.021).sin()*0.2;}Ok(())}).unwrap();
  let bytes=std::fs::read(&path).unwrap();let hash=daw_freeze::hash_bytes(&bytes);
  let r=daw_freeze::Rendered{path:path.to_str().unwrap().into(),source_sha256:"0".repeat(64),audio_sha256:hash.clone(),label:"test".into()};
  warm_plugin_preview602(&path,8192).unwrap();
  assert!(plugin_cache602().lock().unwrap().iter().any(|(key,_)|key==&hash));
  let cold=plugin_render_wave(&r,MAX_INPUT).unwrap().pcm;
  assert_eq!(preview_plugin_wave602(&r,MAX_INPUT).unwrap().pcm,cold);
  assert!(preview_plugin_wave602(&r,1024).is_err());
  std::fs::write(&path,b"changed").unwrap();assert!(preview_plugin_wave602(&r,MAX_INPUT).is_err());
  std::fs::remove_file(&path).unwrap();assert!(preview_plugin_wave602(&r,MAX_INPUT).is_err());
  std::fs::remove_dir_all(dir).unwrap();
 }
}

/// Explicit non-destructive compact import; mono stays mono, original rate resampled once.
/// Probe using the very same bounded decoders as the mixer. No duration guessed from extension.
pub(crate) fn media_duration(path:&Path,tick_rate:i64)->R<i64>{Ok(media_info(path,tick_rate)?.0)}
pub(crate) fn media_info(path:&Path,tick_rate:i64)->R<(i64,Value)>{
 let mut h=[0;4];File::open(path).and_then(|mut f|f.read_exact(&mut h)).map_err(|e|e.to_string())?;
 let (frames,rate,channels,layout,bits,valid_bits)=if &h==b"RIFF"||&h==b"RF64"{let w=Wave::open_wav(path)?;(usize::try_from(w.byte_len()/(w.channels*(w.bits/8)) as u64).map_err(|_|"audio duration overflow")?,w.rate,w.channels,w.layout,Some(w.bits),Some(w.bits-usize::from(w.padding_bits)))}else{
  let (frames,channels)=opus_audio::inspect_file(path)?;(usize::try_from(frames).map_err(|_|"Opus duration overflow")?,audio::RATE,channels,0,None,None)
 };
 let duration=crate::media_source::duration_ticks(frames,rate,tick_rate)?;
 Ok((duration,json!({"audio_seconds":duration as f64/tick_rate as f64,"audio_source_channels":channels,"audio_sample_rate":rate,"audio_channel_mask":layout,"audio_container_bits":bits,"audio_valid_bits":valid_bits,"audio_mix_channels":channels.min(2)})))
}
/// Legacy pitch worker input: raw source, not a timeline mix. Preserve channels and time.
fn pitch_source(path:&Path)->R<(Wave,String)>{
 let bytes=read_input(path)?;let hash=daw_freeze::hash_bytes(&bytes);
 let w=if bytes.starts_with(b"OggS"){let (pcm,channels)=opus_audio::decode(&bytes,MAX_INPUT)?;Wave{pcm,paged:None,channels,bits:32,format:3,rate:audio::RATE,layout:0,padding_bits:0,downmix:[[0.;2];8],resampler:None}}else{Wave::parse(&bytes)?};require(w.channels<=2,"pitch editing requires mono/stereo; convert surround to Opus first")?;Ok((w,hash))
}
fn pitch_frames(w:&Wave)->R<usize>{let n=w.pcm.len()/(w.channels*(w.bits/8));let frames=(n as u64*audio::RATE as u64).div_ceil(w.rate as u64) as usize;require(frames>0&&frames<=60*48000,"pitch source must be 0–60 seconds")?;Ok(frames)}
// Raw-source waveform and offline stretch use the same bounded decoders as the mixer.
pub(crate) fn inspect_stretch(source:&Path)->R<Value>{
 let (w,hash)=pitch_source(source)?;let frames=pitch_frames(&w)?;require(frames>=960,"warp source too short")?;
 let peaks:Vec<f32>=(0..160).map(|i|{let a=i*frames/160;let b=(i+1)*frames/160;(a..b).step_by(4).fold(0f32,|v,j|v.max(w.sample(j,0).abs()).max(w.sample(j,w.channels-1).abs())).min(1.)}).collect();
 Ok(json!({"frames":frames,"channels":w.channels,"source_sha256":hash,"peaks":peaks}))
}
pub(crate) fn render_stretch(source:&Path,dest:&Path,hash:&str,map:daw_stretch::Warp,preserve:bool)->R<Value>{
 let(w,actual)=pitch_source(source)?;require(hash==actual,"warp source changed")?;let n=pitch_frames(&w)?;map.validate(n)?;
 let mut input=Vec::with_capacity(n*w.channels);for i in 0..n{for c in 0..w.channels{input.push(w.sample(i,c));}}
 let ch=w.channels;drop(w);let pcm=daw_stretch::render(&input,ch,map,preserve)?;drop(input);
 let mut guard=audio::PeakGuard::default();let mut stereo=[0f32;1920];opus_audio::encode_file(dest,ch,map.output_frames,|offset,out|{let count=out.len()/ch;for i in 0..count{for c in 0..2{stereo[i*2+c]=pcm[(offset+i)*ch+c.min(ch-1)];}}guard.process(&mut stereo[..count*2]);for i in 0..count{for c in 0..ch{out[i*ch+c]=stereo[i*2+c];}}Ok(())})?;
 Ok(json!({"frames":map.output_frames,"source_sha256":actual}))
}
pub(crate) fn validate_stretch(source:&Path,dest:&Path,hash:&str,frames:usize)->R<()>{
 let(w,actual)=pitch_source(source)?;let n=pitch_frames(&w)?;require(hash==actual&&frames>=480&&frames<=120*48000&&frames*2>=n&&frames<=n*2,"warp source or duration changed")?;
 let bytes=read_input(dest)?;require(bytes.starts_with(b"OggS"),"warp output must be Opus")?;let (pcm,ch)=opus_audio::decode(&bytes,MAX_INPUT)?;require(ch==w.channels&&pcm.len()==frames*ch*4,"warp output duration/channel mismatch")
}
pub(crate) fn prepare_pitch(source:&Path,dest:&Path)->R<Value>{
 let (w,hash)=pitch_source(source)?;let frames=pitch_frames(&w)?;let size=(frames*w.channels*2) as u32;
 let mut f=OpenOptions::new().write(true).create_new(true).open(dest).map_err(|e|e.to_string())?;
 let result=(||->std::io::Result<()>{f.write_all(b"RIFF")?;f.write_all(&(36+size).to_le_bytes())?;f.write_all(b"WAVEfmt ")?;f.write_all(&16u32.to_le_bytes())?;f.write_all(&1u16.to_le_bytes())?;f.write_all(&(w.channels as u16).to_le_bytes())?;f.write_all(&audio::RATE.to_le_bytes())?;f.write_all(&(audio::RATE*w.channels as u32*2).to_le_bytes())?;f.write_all(&((w.channels*2)as u16).to_le_bytes())?;f.write_all(&16u16.to_le_bytes())?;f.write_all(b"data")?;f.write_all(&size.to_le_bytes())?;
 let mut out=std::io::BufWriter::new(&mut f);for i in 0..frames{for ch in 0..w.channels{let v=(w.sample(i,ch)*32768.).round().clamp(-32768.,32767.) as i16;out.write_all(&v.to_le_bytes())?;}}out.flush()})();drop(f);if let Err(e)=result{let _=std::fs::remove_file(dest);return Err(e.to_string())}Ok(json!({"frames":frames,"channels":w.channels,"source_sha256":hash}))
}
pub(crate) fn validate_pitch_replacement(source:&Path,dest:&Path,hash:&str)->R<i64>{
 let (w,actual)=pitch_source(source)?;require(actual==hash,"pitch source changed")?;let frames=pitch_frames(&w)?;
 let bytes=read_input(dest)?;require(bytes.starts_with(b"OggS"),"pitch result must be Ogg Opus")?;let (pcm,channels)=opus_audio::decode(&bytes,MAX_INPUT)?;require(channels==w.channels&&pcm.len()==frames*channels*4,"pitch result duration or channel count changed")?;Ok(frames as i64)
}
pub fn convert_opus(src:&Path,dst:&Path)->R<usize>{
 let w=Wave::open_wav(src)?;
 let source_frames=w.byte_len()/(w.channels*(w.bits/8)) as u64;
 let frames=usize::try_from((source_frames as u128*audio::RATE as u128).div_ceil(w.rate as u128)).map_err(|_|"Opus duration overflow")?;
 require(frames>0,"empty audio")?;
 // Use the same sample peak guard as preview for stereo; mono applies linked gains too.
 let mut guard=audio::PeakGuard::default();let mut stereo=[0f32;1920];
 let channels=w.mix_channels();
 opus_audio::encode_file(dst,channels,frames,|offset,out|{let n=out.len()/channels;for i in 0..n{for ch in 0..2{stereo[2*i+ch]=w.sample(offset+i,ch);}}guard.process(&mut stereo[..n*2]);for i in 0..n{for ch in 0..channels{out[i*channels+ch]=stereo[2*i+ch];}}w.check_io()})?;Ok(frames)
}
/// Exact staged post-plugin PCM, not a source clip: never run lane gain or peak guard again.
pub(crate) struct FxExportPcm<T=File>{reader:T,frames:usize,data_offset:u64}
impl FxExportPcm<File>{
 pub(crate) fn open(p:&Project,path:&Path,start:i64,duration:i64)->R<Self>{
  p.validate()?;require(!p.read_only&&start>=0&&duration>0&&start.checked_add(duration).is_some_and(|e|e<=MAX_TIME),"FX media export range")?;
  let frames=usize::try_from(frame_at(start+duration,p.tick_rate)-frame_at(start,p.tick_rate)).map_err(|_|"FX frame count overflow")?;
  Self::from_reader(File::open(path).map_err(|e|e.to_string())?,frames)
 }
}
impl<T:Read+std::io::Seek> FxExportPcm<T>{
 fn from_reader(mut reader:T,frames:usize)->R<Self>{
  use std::io::SeekFrom;
  require(frames>0,"FX media frame count")?;
  let size=(frames as u64).checked_mul(8).ok_or("FX WAV overflow")?;
  let len=reader.seek(SeekFrom::End(0)).map_err(|e|e.to_string())?;
  reader.seek(SeekFrom::Start(0)).map_err(|e|e.to_string())?;
  let mut lead=[0u8;12];reader.read_exact(&mut lead).map_err(|e|e.to_string())?;
  let rf64=&lead[..4]==b"RF64";let data_offset=if rf64{92u64}else{56u64};
  require(len==size.checked_add(data_offset).ok_or("FX WAV overflow")?&&&lead[8..]==b"WAVE","FX WAV exact byte count")?;
  if rf64{let mut ds=[0u8;36];reader.read_exact(&mut ds).map_err(|e|e.to_string())?;let u64at=|at:usize|u64::from_le_bytes(ds[at..at+8].try_into().unwrap());require(u32le(&lead[4..])==u32::MAX&&&ds[..4]==b"ds64"&&u32le(&ds[4..])==28&&u64at(8)==len-8&&u64at(16)==size&&u64at(24)==frames as u64&&u32le(&ds[32..])==0,"FX RF64 ds64 mismatch")?;}else{require(&lead[..4]==b"RIFF"&&u64::from(u32le(&lead[4..]))==len-8,"FX RIFF size mismatch")?;}
  let mut tail=[0u8;44];reader.read_exact(&mut tail).map_err(|e|e.to_string())?;let b=&tail;
  require(&b[..4]==b"fmt "&&u32le(&b[4..])==16&&parse_fmt(&b[8..24])?==(3,2,48000,8,32,0,0)&&u32le(&b[16..])==384000&&&b[24..28]==b"fact"&&u32le(&b[28..])==4&&u64::from(u32le(&b[32..]))==(frames as u64).min(u32::MAX as u64)&&&b[36..40]==b"data"&&u64::from(u32le(&b[40..]))==(if rf64{u32::MAX as u64}else{size}),"FX WAV header mismatch")?;
  Ok(Self{reader,frames,data_offset})
 }
 pub(crate) fn frames(&self)->usize{self.frames}
 /// Read only the requested frames; video padding is the sole source of added silence.
 pub(crate) fn fill(&mut self,offset:usize,out:&mut[f32])->R<()>{
  use std::io::SeekFrom;
  require(out.len()%2==0,"FX WAV stereo output length")?;
  out.fill(0.);let start=offset.min(self.frames);let n=(out.len()/2).min(self.frames-start)*2;
  if n==0{return Ok(())}
  self.reader.seek(SeekFrom::Start(self.data_offset+start as u64*8)).map_err(|e|e.to_string())?;
  let mut block=[0u8;8192];
  for dst in out[..n].chunks_mut(block.len()/4){let bytes=&mut block[..dst.len()*4];self.reader.read_exact(bytes).map_err(|e|e.to_string())?;for (sample,b) in dst.iter_mut().zip(bytes.chunks_exact(4)){let v=f32::from_le_bytes(b.try_into().unwrap());require(v.is_finite()&&v.abs()<=1.00001,"invalid FX WAV sample")?;*sample=v;}}
  Ok(())
 }
}
pub(crate) fn render_fx_opus(p:&Project,source:&Path,path:&Path,start:i64,duration:i64)->R<usize>{
 let mut pcm=FxExportPcm::open(p,source,start,duration)?;let frames=pcm.frames();opus_audio::encode_file(path,2,frames,|offset,out|pcm.fill(offset,out))?;Ok(frames)
}
#[cfg(test)]mod fx_export_tests{use super::*;
 fn wav(samples:&[f32])->Vec<u8>{let n=(samples.len()/2) as u32;let mut b=Vec::new();b.extend(b"RIFF");b.extend((48+n*8).to_le_bytes());b.extend(b"WAVEfmt ");b.extend(16u32.to_le_bytes());b.extend(3u16.to_le_bytes());b.extend(2u16.to_le_bytes());b.extend(48000u32.to_le_bytes());b.extend(384000u32.to_le_bytes());b.extend(8u16.to_le_bytes());b.extend(32u16.to_le_bytes());b.extend(b"fact");b.extend(4u32.to_le_bytes());b.extend(n.to_le_bytes());b.extend(b"data");b.extend((n*8).to_le_bytes());for x in samples{b.extend(x.to_le_bytes());}b}
 #[test]fn fx_export_exact_pcm_and_padding(){let b=wav(&[0.25,-0.5,0.75,-1.]);let mut pcm=FxExportPcm::from_reader(std::io::Cursor::new(&b),2).unwrap();let mut out=[2.;6];pcm.fill(0,&mut out).unwrap();assert_eq!(out,[0.25,-0.5,0.75,-1.,0.,0.]);pcm.fill(1,&mut out).unwrap();assert_eq!(out,[0.75,-1.,0.,0.,0.,0.]);pcm.fill(2,&mut out).unwrap();assert_eq!(out,[0.;6]);assert!(FxExportPcm::from_reader(std::io::Cursor::new(&b),3).is_err());for i in [0,4,20,22,24,28,32,34,36,44,48,52]{let mut bad=b.clone();bad[i]^=1;assert!(FxExportPcm::from_reader(std::io::Cursor::new(&bad),2).is_err());}assert!(FxExportPcm::from_reader(std::io::Cursor::new(wav(&[f32::NAN,0.])),1).unwrap().fill(0,&mut out).is_err());assert!(FxExportPcm::from_reader(std::io::Cursor::new(wav(&[1.1,0.])),1).unwrap().fill(0,&mut out).is_err());}
 #[test]fn fx_export_rf64_sparse_over_four_gib(){
  let n=536870912usize+3;let size=n as u64*8;let mut b=Vec::new();b.extend(b"RF64");b.extend(u32::MAX.to_le_bytes());b.extend(b"WAVEds64");b.extend(28u32.to_le_bytes());b.extend((size+84).to_le_bytes());b.extend(size.to_le_bytes());b.extend((n as u64).to_le_bytes());b.extend(0u32.to_le_bytes());let old=wav(&[]);b.extend(&old[12..]);b[80..84].copy_from_slice(&(n as u32).to_le_bytes());b[88..92].copy_from_slice(&u32::MAX.to_le_bytes());assert_eq!(b.len(),92);
  let path=std::env::temp_dir().join(format!("avs-fx-rf64-{}.wav",std::process::id()));let mut f=OpenOptions::new().read(true).write(true).create_new(true).open(&path).unwrap();f.write_all(&b).unwrap();f.set_len(size+92).unwrap();f.seek(SeekFrom::Start(size+84)).unwrap();f.write_all(&0.25f32.to_le_bytes()).unwrap();f.write_all(&(-0.125f32).to_le_bytes()).unwrap();let mut pcm=FxExportPcm::from_reader(f,n).unwrap();let mut out=[0.;4];pcm.fill(n-1,&mut out).unwrap();assert_eq!(out,[0.25,-0.125,0.,0.]);pcm.reader.set_len(92).unwrap();assert!(pcm.fill(n-1,&mut out).is_err());drop(pcm);std::fs::remove_file(path).unwrap();
 }
 #[test]fn fx_export_long_sparse_stream_and_truncated_read(){
  let n=48000usize*301;
  let mut b=wav(&[0.125,-0.25]);b[4..8].copy_from_slice(&((48+n*8) as u32).to_le_bytes());b[44..48].copy_from_slice(&(n as u32).to_le_bytes());b[52..56].copy_from_slice(&((n*8) as u32).to_le_bytes());
  let path=std::env::temp_dir().join(format!("avs-fx-long-{}.wav",std::process::id()));
  let mut f=OpenOptions::new().read(true).write(true).create_new(true).open(&path).unwrap();f.write_all(&b).unwrap();f.set_len((56+n*8) as u64).unwrap();
  let mut pcm=FxExportPcm::from_reader(f,n).unwrap();let mut out=[0.;4];pcm.fill(0,&mut out).unwrap();assert_eq!(out,[0.125,-0.25,0.,0.]);pcm.fill(n-1,&mut out).unwrap();assert_eq!(out,[0.;4]);
  pcm.reader.set_len(64).unwrap();assert!(pcm.fill(n-1,&mut out).is_err());drop(pcm);std::fs::remove_file(path).unwrap();
 }
}
/// Opus mix export uses the same timeline range and block mixer as WAV export.
pub fn render_opus(p:&Project,path:&Path,start:i64,duration:i64)->R<usize>{
 p.validate()?;require(!p.read_only&&start>=0&&duration>0&&start.checked_add(duration).is_some_and(|e|e<=MAX_TIME),"invalid Opus export range")?;
 let a=frame_at(start,p.tick_rate);let b=frame_at(start+duration,p.tick_rate);let frames=(b-a) as usize;
 let mut mix=BlockMix::prepare(p,a,b,false)?;require(!mix.clips.is_empty(),"no supported audible audio placements in range")?;
 opus_audio::encode_file(path,2,frames,|offset,out|{mix.fill(a+offset as i64,out);mix.check_io()})?;Ok(frames)
}

#[cfg(test)]mod avi_tests{use super::*;
 #[test]fn avi_embedded_pcm_and_source_offset(){let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");let mut p=Project::default();p.assets.push(Asset{id:"avi".into(),name:"video".into(),kind:"video".into(),path:path.into(),legacy:Value::Null});p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,id:"clip".into(),name:"clip".into(),parent:None,lane:"lane-1".into(),start:0,duration:200,source_in:100,asset:Some("avi".into()),locked:false,visible:true,legacy:Value::Null,transform:visual::Transform::default()});let mut pcm=PcmStream::open(&p,0,200).unwrap();let mut out=[0.;3200*2];assert_eq!(pcm.pull(&mut out).unwrap(),3200);assert_eq!(out[0],1200./32768.);assert_eq!(out[1],-1200./32768.);assert!(out[3200..].iter().all(|&v|v==0.));}
}

#[cfg(test)]mod split_phase_tests{use super::*;#[test]fn fractional_tick_split_keeps_pcm_phase(){for rate in [1000,44100,90000,1000000]{for start in [0,1,123]{for source in [0,7,201]{for delta in [1,2,17,200]{assert_eq!(source_offset(start,source,rate),source_offset(start+delta,source+delta,rate));let t=frame_at(start+delta,rate);assert_eq!(t+source_offset(start,source,rate),t+source_offset(start+delta,source+delta,rate));}}}}assert_eq!(source_offset(1,0,44100),-1);}}

#[cfg(test)] mod lane_loop_pcm_tests {use super::*;
 #[test] fn avi_pcm_repeats_across_pulls_and_seek(){
  let mut p=Project::default();p.lanes[0].loop_enabled=true;
  p.assets.push(Asset{id:"avi".into(),name:"video".into(),kind:"video".into(),path:concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi").into(),legacy:Value::Null});
  p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,id:"clip".into(),name:"clip".into(),parent:None,lane:"lane-1".into(),start:0,duration:50,source_in:100,asset:Some("avi".into()),locked:false,visible:true,legacy:Value::Null,transform:visual::Transform::default()});
  let mut stream=PcmStream::open(&p,0,100).unwrap();let mut a=[0.;4800];let mut b=[0.;4800];
  assert_eq!(stream.pull(&mut a).unwrap(),2400);assert_eq!(stream.pull(&mut b).unwrap(),2400);assert!(a.iter().any(|&x|x!=0.));assert_eq!(a,b);
  let mut seek=PcmStream::open(&p,50,50).unwrap();let mut c=[0.;4800];assert_eq!(seek.pull(&mut c).unwrap(),2400);assert_eq!(a,c);
  p.lanes[0].loop_enabled=false;let mut normal=PcmStream::open(&p,50,50).unwrap();assert_eq!(normal.pull(&mut c).unwrap(),2400);assert!(c.iter().all(|&x|x==0.));
 }
}

#[cfg(test)]mod repeat_preview_tests{use super::*;
 #[test]fn repeat_stream_crosses_boundary_without_reopen_and_keeps_mix(){
  let mut p=Project::default();p.lanes[0].gain=0.1;p.assets.push(Asset{id:"avi".into(),name:"video".into(),kind:"video".into(),path:concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi").into(),legacy:Value::Null});
  p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,id:"clip".into(),name:"clip".into(),parent:None,lane:"lane-1".into(),start:0,duration:100,source_in:0,asset:Some("avi".into()),locked:false,visible:true,legacy:Value::Null,transform:visual::Transform::default()});
  let mut finite=PcmStream::open(&p,0,100).unwrap();let mut reference=vec![0.;9600];assert_eq!(finite.pull(&mut reference[..8192]).unwrap(),4096);assert_eq!(finite.pull(&mut reference[8192..]).unwrap(),704);
  assert!(reference.iter().any(|x|*x!=0.));
  let mut repeating=PcmStream::open_repeat(&p,75,100).unwrap();let mut out=[0.;4096];assert_eq!(repeating.pull(&mut out).unwrap(),2048);assert_eq!(repeating.cursor,848);
  assert_eq!(&out[..2400],&reference[7200..]);assert_eq!(&out[2400..],&reference[..1696]);
  let mut settings:Vec<_>=p.lanes.iter().map(LiveLane::from).collect();settings[0].muted=true;repeating.update_mix(settings).unwrap();
  for _ in 0..8{assert_eq!(repeating.pull(&mut out).unwrap(),2048);}
  assert!(out.iter().all(|&x|x==0.));assert_eq!(repeating.mix.lanes[0].target,[0.,0.]);
  assert!(PcmStream::open_repeat(&p,0,99).is_err());assert!(PcmStream::open_repeat(&p,100,100).is_err());
 }
}

/// Source-local audio inspection and ASR preparation, not a timeline mix.
/// Same supported decoders as the mixer; simple block averaging for 16 kHz ASR.
// Shared ASR-only downmix. Mixing a polarity-inverted singer L+R silently
// deletes the voice, whichever OS produced the normalized stereo stream.
// Require substantial negative correlation *and* cancellation. Never change
// channel choice on every sample or touch the actual project audio.
fn phase_target834(l:f64,r:f64,cross:f64,mixed:f64,previous:f32)->f32{
 let peak=l.max(r);
 if l<=1e-10||r<=1e-10||cross>=-0.85*(l*r).sqrt()||mixed>=0.0625*peak{return 0.;}
 if previous.abs()>=0.75{return previous.signum();}
 if l>=r{1.}else{-1.}
}

pub fn prepare_analysis(source:&str,kind:&str,dest:&Path)->R<Value>{
 let w=if kind=="video"&&video::is_indexed(source){Wave::open_avi(source)?}
 else {require(kind=="audio","analysis supports WAV/Opus and PCM AVI/AVV only")?;let path=Path::new(source);let mut h=[0u8;4];File::open(path).and_then(|mut f|f.read_exact(&mut h)).map_err(|e|e.to_string())?;if &h==b"OggS"{Wave::open_opus(path)?}else{Wave::open_wav(path)?}};
 let frames=usize::try_from(w.byte_len()/(w.channels*(w.bits/8)) as u64).map_err(|_|"analysis frame count")?;let duration=frames as f64/w.rate as f64;require(duration>0.&&duration<=3600.,"audio analysis duration must be 0–3600 seconds")?;
 let count=((frames as u64*16000)/w.rate as u64) as usize;require(count>0,"audio too short")?;
 let size=u32::try_from(count.checked_mul(2).ok_or("analysis PCM size")?).map_err(|_|"analysis PCM size")?;
 let file=OpenOptions::new().write(true).create_new(true).open(dest).map_err(|e|e.to_string())?;
 let result=(||->R<Value>{let mut f=std::io::BufWriter::new(file);
 f.write_all(b"RIFF").and_then(|_|f.write_all(&(36+size).to_le_bytes())).and_then(|_|f.write_all(b"WAVEfmt ")).and_then(|_|f.write_all(&16u32.to_le_bytes())).and_then(|_|f.write_all(&1u16.to_le_bytes())).and_then(|_|f.write_all(&1u16.to_le_bytes())).and_then(|_|f.write_all(&16000u32.to_le_bytes())).and_then(|_|f.write_all(&32000u32.to_le_bytes())).and_then(|_|f.write_all(&2u16.to_le_bytes())).and_then(|_|f.write_all(&16u16.to_le_bytes())).and_then(|_|f.write_all(b"data")).and_then(|_|f.write_all(&size.to_le_bytes())).map_err(|e|e.to_string())?;
 let mut quiet=None;let mut silence=Vec::new();let mut sum=0f64;let mut peak=0f32;let mut block=0usize;let threshold=10f64.powf(-35./10.);
 let mut recovered=0usize;let mut phase=0f32;
 const WINDOW:usize=320;const STEP:f32=1./64.;
 let mut samples=[[0f32;2];WINDOW];
 for first in (0..count).step_by(WINDOW){
  let len=WINDOW.min(count-first);let mut energy=[0f64;4];
  for (j,input) in samples[..len].iter_mut().enumerate(){
   let i=first+j;let a=(i as u64*w.rate as u64/16000) as usize;
   let b=((((i+1) as u64*w.rate as u64/16000) as usize).max(a+1)).min(frames);
   let div=(b-a).max(1) as f32;
   if w.channels==2 {
    let(mut l,mut r)=(0.,0.);
    for n in a..b{l+=w.mix_raw(n,0);r+=w.mix_raw(n,1);}
    let (l,r)=(l/div,r/div);*input=[(l+r)*0.5,(l-r)*0.5];
    let (lf,rf)=(f64::from(l),f64::from(r));let m=f64::from(input[0]);
    energy[0]+=lf*lf;energy[1]+=rf*rf;energy[2]+=lf*rf;energy[3]+=m*m;
   }else{
    // Preserve previous mono and surround reduction order and gain.
    let mut v=0.;for n in a..b{for ch in 0..w.mix_channels(){v+=w.mix_raw(n,ch);}}
    *input=[v/(div*w.mix_channels() as f32),0.];
   }
  }
  let target=if w.channels==2{phase_target834(energy[0],energy[1],energy[2],energy[3],phase)}else{0.};
  if target!=0.{recovered+=1;}
  for (j,&[center,side]) in samples[..len].iter().enumerate(){
   let i=first+j;phase+=(target-phase).clamp(-STEP,STEP);
   let v=(center+side*phase).clamp(-1.,1.);peak=peak.max(v.abs());
   sum+=(v as f64)*(v as f64);block+=1;
   f.write_all(&((v*32767.).round() as i16).to_le_bytes()).map_err(|e|e.to_string())?;
   if block==160||i+1==count{let start=(i+1-block) as f64/16000.;if sum/block as f64<=threshold{if quiet.is_none(){quiet=Some(start);}}else if let Some(q)=quiet.take(){if start-q>=0.5{silence.push(json!({"start":q,"end":start}));}}sum=0.;block=0;}
  }
 }

 if let Some(q)=quiet{let end=count as f64/16000.;if end-q>=0.5{silence.push(json!({"start":q,"end":end}));}}
 w.check_io()?;require(silence.len()<=7200,"too many silence regions")?;f.flush().map_err(|e|e.to_string())?;
 Ok(json!({"duration":duration,"silence":silence,"peak":peak,"phase_recovered_windows":recovered}))})();
 if result.is_err(){let _=std::fs::remove_file(dest);}result
}
#[cfg(test)] mod media_analysis_tests {use super::*;
 #[test] fn silent_pcm_source_to_16k_mono(){let dir=std::env::temp_dir().join(format!("avs-analysis-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();let source=dir.join("source.wav");let dest=dir.join("asr.wav");let mut bytes=Vec::new();bytes.extend_from_slice(b"RIFF");bytes.extend_from_slice(&16036u32.to_le_bytes());bytes.extend_from_slice(b"WAVEfmt ");bytes.extend_from_slice(&16u32.to_le_bytes());bytes.extend_from_slice(&1u16.to_le_bytes());bytes.extend_from_slice(&1u16.to_le_bytes());bytes.extend_from_slice(&8000u32.to_le_bytes());bytes.extend_from_slice(&16000u32.to_le_bytes());bytes.extend_from_slice(&2u16.to_le_bytes());bytes.extend_from_slice(&16u16.to_le_bytes());bytes.extend_from_slice(b"data");bytes.extend_from_slice(&16000u32.to_le_bytes());bytes.resize(16044,0);std::fs::write(&source,bytes).unwrap();let v=prepare_analysis(source.to_str().unwrap(),"audio",&dest).unwrap();assert_eq!(v["duration"].as_f64(),Some(1.));assert_eq!(v["silence"][0]["end"].as_f64(),Some(1.));let out=Wave::parse(&std::fs::read(dest).unwrap()).unwrap();assert_eq!((out.rate,out.channels,out.pcm.len()),(16000,1,32000));std::fs::remove_dir_all(dir).unwrap();}
}

#[cfg(test)]mod daw_bus_mix_tests{use super::*;
 fn impulse_mix()->BlockMix{
  let mut p=Project::default();p.daw_bus.groups.push(daw_bus::Group{gain:0.5,output:0,fx:None});p.daw_bus.returns.push(daw_bus::Return{gain:0.8,a:10,b:20,output:0,fx:None});p.daw_bus.routes.insert("lane-1".into(),daw_bus::LaneRoute{output:1,sends:vec![0.5]});p.validate().unwrap();
  let mut m=BlockMix::prepare(&p,0,2000,true).unwrap();let mut bytes=Vec::new();bytes.extend(0.4f32.to_le_bytes());bytes.extend((-0.2f32).to_le_bytes());m.cache.insert("test".into(),Wave{pcm:bytes,paged:None,channels:2,bits:32,format:3,rate:audio::RATE,layout:0,padding_bits:0,downmix:[[0.;2];8],resampler:None});m.clips.push(Clip{asset:"test".into(),from:0,to:1,origin:0,source:0,lane:0,repeat:None,fade:(1.,0.,0.),speed:(1.,1.),pitch:None});m
 }
 #[test]fn dry_and_wet_impulse_with_block_split(){let mut whole=vec![0.;4000];impulse_mix().fill(0,&mut whole);assert!((whole[0]-0.2).abs()<1e-6);assert!((whole[960]-0.072).abs()<1e-6);assert!((whole[1920]-0.048).abs()<1e-6);assert!((whole[961]+0.036).abs()<1e-6);let mut split=vec![0.;4000];let mut mixer=impulse_mix();for (i,block) in split.chunks_mut(254).enumerate(){mixer.fill((i*127) as i64,block);}assert_eq!(split,whole);}
 #[test]fn lane_insert_before_dry_and_send(){let mut m=impulse_mix();m.lanes[0].fx=daw_lane_fx::Insert::new(daw_lane_fx::Settings{reverb:1.,..Default::default()});let mut out=vec![0.;8000];m.fill(0,&mut out);assert!((out[0]-0.2*0.78).abs()<1e-6);assert!((out[960]-0.072*0.78).abs()<1e-6);assert!((out[1427*2]-0.4*0.35*0.5).abs()<1e-6);assert!((out[(1427+480)*2]-0.4*0.35*0.5*0.8*0.45).abs()<1e-6);}

 #[test]fn external_lane_transaction_and_routing(){
  let mut m=impulse_mix();let mut second=m.lanes[0].settings.clone();second.id="lane-2".into();second.gain=1.;
  m.lanes.push(LaneMix{settings:second,current:[1.;2],target:[1.;2],remaining:0,peak:[0.;2],unsupported:false,route:daw_bus::Settings::default().resolve("lane-2"),fx:None});
  m.clips.push(Clip{asset:"test".into(),from:0,to:1,origin:0,source:0,lane:1,repeat:None,fade:(1.,0.,0.),speed:(1.,1.),pitch:None});
  let mut stream=PcmStream{repeat_floor:0,mix:m,cursor:0,end:1000,repeat:false,pending_lane:None,staged_lanes:Vec::new()};let mut dry=[0.;512];
  assert!(stream.prepare_lane("missing",&mut dry).is_err());assert_eq!(stream.prepare_lane("lane-1",&mut dry).unwrap(),256);assert_eq!(dry[..2],[0.4,-0.2]);
  assert!(stream.pull(&mut [0.;512]).is_err());assert!(stream.prepare_lane("lane-1",&mut [0.;512]).is_err());assert!(stream.update_mix(vec![]).is_err());
  let mut out=[0.;512];assert!(stream.finish_lane(&[0.;2],&mut out).is_err());let mut wet=dry.map(|v|v*0.5);wet[0]=f32::NAN;assert!(stream.finish_lane(&wet,&mut out).is_err());wet[0]=0.2;
  assert_eq!(stream.finish_lane(&wet,&mut out).unwrap(),256);assert!((out[0]-0.5).abs()<1e-6);assert!((out[1]+0.25).abs()<1e-6);assert!(stream.finish_lane(&wet,&mut out).is_err());
  assert_eq!(stream.prepare_lane("lane-1",&mut dry).unwrap(),256);assert_eq!(stream.finish_lane(&dry,&mut out).unwrap(),256);assert!((out[(480-256)*2]-0.036).abs()<1e-6);
  let mut last=[0.;1024];assert_eq!(stream.prepare_lane("lane-1",&mut last).unwrap(),488);let mut last_out=[0.;976];assert_eq!(stream.finish_lane(&last[..976],&mut last_out).unwrap(),488);assert_eq!(stream.prepare_lane("lane-1",&mut last).unwrap(),0);
 }
 #[test] fn external_multiple_lanes_single_route(){
  let mut m=impulse_mix();let mut second=m.lanes[0].settings.clone();second.id="lane-2".into();
  m.lanes.push(LaneMix{settings:second,current:[1.;2],target:[1.;2],remaining:0,peak:[0.;2],unsupported:false,route:daw_bus::Settings::default().resolve("lane-2"),fx:None});
  m.clips.push(Clip{asset:"test".into(),from:0,to:1,origin:0,source:0,lane:1,repeat:None,fade:(1.,0.,0.),speed:(1.,1.),pitch:None});
  let mut stream=PcmStream{repeat_floor:0,mix:m,cursor:0,end:1000,repeat:false,pending_lane:None,staged_lanes:Vec::new()};
  let first=stream.mix.lanes[0].settings.id.clone();let second=stream.mix.lanes[1].settings.id.clone();
  let mut dry=[0.;512];let mut out=[0.;512];
  assert_eq!(stream.prepare_lane(&first,&mut dry).unwrap(),256);
  let wet=dry.map(|v|v*0.5);assert_eq!(stream.stage_lane(&wet).unwrap(),256);
  assert_eq!(stream.cursor,0);assert!(stream.pull(&mut out).is_err());assert!(stream.prepare_lane(&first,&mut dry).is_err());
  assert!(stream.prepare_lane(&second,&mut dry[..256]).is_err());
  assert_eq!(stream.prepare_lane(&second,&mut dry).unwrap(),256);
  assert_eq!(stream.finish_lane(&dry.map(|v|v*0.),&mut out).unwrap(),256);
  assert_eq!(stream.cursor,256);assert!(stream.staged_lanes.is_empty());assert!((out[0]-0.1).abs()<1e-6);assert!((out[1]+0.05).abs()<1e-6);
 }
 #[test]fn bus_graph_external_identity_matches_normal(){
  let make=||{let mut m=impulse_mix();let mut p=Project::default();p.daw_bus.groups.push(daw_bus::Group{gain:0.5,output:0,fx:Some(daw_lane_fx::Settings{reverb:1.,..Default::default()})});p.daw_bus.returns.push(daw_bus::Return{gain:0.8,a:10,b:20,output:0,fx:None});p.daw_bus.routes.insert("lane-1".into(),daw_bus::LaneRoute{output:1,sends:vec![0.5]});p.validate().unwrap();m.delay=None;m.bus_graph=daw_bus::Graph::new(&p,MAX_PULL_FRAMES);PcmStream{repeat_floor:0,mix:m,cursor:0,end:2000,repeat:false,pending_lane:None,staged_lanes:Vec::new()}};
  let mut normal=make();let mut external=make();let mut expected=[0.;4000];let mut actual=[0.;4000];normal.pull(&mut expected).unwrap();for block in actual.chunks_mut(512){let mut dry=vec![0.;block.len()];external.prepare_lane("lane-1",&mut dry).unwrap();external.finish_lane(&dry,block).unwrap();}assert_eq!(expected,actual);assert!((actual[0]-0.4*0.78*0.5).abs()<1e-6);assert!((actual[1427*2]-0.4*0.35*0.5).abs()<1e-6);
 }
 #[test]fn staged_bus_parent_receives_wet_and_cursor_commits_once(){
  let mut m=impulse_mix();let mut p=Project::default();
  p.daw_bus.groups=vec![daw_bus::Group{gain:0.5,output:2,fx:None},daw_bus::Group{gain:0.25,output:0,fx:None}];
  p.daw_bus.returns=vec![daw_bus::Return{gain:0.8,a:10,b:20,output:1,fx:None}];
  p.daw_bus.routes.insert("lane-1".into(),daw_bus::LaneRoute{output:1,sends:vec![0.5]});p.validate().unwrap();m.bus_settings=p.daw_bus;
  let mut stream=PcmStream{repeat_floor:0,mix:m,cursor:0,end:1000,repeat:false,pending_lane:None,staged_lanes:Vec::new()};
  let mut rendered=Vec::new();
  for frames in [256,256,256,232]{
   let cursor=stream.cursor;let mut lane=vec![0.;frames*2];assert_eq!(stream.prepare_lane("lane-1",&mut lane).unwrap(),frames);stream.stage_lane(&lane).unwrap();assert_eq!(stream.begin_bus_block(256).unwrap(),frames);let mut pcm=vec![0.;frames*2];
   assert!(stream.pull(&mut pcm).is_err());assert!(stream.update_mix(vec![]).is_err());assert!(stream.finish_bus_block(&mut pcm).is_err());
   assert_eq!(stream.prepare_bus_stage(&mut pcm).unwrap(),1);assert!(stream.prepare_bus_stage(&mut pcm).is_err());assert!(stream.commit_bus_stage(33,&pcm).is_err());
   let original=pcm[0];pcm[0]=f32::NAN;assert!(stream.commit_bus_stage(1,&pcm).is_err());pcm[0]=original;
   for v in &mut pcm{*v*=0.5;}stream.commit_bus_stage(1,&pcm).unwrap();assert!(stream.commit_bus_stage(1,&pcm).is_err());
   assert_eq!(stream.prepare_bus_stage(&mut pcm).unwrap(),33);for v in &mut pcm{*v*=0.5;}stream.commit_bus_stage(33,&pcm).unwrap();
   assert_eq!(stream.prepare_bus_stage(&mut pcm).unwrap(),34);for v in &mut pcm{*v*=0.25;}stream.commit_bus_stage(34,&pcm).unwrap();
   assert_eq!(stream.prepare_bus_stage(&mut pcm).unwrap(),0);assert_eq!(stream.cursor,cursor);assert_eq!(stream.finish_bus_block(&mut pcm).unwrap(),frames);assert_eq!(stream.cursor,cursor+frames as i64);rendered.extend(pcm);
  }
  assert_eq!(stream.begin_bus_block(256).unwrap(),0);assert!((rendered[0]-0.4*0.5*0.5*0.25*0.25).abs()<1e-6);assert!((rendered[960]-0.4*0.5*0.45*0.5*0.8*0.5*0.5*0.25*0.25).abs()<1e-6);
  let mut ordinary=PcmStream{repeat_floor:0,mix:impulse_mix(),cursor:0,end:1000,repeat:false,pending_lane:None,staged_lanes:Vec::new()};ordinary.pull(&mut [0.;2]).unwrap();assert!(ordinary.begin_bus_block(256).is_err());
 }
 #[test]fn external_identity_matches_normal_dsp(){
  let make=||{let mut m=impulse_mix();m.lanes[0].fx=daw_lane_fx::Insert::new(daw_lane_fx::Settings{reverb:1.,..Default::default()});PcmStream{repeat_floor:0,mix:m,cursor:0,end:2000,repeat:false,pending_lane:None,staged_lanes:Vec::new()}};
  let mut normal=make();let mut external=make();let mut expected=[0.;4000];let mut actual=[0.;4000];normal.pull(&mut expected).unwrap();
  for block in actual.chunks_mut(512){let mut dry=vec![0.;block.len()];external.prepare_lane("lane-1",&mut dry).unwrap();external.finish_lane(&dry,block).unwrap();}assert_eq!(expected,actual);
 }

}

#[cfg(test)]mod pitch_tests{use super::*;
 #[test]fn source_pitch_roundtrip_and_hash(){
  let dir=std::env::temp_dir().join(format!("avs-pitch-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();
  let source=Path::new(concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/tone4801.opus"));let wav=dir.join("input.wav");let out=dir.join("output.opus");
  let info=prepare_pitch(source,&wav).unwrap();let frames=info["frames"].as_u64().unwrap() as usize;let hash=info["source_sha256"].as_str().unwrap();assert_eq!(convert_opus(&wav,&out).unwrap(),frames);assert_eq!(validate_pitch_replacement(source,&out,hash).unwrap(),frames as i64);assert!(validate_pitch_replacement(source,&out,&"0".repeat(64)).is_err());
  let mut e=Engine::default();let path=source.to_str().unwrap().to_string();let duration=media_duration(source,e.project.tick_rate).unwrap();e.project.assets.push(Asset{id:"pitch-original".into(),name:"Voice".into(),kind:"audio".into(),path,legacy:Value::Null});
  for i in 0..2 {e.project.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:format!("voice-{i}"),name:"Voice".into(),parent:None,lane:"lane-1".into(),start:i*duration,duration,source_in:0,asset:Some("pitch-original".into()),locked:false,visible:true,legacy:Value::Null});}
  e.selection=vec!["voice-0".into()];let original=e.project.clone();let rev=e.revision;
  e.run(Command::ReplaceDawPitch{id:"voice-0".into(),path:out.to_str().unwrap().into(),source_sha256:hash.into(),expected_revision:rev}).unwrap();assert_eq!(e.project.nodes[1],original.nodes[1]);assert_ne!(e.project.nodes[0].asset,original.nodes[0].asset);assert_eq!(e.project.nodes[0].duration,duration);e.run(Command::Undo).unwrap();assert_eq!(e.project.nodes,original.nodes);assert_eq!(e.project.assets,original.assets);std::fs::remove_dir_all(dir).unwrap();
 }
}
#[cfg(test)]mod stretch_tests{use super::*;
 #[test]fn stretch_opus_and_atomic_placement(){
  let dir=std::env::temp_dir().join(format!("avs-warp-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();
  let source=Path::new(concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/tone4801.opus"));let output=dir.join("warp.opus");let info=inspect_stretch(source).unwrap();let n=info["frames"].as_u64().unwrap() as usize;let hash=info["source_sha256"].as_str().unwrap();assert_eq!(info["peaks"].as_array().unwrap().len(),160);
  let frames=n*3/4;let map=daw_stretch::Warp{source_anchor:n/2,output_anchor:frames/2,output_frames:frames};render_stretch(source,&output,hash,map,true).unwrap();validate_stretch(source,&output,hash,frames).unwrap();assert!(validate_stretch(source,&output,hash,frames+1).is_err());assert!(validate_stretch(source,&output,&"0".repeat(64),frames).is_err());
  let mut e=Engine::default();let duration=media_duration(source,e.project.tick_rate).unwrap();e.project.assets.push(Asset{id:"warp-original".into(),name:"Voice".into(),kind:"audio".into(),path:source.to_str().unwrap().into(),legacy:Value::Null});
  for i in 0..2{e.project.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:format!("warp-{i}"),name:"Voice".into(),parent:None,lane:"lane-1".into(),start:i*duration,duration,source_in:0,asset:Some("warp-original".into()),locked:false,visible:true,legacy:Value::Null});}
  e.selection=vec!["warp-0".into()];let original=e.project.clone();let rev=e.revision;let path=output.to_str().unwrap().to_owned();
  e.run(Command::ReplaceDawStretch{id:"warp-0".into(),path,source_sha256:hash.into(),output_frames:frames,expected_revision:rev}).unwrap();assert_eq!(e.project.nodes[1],original.nodes[1]);assert_eq!(e.project.nodes[0].duration,media_duration(&output,e.project.tick_rate).unwrap());assert_ne!(e.project.nodes[0].asset,original.nodes[0].asset);e.run(Command::Undo).unwrap();assert_eq!(e.project.nodes,original.nodes);assert_eq!(e.project.assets,original.assets);std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]mod paged_import_tests{use super::*;
 #[test]fn sparse_rf64_over_four_gib(){let path=std::env::temp_dir().join(format!("avs-rf64-{}.wav",std::process::id()));let n=4u64*1024*1024*1024+65536;let mut f=OpenOptions::new().write(true).create_new(true).open(&path).unwrap();let mut h=Vec::new();h.extend(b"RF64");h.extend(u32::MAX.to_le_bytes());h.extend(b"WAVEds64");h.extend(28u32.to_le_bytes());h.extend((n+72).to_le_bytes());h.extend(n.to_le_bytes());h.extend((n/4).to_le_bytes());h.extend(0u32.to_le_bytes());h.extend(b"fmt ");h.extend(16u32.to_le_bytes());h.extend(1u16.to_le_bytes());h.extend(2u16.to_le_bytes());h.extend(48000u32.to_le_bytes());h.extend(192000u32.to_le_bytes());h.extend(4u16.to_le_bytes());h.extend(16u16.to_le_bytes());h.extend(b"data");h.extend(u32::MAX.to_le_bytes());assert_eq!(h.len(),80);f.write_all(&h).unwrap();f.set_len(n+80).unwrap();f.seek(SeekFrom::Start(n+76)).unwrap();f.write_all(&[0,64,0,192]).unwrap();drop(f);let w=Wave::open_wav(&path).unwrap();assert_eq!(w.byte_len(),n);assert!(w.pcm.is_empty());assert_eq!(w.sample((n/4-1) as usize,0),0.5);assert_eq!(w.sample((n/4-1) as usize,1),-0.5);assert_eq!(w.sample(0,0),0.);w.check_io().unwrap();drop(w);std::fs::remove_file(path).unwrap();}
}

/// Native mobile image decoder handoff. A temporary sequence of length-prefixed
/// full-size JPEGs is muxed with optional paged PCM, on the same clock as AVI.
pub(crate) fn mux_mobile_video(source:&Path,audio_path:Option<&Path>,dest:&Path)->R<usize>{
 use std::io::{BufReader,BufWriter};
 let mut input=BufReader::new(File::open(source).map_err(|e|e.to_string())?);let mut h=[0u8;32];input.read_exact(&mut h).map_err(|e|e.to_string())?;
 if &h[..8]==b"AVSJ242\0"{drop(input);return mux_vfr_cache(source,audio_path,dest)}
 require(&h[..8]==b"AVSJ238\0","invalid native video handoff")?;
 let field=|i:usize|u32::from_le_bytes(h[i..i+4].try_into().unwrap());let (w,height,fps,scale,count,has_audio)=(field(8),field(12),field(16),field(20),field(24),field(28));
 require(has_audio<=1&&(has_audio==1)==audio_path.is_some(),"native video audio handoff mismatch")?;
 let audio=audio_path.map(Wave::open_wav).transpose()?;
 let file=OpenOptions::new().write(true).create_new(true).open(dest).map_err(|e|e.to_string())?;
 let result=(||->R<usize>{let mut avi=crate::avi::Avi::rational(BufWriter::new(file),w,height,fps,scale,count).map_err(|e|e.to_string())?;let mut at=0usize;let mut rng=0x8a7f31cd;let mut jpeg=Vec::new();let mut pcm=Vec::new();
  for _ in 0..count{let mut size=[0u8;4];input.read_exact(&mut size).map_err(|e|e.to_string())?;let n=u32::from_le_bytes(size) as usize;require((4..=128*1024*1024).contains(&n),"invalid native JPEG packet")?;jpeg.resize(n,0);input.read_exact(&mut jpeg).map_err(|e|e.to_string())?;
   let frames=avi.pcm_frames();pcm.clear();for i in 0..frames{for ch in 0..2{let v=audio.as_ref().map_or(0.,|a|a.sample(at+i,ch));pcm.extend_from_slice(&quantize(v,&mut rng).to_le_bytes());}}if let Some(a)=&audio{a.check_io()?;}
   avi.frame(&jpeg,&pcm).map_err(|e|e.to_string())?;at+=frames;
  }let mut extra=[0];require(input.read(&mut extra).map_err(|e|e.to_string())?==0,"trailing native video packets")?;let writer=avi.finish().map_err(|e|e.to_string())?;writer.get_ref().sync_all().map_err(|e|e.to_string())?;Ok(count as usize)})();
 if result.is_err(){let _=std::fs::remove_file(dest);}result
}

#[cfg(test)]mod mobile_mux238_tests{use super::*;
 #[test]fn rational_native_frame_handoff(){
  let root=std::env::temp_dir().join(format!("avs-mux238-{}-{:?}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&root).unwrap();
  let fixture=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");let v=video::AviSource::open(fixture).unwrap();let spool=root.join("frames");let dest=root.join("video.avi");
  let mut f=File::create(&spool).unwrap();f.write_all(b"AVSJ238\0").unwrap();for n in [v.width,v.height,24000,1001,5,0]{f.write_all(&n.to_le_bytes()).unwrap();}for i in 0..5{let j=v.jpeg(fixture,i).unwrap();f.write_all(&(j.len() as u32).to_le_bytes()).unwrap();f.write_all(&j).unwrap();}drop(f);
  assert_eq!(mux_mobile_video(&spool,None,&dest).unwrap(),5);let a=video::AviSource::open(dest.to_str().unwrap()).unwrap();assert_eq!((a.fps,a.scale,a.frame_count(),a.pcm_len()),(24000,1001,5,5*2002*4));assert_eq!(a.jpeg(dest.to_str().unwrap(),4).unwrap(),v.jpeg(fixture,4).unwrap());assert!(a.pcm(dest.to_str().unwrap(),50000).unwrap().iter().all(|&b|b==0));
  std::fs::remove_dir_all(root).unwrap();
 }
}

#[cfg(test)]mod opus_paged240_tests{use super::*;
 #[test]fn paged_opus_matches_old_decoder_without_disk_cache(){
  let path=Path::new(concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/tone4801.opus"));let (old,ch)=opus_audio::decode(&std::fs::read(path).unwrap(),65536).unwrap();let w=Wave::open_opus(path).unwrap();assert_eq!(w.channels,ch);assert_eq!(w.byte_len(),old.len() as u64);assert!(w.pcm.is_empty());
  assert!(matches!(&w.paged.as_ref().unwrap().borrow().location,PcmLocation::Opus(_)));for i in (0..old.len()/4).rev(){let x=f32::from_le_bytes(old[i*4..i*4+4].try_into().unwrap());assert_eq!(w.raw(i/ch,i%ch),x.clamp(-16.,16.));}w.check_io().unwrap();drop(w);
 }
}

// Preserve frame PTS rather than remuxing to a uniform AVI clock. Reuse the
// paged WAV resampler/quantizer and store a single PCM span after the frames.
fn mux_vfr_cache(source:&Path,audio_path:Option<&Path>,dest:&Path)->R<usize>{
 use std::io::BufWriter;
 let mut input=File::open(source).map_err(|e|e.to_string())?;
 let (v,end,has_audio)=video::scan_vfr(&mut input,true)?;
 require(has_audio==audio_path.is_some(),"AVV audio handoff mismatch")?;
 let audio=audio_path.map(Wave::open_wav).transpose()?;
 let file=OpenOptions::new().write(true).create_new(true).open(dest).map_err(|e|e.to_string())?;
 let result=(||->R<usize>{let mut out=BufWriter::new(file);input.seek(SeekFrom::Start(0)).map_err(|e|e.to_string())?;
  require(std::io::copy(&mut (&mut input).take(end),&mut out).map_err(|e|e.to_string())?==end,"short AVV frame spool")?;
  if let Some(a)=audio{let frames=video::vfr_pcm_bytes(v.exact_duration_us().ok_or("AVV duration")?)?/4;let frames=usize::try_from(frames).map_err(|_|"AVV sample count")?;let mut rng=0x8a7f31cd;let mut pcm=Vec::with_capacity(16384);
   for start in (0..frames).step_by(4096){pcm.clear();for i in start..(start+4096).min(frames){for ch in 0..2{pcm.extend_from_slice(&quantize(a.sample(i,ch),&mut rng).to_le_bytes());}}a.check_io()?;out.write_all(&pcm).map_err(|e|e.to_string())?;}
  }
  out.flush().map_err(|e|e.to_string())?;out.get_ref().sync_all().map_err(|e|e.to_string())?;Ok(v.frame_count())})();
 if result.is_err(){let _=std::fs::remove_file(dest);}result
}

// Apple native index spool: exactly 40 header bytes followed by u64 PTS.
// Reuse the existing AVD header and paged PCM writer; no decoded image data.
pub(crate) fn mux_direct_video(source:&Path,audio_path:Option<&Path>,original:&Path,dest:&Path)->R<usize>{
 use std::io::{BufReader,BufWriter};
 let mut input=BufReader::new(File::open(source).map_err(|e|e.to_string())?);let mut h=[0u8;40];input.read_exact(&mut h).map_err(|e|e.to_string())?;
 let backend=match &h[..8]{b"AVSI245\0"=>1u32,b"AVSI246\0"=>2u32,_=>return Err("native direct index magic".into())};
 let field=|i:usize|u32::from_le_bytes(h[i..i+4].try_into().unwrap());let(w,height,fps,scale,count,has)=(field(8),field(12),field(16),field(20),field(24),field(28));let duration=u64::from_le_bytes(h[32..40].try_into().unwrap());
 require(w>0&&height>0&&u64::from(w)*u64::from(height)<=33554432&&fps>0&&scale>0&&count>0&&has<=1&&(has==1)==audio_path.is_some()&&duration>0&&duration<=3_600_000_000_000,"native direct index header")?;
 require(input.get_ref().metadata().map_err(|e|e.to_string())?.len()==40+u64::from(count)*8,"native direct index length")?;
 let path=original.to_str().ok_or("direct path UTF8")?.as_bytes();require(original.is_absolute()&&!path.is_empty()&&path.len()<=32768,"direct original path")?;
 let stamp=std::fs::metadata(original).map_err(|e|e.to_string())?;require(stamp.is_file()&&stamp.len()>0,"direct original missing")?;
 let millis=u64::try_from(stamp.modified().map_err(|e|e.to_string())?.duration_since(std::time::UNIX_EPOCH).map_err(|e|e.to_string())?.as_millis()).map_err(|_|"direct mtime")?;
 let audio=audio_path.map(Wave::open_wav).transpose()?;
 let file=OpenOptions::new().write(true).create_new(true).open(dest).map_err(|e|e.to_string())?;
 let result=(||->R<usize>{let mut out=BufWriter::new(file);let mut header=[0u8;64];header[..8].copy_from_slice(b"AVSD244\0");header[8..40].copy_from_slice(&h[8..40]);header[40..48].copy_from_slice(&stamp.len().to_le_bytes());header[48..56].copy_from_slice(&millis.to_le_bytes());header[56..60].copy_from_slice(&(path.len() as u32).to_le_bytes());header[60..64].copy_from_slice(&backend.to_le_bytes());
  out.write_all(&header).and_then(|_|out.write_all(path)).map_err(|e|e.to_string())?;
  let mut last=0;for _ in 0..count{let mut b=[0u8;8];input.read_exact(&mut b).map_err(|e|e.to_string())?;let t=u64::from_le_bytes(b);require(t>=last&&t<duration,"native direct PTS order")?;last=t;out.write_all(&b).map_err(|e|e.to_string())?;}
  if let Some(a)=audio{let frames=usize::try_from(video::vfr_pcm_bytes(duration)?/4).map_err(|_|"direct PCM sample count")?;let mut rng=0x8a7f31cd;let mut pcm=Vec::with_capacity(16384);
   for start in (0..frames).step_by(4096){pcm.clear();for i in start..(start+4096).min(frames){for ch in 0..2{pcm.extend_from_slice(&quantize(a.sample(i,ch),&mut rng).to_le_bytes());}}a.check_io()?;out.write_all(&pcm).map_err(|e|e.to_string())?;}}
  out.flush().map_err(|e|e.to_string())?;out.get_ref().sync_all().map_err(|e|e.to_string())?;let after=std::fs::metadata(original).map_err(|e|e.to_string())?;require(after.len()==stamp.len()&&after.modified().ok()==stamp.modified().ok(),"direct original changed")?;Ok(count as usize)})();
 if result.is_err(){let _=std::fs::remove_file(dest);}result
}

#[cfg(test)]mod direct245_tests{use super::*;
 #[test]fn native_index_descriptor_and_corruption(){
  let root=std::env::temp_dir().join(format!("avs-direct245-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&root).unwrap();
  let original=root.join("original.avi");std::fs::copy(concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi"),&original).unwrap();
  let spool=root.join("index");let dest=root.join("playable.avd");let mut bytes=Vec::from(&b"AVSI245\0"[..]);for n in [32u32,24,25,1,3,0]{bytes.extend(n.to_le_bytes());}bytes.extend(200000u64.to_le_bytes());for t in [0u64,40000,123456]{bytes.extend(t.to_le_bytes());}std::fs::write(&spool,&bytes).unwrap();
  assert_eq!(mux_direct_video(&spool,None,&original,&dest).unwrap(),3);let v=video::AviSource::open(dest.to_str().unwrap()).unwrap();assert_eq!(v.metadata()["direct_backend"],json!(1));assert_eq!(v.frame_index([123455,1000000]).unwrap(),1);assert_eq!(v.frame_index([123456,1000000]).unwrap(),2);assert_eq!(v.pcm_len(),0);
  drop(v);std::fs::remove_file(&dest).unwrap();bytes[..8].copy_from_slice(b"AVSI246\0");std::fs::write(&spool,&bytes).unwrap();assert_eq!(mux_direct_video(&spool,None,&original,&dest).unwrap(),3);let v=video::AviSource::open(dest.to_str().unwrap()).unwrap();assert_eq!(v.metadata()["direct_backend"],json!(2));drop(v);std::fs::remove_file(&dest).unwrap();bytes[56..64].copy_from_slice(&1u64.to_le_bytes());std::fs::write(&spool,&bytes).unwrap();assert!(mux_direct_video(&spool,None,&original,&dest).is_err());assert!(!dest.exists());std::fs::remove_dir_all(root).unwrap();
 }
}

#[cfg(test)]mod surround249_tests{use super::*;
 fn fixture(mask:u32,channels:u16,bits:u16,valid:u16,pcm:&[u8])->Vec<u8>{
  let mut b=Vec::new();b.extend(b"RIFF");b.extend((60u32+pcm.len() as u32+(pcm.len()%2) as u32).to_le_bytes());b.extend(b"WAVEfmt ");b.extend(40u32.to_le_bytes());
  b.extend(0xfffeu16.to_le_bytes());b.extend(channels.to_le_bytes());b.extend(48000u32.to_le_bytes());b.extend((48000*u32::from(channels)*u32::from(bits/8)).to_le_bytes());b.extend((channels*(bits/8)).to_le_bytes());b.extend(bits.to_le_bytes());b.extend(22u16.to_le_bytes());b.extend(valid.to_le_bytes());b.extend(mask.to_le_bytes());b.extend(1u16.to_le_bytes());b.extend([0,0,0,0,0x10,0,0x80,0,0,0xaa,0,0x38,0x9b,0x71]);b.extend(b"data");b.extend((pcm.len() as u32).to_le_bytes());b.extend(pcm);if pcm.len()%2!=0{b.push(0)}b
 }
 #[test]fn direct_surround_impulses_and_layout(){for (mask,ch) in [(0x7,3),(0xb,3),(0x33,4),(0x107,4),(0x37,5),(0x607,5),(0x3f,6),(0x60f,6),(0x70f,7),(0x63f,8)]{
  let mut bytes=Vec::new();for i in 0..ch{for j in 0..ch{bytes.extend((if i==j{16384i16}else{0}).to_le_bytes());}}
  let w=Wave::parse(&fixture(mask,ch,16,16,&bytes)).unwrap();assert_eq!(w.channels,ch as usize);assert_eq!(w.mix_channels(),2);let m=downmix_matrix(mask);
  for i in 0..ch as usize{for side in 0..2{assert!((w.sample(i,side)-m[i][side]*0.5).abs()<1e-6);}}
  assert!((m.iter().map(|v|v[0]).sum::<f32>()-1.).abs()<1e-6);assert!((m.iter().map(|v|v[1]).sum::<f32>()-1.).abs()<1e-6);
 }assert!(Wave::parse(&fixture(0,6,16,16,&[0;12])).is_err());assert!(Wave::parse(&fixture(0x3f,8,16,16,&[0;16])).is_err());}
 #[test]fn valid_bits_and_paged_parity(){
  let mut pcm=Vec::new();for i in 0..17000{for c in 0..6{let value=if (i+c)%2==0{0x400000ffu32}else{0xc00000ff};pcm.extend(value.to_le_bytes());}}
  let bytes=fixture(0x3f,6,32,24,&pcm);let mem=Wave::parse(&bytes).unwrap();assert_eq!(mem.raw(0,0),0.5);assert_eq!(mem.raw(0,1),-0.5);
  let path=std::env::temp_dir().join(format!("avs-surround249-{}-{}.wav",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::write(&path,&bytes).unwrap();let paged=Wave::open_wav(&path).unwrap();
  for i in [0,2730,2731,8191,8192,16999,0,17000]{for side in 0..2{assert_eq!(mem.sample(i,side),paged.sample(i,side));}}paged.check_io().unwrap();let(d,meta)=media_info(&path,1000).unwrap();assert_eq!(d,355);assert_eq!(meta["audio_source_channels"],6);assert_eq!(meta["audio_valid_bits"],24);drop(paged);std::fs::remove_file(path).unwrap();
 }
}

#[cfg(test)]mod media_final250_tests{use super::*;
 #[test]fn changed_source_rejected_even_when_current_pcm_page_cached(){
  let dir=std::env::temp_dir().join(format!("avs-media250-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();
  for (name,fixture) in [("tone.opus",include_bytes!("../../../Tests/tone4801.opus").as_slice()),("movie.avi",include_bytes!("../../../Tests/avi-profile.avi").as_slice())]{
   let path=dir.join(name);std::fs::write(&path,fixture).unwrap();let w=if name.ends_with("opus"){Wave::open_opus(&path).unwrap()}else{Wave::open_avi(path.to_str().unwrap()).unwrap()};assert!(w.byte_len()>0);let _=w.raw(0,0);w.check_io().unwrap();
   // Change length instead of relying on filesystem timestamp granularity.
   OpenOptions::new().append(true).open(&path).unwrap().write_all(&[0]).unwrap();assert!(w.check_io().is_err());drop(w);std::fs::remove_file(path).unwrap();
  }
  std::fs::remove_dir_all(dir).unwrap();
 }
}
#[cfg(test)]mod live_pcm341_tests{
 use super::*;
 #[test]fn capture_pcm_uses_existing_lane_and_offline_is_silent(){
  let id="34100000000000000000000000000001";let mut p=Project::default();media_source::add_capture(&mut p,"Screen".into(),id.into(),0).unwrap();
  let token=live_capture::open(id).unwrap();let packet:Vec<u8>=(0..960).flat_map(|_|[0u8,64,0,224]).collect();live_capture::push_pcm(id,token,1,&packet).unwrap();
  let mut stream=PcmStream::open(&p,0,1000).unwrap();let mut out=[0.;1920];assert_eq!(stream.pull(&mut out).unwrap(),960);assert_eq!(out[0],0.5);assert_eq!(out[1],-0.25);
  let mut offline=PcmStream::open_export(&p,0,1000).unwrap();offline.pull(&mut out).unwrap();assert!(out.iter().all(|x|*x==0.));
  p.lanes[0].muted=true;let mut muted=PcmStream::open(&p,0,1000).unwrap();muted.pull(&mut out).unwrap();assert!(out.iter().all(|x|*x==0.));
  live_capture::close(id,token);stream.pull(&mut out).unwrap();assert!(out.iter().all(|x|*x==0.));
 }
}

/// Bounded read-only strip preview. Actual source frames and sampled PCM, never synthetic data.
pub(crate) fn inspect_clip_strip(path:&str,kind:&str,source_in:i64,duration:i64,rate:i64,thumbs:usize,bins:usize,speed:(f64,f64),cache_dir:Option<&str>,thumb_from:usize,thumb_limit:Option<usize>)->R<Value>{
 require(thumb_from<=thumbs&&thumb_limit.map_or(true,|v|v>0&&v<=24),"thumbnail range")?;
 require(source_in>=0&&duration>0&&duration<=MAX_TIME&&rate>0&&rate<=1_000_000&&thumbs<=24&&bins<=4096&&[speed.0,speed.1].into_iter().all(|v|v.is_finite()&&(0.125..=8.).contains(&v)),"strip input bounds")?;
 let source=|fraction:f64|source_in as f64+crate::clip_media430::map(duration as f64*fraction,duration as f64,speed);
 let cache=crate::strip_cache433::directory(cache_dir,path,kind);
 let mut images:Vec<Vec<u8>>=vec![];let mut peaks=vec![];let mut minima=vec![];let mut maxima=vec![];let mut errors:Vec<String>=vec![];
 if kind=="video"&&thumbs>0{let result=(||->R<()>{let v=video::AviSource::open(path)?.preview_scaled(240);v.verify_original()?;for i in thumb_from..thumb_from.saturating_add(thumb_limit.unwrap_or(thumbs)).min(thumbs){let at=source((i as f64+0.5)/thumbs as f64).floor() as u64;let ordinal=v.frame_index([at,rate as u64])?;let name=format!("frame-{ordinal}.png");if let Some(b)=crate::strip_cache433::read(cache.as_deref(),&name,128*1024){if image::load_from_memory_with_format(&b,image::ImageFormat::Png).ok().is_some_and(|im|im.width()==120&&im.height()==68){images.push(b);continue;}}let frame=v.rgba(path,ordinal)?;let small=image::imageops::resize(&frame,120,68,image::imageops::FilterType::Triangle);let mut bytes=std::io::Cursor::new(Vec::new());image::DynamicImage::ImageRgba8(small).write_to(&mut bytes,image::ImageFormat::Png).map_err(|e|e.to_string())?;let bytes=bytes.into_inner();crate::strip_cache433::write(cache.as_deref(),&name,&bytes);images.push(bytes);}Ok(())})();if let Err(e)=result{errors.push(e);}}
 if bins>0{let result=(||->R<()>{let wave=if video::is_indexed(path){video::AviSource::open(path)?.verify_original()?;Wave::open_avi(path)?}else{let p=Path::new(path);let mut h=[0;4];File::open(p).and_then(|mut f|f.read_exact(&mut h)).map_err(|e|e.to_string())?;if &h==b"RIFF"||&h==b"RF64"{Wave::open_wav(p)?}else{Wave::open_opus(p)?}};let mut pyramid=crate::strip_cache433::Peaks::new(cache.clone());for i in 0..bins{let frames=wave.byte_len()/(wave.channels*(wave.bits/8)) as u64;let a=((source(i as f64/bins as f64)*wave.rate as f64/rate as f64).floor() as u64).min(frames) as usize;let b=((source((i+1) as f64/bins as f64)*wave.rate as f64/rate as f64).ceil() as u64).min(frames) as usize;let (lo,hi)=pyramid.range(a,b,frames as usize,&|j|{let l=wave.mix_raw(j,0).clamp(-1.,1.);let r=wave.mix_raw(j,1).clamp(-1.,1.);(l.min(r),l.max(r))},&||wave.check_io().is_ok());minima.push(lo.clamp(-1.,1.));maxima.push(hi.clamp(-1.,1.));peaks.push(lo.abs().max(hi).clamp(0.,1.));}wave.check_io()?;Ok(())})();if let Err(e)=result{errors.push(e);}}
 Ok(json!({"thumb_from":thumb_from,"images":images,"peaks":peaks,"minima":minima,"maxima":maxima,"errors":errors}))
}

#[cfg(test)]mod strip_range440_tests{use super::*;
 #[test]fn partial_frames_match_complete_strip(){let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");let all=inspect_clip_strip(path,"video",0,1000,1000,5,0,(1.,1.),None,0,None).unwrap();let first=inspect_clip_strip(path,"video",0,1000,1000,5,0,(1.,1.),None,0,Some(1)).unwrap();let tail=inspect_clip_strip(path,"video",0,1000,1000,5,0,(1.,1.),None,1,Some(4)).unwrap();assert_eq!(all["errors"],json!([]));assert_eq!(tail["errors"],json!([]));let mut joined=first["images"].as_array().unwrap().clone();joined.extend(tail["images"].as_array().unwrap().iter().cloned());assert_eq!(json!(joined),all["images"]);assert_eq!(tail["thumb_from"],1);assert!(inspect_clip_strip(path,"video",0,1000,1000,5,0,(1.,1.),None,6,Some(1)).is_err());}
}

#[cfg(test)] mod resilient601_tests{
 use super::*;
 #[test] fn bad_midi_and_pcm_do_not_block_good_clip_or_mix_controls(){
  let dir=std::env::temp_dir().join(format!("avs-pcm601-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir_all(&dir).unwrap();
  let good=dir.join("good.mid");let mut score=midi::Score::empty(120.);score.notes.push(midi::Note{id:1,track:0,channel:0,pitch:69,velocity:100,start:0,length:480,lyric:String::new()});score.write_new(good.to_str().unwrap()).unwrap();
  let bad=dir.join("bad.mid");std::fs::write(&bad,b"bad midi").unwrap();let bad_pcm=dir.join("bad.opus");std::fs::write(&bad_pcm,b"bad PCM").unwrap();
  let mut e=Engine::default();for (i,path) in [&good,&bad,&bad_pcm].into_iter().enumerate(){
   e.run(Command::AddAsset{name:format!("source-{i}"),kind:if i==2{"audio".into()}else{"midi".into()},path:path.to_string_lossy().into_owned()}).unwrap();let id=e.project.assets.last().unwrap().id.clone();
   e.run(serde_json::from_value(json!({"op":"place","asset":id,"parent":null,"lane":"lane-1","start":0,"duration":500})).unwrap()).unwrap();
  }
  let original=e.project.clone();let mut pcm=PcmStream::open(&e.project,0,500).unwrap();let mut out=[0.;2048];assert_eq!(pcm.pull(&mut out).unwrap(),1024);assert!(out.iter().any(|x|x.abs()>0.005));assert_eq!(pcm.meters()["warnings"].as_array().unwrap().len(),2);
  let mut settings=vec![LiveLane::from(&e.project.lanes[0])];settings[0].muted=true;pcm.update_mix(settings.clone()).unwrap();settings[0].muted=false;pcm.update_mix(settings).unwrap();assert_eq!(e.project,original);
  assert!(PcmStream::open_export(&e.project,0,500).is_err());drop(pcm);std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]
mod speech_phase834 {
 use super::*;
 fn wav(path:&Path, samples:&[(i16,i16)], apple:bool){
  let size=samples.len() as u32*if apple{8}else{4};let mut b=Vec::new();
  if apple{
   b.extend(b"RF64");b.extend(u32::MAX.to_le_bytes());b.extend(b"WAVEds64");b.extend(28u32.to_le_bytes());
   b.extend((u64::from(size)+72).to_le_bytes());b.extend(u64::from(size).to_le_bytes());b.extend((samples.len() as u64).to_le_bytes());b.extend(0u32.to_le_bytes());
  }else{b.extend(b"RIFF");b.extend((size+36).to_le_bytes());b.extend(b"WAVE");}
  b.extend(b"fmt ");b.extend(16u32.to_le_bytes());b.extend((if apple{3u16}else{1}).to_le_bytes());b.extend(2u16.to_le_bytes());
  b.extend(48000u32.to_le_bytes());b.extend((if apple{384000u32}else{192000}).to_le_bytes());
  b.extend((if apple{8u16}else{4}).to_le_bytes());b.extend((if apple{32u16}else{16}).to_le_bytes());
  b.extend(b"data");b.extend((if apple{u32::MAX}else{size}).to_le_bytes());
  for &(l,r) in samples{for s in [l,r]{if apple{b.extend((f32::from(s)/32768.).to_le_bytes());}else{b.extend(s.to_le_bytes());}}}
  std::fs::write(path,b).unwrap();
 }
 fn avv(path:&Path, samples:&[(i16,i16)]){
  let mut b=b"AVSJ242\0".to_vec();for v in [2u32,2,1,1,1,1]{b.extend(v.to_le_bytes());}
  b.extend(1_000_000u64.to_le_bytes());b.extend(0u64.to_le_bytes());
  let mut jpg=vec![];image::codecs::jpeg::JpegEncoder::new(&mut jpg).encode(&[0;12],2,2,image::ExtendedColorType::Rgb8).unwrap();
  b.extend((jpg.len() as u32).to_le_bytes());b.extend(jpg);
  for &(l,r) in samples{b.extend(l.to_le_bytes());b.extend(r.to_le_bytes());}std::fs::write(path,b).unwrap();
 }
 #[test]fn phase_recovery_from_apple_rf64_stereo_pcm_and_real_avv_container(){
  assert_eq!(phase_target834(20.,20.,20.,20.,0.),0.);
  assert_eq!(phase_target834(20.,0.0001,0.,5.,0.),0.);
  let dir=std::env::temp_dir().join(format!("avs-speech-phase834-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let stereo=dir.join("stereo.wav");let apple=dir.join("apple.wav");let video=dir.join("test.avv");
  let samples:Vec<_>=(0..48000).map(|i|{let v=if i<12000{0}else{((i%97) as i16-48)*160};(v,-v)}).collect();
  wav(&stereo,&samples,false);wav(&apple,&samples,true);avv(&video,&samples);
  let mut pcm=None;
  for (i,(src,kind)) in [(&stereo,"audio"),(&apple,"audio"),(&video,"video")].into_iter().enumerate(){
   let dst=dir.join(format!("result-{i}.wav"));
   let r=Engine::default().run(Command::PrepareMediaAnalysis{source:src.to_string_lossy().into(),kind:kind.into(),path:dst.to_string_lossy().into()}).unwrap();
   assert_eq!(r["duration"],1.);
   assert!(r["phase_recovered_windows"].as_u64().unwrap()>30&&r["peak"].as_f64().unwrap()>0.15);
   let output=std::fs::read(dst).unwrap();assert_eq!(output.len(),32044);
   assert!(output[44..8044].iter().all(|b|*b==0));
   if let Some(first)=&pcm{assert_eq!(&output,first);}else{pcm=Some(output);}
  }
  let normal:Vec<_>=samples.iter().map(|&(l,_)|(l,l)).collect();
  wav(&stereo,&normal,false);
  let out=dir.join("normal.wav");let r=prepare_analysis(stereo.to_str().unwrap(),"audio",&out).unwrap();
  assert_eq!(r["phase_recovered_windows"],0);assert!(r["peak"].as_f64().unwrap()>0.15);
  if let Ok(src)=std::env::var("AVS_SPEECH_QA834"){
   let speech=Wave::open_wav(Path::new(&src)).unwrap();assert_eq!(speech.rate,16000);assert_eq!(speech.channels,1);
   let v:Vec<_>=(0..speech.byte_len() as usize/2).flat_map(|i|{let q=(speech.raw(i,0)*32768.).round() as i16;[(q,-q);3]}).collect();
   wav(&stereo,&v,false);let output=std::env::var("AVS_SPEECH_OUT834").unwrap();
   let r=prepare_analysis(stereo.to_str().unwrap(),"audio",Path::new(&output)).unwrap();
   assert_eq!(r["duration"],5.);assert!(r["phase_recovered_windows"].as_u64().unwrap()>200);
  }
  std::fs::remove_dir_all(dir).unwrap();
 }
}



const EDGE_SCAN_MAX_SECONDS905:u64=10;
const EDGE_SILENCE_MIN_MS905:i64=250;
const EDGE_GUARD_MS905:i64=60;

impl Wave {
 fn zero_frame905(&self,frame:u64)->R<bool>{
  let size=self.bits/8;
  for ch in 0..self.channels {
   let at=frame.checked_mul(self.channels as u64).and_then(|i|i.checked_add(ch as u64))
    .and_then(|i|i.checked_mul(size as u64)).ok_or("PCM offset overflow")?;
   // Read directly and do not coerce short reads, faults, NaN or subnormal
   // float samples to silence. Exact zero in *every original channel* only.
   let mut bytes=if let Some(p)=&self.paged{
    p.borrow_mut().sample_bytes(at,size).ok_or("could not read PCM frame")?
   } else {
    let i=usize::try_from(at).map_err(|_|"PCM offset overflow")?;
    let x=self.pcm.get(i..i.checked_add(size).ok_or("PCM offset overflow")?).ok_or("truncated PCM frame")?;
    let mut b=[0;4];b[..size].copy_from_slice(x);b
   };
   if self.padding_bits>0{bytes=(u32::from_le_bytes(bytes)&!((1u32<<self.padding_bits)-1)).to_le_bytes();}
   let zero=match (self.format,self.bits){
    (1,8)=>bytes[0]==128,
    (1,16|24|32)=>bytes[..size].iter().all(|&b|b==0),
    (3,32)=>u32::from_le_bytes(bytes)&0x7fff_ffff==0, // both signs of IEEE zero
    _=>false,
   };
   if !zero{return Ok(false)}
  }
  Ok(true)
 }
}

pub(super) fn plan_edge_silence905(p:&Project,id:&str)->R<(i64,i64)>{
 require(!p.read_only,"read-only project")?;p.editable(id)?;
 let n=p.node(id)?;
 require(!n.time_locked&&n.parent.is_none()&&!p.lanes.iter().any(|l|l.id==n.lane&&l.loop_enabled)
   &&clip_media430::speed(n)==(1.,1.)&&clip_media430::fades(n)==(0,0)&&!clip_media430::audio_disabled(n),
   "edge silence requires an unlocked root clip at normal speed, without fades or looping and with source audio enabled")?;
 let a=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).ok_or("missing silence source")?;
 require(a.legacy["separated_video_audio"].as_bool()!=Some(true),"edge silence does not change separated video audio")?;
 let w=if a.kind=="video"&&video::is_indexed(&a.path){Wave::open_avi(&a.path)?}
 else {
  require(a.kind=="audio","edge silence supports WAV/RF64, Opus, and indexed video with PCM")?;
  let path=Path::new(&a.path);let mut h=[0;4];
  File::open(path).and_then(|mut f|f.read_exact(&mut h)).map_err(|e|e.to_string())?;
  if &h==b"OggS"{Wave::open_opus(path)?}else{Wave::open_wav(path)?}
 };
 let frames=w.byte_len()/((w.channels*(w.bits/8)) as u64);
 let tick_rate=i128::from(p.tick_rate);let rate=i128::from(w.rate);
 let source_end=n.source_in.checked_add(n.duration).ok_or("audio range overflow")?;
 require(tick_rate>0&&n.source_in>=0&&n.duration>0,"invalid silence source range")?;
 let first=u64::try_from(i128::from(n.source_in)*rate/tick_rate).map_err(|_|"audio range overflow")?;
 let end=u64::try_from((i128::from(source_end)*rate+tick_rate-1)/tick_rate).map_err(|_|"audio range overflow")?;
 require(first<end&&end<=frames,"clip range is not covered by decoded audio")?;
 let cap=EDGE_SCAN_MAX_SECONDS905*u64::from(w.rate);
 let mut lead=None;
 for frame in first..end.min(first+cap){if !w.zero_frame905(frame)?{lead=Some(frame);break;}}
 let lead=lead.ok_or("no nonzero audio found inside the bounded leading scan")?;
 let mut trail=None;
 for frame in (first.max(end.saturating_sub(cap))..end).rev(){if !w.zero_frame905(frame)?{trail=Some(frame);break;}}
 let trail=trail.ok_or("no nonzero audio found inside the bounded trailing scan")?;
 w.check_io()?;
 let last_end_ticks=i64::try_from(((i128::from(trail)+1)*tick_rate+rate-1)/rate).map_err(|_|"audio range overflow")?;
 let first_tick=i64::try_from(i128::from(lead)*tick_rate/rate).map_err(|_|"audio range overflow")?;
 let minimum=(EDGE_SILENCE_MIN_MS905*p.tick_rate+999)/1000;
 let guard=(EDGE_GUARD_MS905*p.tick_rate+999)/1000;
 let cut=|zero_ticks:i64| if zero_ticks>=minimum {zero_ticks-guard} else {0};
 let head=cut(first_tick-n.source_in);let tail=cut(source_end-last_end_ticks);
 require(head>=0&&tail>=0&&head+tail>0&&head+tail<n.duration,"no eligible digital silence at the edges")?;
 Ok((head,tail))
}

#[cfg(test)] mod edge_silence905_tests {
 use super::*;
 fn wav(path:&Path, quiet:bool, changed:bool) {
  let frames=2*48000u32;
  let size=frames*4;let mut bytes=Vec::with_capacity((size+44) as usize);
  bytes.extend_from_slice(b"RIFF");bytes.extend_from_slice(&(36+size).to_le_bytes());
  bytes.extend_from_slice(b"WAVEfmt ");bytes.extend_from_slice(&16u32.to_le_bytes());
  bytes.extend_from_slice(&1u16.to_le_bytes());bytes.extend_from_slice(&2u16.to_le_bytes());
  bytes.extend_from_slice(&48000u32.to_le_bytes());bytes.extend_from_slice(&192000u32.to_le_bytes());
  bytes.extend_from_slice(&4u16.to_le_bytes());bytes.extend_from_slice(&16u16.to_le_bytes());
  bytes.extend_from_slice(b"data");bytes.extend_from_slice(&size.to_le_bytes());
  for i in 0..frames {
   let v=if quiet{0i16}else if i==9600&&changed{1}else if (24000..36000).contains(&i){1}
   else if (55200..69600).contains(&i){125}else{0};
   bytes.extend_from_slice(&v.to_le_bytes());bytes.extend_from_slice(&(-v).to_le_bytes());
  }
  std::fs::write(path,bytes).unwrap();
 }
 #[test] fn exact_opposite_phase_and_trimmed_source_undo905(){
  let path=std::env::temp_dir().join(format!("avs-edge-silence905-{}.wav",std::process::id()));
  wav(&path,false,false);
  let mut e=Engine::default();
  let aid="source905".to_owned();let id="node905".to_owned();
  e.project.assets.push(Asset{id:aid.clone(),name:"audio".into(),kind:"audio".into(),path:path.to_str().unwrap().into(),legacy:Value::Null});
  e.project.nodes.push(Node{id:id.clone(),name:"audio".into(),parent:None,lane:"lane-1".into(),start:2500,duration:1800,source_in:100,asset:Some(aid),
    locked:false,time_locked:false,visible:true,folder_kind:None,transform:visual::Transform::default(),transform_keys:vec![],legacy:Value::Null});
  e.selection=vec![id.clone()];e.tick=2600;
  let before=e.project.clone();let rev=e.revision;
  let plan=|| Command::PlanEdgeSilence905{id:id.clone(),expected_revision:rev,expected_tick:2600};
  let apply=|| Command::ApplyEdgeSilence905{id:id.clone(),head:340,tail:390,expected_revision:rev,expected_tick:2600};
  assert_eq!(e.run(plan()).unwrap(),json!({"head":340,"tail":390}));
  assert_eq!((e.project.clone(),e.revision,e.undo.len()),(before.clone(),rev,0));
  assert!(e.run(Command::PlanEdgeSilence905{id:id.clone(),expected_revision:rev,expected_tick:2601}).is_err());
  wav(&path,true,false);assert!(e.run(plan()).is_err());assert_eq!(e.project,before);
  wav(&path,false,true);assert_eq!(e.run(plan()).unwrap(),json!({"head":0,"tail":390}));
  assert!(e.run(apply()).is_err());assert_eq!(e.project,before);
  wav(&path,false,false);
  e.run(apply()).unwrap();let n=e.project.node(&id).unwrap();
  assert_eq!((n.start,n.source_in,n.duration),(2840,440,1070));
  assert_eq!((e.revision,e.undo.len()),(rev+1,1));
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  let _=std::fs::remove_file(path);
 }
 #[test] fn float_precision_and_unsigned_pcm_905(){
  let test=|v:Vec<u8>,bits,format|Wave{pcm:v,paged:None,channels:1,bits,format,rate:48000,layout:0,padding_bits:0,
    downmix:[[0.;2];8],resampler:None}.zero_frame905(0).unwrap();
  assert!(test(vec![128],8,1));assert!(!test(vec![127],8,1));
  assert!(test((-0.0f32).to_le_bytes().to_vec(),32,3));
  assert!(!test(f32::from_bits(1).to_le_bytes().to_vec(),32,3));
  assert!(!test(f32::NAN.to_le_bytes().to_vec(),32,3));
 }
}




const INNER_SCAN_SECONDS906:i64=60;
const INNER_MIN_CUT_MS906:i64=600;
const INNER_GUARD_MS906:i64=80;
const INNER_MAX_RANGES906:usize=8;

pub(super) fn plan_inner_silence906(p:&Project,id:&str)->R<Vec<(i64,i64)>>{scan_inner_silence906(p,id,false)}
pub(super) fn scan_inner_silence906(p:&Project,id:&str,allow_linked:bool)->R<Vec<(i64,i64)>>{
 require(!p.read_only,"read-only project")?;p.editable(id)?;p.time_movable(id)?;
 let n=p.node(id)?;
 let lane=p.lanes.iter().find(|l|l.id==n.lane).ok_or("silence lane is missing")?;
 require(n.visible&&n.parent.is_none()&&!lane.loop_enabled&&!n.folder()
   &&n.transform==visual::Transform::default()&&n.transform_keys.is_empty()
   &&(n.legacy.is_null()||n.legacy.as_object().is_some_and(|m|m.keys().all(|k|k=="media430"||k==digest_export917::KEY)))
   &&clip_media430::speed(n)==(1.,1.)&&clip_media430::fades(n)==(0,0)&&!clip_media430::audio_disabled(n),
   "inner silence requires a visible, ordinary unlocked root clip at normal speed with no transforms, fades, loops or disabled audio")?;
 require(allow_linked||!p.nodes.iter().any(|x|x.legacy["subtitle_link439"]["source"].as_str()==Some(id)),
   "inner silence does not change clips with linked subtitles")?;
 require(!p.daw_bus.routes.contains_key(&n.lane)
   &&!p.daw_saved_fx.iter().any(|fx|fx.bus.is_none()&&(fx.lane.is_none()||fx.lane.as_deref()==Some(n.lane.as_str()))),
   "inner silence cannot infer rendered tails on a routed or processed audio lane")?;
 let a=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).ok_or("missing silence source")?;
 require(a.legacy["separated_video_audio"].as_bool()!=Some(true),"inner silence does not change separated video audio")?;
 let tick_rate=i128::from(p.tick_rate);
 require(tick_rate>0&&n.source_in>=0&&n.duration>0&&i128::from(n.duration)<=tick_rate*i128::from(INNER_SCAN_SECONDS906),
   "inner silence supports at most 60 seconds of selected source coverage")?;
 let source_end=n.source_in.checked_add(n.duration).ok_or("audio range overflow")?;
 let w=if a.kind=="video"&&video::is_indexed(&a.path){
   video::AviSource::open(&a.path)?.verify_original()?;
   Wave::open_avi(&a.path)?
 }else{
   require(a.kind=="audio","inner silence requires PCM WAV/RF64 or indexed video with PCM")?;
   Wave::open_wav(Path::new(&a.path))?
 };
 require(w.rate>0&&w.channels>0&&w.channels<=8&&w.bits>=8,"unsupported PCM shape")?;
 let frames=w.byte_len()/((w.channels*(w.bits/8)) as u64);
 let rate=i128::from(w.rate);
 let first=u64::try_from(i128::from(n.source_in)*rate/tick_rate).map_err(|_|"audio range overflow")?;
 let end=u64::try_from((i128::from(source_end)*rate+tick_rate-1)/tick_rate).map_err(|_|"audio range overflow")?;
 require(first<end&&end<=frames&&end-first<=6_000_002,"clip range is not covered by bounded decoded audio")?;
 let guard=(i128::from(INNER_GUARD_MS906)*tick_rate+999)/1000;
 let minimum=(i128::from(INNER_MIN_CUT_MS906)*tick_rate+999)/1000;
 let mut ranges=Vec::new();let mut seen_sound=false;let mut gap=None;
 for frame in first..end {
  if w.zero_frame905(frame)?{
   if seen_sound&&gap.is_none(){gap=Some(frame);}
  } else {
   if let Some(begin)=gap.take() {
    // Round toward the interior so no original nonzero sample can be deleted.
    let left=(i128::from(begin)*tick_rate+rate-1)/rate+guard;
    let right=i128::from(frame)*tick_rate/rate-guard;
    if right-left>=minimum&&ranges.len()<INNER_MAX_RANGES906{
     let start=i64::try_from(i128::from(n.start)+left-i128::from(n.source_in)).map_err(|_|"audio range overflow")?;
     let duration=i64::try_from(right-left).map_err(|_|"audio range overflow")?;
     ranges.push((start,duration));
    }
   }
   seen_sound=true;
  }
 }
 // No exit during trailing zeros: neither an edge run nor an all-zero clip is returned.
 w.check_io()?;
 Ok(ranges)
}

pub(super) fn apply_inner_silence906(p:&mut Project,id:&str,start:i64,duration:i64)->R<()>{
 require(plan_inner_silence906(p,id)?.contains(&(start,duration)),"silence boundaries changed; create a new draft")?;
 require(p.nodes.len()<MAX_ITEMS,"project size")?;
 let old=p.node(id)?.clone();
 let end=start.checked_add(duration).ok_or("silence edit overflow")?;
 require(old.start<start&&end<old.end()?,"silence must be strictly inside the clip")?;
 let mut left=old.clone();let mut right=old.clone();
 clip_media430::segment(&mut left,&old,old.start,start)?;
 clip_media430::segment(&mut right,&old,end,old.end()?)?;
 right.start=start;right.id=p.id("placement")?;
 // Keep stacking order and all unrelated placements exactly as with a normal split.
 let i=p.nodes.iter().position(|n|n.id==id).ok_or("missing silence target")?;
 p.nodes[i]=left;p.nodes.insert(i+1,right);
 Ok(())
}



#[cfg(test)] mod inner_silence906_tests{
 use super::*;
 fn wav(path:&Path,mode:u8){
  let frames=3*48000u32;let size=frames*4;
  let mut b=Vec::with_capacity((size+44) as usize);
  b.extend_from_slice(b"RIFF");b.extend_from_slice(&(36+size).to_le_bytes());
  b.extend_from_slice(b"WAVEfmt ");b.extend_from_slice(&16u32.to_le_bytes());
  b.extend_from_slice(&1u16.to_le_bytes());b.extend_from_slice(&2u16.to_le_bytes());
  b.extend_from_slice(&48000u32.to_le_bytes());b.extend_from_slice(&192000u32.to_le_bytes());
  b.extend_from_slice(&4u16.to_le_bytes());b.extend_from_slice(&16u16.to_le_bytes());
  b.extend_from_slice(b"data");b.extend_from_slice(&size.to_le_bytes());
  for j in 0..frames{
   let m=j/48;
   let v=if mode==2{0i16}else if (200..400).contains(&m)||(1300..1500).contains(&m)||(2600..2800).contains(&m)||mode==1&&j==43200{1}else{0};
   b.extend_from_slice(&v.to_le_bytes());b.extend_from_slice(&(-v).to_le_bytes());
  }
  std::fs::write(path,b).unwrap();
 }
 #[test] fn inner_silence906_geometry_stale_isolation_undo(){
  let path=std::env::temp_dir().join(format!("avs-inner-silence906-{}.wav",std::process::id()));
  wav(&path,0);
  let mut e=Engine::default();let aid="source906".to_owned();let id="node906".to_owned();
  e.project.assets.push(Asset{id:aid.clone(),name:"audio".into(),kind:"audio".into(),path:path.to_str().unwrap().into(),legacy:Value::Null});
  e.project.nodes.push(Node{id:id.clone(),name:"audio".into(),parent:None,lane:"lane-1".into(),start:2500,duration:2800,source_in:100,asset:Some(aid),
   locked:false,time_locked:false,visible:true,folder_kind:None,transform:visual::Transform::default(),transform_keys:vec![],legacy:Value::Null});
  let mut neighbor=e.project.nodes[0].clone();neighbor.id="neighbor906".into();neighbor.start=5500;e.project.nodes.push(neighbor.clone());
  e.selection=vec![id.clone()];e.tick=2600;
  let before=e.project.clone();let rev=e.revision;
  let plan=|| Command::PlanInnerSilence906{id:id.clone(),expected_revision:rev,expected_tick:2600};
  let apply=|| Command::ApplyInnerSilence906{id:id.clone(),start:2880,duration:740,expected_revision:rev,expected_tick:2600};
  assert_eq!(e.run(plan()).unwrap(),json!({"ranges":[{"start":2880,"duration":740},{"start":3980,"duration":940}]}));
  assert_eq!((e.project.clone(),e.revision,e.undo.len()),(before.clone(),rev,0));
  e.project.nodes[1].legacy=json!({"subtitle_link439":{"source":id}});
  assert!(e.run(plan()).is_err());e.project=before.clone();
  e.tick=2601;assert!(e.run(apply()).is_err());e.tick=2600;
  wav(&path,1);
  assert_eq!(e.run(plan()).unwrap(),json!({"ranges":[{"start":3980,"duration":940}]}));
  assert!(e.run(apply()).is_err());assert_eq!(e.project,before);
  wav(&path,2);assert_eq!(e.run(plan()).unwrap(),json!({"ranges":[]}));
  wav(&path,0);e.run(apply()).unwrap();
  let left=e.project.node(&id).unwrap();let right=&e.project.nodes[1];
  assert_eq!((left.start,left.source_in,left.duration),(2500,100,380));
  assert_eq!((right.start,right.source_in,right.duration),(2880,1220,1680));
  assert_eq!(e.project.nodes[2],neighbor);
  assert_eq!((e.revision,e.undo.len()),(rev+1,1));
  assert!(e.run(apply()).is_err());
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  e.run(Command::Redo).unwrap();assert_eq!(e.project.nodes[1].source_in,1220);
  let _=std::fs::remove_file(path);
 }

 #[test] fn multiple_inner_silence907_atomic_selection_and_scope(){
  let path=std::env::temp_dir().join(format!("avs-inner-silence907-{}.wav",std::process::id()));
  wav(&path,0);
  let mut e=Engine::default();let aid="source907".to_owned();let id="node907".to_owned();
  e.project.assets.push(Asset{id:aid.clone(),name:"audio".into(),kind:"audio".into(),path:path.to_str().unwrap().into(),legacy:Value::Null});
  e.project.nodes.push(Node{id:id.clone(),name:"audio".into(),parent:None,lane:"lane-1".into(),start:2500,duration:2800,source_in:100,asset:Some(aid),locked:false,time_locked:false,visible:true,folder_kind:None,transform:visual::Transform::default(),transform_keys:vec![],legacy:Value::Null});
  let mut neighbor=e.project.nodes[0].clone();neighbor.id="neighbor907".into();neighbor.start=5500;e.project.nodes.push(neighbor.clone());
  e.selection=vec![id.clone()];e.tick=2600;
  let before=e.project.clone();let rev=e.revision;
  let a=json!({"start":2880,"duration":740});let b=json!({"start":3980,"duration":940});
  let req=|ranges:Vec<Value>|serde_json::from_value::<Command>(json!({"op":"apply_inner_silence907","id":id,"ranges":ranges,"expected_ranges":[a.clone(),b.clone()],"expected_revision":rev,"expected_tick":2600})).unwrap();
  for invalid in [vec![],vec![a.clone(),a.clone()],vec![a.clone(),json!({"start":3980,"duration":939})],vec![a.clone();9]]{
   assert!(e.run(req(invalid)).is_err());
   assert_eq!((e.project.clone(),e.revision,e.undo.len()),(before.clone(),rev,0));
  }
  wav(&path,1);assert!(e.run(req(vec![b.clone()])).is_err());assert_eq!(e.project,before);
  wav(&path,0);e.run(req(vec![b.clone(),a.clone()])).unwrap();
  let ts:Vec<_>=e.project.nodes[..3].iter().map(|n|(n.start,n.source_in,n.duration)).collect();
  assert_eq!(ts,vec![(2500,100,380),(2880,1220,360),(3240,2520,380)]);
  assert_eq!(e.project.nodes[0].id,id);assert_eq!(e.project.nodes[3],neighbor);
  assert_eq!((e.revision,e.undo.len()),(rev+1,1));
  assert!(e.run(req(vec![a.clone(),b.clone()])).is_err());
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  e.run(Command::Redo).unwrap();assert_eq!(e.project.nodes[2].source_in,2520);
  let p=e.project.clone();e.run(Command::Load{project:serde_json::from_str(&serde_json::to_string(&p).unwrap()).unwrap()}).unwrap();assert_eq!(e.project,p);
  let _=std::fs::remove_file(path);
 }


 #[test] fn linked_inner_silence908_block_overlap_reanchor_move_collision_undo(){
  let path=std::env::temp_dir().join(format!("avs-inner-silence908-{}.wav",std::process::id()));
  wav(&path,0);
  let mut e=Engine::default();let aid="source908".to_owned();let id="node908".to_owned();
  e.project.assets.push(Asset{id:aid.clone(),name:"audio".into(),kind:"audio".into(),path:path.to_str().unwrap().into(),legacy:Value::Null});
  e.project.assets.push(Asset{id:"cap908".into(),name:"caption".into(),kind:"image".into(),path:"fixture908.png".into(),legacy:Value::Null});
  let src=Node{id:id.clone(),name:"audio".into(),parent:None,lane:"lane-1".into(),start:2500,duration:2800,source_in:100,asset:Some(aid),locked:false,time_locked:false,visible:true,folder_kind:None,transform:visual::Transform::default(),transform_keys:vec![],legacy:Value::Null};
  let mut caplane=e.project.lanes[0].clone();caplane.id="captions908".into();e.project.lanes.insert(0,caplane);
  e.project.nodes.push(src.clone());
  for (key,a,b) in [("before908",0.25,0.35),("blocked908",1.95,2.05),("after908",2.65,2.75),("manual908",0.55,0.58)]{
   let st=src.start+(a*1000.-100.) as i64;let dur=((b-a)*1000_f64).round() as i64;
   let cue=subtitles436::Cue436{start:st,duration:dur,source_start:a,source_end:b,text:key.into()};
   let mut c=src.clone();c.id=key.into();c.lane="captions908".into();c.asset=Some("cap908".into());c.start=st;c.duration=dur;c.source_in=0;
   c.legacy=json!({"subtitle_link439":subtitle_link439::new_link(key,&src,&c.lane,&cue)});
   if key=="manual908"{c.legacy["subtitle_link439"]["status"]=json!("manual");}
   e.project.nodes.push(c);
  }
  e.selection=vec![id.clone()];e.tick=2600;let rev=e.revision;
  let req=|op:&str, target:&str,r:i64,t:i64,v:Value|{let mut d=json!({"op":op,"id":target,"expected_revision":r,"expected_tick":t});if let Some(m)=v.as_object(){d.as_object_mut().unwrap().extend(m.clone());}serde_json::from_value::<Command>(d).unwrap()};
  let a=json!({"start":2880,"duration":740});let b=json!({"start":3980,"duration":940});
  let apply=|ranges:Value|req("apply_inner_silence908",&id,rev as i64,2600,json!({"ranges":ranges,"expected_ranges":[a.clone(),b.clone()]}));
  let before=e.project.clone();
  assert_eq!(e.run(req("plan_inner_silence908",&id,rev as i64,2600,Value::Null)).unwrap(),json!({"ranges":[a.clone()],"blocked":[{"start":3980,"duration":940,"reason":"linked_caption_overlap"}]}));
  assert!(e.run(apply(json!([a.clone(),b.clone()]))).is_err());
  assert_eq!(e.project,before);
  // A manual caption occupies only the new position of the last linked cue.
  e.project.nodes.iter_mut().find(|n|n.id=="manual908").unwrap().start=4310;
  let colliding=e.project.clone();assert!(e.run(apply(json!([a.clone()]))).is_err());assert_eq!(e.project,colliding);
  e.project=before.clone();
  e.run(apply(json!([a.clone()]))).unwrap();
  let right=e.project.nodes[1].id.clone();
  assert_eq!((e.project.nodes[1].start,e.project.nodes[1].source_in),(2880,1220));
  let c=e.project.node("after908").unwrap();
  assert_eq!(c.legacy["subtitle_link439"]["source"],right);assert_eq!(c.legacy["subtitle_link439"]["status"],"linked");
  assert_eq!((c.start,c.duration),(4310,100));assert_eq!(e.project.node("manual908").unwrap(),before.node("manual908").unwrap());
  assert_eq!(e.project.node("before908").unwrap().start,2650);
  let after=e.project.clone();e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
  e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
  e.run(Command::Load{project:serde_json::from_value(serde_json::to_value(&after).unwrap()).unwrap()}).unwrap();assert_eq!(e.project,after);
  e.run(Command::Move{ids:vec![right.clone()],delta:200,lane_delta:0,expected_revision:Some(e.revision),overwrite:false,new_lane:false}).unwrap();
  assert_eq!(e.project.node("after908").unwrap().start,4510);
  assert_eq!(e.project.node("manual908").unwrap(),before.node("manual908").unwrap());
  e.selection=vec![right.clone()];
  let r=e.run(req("plan_inner_silence908",&right,e.revision as i64,e.tick,Value::Null)).unwrap();
  assert_eq!(r,json!({"ranges":[],"blocked":[{"start":3440,"duration":940,"reason":"linked_caption_overlap"}]}));
  let _=std::fs::remove_file(path);
 }

}



#[derive(Clone,Debug,serde::Deserialize)]
#[serde(deny_unknown_fields)]
pub struct InnerSilenceRange907{start:i64,duration:i64}

pub(super) fn apply_inner_silence907(p:&mut Project,id:&str,ranges:Vec<InnerSilenceRange907>,expected_ranges:Vec<InnerSilenceRange907>)->R<()>{
 let live=plan_inner_silence906(p,id)?;
 let requested=validate_inner_ranges907(ranges,expected_ranges,&live)?;
 split_inner_ranges907(p,id,requested)?;
 Ok(())
}

pub(super) fn validate_inner_ranges907(ranges:Vec<InnerSilenceRange907>,expected_ranges:Vec<InnerSilenceRange907>,live:&[(i64,i64)])->R<Vec<(i64,i64)>>{
 require((1..=INNER_MAX_RANGES906).contains(&ranges.len()),"select one to eight silence ranges")?;
 let mut requested:Vec<_>=ranges.into_iter().map(|r|(r.start,r.duration)).collect();
 requested.sort_unstable();
 require(requested.windows(2).all(|w|w[0]!=w[1]),"duplicate silence range")?;
 require((1..=INNER_MAX_RANGES906).contains(&expected_ranges.len())&&live.iter().copied().eq(expected_ranges.into_iter().map(|r|(r.start,r.duration))),"silence candidates changed; create a new draft")?;
 require(requested.iter().all(|r|live.contains(r)),"silence boundaries changed; create a new draft")?;
 Ok(requested)
}

pub(super) fn split_inner_ranges907(p:&mut Project,id:&str,requested:Vec<(i64,i64)>)->R<Vec<String>>{
 require(p.nodes.len().checked_add(requested.len()).is_some_and(|n|n<=MAX_ITEMS),"project size")?;
 let old=p.node(id)?.clone();let old_end=old.end()?;
 let i=p.nodes.iter().position(|n|n.id==id).ok_or("missing silence target")?;
 let mut cursor=old.start;let mut removed=0i64;let mut segments=Vec::with_capacity(requested.len()+1);
 for (start,duration) in requested.into_iter().chain(std::iter::once((old_end,0))){
  let end=start.checked_add(duration).ok_or("silence edit overflow")?;
  require(cursor<start&&end<=old_end,"invalid silence interval sequence")?;
  let mut keep=old.clone();
  if !segments.is_empty(){keep.id=p.id("placement")?;}
  clip_media430::segment(&mut keep,&old,cursor,start)?;
  keep.start=cursor.checked_sub(removed).ok_or("silence placement overflow")?;
  segments.push(keep);
  cursor=end;removed=removed.checked_add(duration).ok_or("silence edit overflow")?;
 }
 let ids=segments.iter().map(|n|n.id.clone()).collect();
 p.nodes.splice(i..=i,segments);
 Ok(ids)
}



pub(super) fn measure_intro_wav913(path:&Path,tick_rate:i64)->R<(i64,String)>{
 use sha2::{Digest,Sha256};
 const MAX_BYTES:u64=32*1024*1024;
 require(path.is_absolute()&&path.extension().and_then(|x|x.to_str()).is_some_and(|ext|ext.eq_ignore_ascii_case("wav")),
  "opening narration requires an absolute WAV path")?;
 let file=File::open(path).map_err(|e|format!("opening narration WAV: {e}"))?;
 let meta=file.metadata().map_err(|e|e.to_string())?;
 require(meta.is_file()&&(44..=MAX_BYTES).contains(&meta.len()),"opening narration WAV file size is invalid")?;
 let mut bytes=Vec::new();
 file.take(MAX_BYTES+1).read_to_end(&mut bytes).map_err(|e|e.to_string())?;
 require(bytes.len() as u64==meta.len()&&bytes.starts_with(b"RIFF"),"opening narration must be a complete RIFF WAV file")?;
 let w=Wave::parse(&bytes)?;
 require(w.format==1&&w.bits==16&&w.padding_bits==0&&(1..=2).contains(&w.channels)&&(8000..=96000).contains(&w.rate),
  "opening narration requires PCM16 mono/stereo WAV")?;
 let frames=w.pcm.len()/(w.channels*2);
 require(frames>0&&frames as u64<=u64::from(w.rate)*30&&w.pcm.iter().any(|&b|b!=0),"opening narration must contain sound and be at most 30 seconds")?;
 let ticks=crate::media_source::duration_ticks(frames,w.rate,tick_rate)?;
 Ok((ticks,format!("{:x}",Sha256::digest(&bytes))))
}

