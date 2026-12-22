//! Shared Ogg Opus codec. All decoding/encoding occurs outside audio callbacks.
use super::{require,R};
use opus_pure::{Application, OpusEncoder, OpusHead, OggOpusReader, OggOpusWriter, Trim, MAX_PACKET_BYTES, MAX_PACKET_SAMPLES};
use std::{io::{Cursor,Write},fs::OpenOptions,path::Path};
const FRAME:usize=960;
const RATE:i32=48_000;
pub const BITRATE:i32=160_000;
fn err(e:impl std::fmt::Display)->String{e.to_string()}
/// Same packet decoder for bounded offline operations, metadata and paged playback.
fn decode_stream(input:impl std::io::Read+std::io::Seek,mut sink:impl FnMut(&[f32])->R<()>)->R<(u64,usize)>{
 let mut reader=OggOpusReader::new(std::io::BufReader::new(input)).map_err(err)?;
 let channels=reader.head().channel_count as usize;
 require(matches!(channels,1|2),"Opus mono/stereo only")?;
 let mut decoder=reader.head().decoder(RATE).map_err(err)?;
 let mut trim=Trim::new(reader.head(),RATE,channels).map_err(err)?;
 let mut block=vec![0.;MAX_PACKET_SAMPLES*channels];let mut frames=0u64;let mut ended=false;let skip=reader.head().pre_skip as i64;let mut final_granule=0i64;
 for packet in reader.packets(){
  let packet=packet.map_err(err)?;require(!ended,"chained Opus streams unsupported")?;if packet.end_of_stream{ended=true;final_granule=packet.page_granule;}
  let n=decoder.decode(&packet.data,MAX_PACKET_SAMPLES,&mut block).map_err(err)?;
  let samples=trim.keep(&packet,&block[..n*channels]);require(samples.len()%channels==0,"Opus sample alignment")?;
  frames=frames.checked_add((samples.len()/channels) as u64).ok_or("Opus duration overflow")?;sink(samples)?;
 }
 require(ended&&final_granule>=skip&&(final_granule-skip) as u64==frames,"incomplete Opus stream or inconsistent duration")?;require(frames>0,"empty Opus audio")?;Ok((frames,channels))
}
/// Retained memory stays bounded for pitch/analysis and existing plugin renders.
pub fn decode(bytes:&[u8],limit:usize)->R<(Vec<u8>,usize)>{
 let mut pcm=Vec::new();let (_,channels)=decode_stream(Cursor::new(bytes),|samples|{
  let extra=samples.len().checked_mul(4).ok_or("Opus size overflow")?;
  require(extra<=limit.saturating_sub(pcm.len()),"decoded Opus exceeds PCM cache limit")?;
  if pcm.capacity().saturating_sub(pcm.len())<extra{let goal=pcm.capacity().saturating_mul(2).max(pcm.len()+extra).min(limit);pcm.try_reserve_exact(goal-pcm.len()).map_err(err)?;}
  for &sample in samples{pcm.extend_from_slice(&(if sample.is_finite(){sample}else{0.}).to_le_bytes());}Ok(())
 })?;Ok((pcm,channels))
}
pub(crate) fn inspect_file(path:&Path)->R<(u64,usize)>{decode_stream(std::fs::File::open(path).map_err(err)?,|_|Ok(()))}
/// Decode once, sequentially, into a caller-owned temporary PCM file. Only a
/// packet and a bounded writer buffer are retained; pre-skip/EOS are identical.
pub(crate) fn decode_to_file(path:&Path,out:&mut std::fs::File)->R<(u64,usize)>{
 let mut writer=std::io::BufWriter::new(out);let mut bytes=Vec::new();
 let result=decode_stream(std::fs::File::open(path).map_err(err)?,|samples|{bytes.clear();for &sample in samples{bytes.extend_from_slice(&(if sample.is_finite(){sample}else{0.}).to_le_bytes());}writer.write_all(&bytes).map_err(err)})?;
 writer.flush().map_err(err)?;Ok(result)
}
/// Playback metadata scan: validate the Ogg packet stream and EOS granule without
/// decoding all PCM at open. Import keeps the full decoder validation above.
fn probe_file(path:&Path)->R<(u64,usize)>{
 let mut reader=OggOpusReader::new(std::io::BufReader::new(std::fs::File::open(path).map_err(err)?)).map_err(err)?;
 let channels=reader.head().channel_count as usize;require(matches!(channels,1|2),"Opus mono/stereo only")?;
 let skip=reader.head().pre_skip as i64;let mut end=None;
 for packet in reader.packets(){let p=packet.map_err(err)?;require(end.is_none(),"chained Opus streams unsupported")?;if p.end_of_stream{end=Some(p.page_granule);}}
 let frames=end.ok_or("missing Opus EOS")?.checked_sub(skip).ok_or("Opus granule overflow")?;require(frames>0,"empty Opus audio")?;Ok((frames as u64,channels))
}
// Translation of StudioInternalOpus424.OwnedSequence433: keep one sequential
// decoder alive across page requests; restart from zero on a backwards miss.
// The same packet decoder/Trim as full decode preserves pre-skip and EOS.
// Keep a bounded LRU (8 MiB) for repeated seeks and overlapping clips.
// Uncached backwards seeks still restart to preserve exact decoder history.
use std::sync::{mpsc,Arc,atomic::{AtomicBool,Ordering}};
use std::collections::VecDeque;
const PAGE_BYTES:usize=64*1024;
const RECENT_PAGES:usize=128;
struct PageWorker{request:Option<mpsc::Sender<(u64,usize)>>,reply:mpsc::Receiver<R<Vec<u8>>>,cancel:Arc<AtomicBool>,join:Option<std::thread::JoinHandle<()>>}
impl Drop for PageWorker{fn drop(&mut self){self.cancel.store(true,Ordering::Relaxed);self.request.take();if let Some(t)=self.join.take(){let _=t.join();}}}
fn serve_pages(path:std::path::PathBuf,len:u64,rx:mpsc::Receiver<(u64,usize)>,tx:mpsc::Sender<R<Vec<u8>>>,cancel:Arc<AtomicBool>){
 let mut pending=rx.recv().ok();
 while let Some((mut start,mut count))=pending.take(){
  let mut cursor=0u64;let mut output=Vec::with_capacity(count);let mut restart=false;let mut stop=false;
  let result=std::fs::File::open(&path).map_err(err).and_then(|file|decode_stream(file,|samples|{
   if cancel.load(Ordering::Relaxed){stop=true;return Err("Opus page cancelled".into())}
   let end=cursor.checked_add((samples.len()*4) as u64).ok_or("Opus page offset")?;require(end<=len,"Opus source duration changed")?;
   while cursor<end {
    let wanted=start+output.len() as u64;
    if wanted<cursor{restart=true;pending=Some((start,count));return Err("Opus backward seek".into())}
    if wanted>=end{cursor=end;break}
    let sample=((wanted-cursor)/4) as usize;let n=((end-wanted)/4).min(((count-output.len())/4) as u64) as usize;
    // cursor is an absolute byte position, while samples begins at packet_base.
    let packet_base=end-(samples.len()*4) as u64;let sample=sample+((cursor-packet_base)/4) as usize;
    for &v in &samples[sample..sample+n]{output.extend_from_slice(&(if v.is_finite(){v}else{0.}).to_le_bytes());}
    cursor=wanted+n as u64*4;
    if output.len()==count {
     // Validate the EOS and total count before returning the final page.
     if cursor==len{break}
     if tx.send(Ok(std::mem::take(&mut output))).is_err(){stop=true;return Err("Opus reader closed".into())}
     match rx.recv(){Ok((a,b))=>{start=a;count=b;output=Vec::with_capacity(b);},Err(_)=>{stop=true;return Err("Opus reader closed".into())}}
    }
   }
   Ok(())
  }));
  if stop||cancel.load(Ordering::Relaxed){return}
  if restart{continue}
  match result{Ok((frames,ch)) if frames.checked_mul((ch*4) as u64)==Some(len)&&output.len()==count=>{if tx.send(Ok(output)).is_err(){return}},Ok(_)=>{let _=tx.send(Err("Opus page incomplete or source changed".into()));return},Err(e)=>{let _=tx.send(Err(e));return}}
  pending=rx.recv().ok();
 }
}
// Foundation StudioCompressedPcm379.Key: a page belongs to a particular file size and modification stamp.
fn source_stamp(path:&Path)->R<(u64,std::time::SystemTime)>{let m=std::fs::metadata(path).map_err(err)?;require(m.is_file(),"Opus source is not a file")?;Ok((m.len(),m.modified().map_err(err)?))}
pub(crate) struct OpusPages{path:std::path::PathBuf,stamp:(u64,std::time::SystemTime),pub len:u64,pub channels:usize,worker:Option<PageWorker>,recent:VecDeque<(u64,Vec<u8>)>}
impl OpusPages{
 pub(crate) fn open(path:&Path)->R<Self>{let stamp=source_stamp(path)?;let (frames,channels)=probe_file(path)?;require(source_stamp(path)?==stamp,"Opus source changed during probe")?;let len=frames.checked_mul((channels*4) as u64).ok_or("Opus PCM size")?;Ok(Self{path:path.to_owned(),stamp,len,channels,worker:None,recent:VecDeque::new()})}
 pub(crate) fn verify(&self)->R<()>{require(source_stamp(&self.path)?==self.stamp,"Opus source changed; reopen media")}
 pub(crate) fn read(&mut self,base:u64,out:&mut[u8])->R<()>{
  self.verify()?;
  require(base%PAGE_BYTES as u64==0&&base<self.len&&out.len()==(self.len-base).min(PAGE_BYTES as u64) as usize,"Opus page bounds")?;
  if let Some(i)=self.recent.iter().position(|(at,_)|*at==base){let page=self.recent.remove(i).unwrap();out.copy_from_slice(&page.1);self.recent.push_back(page);return Ok(())}
  if self.worker.is_none(){let (request,rx)=mpsc::channel();let (tx,reply)=mpsc::channel();let cancel=Arc::new(AtomicBool::new(false));let token=cancel.clone();let path=self.path.clone();let len=self.len;
   let join=std::thread::Builder::new().name("avs-opus-page".into()).spawn(move||serve_pages(path,len,rx,tx,token)).map_err(err)?;self.worker=Some(PageWorker{request:Some(request),reply,cancel,join:Some(join)});}
  let worker=self.worker.as_ref().unwrap();worker.request.as_ref().unwrap().send((base,out.len())).map_err(err)?;let bytes=worker.reply.recv().map_err(err)??;require(bytes.len()==out.len(),"Opus page length")?;require(source_stamp(&self.path)?==self.stamp,"Opus source changed during decode")?;out.copy_from_slice(&bytes);if self.recent.len()==RECENT_PAGES{self.recent.pop_front();}self.recent.push_back((base,bytes));Ok(())
 }
}
/// Encode finite interleaved PCM supplied by a producer. Flush encoder delay and trim final page.
/// Destination must not exist. No partial destination survives a reported IO/codec failure.
pub fn encode_file(path:&Path,channels:usize,frames:usize,mut fill:impl FnMut(usize,&mut[f32])->R<()>)->R<()> {
 require(matches!(channels,1|2)&&frames>0,"invalid Opus export format")?;
 let mut encoder=OpusEncoder::new(RATE,channels,Application::Audio).map_err(err)?;
 encoder.bitrate_bps=BITRATE;
 let head=OpusHead::for_encoder(&encoder,RATE as u32);
 let skip=head.pre_skip as usize;
 let packet_count=frames.checked_add(skip).ok_or("Opus duration overflow")?.div_ceil(FRAME);
 let final_granule=frames.checked_add(skip).ok_or("Opus duration overflow")? as u64;
 let mut file=OpenOptions::new().write(true).create_new(true).open(path).map_err(err)?;
 let result=(||->R<()>{
  let mut writer=OggOpusWriter::new(&mut file,head).map_err(err)?;
  let mut packet=vec![0u8;MAX_PACKET_BYTES];let mut block=vec![0f32;FRAME*channels];
  for i in 0..packet_count{
   let offset=i*FRAME;let valid=frames.saturating_sub(offset).min(FRAME);
   block.fill(0.);if valid>0{fill(offset,&mut block[..valid*channels])?;}
   for x in &mut block{*x=if x.is_finite(){x.clamp(-1.,1.)}else{0.};}
   let n=encoder.encode(&block,FRAME,&mut packet).map_err(err)?;
   if i+1==packet_count{
    let remaining=final_granule.checked_sub(writer.granule() as u64).ok_or("invalid Opus final granule")?;
    require(remaining>0&&remaining<=FRAME as u64,"invalid Opus final packet duration")?;
    writer.write_packet_with_duration(&packet[..n],remaining as u32).map_err(err)?;
   }else{writer.write_packet(&packet[..n]).map_err(err)?;}
  }
  writer.finish().map_err(err)?;Ok(())
 })().and_then(|_|file.flush().map_err(err)).and_then(|_|file.sync_all().map_err(err));
 drop(file);if result.is_err(){let _=std::fs::remove_file(path);}result
}

#[cfg(test)] mod tests {
 use super::*;
 #[test] fn demand_pages_match_sequential_decode_and_backwards_seek(){
  let dir=std::env::temp_dir().join(format!("avs-opus-pages-{}-{:?}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();
  for channels in [1,2]{let path=dir.join(format!("{channels}.opus"));let frames=PAGE_BYTES*7/(channels*4)+317;
   encode_file(&path,channels,frames,|offset,out|{for (i,v) in out.iter_mut().enumerate(){*v=((offset+i/channels) as f32*0.023+i as f32%channels as f32*0.3).sin()*0.2;}Ok(())}).unwrap();
   let (expected,ch)=decode(&std::fs::read(&path).unwrap(),PAGE_BYTES*8).unwrap();let mut pages=OpusPages::open(&path).unwrap();assert_eq!(ch,channels);assert_eq!(pages.len,expected.len() as u64);assert!(pages.worker.is_none());
   for (i,index) in [0,1,2,3,4,5,1,6,7,0,7,2].into_iter().enumerate(){if i==9{pages.recent.clear();}let base=index*PAGE_BYTES;let end=(base+PAGE_BYTES).min(expected.len());let mut page=vec![0;end-base];pages.read(base as u64,&mut page).unwrap();assert_eq!(&page,&expected[base..end]);assert!(pages.recent.len()<=RECENT_PAGES);}
   drop(pages);
  }std::fs::remove_dir_all(dir).unwrap();
 }
 #[test] fn demand_cache_evicts_oldest_and_preserves_backward_pcm(){
  let dir=std::env::temp_dir().join(format!("avs-opus-lru-{}-{:?}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();
  let path=dir.join("lru.opus");let frames=PAGE_BYTES*(RECENT_PAGES+2)/8;
  encode_file(&path,2,frames,|offset,out|{for (i,v) in out.iter_mut().enumerate(){*v=((offset+i/2) as f32*0.027+(i%2) as f32*0.3).sin()*0.2;}Ok(())}).unwrap();
  let (expected,_)=decode(&std::fs::read(&path).unwrap(),PAGE_BYTES*(RECENT_PAGES+2)).unwrap();let mut pages=OpusPages::open(&path).unwrap();
  for i in (0..RECENT_PAGES+2).chain([2,0,RECENT_PAGES+1]){let mut buf=vec![0;PAGE_BYTES];pages.read((i*PAGE_BYTES) as u64,&mut buf).unwrap();assert_eq!(&buf,&expected[i*PAGE_BYTES..(i+1)*PAGE_BYTES]);assert!(pages.recent.len()<=RECENT_PAGES);}
  assert_eq!(pages.recent.back().unwrap().0,((RECENT_PAGES+1)*PAGE_BYTES) as u64);drop(pages);std::fs::remove_dir_all(dir).unwrap();
 }
 #[test] fn independent_fixture_and_cache_limit(){
  let bytes=include_bytes!("../../../Tests/tone4801.opus");
  let (pcm,ch)=decode(bytes,64*1024).unwrap();assert_eq!(ch,1);assert_eq!(pcm.len(),4801*4);
  assert!(decode(bytes,4096).is_err());assert!(decode(&bytes[..bytes.len()/2],64*1024).is_err());
 }
}

#[cfg(test)]mod changed249_tests{use super::*;#[test]fn cached_page_rejects_modified_source(){let p=std::env::temp_dir().join(format!("avs-opus249-{}-{}.opus",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::write(&p,include_bytes!("../../../Tests/tone4801.opus")).unwrap();let mut pages=OpusPages::open(&p).unwrap();let mut out=vec![0;pages.len as usize];pages.read(0,&mut out).unwrap();{let mut f=std::fs::OpenOptions::new().append(true).open(&p).unwrap();f.write_all(&[0]).unwrap();}assert!(pages.read(0,&mut out).is_err());drop(pages);std::fs::remove_file(p).unwrap();}}
