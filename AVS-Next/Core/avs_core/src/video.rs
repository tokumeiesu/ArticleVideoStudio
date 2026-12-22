//! Indexed MJPEG AVI and internal AVV timestamped frame caches.
//! General compressed formats are normalized by the platform media adapter.
use std::{fs::File,io::{Read,Seek,SeekFrom},path::Path};
pub(crate) const MAX_FRAMES:u32=1800;
// Guard one malformed compressed JPEG packet, not the total media file. Decoded frame budget is separate.
const MAX_PACKET:u64=128*1024*1024;
type R<T>=Result<T,String>;
fn read(f:&mut File,pos:u64,len:usize)->R<Vec<u8>>{f.seek(SeekFrom::Start(pos)).map_err(|e|e.to_string())?;let mut b=vec![0;len];f.read_exact(&mut b).map_err(|e|e.to_string())?;Ok(b)}
fn u32le(b:&[u8],at:usize)->u32{u32::from_le_bytes(b[at..at+4].try_into().unwrap())}
fn u16le(b:&[u8],at:usize)->u16{u16::from_le_bytes(b[at..at+2].try_into().unwrap())}
#[derive(Clone,Copy)]struct Chunk{tag:[u8;4],pos:u64,len:u64}
fn chunks(f:&mut File,mut pos:u64,end:u64,max:usize)->R<Vec<Chunk>>{
 let mut result=Vec::new();while pos<end{if end-pos<8||result.len()>=max{return Err("AVI chunk bounds/count".into())}let b=read(f,pos,8)?;let len=u32le(&b,4) as u64;let next=pos+8+len+(len&1);if next>end{return Err("truncated AVI chunk".into())}result.push(Chunk{tag:b[..4].try_into().unwrap(),pos:pos+8,len});pos=next;}Ok(result)
}
fn list(f:&mut File,c:Chunk,kind:&[u8;4])->R<bool>{Ok(c.tag==*b"LIST"&&c.len>=4&&read(f,c.pos,4)?.as_slice()==kind)}
fn payload(f:&mut File,c:Chunk,min:u64,max:u64)->R<Vec<u8>>{if c.len<min||c.len>max{return Err("AVI header or packet size".into())}read(f,c.pos,c.len as usize)}
#[derive(Clone)]pub struct AviSource{pub fps:u32,pub scale:u32,pub width:u32,pub height:u32,video:std::sync::Arc<Vec<Chunk>>,audio:std::sync::Arc<Vec<Chunk>>,audio_offsets:std::sync::Arc<Vec<u64>>,pts_us:Option<std::sync::Arc<Vec<u64>>>,duration_us:Option<u64>,direct:Option<crate::direct_video::DirectVideo>}
pub(crate) fn dimensions(meta:&serde_json::Value)->Option<[u32;2]>{
 let w=meta.get("width")?.as_u64()?;let h=meta.get("height")?.as_u64()?;
 if meta.get("avi_profile")?.as_bool()?&&w>0&&h>0&&w<=u32::MAX as u64&&h<=u32::MAX as u64{Some([w as u32,h as u32])}else{None}
}
pub fn is_indexed(path:&str)->bool{Path::new(path).extension().and_then(|x|x.to_str()).is_some_and(|x|x.eq_ignore_ascii_case("avi")||x.eq_ignore_ascii_case("avv")||x.eq_ignore_ascii_case("avd"))}
// AVSJ242: 40-byte little-endian header, chronological (u64 PTS us, u32 JPEG length, JPEG),
// then optional continuous 48kHz stereo PCM16. The same header is used for the native spool.
// Keep only offsets/PTS in RAM; read each JPEG and PCM page on demand.
fn u64le(b:&[u8],at:usize)->u64{u64::from_le_bytes(b[at..at+8].try_into().unwrap())}
pub(crate) fn vfr_pcm_bytes(duration:u64)->R<u64>{
 u64::try_from((u128::from(duration)*48000).div_ceil(1_000_000)*4).map_err(|_|"AVV PCM length overflow".into())
}
pub(crate) fn scan_vfr(f:&mut File,spool:bool)->R<(AviSource,u64,bool)>{
 let size=f.metadata().map_err(|e|e.to_string())?.len();let h=read(f,0,40)?;
 if &h[..8]!=b"AVSJ242\0"{return Err("AVV magic".into())}
 let (width,height,fps,scale,count,has)=(u32le(&h,8),u32le(&h,12),u32le(&h,16),u32le(&h,20),u32le(&h,24),u32le(&h,28));let duration=u64le(&h,32);
 if width==0||height==0||u64::from(width)*u64::from(height)>128*1024*1024/4||fps==0||scale==0||count==0||has>1||duration==0||duration>3_600_000_000_000||u64::from(count)>size.saturating_sub(40)/16{return Err("AVV header".into())}
 let mut at=40u64;let mut video=Vec::new();let mut pts=Vec::new();
 for _ in 0..count{let b=read(f,at,12)?;let t=u64le(&b,0);let n=u32le(&b,8) as u64;let pos=at.checked_add(12).ok_or("AVV offset")?;at=pos.checked_add(n).ok_or("AVV packet overflow")?;
  if !(4..=MAX_PACKET).contains(&n)||at>size||t>=duration||pts.last().is_some_and(|&previous|previous>t){return Err("AVV packet bounds or timestamps".into())}
  if read(f,pos,2)?!=[255,216]||read(f,at-2,2)?!=[255,217]{return Err("AVV JPEG marker".into())}
  pts.push(t);video.push(Chunk{tag:*b"00dc",pos,len:n});
 }
 let pcm=if has==1&&!spool{vfr_pcm_bytes(duration)?}else{0};if at.checked_add(pcm)!=Some(size){return Err("AVV trailing data or PCM length mismatch".into())}
 let audio=if pcm>0{vec![Chunk{tag:*b"01wb",pos:at,len:pcm}]}else{Vec::new()};let offsets=if pcm>0{vec![0,pcm]}else{vec![0]};
 Ok((AviSource{fps,scale,width,height,video:std::sync::Arc::new(video),audio:std::sync::Arc::new(audio),audio_offsets:std::sync::Arc::new(offsets),pts_us:Some(std::sync::Arc::new(pts)),duration_us:Some(duration),direct:None},at,has==1))
}
impl AviSource{
 pub fn open(path:&str)->R<Self>{
  let mut f=File::open(path).map_err(|e|e.to_string())?;let meta=f.metadata().map_err(|e|e.to_string())?;let size=meta.len();if !meta.is_file()||size<12{return Err("invalid AVI file".into())}
  if size>=64&&read(&mut f,0,8)?.as_slice()==b"AVSD244\0"{return Self::open_direct(&mut f,size)}
  if size>=40&&read(&mut f,0,8)?.as_slice()==b"AVSJ242\0"{return scan_vfr(&mut f,false).map(|v|v.0)}
  if size>=224&&read(&mut f,108,8)?.as_slice()==b"vidsDIB "{return Self::open_native_dib444(&mut f,size)}
  // OpenDML appends RIFF AVIX segments after the initial RIFF AVI. Keep file
  // positions in u64 and scan each movi, rather than loading the whole file.
  let mut pos=0u64;let mut hdrl=None;let mut movis=Vec::new();let mut segments=0usize;
  while pos<size{let head=read(&mut f,pos,12)?;let len=u32le(&head,4) as u64;let end=pos.checked_add(8+len).ok_or("RIFF overflow")?;
   if &head[..4]!=b"RIFF"||len<4||end>size||&head[8..]!=(if segments==0{b"AVI "}else{b"AVIX"}){return Err("invalid AVI/OpenDML RIFF segment".into())}
   for c in chunks(&mut f,pos+12,end,usize::MAX)?{if list(&mut f,c,b"hdrl")?{if segments!=0||hdrl.replace(c).is_some(){return Err("duplicate hdrl".into())}}else if list(&mut f,c,b"movi")?{movis.push(c);}}
   pos=end+(len&1);segments+=1;
  }
  if pos!=size||movis.is_empty(){return Err("missing movi".into())}
  let h=hdrl.ok_or("missing hdrl")?;let mut main=None;let mut streams=Vec::new();
  for c in chunks(&mut f,h.pos+4,h.pos+h.len,64)?{if c.tag==*b"avih"{if main.replace(payload(&mut f,c,56,56)?).is_some(){return Err("duplicate avih".into())}}else if list(&mut f,c,b"strl")?{let mut sh=None;let mut sf=None;for x in chunks(&mut f,c.pos+4,c.pos+c.len,32)?{if x.tag==*b"strh"{if sh.replace(payload(&mut f,x,56,56)?).is_some(){return Err("duplicate strh".into())}}else if x.tag==*b"strf"{if sf.replace(payload(&mut f,x,16,256)?).is_some(){return Err("duplicate strf".into())}}}streams.push((sh.ok_or("missing strh")?,sf.ok_or("missing strf")?));}}
  let main=main.ok_or("missing avih")?;if !(1..=2).contains(&streams.len())||u32le(&main,24) as usize!=streams.len(){return Err("AVI requires one video and optional PCM audio stream".into())}
  let (v,vf)=&streams[0];let fps=u32le(v,24);let scale=u32le(v,20);let count=u32le(v,32);let width=u32le(&main,32);let height=u32le(&main,36);
  if &v[..8]!=b"vidsMJPG"||scale==0||fps==0||u32le(v,28)!=0||count==0||width==0||height==0||u64::from(width)*u64::from(height)>128*1024*1024/4||vf.len()<40||u32le(vf,0)!=40||u32le(vf,4)!=width||u32le(vf,8)!=height||u16le(vf,12)!=1||u16le(vf,14)!=24||&vf[16..20]!=b"MJPG"{return Err("unsupported MJPEG AVI video profile".into())}
  if let Some((a,af))=streams.get(1){
   if &a[..4]!=b"auds"||u32le(a,20)!=1&&u32le(a,20)!=4||u32le(a,28)!=0||u32le(a,44)!=4||af.len()<16||u16le(af,0)!=1||u16le(af,2)!=2||u32le(af,4)!=48000||u32le(af,8)!=192000||u16le(af,12)!=4||u16le(af,14)!=16{return Err("unsupported AVI audio profile".into())}
   if u32le(a,24)!=48000&&u32le(a,24)!=192000{return Err("unsupported AVI audio timebase".into())}
  }
  let mut video=Vec::new();let mut audio=Vec::new();let mut audio_offsets=vec![0u64];
  for m in movis{let mut ranges=vec![(m.pos+4,m.pos+m.len)];while let Some((mut at,end))=ranges.pop(){
   while at<end{if end-at<8{return Err("truncated movi".into())}let b=read(&mut f,at,8)?;let len=u32le(&b,4) as u64;let c=Chunk{tag:b[..4].try_into().unwrap(),pos:at+8,len};at=c.pos+len+(len&1);if at>end{return Err("truncated AVI packet".into())}
    match &c.tag{
     b"00dc"|b"00db"=>{if !(4..=MAX_PACKET).contains(&c.len){return Err("invalid AVI video packet".into())}video.push(c);},
     b"01wb" if streams.len()==2=>{if c.len==0||c.len%4!=0{return Err("invalid AVI audio packet".into())}audio.push(c);audio_offsets.push(audio_offsets.last().copied().unwrap().checked_add(c.len).ok_or("PCM offset overflow")?);},
     b"LIST" if list(&mut f,c,b"rec ")?=>{ranges.push((at,end));at=c.pos+4;ranges.push((at,c.pos+c.len));break;},
     b"JUNK"|b"ix00"|b"ix01"=>{},_=>return Err("unsupported AVI packet layout".into())
    }
   }
  }}
  if video.is_empty()||segments==1&&video.len()!=count as usize||streams.len()==2&&audio.is_empty(){return Err("AVI packet count mismatch".into())}
  Ok(Self{fps,scale,width,height,video:std::sync::Arc::new(video),audio:std::sync::Arc::new(audio),audio_offsets:std::sync::Arc::new(audio_offsets),pts_us:None,duration_us:None,direct:None})
 }
 fn open_native_dib444(f:&mut File,size:u64)->R<Self>{
  let h=read(f,0,224)?;let u=|i|u32le(&h,i);let t=|i:usize,b:&[u8;4]|&h[i..i+4]==b;
  let (w,hh,fps,count)=(u(64),u(68),u(132),u(48));
  if !(1..=512).contains(&w)||!(1..=512).contains(&hh)||!(1..=30).contains(&fps)||!(2..=33).contains(&count){return Err("native DIB dimensions/time".into())}
  let stride=(w*3+3)&!3;let bytes=stride*hh;let chunk=8+u64::from(bytes);let idx=224+u64::from(count)*chunk;
  if size!=idx+8+u64::from(count)*16||!t(0,b"RIFF")||u64::from(u(4))+8!=size||!t(8,b"AVI ")||!t(12,b"LIST")||u(16)!=192||!t(20,b"hdrl")||!t(24,b"avih")||u(28)!=56||u(32)!=1_000_000/fps||u(56)!=1||!t(88,b"LIST")||u(92)!=116||!t(96,b"strl")||!t(100,b"strh")||u(104)!=56||!t(108,b"vids")||!t(112,b"DIB ")||u(128)!=1||u(136)!=0||u(140)!=count||!t(164,b"strf")||u(168)!=40||u(172)!=40||u(176)!=w||u(180)!=hh||u(184)!=0x00180001||u(188)!=0||u(192)!=bytes||!t(212,b"LIST")||u64::from(u(216))!=4+u64::from(count)*chunk||!t(220,b"movi"){return Err("native DIB header".into())}
  let ih=read(f,idx,8)?;if &ih[..4]!=b"idx1"||u32le(&ih,4)!=count*16{return Err("native DIB index".into())}
  let mut video=Vec::new();for i in 0..u64::from(count){let at=224+i*chunk;let c=read(f,at,8)?;let e=read(f,idx+8+i*16,16)?;if &c[..4]!=b"00db"||u32le(&c,4)!=bytes||&e[..4]!=b"00db"||u32le(&e,4)!=16||u64::from(u32le(&e,8))!=4+i*chunk||u32le(&e,12)!=bytes{return Err("native DIB frame/index mismatch".into())}video.push(Chunk{tag:*b"DIB ",pos:at+8,len:u64::from(bytes)});}
  Ok(Self{fps,scale:1,width:w,height:hh,video:std::sync::Arc::new(video),audio:std::sync::Arc::new(vec![]),audio_offsets:std::sync::Arc::new(vec![0]),pts_us:None,duration_us:None,direct:None})
 }
 fn dib_rgb444(&self,path:&str,index:usize)->R<image::RgbImage>{let c=*self.video.get(index).ok_or("native DIB frame")?;let stride=(self.width*3+3)&!3;if c.tag!=*b"DIB "||c.len!=u64::from(stride)*u64::from(self.height){return Err("native DIB size".into())}let mut f=File::open(path).map_err(|e|e.to_string())?;let b=read(&mut f,c.pos,c.len as usize)?;let mut rgb=image::RgbImage::new(self.width,self.height);for y in 0..self.height{for x in 0..self.width{let p=((self.height-1-y)*stride+x*3) as usize;rgb.put_pixel(x,y,image::Rgb([b[p+2],b[p+1],b[p]]));}}Ok(rgb)}
 pub(crate) fn metadata(&self)->serde_json::Value{serde_json::json!({"avi_profile":true,"direct_profile":self.is_direct(),"hdr_to_sdr":self.direct.as_ref().is_some_and(|d|d.backend()==3),"direct_backend":self.direct.as_ref().map(|d|d.backend()),"vfr_profile":self.pts_us.is_some(),"duration_us":self.duration_us,"first_pts_us":self.pts_us.as_ref().and_then(|p|p.first().copied()),"duration_ms":self.duration_ms(),"frame_count":self.frame_count(),"fps":if self.scale==1{serde_json::json!(self.fps)}else{serde_json::json!(self.fps as f64/self.scale as f64)},"fps_numerator":self.fps,"fps_denominator":self.scale,"width":self.width,"height":self.height,"has_audio":!self.audio.is_empty()})}
 pub fn frame_count(&self)->usize{self.pts_us.as_ref().map_or(self.video.len(),|p|p.len())}
 pub(crate) fn independent_decoder(&self)->Self{Self{direct:self.direct.as_ref().map(|d|d.independent()),..self.clone()}}
 pub(crate) fn is_direct(&self)->bool{self.direct.is_some()}
 // Preview clones share the decoder state but not the canonical dimensions.
 // The original index and export/paint callers retain full resolution.
 pub(crate) fn preview_scaled(&self,max_side:u32)->Self{
  let mut s=self.clone();let longest=self.width.max(self.height);
  if max_side>0&&longest>max_side&&self.direct.as_ref().is_some_and(|d|matches!(d.backend(),0|3)){
   s.direct=self.direct.as_ref().map(|d|d.preview_cuda());
   s.width=((u64::from(self.width)*u64::from(max_side)+u64::from(longest)/2)/u64::from(longest)).max(1) as u32;
   s.height=((u64::from(self.height)*u64::from(max_side)+u64::from(longest)/2)/u64::from(longest)).max(1) as u32;
  }s
 }
 pub(crate) fn can_read_next(&self,index:usize)->bool{index<self.frame_count()&&self.direct.as_ref().map_or(true,|d|d.can_read_next(index))}
 pub(crate) fn suspend_direct(&self){if let Some(d)=&self.direct{d.suspend();}}
 pub(crate) fn verify_original(&self)->R<()>{if let Some(d)=&self.direct{d.verify()?;}Ok(())}
 #[cfg(any(target_os="ios",target_os="macos"))]
 pub(crate) fn native_surface(&self,index:usize)->Option<crate::direct_video::ApplePixel>{self.direct.as_ref()?.frame_surface(index,self.width,self.height,self.pts_us.as_ref()?.as_slice())}
 pub(crate) fn rgba(&self,path:&str,index:usize)->R<image::RgbaImage>{if index>=self.frame_count(){return Err("video frame index".into())}if let Some(d)=&self.direct{return d.frame(index,self.width,self.height,self.pts_us.as_ref().ok_or("direct PTS index")?.as_slice())}if self.video.get(index).is_some_and(|c|c.tag==*b"DIB "){return Ok(image::DynamicImage::ImageRgb8(self.dib_rgb444(path,index)?).to_rgba8())}let b=self.jpeg(path,index)?;let mut r=image::ImageReader::with_format(std::io::Cursor::new(b),image::ImageFormat::Jpeg);let mut lim=image::Limits::default();lim.max_image_width=Some(self.width);lim.max_image_height=Some(self.height);lim.max_alloc=Some(u64::from(self.width)*u64::from(self.height)*8);r.limits(lim);let im=r.decode().map_err(|e|e.to_string())?;if im.width()!=self.width||im.height()!=self.height{return Err("video frame dimensions mismatch".into())}Ok(im.to_rgba8())}
 fn open_direct(f:&mut File,size:u64)->R<Self>{
  let h=read(f,0,64)?;let (width,height,fps,scale,count,has)=(u32le(&h,8),u32le(&h,12),u32le(&h,16),u32le(&h,20),u32le(&h,24),u32le(&h,28));let duration=u64le(&h,32);let len=u64le(&h,40);let mtime=u64le(&h,48);let path_len=u32le(&h,56) as usize;
  if width==0||height==0||u64::from(width)*u64::from(height)>32*1024*1024||fps==0||scale==0||count==0||has>1||duration==0||duration>3_600_000_000_000||path_len==0||path_len>32768||u32le(&h,60)>3{return Err("direct video header".into())}
  let start=64+path_len as u64;let end=start+u64::from(count)*8;let pcm=if has==1{vfr_pcm_bytes(duration)?}else{0};if end.checked_add(pcm)!=Some(size){return Err("direct index length".into())}
  let path=std::path::PathBuf::from(String::from_utf8(read(f,64,path_len)?).map_err(|_|"direct path encoding")?);if !path.is_absolute()||!path.extension().and_then(|v|v.to_str()).is_some_and(|v|matches!(v.to_ascii_lowercase().as_str(),"mp4"|"mov"|"mkv"|"webm"|"avi"|"m4v"|"3gp"|"ts"|"mts"|"m2ts"|"mpg"|"mpeg"|"wmv"|"flv")){return Err("direct original path".into())}
  let direct=crate::direct_video::DirectVideo::new(path,len,mtime,u32le(&h,60))?;f.seek(SeekFrom::Start(start)).map_err(|e|e.to_string())?;let mut pts=Vec::new();let mut reader=std::io::BufReader::new(&mut *f);for _ in 0..count{let mut b=[0;8];reader.read_exact(&mut b).map_err(|e|e.to_string())?;let t=u64::from_le_bytes(b);if t>=duration||pts.last().is_some_and(|&p|p>t){return Err("direct index PTS".into())}pts.push(t);}
  Ok(Self{fps,scale,width,height,video:std::sync::Arc::new(vec![]),audio:std::sync::Arc::new(if pcm>0{vec![Chunk{tag:*b"01wb",pos:end,len:pcm}]}else{vec![]}),audio_offsets:std::sync::Arc::new(if pcm>0{vec![0,pcm]}else{vec![0]}),pts_us:Some(std::sync::Arc::new(pts)),duration_us:Some(duration),direct:Some(direct)})
 }
 pub fn duration_ms(&self)->u64{self.duration_ticks(1000).min(u64::MAX as u128) as u64}
 pub(crate) fn duration_ticks(&self,rate:u64)->u128{if let Some(us)=self.duration_us{(u128::from(us)*u128::from(rate)).div_ceil(1_000_000)}else{(self.video.len() as u128*u128::from(rate)*u128::from(self.scale)).div_ceil(u128::from(self.fps))}}
 pub(crate) fn exact_duration_us(&self)->Option<u64>{self.duration_us}
 // Extended clip holds the final image; audio becomes silent beyond source duration.
 pub fn frame_index(&self,time:[u64;2])->R<usize>{if time[1]==0{return Err("AVI time denominator is zero".into())}if let Some(pts)=&self.pts_us{let at=u128::from(time[0])*1_000_000/u128::from(time[1]);return Ok(pts.partition_point(|&p|u128::from(p)<=at).saturating_sub(1))}Ok((u128::from(time[0])*u128::from(self.fps)/(u128::from(time[1])*u128::from(self.scale))).min((self.video.len()-1) as u128) as usize)}
 pub fn jpeg(&self,path:&str,index:usize)->R<Vec<u8>>{let c=*self.video.get(index).ok_or("AVI frame index")?;if c.tag==*b"DIB "{let rgb=self.dib_rgb444(path,index)?;let mut out=Vec::new();image::codecs::jpeg::JpegEncoder::new_with_quality(&mut out,90).encode(rgb.as_raw(),self.width,self.height,image::ExtendedColorType::Rgb8).map_err(|e|e.to_string())?;return Ok(out)}let mut f=File::open(path).map_err(|e|e.to_string())?;let b=payload(&mut f,c,4,MAX_PACKET)?;if !b.starts_with(&[255,216])||!b.ends_with(&[255,217]){return Err("invalid AVI JPEG packet".into())}Ok(b)}
 pub fn pcm_len(&self)->u64{*self.audio_offsets.last().unwrap()}
 // Read a bounded page across packet boundaries, with binary search by byte offset.
 pub fn pcm_page(&self,f:&mut File,first:u64,out:&mut [u8])->R<usize>{
  if first>=self.pcm_len(){return Ok(0)}let mut n=0usize;let mut at=first;
  let mut i=self.audio_offsets.partition_point(|&v|v<=first)-1;
  while n<out.len()&&i<self.audio.len(){let c=self.audio[i];let skip=at-self.audio_offsets[i];let take=(c.len-skip).min((out.len()-n) as u64) as usize;f.seek(SeekFrom::Start(c.pos+skip)).map_err(|e|e.to_string())?;f.read_exact(&mut out[n..n+take]).map_err(|e|e.to_string())?;n+=take;at+=take as u64;i+=1;}
  Ok(n)
 }
 pub fn pcm(&self,path:&str,limit:usize)->R<Vec<u8>>{let size=self.audio.iter().map(|x|x.len).sum::<u64>();if size>limit as u64{return Err("AVI PCM exceeds cache limit".into())}let mut f=File::open(path).map_err(|e|e.to_string())?;let mut out=vec![0;size as usize];if self.pcm_page(&mut f,0,&mut out)?!=out.len(){return Err("short PCM read".into())}Ok(out)}
}
#[cfg(test)]mod tests{use super::*;
 #[test]fn native_dib444_roundtrip(){let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/native_dib444.avi");let a=AviSource::open(path).unwrap();assert_eq!((a.width,a.height,a.fps,a.frame_count(),a.duration_ms(),a.pcm_len()),(2,2,8,2,250,0));assert_eq!(a.dib_rgb444(path,0).unwrap().as_raw().as_slice(),&[255,0,0,0,255,0,0,0,255,255,255,255]);assert_eq!(a.rgba(path,1).unwrap().get_pixel(1,1).0,[255,0,255,255]);assert!(a.jpeg(path,0).unwrap().starts_with(&[255,216]));assert!(a.rgba(path,2).is_err());let mut b=std::fs::read(path).unwrap();b[224]=0;let file=std::env::temp_dir().join(format!("avs-dib444-bad-{}.avi",std::process::id()));std::fs::write(&file,b).unwrap();assert!(AviSource::open(file.to_str().unwrap()).is_err());std::fs::remove_file(file).unwrap();}

 #[test]fn long_writer_reader_roundtrip(){
  use std::io::BufWriter;
  let fixture=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");let source=AviSource::open(fixture).unwrap();let jpeg=source.jpeg(fixture,0).unwrap();
  let path=std::env::temp_dir().join(format!("avs-long-{}-{}.avi",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));
  let f=std::fs::OpenOptions::new().write(true).create_new(true).open(&path).unwrap();let mut out=crate::avi::Avi::new(BufWriter::new(f),32,24,30,MAX_FRAMES).unwrap();
  for _ in 0..MAX_FRAMES{out.frame(&jpeg,&[0;6400]).unwrap();}drop(out.finish().unwrap());
  let p=path.to_str().unwrap();let a=AviSource::open(p).unwrap();assert_eq!(a.frame_count(),1800);assert_eq!(a.duration_ms(),60000);assert_eq!(a.frame_index([1799,30]).unwrap(),1799);assert_eq!(a.jpeg(p,1799).unwrap(),jpeg);assert_eq!(a.pcm(p,1800*6400).unwrap().len(),1800*6400);assert_eq!(dimensions(&a.metadata()),Some([32,24]));std::fs::remove_file(path).unwrap();
 }
 #[test]fn external_fixture(){let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");let a=AviSource::open(path).unwrap();assert_eq!((a.fps,a.width,a.height,a.duration_ms()),(30,32,24,167));assert_eq!([0,33,34,66,67,133,134,999].map(|t|a.frame_index([t,1000]).unwrap()),[0,0,1,1,2,3,4,4]);assert_eq!(a.frame_index([1,30]).unwrap(),1);assert!(a.frame_index([0,0]).is_err());assert_ne!(a.jpeg(path,0).unwrap(),a.jpeg(path,1).unwrap());let p=a.pcm(path,32000).unwrap();assert_eq!(p.len(),32000);assert_eq!(&p[..4],&[176,4,80,251]);assert!(p[25600..].iter().all(|&x|x==0));assert!(a.pcm(path,31999).is_err());}
}

#[cfg(test)]mod streaming_import_tests{use super::*;use std::io::Write;
 #[test]fn avix_sparse_over_512_mib_and_pcm_page(){
  let fixture=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");let old=AviSource::open(fixture).unwrap();let bytes=std::fs::read(fixture).unwrap();let mut pos=12;let movi=loop{let n=u32le(&bytes,pos+4) as usize;let end=pos+8+n+(n&1);if &bytes[pos..pos+4]==b"LIST"&&&bytes[pos+8..pos+12]==b"movi"{break &bytes[pos..end]}pos=end;};
  let path=std::env::temp_dir().join(format!("avs-avix-{}.avi",std::process::id()));let mut out=std::fs::OpenOptions::new().write(true).create_new(true).open(&path).unwrap();out.write_all(&bytes).unwrap();let junk=520u32*1024*1024;let segment=4+8+junk+movi.len() as u32;out.write_all(b"RIFF").unwrap();out.write_all(&segment.to_le_bytes()).unwrap();out.write_all(b"AVIXJUNK").unwrap();out.write_all(&junk.to_le_bytes()).unwrap();out.seek(SeekFrom::Current(junk as i64)).unwrap();out.write_all(movi).unwrap();drop(out);
  let p=path.to_str().unwrap();let a=AviSource::open(p).unwrap();assert_eq!(a.frame_count(),old.frame_count()*2);assert_eq!(a.jpeg(p,old.frame_count()).unwrap(),old.jpeg(fixture,0).unwrap());let mut f=File::open(p).unwrap();let mut page=[0u8;16];let offset=old.pcm_len()-8;assert_eq!(a.pcm_page(&mut f,offset,&mut page).unwrap(),16);let pcm=old.pcm(fixture,32000).unwrap();assert_eq!(&page[..8],&pcm[pcm.len()-8..]);assert_eq!(&page[8..],&pcm[..8]);drop(f);std::fs::remove_file(path).unwrap();
 }
}

#[cfg(test)]mod vfr242_tests{use super::*;use std::io::Write;
 #[test]fn variable_pts_pcm_pages_and_duration(){
  let root=std::env::temp_dir().join(format!("avs-vfr242-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&root).unwrap();
  let fixture=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");let src=AviSource::open(fixture).unwrap();let spool=root.join("source.frames");let dest=root.join("source.avv");
  let mut f=File::create(&spool).unwrap();f.write_all(b"AVSJ242\0").unwrap();for n in [src.width,src.height,30,1,5,0]{f.write_all(&n.to_le_bytes()).unwrap();}f.write_all(&340001u64.to_le_bytes()).unwrap();
  for (i,pts) in [0u64,40000,120000,140000,300000].into_iter().enumerate(){let jpeg=src.jpeg(fixture,i).unwrap();f.write_all(&pts.to_le_bytes()).unwrap();f.write_all(&(jpeg.len() as u32).to_le_bytes()).unwrap();f.write_all(&jpeg).unwrap();}drop(f);
  assert_eq!(crate::wave::mux_mobile_video(&spool,None,&dest).unwrap(),5);let path=dest.to_str().unwrap();let v=AviSource::open(path).unwrap();assert_eq!(v.duration_ticks(1000),341);assert_eq!(v.pcm_len(),0);assert_eq!(v.metadata()["vfr_profile"],true);
  assert_eq!([0,39,40,119,120,139,140,299,300,900].map(|t|v.frame_index([t,1000]).unwrap()),[0,0,1,1,2,2,3,3,4,4]);for i in 0..5{assert_eq!(v.jpeg(path,i).unwrap(),src.jpeg(fixture,i).unwrap());}
  let (_,ticks,meta)=crate::media_source::probe(path,1000).unwrap();assert_eq!(ticks,341);assert_eq!(meta["duration_us"],340001);
  let audio=root.join("audio.wav");let mut wav=File::create(&audio).unwrap();let pcm_frames=16321u32;let bytes=pcm_frames*4;wav.write_all(b"RIFF").unwrap();wav.write_all(&(36+bytes).to_le_bytes()).unwrap();wav.write_all(b"WAVEfmt ").unwrap();wav.write_all(&16u32.to_le_bytes()).unwrap();wav.write_all(&1u16.to_le_bytes()).unwrap();wav.write_all(&2u16.to_le_bytes()).unwrap();wav.write_all(&48000u32.to_le_bytes()).unwrap();wav.write_all(&192000u32.to_le_bytes()).unwrap();wav.write_all(&4u16.to_le_bytes()).unwrap();wav.write_all(&16u16.to_le_bytes()).unwrap();wav.write_all(b"data").unwrap();wav.write_all(&bytes.to_le_bytes()).unwrap();for _ in 0..pcm_frames{wav.write_all(&[0,64,0,192]).unwrap();}drop(wav);
  let mut f=std::fs::OpenOptions::new().write(true).open(&spool).unwrap();f.seek(SeekFrom::Start(28)).unwrap();f.write_all(&1u32.to_le_bytes()).unwrap();drop(f);let sound=root.join("sound.avv");crate::wave::mux_mobile_video(&spool,Some(&audio),&sound).unwrap();let av=AviSource::open(sound.to_str().unwrap()).unwrap();assert_eq!(av.pcm_len(),u64::from(bytes));let mut file=File::open(&sound).unwrap();let mut page=[0u8;16];assert_eq!(av.pcm_page(&mut file,65520,&mut page).unwrap(),0);assert_eq!(av.pcm_page(&mut file,bytes as u64-16,&mut page).unwrap(),16);for pair in page.chunks_exact(4){assert!((i16::from_le_bytes(pair[..2].try_into().unwrap()) as i32-16384).abs()<=2);assert!((i16::from_le_bytes(pair[2..].try_into().unwrap()) as i32+16384).abs()<=2);}drop(file);
  let mut b=std::fs::read(&dest).unwrap();b.push(0);std::fs::write(&dest,&b).unwrap();assert!(AviSource::open(path).is_err());std::fs::remove_dir_all(root).unwrap();
 }
}

#[cfg(test)]mod preview_scaled431_tests{use super::*;
 #[test]fn preview_clone_never_changes_canonical_dimensions(){let path=std::path::PathBuf::from(concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi"));let mut v=AviSource::open(path.to_str().unwrap()).unwrap();let m=std::fs::metadata(&path).unwrap();v.direct=Some(crate::direct_video::DirectVideo::new(path,m.len(),m.modified().unwrap().duration_since(std::time::UNIX_EPOCH).unwrap().as_millis() as u64,0).unwrap());v.width=3840;v.height=2160;let p=v.preview_scaled(960);assert_eq!((p.width,p.height),(960,540));assert_eq!((v.width,v.height),(3840,2160));let full=v.preview_scaled(0);assert_eq!((full.width,full.height),(3840,2160));assert_eq!(v.frame_count(),p.frame_count());}
}

/// Bounded source-frame sampling for local vision analysis (not motion inference).
pub(crate) fn vision_frames458(path:&str)->R<serde_json::Value>{vision_frames462(path,None)}
pub(crate) fn vision_frames462(path:&str,range:Option<[u64;2]>)->R<serde_json::Value>{
 let source=AviSource::open(path)?.preview_scaled(384);source.verify_original()?;
 let duration=u64::try_from(source.duration_ticks(1_000_000)).map_err(|_|"vision source duration")?;
 if duration==0||duration>3_600_000_000_000{return Err("vision source duration".into())}
 let [start,end]=range.unwrap_or([0,duration]);
 if start>=end||end>duration{return Err("vision sample range outside source duration".into())}
 let timestamp=|index:usize|source.pts_us.as_ref().map(|pts|pts[index]).unwrap_or_else(||((index as u128)*u128::from(source.scale)*1_000_000/u128::from(source.fps)) as u64);
 let mut rows=Vec::new();let mut previous=None;
 for i in 0..4u64{
  let requested=start+(end-start)*(2*i+1)/8;
  let mut index=source.frame_index([requested,1_000_000])?;
  // The active frame may start before the requested range. Use the next
  // actual frame only if its timestamp is inside the selected interval.
  if timestamp(index)<start&&index+1<source.frame_count(){index+=1;}
  let time=timestamp(index);
  if time<start||time>=end{continue}
  if previous.is_some_and(|last|last>=time){continue}
  previous=Some(time);
  let frame=source.rgba(path,index)?;let (w,h)=frame.dimensions();let longest=w.max(h);
  let rgb=image::DynamicImage::ImageRgba8(frame).to_rgb8();
  let small=if longest>384{let w=((u64::from(w)*384+u64::from(longest)/2)/u64::from(longest)).max(1) as u32;let h=((u64::from(h)*384+u64::from(longest)/2)/u64::from(longest)).max(1) as u32;image::imageops::resize(&rgb,w,h,image::imageops::FilterType::Triangle)}else{rgb};
  let mut png=std::io::Cursor::new(Vec::new());image::DynamicImage::ImageRgb8(small).write_to(&mut png,image::ImageFormat::Png).map_err(|e|e.to_string())?;
  rows.push(serde_json::json!({"time_us":time,"png":png.into_inner()}));
 }
 source.verify_original()?;if rows.is_empty(){return Err("no vision source frame".into())}
 Ok(serde_json::json!({"frames":rows,"duration_us":duration}))
}
#[cfg(test)] mod vision458_tests{
 use super::*;
 #[test]fn samples_real_avi(){let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");let v=vision_frames458(path).unwrap();let rows=v["frames"].as_array().unwrap();assert!(!rows.is_empty()&&rows.len()<=4);assert!(rows.windows(2).all(|w|w[0]["time_us"].as_u64()<w[1]["time_us"].as_u64()));for row in rows{let bytes:Vec<u8>=serde_json::from_value(row["png"].clone()).unwrap();let im=image::load_from_memory_with_format(&bytes,image::ImageFormat::Png).unwrap();assert!(im.width().max(im.height())<=384);}}
}

#[cfg(test)] mod vision462_range_tests {
 use super::*;
 #[test] fn selected_range_and_rejection(){
  let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");
  let src=AviSource::open(path).unwrap();let duration=src.duration_ticks(1_000_000) as u64;
  let start=duration/3;let rows=vision_frames462(path,Some([start,duration])).unwrap();
  let frames=rows["frames"].as_array().unwrap();assert!(!frames.is_empty()&&frames.len()<=4);
  assert!(frames.iter().all(|v|{let t=v["time_us"].as_u64().unwrap();t>=start&&t<duration}));
  assert!(vision_frames462(path,Some([0,duration+1])).is_err());
  assert!(vision_frames462(path,Some([start,start])).is_err());
 }
}
