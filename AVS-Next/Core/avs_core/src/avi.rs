//! OpenDML MJPEG + interleaved PCM16 stereo. No platform codec or subprocess.
use std::io::{self,Write,Seek,SeekFrom};
const SEGMENT_BYTES:u64=1024*1024*1024;
const SUPER_CAPACITY:usize=8192;
fn invalid(msg:&str)->io::Error{io::Error::new(io::ErrorKind::InvalidInput,msg)}
fn u32w(w:&mut impl Write,v:u32)->io::Result<()>{w.write_all(&v.to_le_bytes())}
fn u16w(w:&mut impl Write,v:u16)->io::Result<()>{w.write_all(&v.to_le_bytes())}
fn start(w:&mut(impl Write+Seek),tag:&[u8;4])->io::Result<u64>{w.write_all(tag)?;let p=w.stream_position()?;u32w(w,0)?;Ok(p)}
fn end(w:&mut(impl Write+Seek),p:u64)->io::Result<()> {let e=w.stream_position()?;let size=e.checked_sub(p+4).ok_or_else(||invalid("chunk size"))?;let size=u32::try_from(size).map_err(|_|invalid("AVI chunk overflow"))?;w.seek(SeekFrom::Start(p))?;u32w(w,size)?;w.seek(SeekFrom::Start(e))?;if size%2!=0{w.write_all(&[0])?;}Ok(())}
fn list(w:&mut(impl Write+Seek),kind:&[u8;4])->io::Result<u64>{let p=start(w,b"LIST")?;w.write_all(kind)?;Ok(p)}
fn chunk(w:&mut(impl Write+Seek),tag:&[u8;4],data:&[u8])->io::Result<()> {let p=start(w,tag)?;w.write_all(data)?;end(w,p)}
fn words(w:&mut impl Write,values:&[u32])->io::Result<()>{for &v in values{u32w(w,v)?;}Ok(())}
fn stream_header(w:&mut(impl Write+Seek),kind:&[u8;4],handler:&[u8;4],scale:u32,rate:u32,length:u32,buffer:u32,sample_size:u32,width:u16,height:u16)->io::Result<()> {
 let p=start(w,b"strh")?;w.write_all(kind)?;w.write_all(handler)?;words(w,&[0,0,0,scale,rate,0,length,buffer,u32::MAX,sample_size])?;for v in [0,0,width,height]{u16w(w,v)?;}end(w,p)
}
struct Entry{tag:[u8;4],offset:u32,size:u32}
#[derive(Clone,Copy)]struct SuperEntry{offset:u64,size:u32,duration:u32}
fn reserve_super(w:&mut(impl Write+Seek),tag:&[u8;4])->io::Result<u64>{
 let p=start(w,b"indx")?;u16w(w,4)?;w.write_all(&[0,0])?;let count=w.stream_position()?;u32w(w,0)?;w.write_all(tag)?;words(w,&[0,0,0])?;w.write_all(&vec![0;SUPER_CAPACITY*16])?;end(w,p)?;Ok(count)
}
fn patch_super(w:&mut(impl Write+Seek),p:u64,entries:&[SuperEntry])->io::Result<()>{
 if entries.len()>SUPER_CAPACITY{return Err(invalid("OpenDML index capacity"))}let pos=w.stream_position()?;w.seek(SeekFrom::Start(p))?;u32w(w,entries.len() as u32)?;w.seek(SeekFrom::Start(p+20))?;for e in entries{w.write_all(&e.offset.to_le_bytes())?;words(w,&[e.size,e.duration])?;}w.seek(SeekFrom::Start(pos))?;Ok(())
}
pub struct Avi<W:Write+Seek>{w:W,riff:u64,movi:u64,entries:Vec<Entry>,count:u32,written:u32,fps:u32,scale:u32,first:bool,segment_bytes:u64,super_pos:[u64;2],super_entries:[Vec<SuperEntry>;2]}
impl<W:Write+Seek>Avi<W>{
 pub fn new(w:W,width:u32,height:u32,fps:u32,count:u32)->io::Result<Self>{Self::with_segment(w,width,height,fps,1,count,SEGMENT_BYTES)}
 pub(crate) fn rational(w:W,width:u32,height:u32,fps:u32,scale:u32,count:u32)->io::Result<Self>{Self::with_segment(w,width,height,fps,scale,count,SEGMENT_BYTES)}
 fn with_segment(mut w:W,width:u32,height:u32,fps:u32,scale:u32,count:u32,segment_bytes:u64)->io::Result<Self>{
  if width==0||height==0||width>4096||height>4096||fps==0||scale==0||u64::from(fps)>480*u64::from(scale)||u64::from(fps)<u64::from(scale)||count==0{return Err(invalid("AVI dimensions/time"))}
  let spf=(48000u64*u64::from(scale)).div_ceil(u64::from(fps)) as u32;let audio_count=u32::try_from(u128::from(count)*48000*u128::from(scale)/u128::from(fps)).map_err(|_|invalid("AVI audio stream duration exceeds 32-bit header"))?;let video_buffer=width*height*4+65536;let audio_buffer=spf*4;
  let riff=start(&mut w,b"RIFF")?;w.write_all(b"AVI ")?;let hdrl=list(&mut w,b"hdrl")?;
  let h=start(&mut w,b"avih")?;words(&mut w,&[(1_000_000u64*u64::from(scale)/u64::from(fps)) as u32,video_buffer.saturating_mul(fps.div_ceil(scale)).saturating_add(192000),0,0x10|0x100,count,0,2,video_buffer.max(audio_buffer),width,height,0,0,0,0])?;end(&mut w,h)?;
  let v=list(&mut w,b"strl")?;stream_header(&mut w,b"vids",b"MJPG",scale,fps,count,video_buffer,0,width as u16,height as u16)?;
  let f=start(&mut w,b"strf")?;words(&mut w,&[40,width,height])?;u16w(&mut w,1)?;u16w(&mut w,24)?;w.write_all(b"MJPG")?;words(&mut w,&[width*height*3,0,0,0,0])?;end(&mut w,f)?;let vs=reserve_super(&mut w,b"00dc")?;end(&mut w,v)?;
  let a=list(&mut w,b"strl")?;stream_header(&mut w,b"auds",&[0;4],4,192000,audio_count,audio_buffer,4,0,0)?;
  let f=start(&mut w,b"strf")?;u16w(&mut w,1)?;u16w(&mut w,2)?;words(&mut w,&[48000,192000])?;u16w(&mut w,4)?;u16w(&mut w,16)?;end(&mut w,f)?;let aus=reserve_super(&mut w,b"01wb")?;end(&mut w,a)?;
  let odml=list(&mut w,b"odml")?;let dmlh=start(&mut w,b"dmlh")?;u32w(&mut w,count)?;w.write_all(&[0;244])?;end(&mut w,dmlh)?;end(&mut w,odml)?;end(&mut w,hdrl)?;
  let movi=list(&mut w,b"movi")?;Ok(Self{w,riff,movi,entries:Vec::new(),count,written:0,fps,scale,first:true,segment_bytes,super_pos:[vs,aus],super_entries:[Vec::new(),Vec::new()]})
 }
 fn packet(&mut self,tag:[u8;4],data:&[u8])->io::Result<()> {
  let pos=self.w.stream_position()?;
  let offset=u32::try_from(pos-(self.movi+4)).map_err(|_|invalid("AVI offset"))?;let size=u32::try_from(data.len()).map_err(|_|invalid("AVI packet size"))?;
  chunk(&mut self.w,&tag,data)?;self.entries.push(Entry{tag,offset,size});Ok(())
 }
 pub(crate) fn pcm_frames(&self)->usize{let sample=|n:u32|u128::from(n)*48000*u128::from(self.scale)/u128::from(self.fps);(sample(self.written+1)-sample(self.written)) as usize}
 pub fn frame(&mut self,jpeg:&[u8],pcm:&[u8])->io::Result<()> {
  if self.written>=self.count||jpeg.len()<4||jpeg.len()>128*1024*1024||!jpeg.starts_with(&[255,216])||!jpeg.ends_with(&[255,217])||pcm.len()!=self.pcm_frames()*4{return Err(invalid("invalid AVI frame or PCM length"))}
  // Keep each RIFF segment below the 32-bit boundary and rotate only between frames.
  let pos=self.w.stream_position()?;let estimated=pos-(self.riff-4)+jpeg.len() as u64+pcm.len() as u64+128+(self.entries.len() as u64+2)*32;
  if !self.entries.is_empty()&&estimated>self.segment_bytes{self.close_segment()?;self.first=false;self.riff=start(&mut self.w,b"RIFF")?;self.w.write_all(b"AVIX")?;self.movi=list(&mut self.w,b"movi")?;}
  self.packet(*b"00dc",jpeg)?;self.packet(*b"01wb",pcm)?;self.written+=1;Ok(())
 }
 fn close_segment(&mut self)->io::Result<()> {
  end(&mut self.w,self.movi)?;
  if self.first{let idx=start(&mut self.w,b"idx1")?;for e in &self.entries{self.w.write_all(&e.tag)?;words(&mut self.w,&[0x10,e.offset,e.size])?;}end(&mut self.w,idx)?;}
  for (i,(tag,ix)) in [(*b"00dc",*b"ix00"),(*b"01wb",*b"ix01")].into_iter().enumerate(){
   if self.super_entries[i].len()>=SUPER_CAPACITY{return Err(invalid("OpenDML superindex full"))}
   let offset=self.w.stream_position()?;let p=start(&mut self.w,&ix)?;u16w(&mut self.w,2)?;self.w.write_all(&[0,1])?;let count=self.entries.iter().filter(|e|e.tag==tag).count() as u32;u32w(&mut self.w,count)?;self.w.write_all(&tag)?;self.w.write_all(&(self.movi+4).to_le_bytes())?;u32w(&mut self.w,0)?;
   for e in self.entries.iter().filter(|e|e.tag==tag){words(&mut self.w,&[e.offset+8,e.size])?;}end(&mut self.w,p)?;
   let size=(self.w.stream_position()?-offset) as u32;self.super_entries[i].push(SuperEntry{offset,size,duration:if i==0{count}else{self.entries.iter().filter(|e|e.tag==tag).map(|e|e.size/4).sum()}});
  }
  end(&mut self.w,self.riff)?;self.entries.clear();Ok(())
 }
 pub fn finish(mut self)->io::Result<W>{if self.written!=self.count{return Err(invalid("incomplete AVI"))}self.close_segment()?;for i in 0..2{patch_super(&mut self.w,self.super_pos[i],&self.super_entries[i])?;}self.w.flush()?;Ok(self.w)}
}
#[cfg(test)]mod tests{use super::*;use std::io::Cursor;
 #[test]fn sizes_index_and_padding(){let mut a=Avi::new(Cursor::new(Vec::new()),4,4,30,1).unwrap();assert!(a.frame(&[255,216,255,217],&[]).is_err());a.frame(&[255,216,0,255,217],&[0;6400]).unwrap();let b=a.finish().unwrap().into_inner();let n=|p:usize|u32::from_le_bytes(b[p..p+4].try_into().unwrap()) as usize;assert_eq!(n(4)+8,b.len());let m=b.windows(4).position(|x|x==b"movi").unwrap();let i=b.windows(4).position(|x|x==b"idx1").unwrap();assert_eq!(n(i+4),32);assert_eq!(n(i+16),4);assert_eq!(n(i+20),5);assert_eq!(&b[m+n(i+32)..m+n(i+32)+4],b"01wb");assert_eq!(n(i+36),6400);assert_eq!(b[m+4+8+5],0);}
 #[test]fn multiple_riff_segments(){let mut a=Avi::with_segment(Cursor::new(Vec::new()),4,4,30,1,4,270000).unwrap();for _ in 0..4{a.frame(&[255,216,0,255,217],&[0;6400]).unwrap();}let b=a.finish().unwrap().into_inner();assert!(b.windows(4).any(|x|x==b"AVIX"));assert!(b.windows(4).any(|x|x==b"ix00"));assert!(b.windows(4).any(|x|x==b"ix01"));}
 #[test]fn invalid_or_incomplete(){assert!(Avi::new(Cursor::new(Vec::new()),4,4,0,1).is_err());assert!(Avi::new(Cursor::new(Vec::new()),4,4,30,1).unwrap().finish().is_err());}
}
