//! Foundation DesktopSequentialVideoFix39: persistent decoder, bounded read,
//! restart on backward seek. No 30fps conversion or JPEG round-trip.
use std::{path::{Path,PathBuf},sync::{Arc,Mutex},time::UNIX_EPOCH};
type R<T>=Result<T,String>;
use crate::video_seek::unique_ordinal;
#[derive(Clone)]pub(crate) struct DirectVideo {path:PathBuf,len:u64,mtime:u64,backend:u32,preview_cuda:bool,state:Arc<Mutex<State>>,hardware_modes:Arc<Vec<Vec<String>>>}
#[derive(Default)]struct State{session:Option<Session>,last:Option<(usize,image::RgbaImage)>,seek_disabled:bool,recent:std::collections::VecDeque<(usize,image::RgbaImage)>,hardware_index:usize,preview_cuda:bool,dimensions:Option<(u32,u32)>,#[cfg(any(target_os="ios",target_os="macos"))] surface_disabled:bool}
impl DirectVideo {
 pub fn new(path:PathBuf,len:u64,mtime:u64,backend:u32)->R<Self>{let s=Self{path,len,mtime,backend,preview_cuda:false,state:Arc::new(Mutex::new(State::default())),hardware_modes:Arc::new(if backend==0{crate::video_hardware::decode_modes()}else{Vec::new()})};s.verify()?;Ok(s)}
 pub(crate) fn preview_cuda(&self)->Self{Self{preview_cuda:true,..self.clone()}}
 // Share immutable original metadata, never the mutable decoder cursor.
 pub(crate) fn independent(&self)->Self{Self{state:Arc::new(Mutex::new(State::default())),..self.clone()}}
 // Speculation must never reopen or seek a decoder solely to predict a frame.
 pub(crate) fn can_read_next(&self,index:usize)->bool{
  self.state.try_lock().ok().is_some_and(|s|s.session.as_ref().is_some_and(|v|v.next()==index))
 }
 pub fn backend(&self)->u32{self.backend}
 // Release decoder and CPU frames without losing the verified source/index or
 // hardware fallback history. Called by the compositor's bounded session pool.
 pub(crate) fn suspend(&self){if let Ok(mut state)=self.state.lock(){state.session=None;state.last=None;state.recent.clear();state.dimensions=None;}}
 pub fn verify(&self)->R<()> {let m=std::fs::metadata(&self.path).map_err(|e|e.to_string())?;if !m.is_file()||m.len()!=self.len||m.modified().map_err(|e|e.to_string())?.duration_since(UNIX_EPOCH).map_err(|e|e.to_string())?.as_millis()!=u128::from(self.mtime){return Err("direct video original changed; repair media".into())}Ok(())}
 // Prefer retained native surfaces for sequential playback. Large/backward
 // seeks retain the verified existing exact CPU path and its fast seek logic.
 #[cfg(any(target_os="ios",target_os="macos"))]
 pub(crate) fn frame_surface(&self,index:usize,w:u32,h:u32,pts:&[u64])->Option<ApplePixel>{
  if self.backend!=1||self.verify().is_err(){return None}
  let mut state=self.state.lock().ok()?;
  if state.surface_disabled{return None}
  if state.dimensions!=Some((w,h)){state.session=None;state.last=None;state.recent.clear();state.dimensions=Some((w,h));}
  let next=state.session.as_ref().map_or(0,Session::next);
  if index<next||index.saturating_sub(next)>8{return None}
  if state.session.is_none(){state.session=Session::open(&self.path,w,h,self.backend).ok();}
  let result=(||->R<ApplePixel>{
   let session=state.session.as_mut().ok_or("native decoder open")?;
   let Session::Apple(reader)=session else{return Err("not Apple decoder".into())};
   while reader.next<index{let (_,actual)=reader.raw(false)?;if actual.as_ref()!=pts.get(reader.next){return Err("native skipped PTS mismatch".into())}reader.next+=1;}
   let (pixel,actual)=reader.surface()?;
   if Some(&actual)!=pts.get(index){return Err("native surface PTS mismatch".into())}
   reader.next=index+1;Ok(pixel)
  })();
  match result{Ok(pixel)=>Some(pixel),Err(_)=>{state.session=None;state.surface_disabled=true;None}}
 }
 // Foundation Session.Read retains its last frame: repeated display ticks must not
 // restart the compressed decoder (e.g. 24fps source in a 60fps export).
 pub fn frame(&self,index:usize,w:u32,h:u32,pts:&[u64])->R<image::RgbaImage>{
  self.verify()?;let mut state=self.state.lock().map_err(|_|"direct decoder lock")?;
  if state.preview_cuda!=self.preview_cuda{state.session=None;state.last=None;state.recent.clear();state.hardware_index=0;state.seek_disabled=false;state.preview_cuda=self.preview_cuda;}
  let target=*pts.get(index).ok_or("direct frame PTS index")?;
  if state.dimensions!=Some((w,h)){state.session=None;state.last=None;state.recent.clear();state.dimensions=Some((w,h));}
  if let Some((i,frame))=&state.last{if *i==index&&frame.dimensions()==(w,h){return Ok(frame.clone())}}
  // Promote a scrub hit without moving the decoder cursor or duplicating a frame.
  if let Some(pos)=state.recent.iter().position(|(i,f)|*i==index&&f.dimensions()==(w,h)){
   let entry=state.recent.remove(pos).unwrap();let frame=entry.1.clone();state.recent.push_front(entry);return Ok(frame)
  }
  // Foundation Fix39/Fix41: seek only for a substantial forward jump or rewind.
  // Keep the ordinal index authoritative; reject ambiguous/mismatched seek output.
  // Foundation Fix42: prefer a real hardware decoder, but retain the same
  // CPU RGBA contract and exact PTS index. Failed modes are retired per source.
  let modes=&self.hardware_modes;
  let result:R<image::RgbaImage>=loop{
   if !self.preview_cuda&&modes.get(state.hardware_index).is_some_and(|m|m.windows(2).any(|a|a[0]=="-hwaccel_output_format"&&a[1]=="cuda")){state.hardware_index+=1;continue;}
   let hardware=modes.get(state.hardware_index).map(Vec::as_slice);
   let result:R<image::RgbaImage>=(||{
  let next=state.session.as_ref().map_or(0,Session::next);
  let far=next>index||index.saturating_sub(next)>=30&&target.saturating_sub(pts.get(next).copied().unwrap_or(0))>=3_000_000;

   if far&&target>=3_000_000&&!state.seek_disabled&&unique_ordinal(pts,target)==Some(index){
    state.session=None;
    match Session::seek_mode(&self.path,w,h,self.backend,index,pts,hardware){
     Ok((session,data))=>{state.session=Some(session);return image::RgbaImage::from_raw(w,h,data).ok_or("direct seek frame dimensions".into())},
     Err(e)=>{if hardware.is_some(){return Err(e)}state.seek_disabled=true;}
    }
   }
   if state.session.as_ref().map_or(true,|v|v.next()>index){state.session=None;state.session=Some(Session::open_mode(&self.path,w,h,self.backend,hardware)?);}
   let data=match state.session.as_mut().unwrap().read(index,pts){Ok(data)=>data,Err(e)=>{
    // An accelerated session can encounter a later PTS discontinuity. Retry once
    // with the original exact sequential path, never return a wrong ordinal.
    if hardware.is_some()||!state.session.as_ref().unwrap().accelerated(){return Err(e)}
    state.seek_disabled=true;state.session=None;state.session=Some(Session::open_mode(&self.path,w,h,self.backend,hardware)?);state.session.as_mut().unwrap().read(index,pts)?
   }};
   image::RgbaImage::from_raw(w,h,data).ok_or("direct frame dimensions".into())
   })();
   if result.is_err()&&hardware.is_some(){
    eprintln!("AVS_MEDIA hardware decode fallback: {}",result.as_ref().err().unwrap());
    state.session=None;state.hardware_index+=1;continue;
   }
   break result;
  };
  match result{Ok(frame)=>{
   // Reuse short backwards scrubs without reopening a codec. Count last+recent
   // against the same bounded per-source pixel budget (one large frame allowed).
   if let Some(old)=state.last.take(){state.recent.retain(|(i,_)|*i!=old.0&&*i!=index);state.recent.push_front(old);}
   let budget=(64*1024*1024usize).saturating_sub(frame.as_raw().len());
   while state.recent.len()>3||state.recent.iter().map(|(_,f)|f.as_raw().len()).sum::<usize>()>budget{state.recent.pop_back();}
   state.last=Some((index,frame.clone()));Ok(frame)
  },Err(e)=>{state.session=None;state.last=None;state.recent.clear();Err(e)}}
 }

}
#[cfg(any(target_os="windows",target_os="linux",target_os="macos"))]
struct DesktopSession {child:std::process::Child,rx:Option<std::sync::mpsc::Receiver<Vec<u8>>>,worker:Option<std::thread::JoinHandle<()>>,next:usize,pts_rx:Option<std::sync::mpsc::Receiver<u64>>,pts_worker:Option<std::thread::JoinHandle<()>>}
#[cfg(any(target_os="windows",target_os="linux",target_os="macos"))]
fn candidates()->Vec<PathBuf>{let mut v=Vec::new();if let Some(p)=std::env::var_os("AVS_FFMPEG"){v.push(p.into());}let name=if cfg!(windows){"ffmpeg.exe"}else{"ffmpeg"};if let Ok(p)=std::env::current_exe(){if let Some(parent)=p.parent(){v.push(parent.join(name));}}
 #[cfg(target_os="windows")]if let Some(p)=std::env::var_os("LOCALAPPDATA"){v.push(PathBuf::from(p).join("Microsoft/WinGet/Links/ffmpeg.exe"));}
 #[cfg(target_os="linux")]v.extend([PathBuf::from("/usr/bin/ffmpeg"),PathBuf::from("/usr/local/bin/ffmpeg")]);
 #[cfg(target_os="macos")]v.extend([PathBuf::from("/opt/homebrew/bin/ffmpeg"),PathBuf::from("/usr/local/bin/ffmpeg")]);
 v.push(name.into());v}
#[cfg(any(target_os="windows",target_os="linux",target_os="macos"))]
impl DesktopSession {
 fn open(path:&Path,w:u32,h:u32)->R<Self>{Self::open_at(path,w,h,None)}
 fn open_at(path:&Path,w:u32,h:u32,seek:Option<u64>)->R<Self>{Self::open_at_mode(path,w,h,seek,None,false)}
 fn open_at_mode(path:&Path,w:u32,h:u32,seek:Option<u64>,hardware:Option<&[String]>,hdr:bool)->R<Self>{use std::{io::{Read,BufRead,BufReader},process::{Command,Stdio},sync::mpsc::sync_channel};let size=(u64::from(w)*u64::from(h)*4) as usize;if size==0||size>128*1024*1024{return Err("direct frame budget".into())}
  let mut child=None;for exe in candidates(){let mut cmd=Command::new(exe);
   if let Some(args)=hardware{cmd.args(args);}
   // Validate hardware output against the exact original PTS even from frame zero.
   let seek=seek.or_else(||hardware.map(|_|0));
   if hdr {
    // The existing compositor is RGBA8 SDR. Preserve original compressed HDR,
    // tone map in linear light before the same RGBA contract. Do not request
    // NV12 hardware output, which would discard 10-bit precision first.
    let filter=format!("zscale=t=linear:npl=100,format=gbrpf32le,zscale=p=bt709,tonemap=tonemap=mobius:desat=2,zscale=t=bt709:m=bt709:r=limited,format=yuv444p,scale={w}:{h},settb=AVTB,showinfo=checksum=0");
    cmd.args(["-nostdin","-v","info","-xerror","-protocol_whitelist","file","-threads","2"]);
    if let Some(us)=seek {cmd.args(["-ss",&format!("{}.{:06}",us/1_000_000,us%1_000_000),"-copyts","-start_at_zero"]);}
    cmd.arg("-i").arg(path).args(["-map","0:V:0","-an","-sn","-dn","-filter_threads","1","-vf",&filter,"-fps_mode","passthrough","-threads:v","1","-pix_fmt","rgba","-f","rawvideo","pipe:1"]).stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::piped());
   }else if let Some(us)=seek{let cuda=hardware.is_some_and(|v|v.windows(2).any(|x|x[0]=="-hwaccel_output_format"&&x[1]=="cuda"));let filter=if cuda{format!("scale_cuda={w}:{h}:format=nv12,hwdownload,format=nv12,settb=AVTB,showinfo=checksum=0")}else{format!("scale={w}:{h},settb=AVTB,showinfo=checksum=0")};cmd.args(["-nostdin","-v","info","-xerror","-protocol_whitelist","file","-threads","2","-ss",&format!("{}.{:06}",us/1_000_000,us%1_000_000),"-copyts","-start_at_zero","-i"]).arg(path).args(["-map","0:V:0","-an","-sn","-dn","-filter_threads","1","-vf",&filter,"-fps_mode","passthrough","-threads:v","1","-pix_fmt","rgba","-f","rawvideo","pipe:1"]).stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::piped());}
   else{let cuda=hardware.is_some_and(|v|v.windows(2).any(|x|x[0]=="-hwaccel_output_format"&&x[1]=="cuda"));let filter=if cuda{format!("scale_cuda={w}:{h}:format=nv12,hwdownload,format=nv12")}else{format!("scale={w}:{h}")};cmd.args(["-nostdin","-v","error","-xerror","-protocol_whitelist","file","-threads","2","-i"]).arg(path).args(["-map","0:V:0","-an","-sn","-dn","-filter_threads","1","-vf",&filter,"-fps_mode","passthrough","-threads:v","1","-pix_fmt","rgba","-f","rawvideo","pipe:1"]).stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::null());}
   #[cfg(target_os="windows")]{use std::os::windows::process::CommandExt;cmd.creation_flags(0x08000000);}
   if let Ok(p)=cmd.spawn(){child=Some(p);break;}}
  let mut child=child.ok_or("FFmpeg direct decoder unavailable")?;let mut out=child.stdout.take().unwrap();let(tx,rx)=sync_channel(1);let worker=std::thread::spawn(move||{loop{let mut b=vec![0;size];if out.read_exact(&mut b).is_err()||tx.send(b).is_err(){break}}});
  let (pts_rx,pts_worker)=if let Some(err)=child.stderr.take(){let(tx,rx)=sync_channel(64);let worker=std::thread::spawn(move||{for line in BufReader::new(err).lines(){let Ok(line)=line else{break};if let Some(pts)=crate::video_seek::showinfo_pts(&line){if tx.send(pts).is_err(){break}}}});(Some(rx),Some(worker))}else{(None,None)};
  Ok(Self{child,rx:Some(rx),worker:Some(worker),next:0,pts_rx,pts_worker})
 }
 fn raw(&mut self)->R<(Vec<u8>,Option<u64>)>{let data=self.rx.as_ref().unwrap().recv_timeout(std::time::Duration::from_secs(30)).map_err(|_|"direct decoder EOF/timeout")?;let pts=match &self.pts_rx{Some(rx)=>Some(rx.recv_timeout(std::time::Duration::from_secs(5)).map_err(|_|"seek PTS EOF/timeout")?),None=>None};Ok((data,pts))}

}
#[cfg(any(target_os="windows",target_os="linux",target_os="macos"))]
impl Drop for DesktopSession {fn drop(&mut self){drop(self.rx.take());drop(self.pts_rx.take());let _=self.child.kill();let _=self.child.wait();if let Some(t)=self.worker.take(){let _=t.join();}if let Some(t)=self.pts_worker.take(){let _=t.join();}}}
// The descriptor explicitly records which decoder generated its PTS index.
// Never guess a different decoder's ordinal mapping on another OS.
enum Session {
 #[cfg(any(target_os="windows",target_os="linux",target_os="macos"))] Desktop(DesktopSession),
 #[cfg(any(target_os="ios",target_os="macos"))] Apple(AppleSession),
 #[cfg(target_os="android")] Android(AndroidSession),
 // Keep the enum inhabited on other targets without a direct adapter.
 Unsupported,
}
impl Session {
 fn open(path:&Path,w:u32,h:u32,backend:u32)->R<Self>{Self::open_mode(path,w,h,backend,None)}
 fn open_mode(path:&Path,w:u32,h:u32,backend:u32,hardware:Option<&[String]>)->R<Self>{match backend{
  #[cfg(any(target_os="windows",target_os="linux",target_os="macos"))] 0|3=>DesktopSession::open_at_mode(path,w,h,None,hardware,backend==3).map(Self::Desktop),
  #[cfg(any(target_os="ios",target_os="macos"))] 1=>AppleSession::open(path,w,h).map(Self::Apple),
  #[cfg(target_os="android")] 2=>AndroidSession::open(path,w,h).map(Self::Android),
  _=>Err("direct video decoder requires media repair on this OS".into())}}
 fn next(&self)->usize{match self{
  #[cfg(any(target_os="windows",target_os="linux",target_os="macos"))] Self::Desktop(v)=>v.next,
  #[cfg(any(target_os="ios",target_os="macos"))] Self::Apple(v)=>v.next,
  #[cfg(target_os="android")] Self::Android(v)=>v.next,
  Self::Unsupported=>0}}
 fn set_next(&mut self,n:usize){match self{
  #[cfg(any(target_os="windows",target_os="linux",target_os="macos"))] Self::Desktop(v)=>v.next=n,
  #[cfg(any(target_os="ios",target_os="macos"))] Self::Apple(v)=>v.next=n,
  #[cfg(target_os="android")] Self::Android(v)=>v.next=n,
  Self::Unsupported=>{}}}
 fn accelerated(&self)->bool{match self{
  #[cfg(any(target_os="windows",target_os="linux",target_os="macos"))] Self::Desktop(v)=>v.pts_rx.is_some(),
  #[cfg(any(target_os="ios",target_os="macos"))] Self::Apple(v)=>v.accelerated,
  #[cfg(target_os="android")] Self::Android(v)=>v.accelerated,
  Self::Unsupported=>false}}
 fn raw(&mut self,pixels:bool)->R<(Vec<u8>,Option<u64>)>{match self{
  #[cfg(any(target_os="windows",target_os="linux",target_os="macos"))] Self::Desktop(v)=>v.raw(),
  #[cfg(any(target_os="ios",target_os="macos"))] Self::Apple(v)=>v.raw(pixels),
  #[cfg(target_os="android")] Self::Android(v)=>v.raw(pixels),
  Self::Unsupported=>Err("direct video decoder unavailable".into())}}
 fn read(&mut self,index:usize,pts:&[u64])->R<Vec<u8>>{
  let mut data=Vec::new();while self.next()<=index{let n=self.next();let (b,actual)=self.raw(n==index)?;if let Some(actual)=actual{if Some(&actual)!=pts.get(n){return Err("direct decoder PTS mismatch; repair media".into())}}self.set_next(n+1);if n==index{data=b;}}
  Ok(data)
 }
 fn seek_mode(path:&Path,w:u32,h:u32,backend:u32,index:usize,pts:&[u64],hardware:Option<&[String]>)->R<(Self,Vec<u8>)>{
  let target=*pts.get(index).ok_or("seek target")?;let us=target.saturating_sub(2_000_000);
  let mut session=match backend{
   #[cfg(any(target_os="windows",target_os="linux",target_os="macos"))] 0|3=>Self::Desktop(DesktopSession::open_at_mode(path,w,h,Some(us),hardware,backend==3)?),
   #[cfg(any(target_os="ios",target_os="macos"))] 1=>Self::Apple(AppleSession::open_at(path,w,h,Some(us))?),
   #[cfg(target_os="android")] 2=>Self::Android(AndroidSession::open_at(path,w,h,Some(us))?),
   _=>return Err("fast seek unavailable".into())};
  let (first,actual)=session.raw(true)?;let start=unique_ordinal(pts,actual.ok_or("missing seek PTS")?).ok_or("ambiguous seek PTS")?;
  if start>index||start==0{return Err("seek did not advance to usable frame".into())}
  // A duplicate PTS anywhere in the traversed range prevents a guaranteed ordinal match.
  if pts[start..=index].windows(2).any(|p|p[0]==p[1]){return Err("duplicate seek PTS".into())}
  session.set_next(start+1);let data=if start==index{first}else{session.read(index,pts)?};Ok((session,data))
 }

}
#[cfg(any(target_os="ios",target_os="macos"))]
pub(crate) struct ApplePixel{owner:*mut std::ffi::c_void,surface:*mut std::ffi::c_void,release:unsafe extern "C" fn(*mut std::ffi::c_void)}
// Immutable retained CVPixelBuffer: the worker transfers exclusive ownership;
// renderer consumes it and waits for GPU completion before drop.
#[cfg(any(target_os="ios",target_os="macos"))]unsafe impl Send for ApplePixel{}
#[cfg(any(target_os="ios",target_os="macos"))]impl ApplePixel{pub(crate) fn surface(&self)->*mut std::ffi::c_void{self.surface}}
#[cfg(any(target_os="ios",target_os="macos"))]impl Drop for ApplePixel{fn drop(&mut self){unsafe{(self.release)(self.owner)}}}
// Symbols live in the existing Apple runner plugin. Dynamic lookup keeps the
// standalone Rust test/static archive independent of the Objective-C runner.
#[cfg(any(target_os="ios",target_os="macos"))]
mod apple {
 use super::*;use std::ffi::{c_char,c_void,CString};
 type Open=unsafe extern "C" fn(*const c_char,u32,u32)->*mut c_void;
 type OpenAt=unsafe extern "C" fn(*const c_char,u32,u32,u64)->*mut c_void;
 type Read=unsafe extern "C" fn(*mut c_void,*mut u8,usize,*mut u64)->i32;
 type Close=unsafe extern "C" fn(*mut c_void);
 extern "C"{fn dlsym(handle:*mut c_void,name:*const c_char)->*mut c_void;}
 pub(super) struct AppleSession{handle:*mut c_void,read_frame:Read,close:Close,size:usize,pub(super) next:usize,pub(super) accelerated:bool}
 // The native reader is exclusively owned and serialized by DirectVideo.state.
 unsafe impl Send for AppleSession{}
 impl AppleSession {
  pub(super) fn open(path:&Path,w:u32,h:u32)->R<Self>{Self::open_at(path,w,h,None)}
  pub(super) fn open_at(path:&Path,w:u32,h:u32,seek:Option<u64>)->R<Self>{let size=u64::from(w)*u64::from(h)*4;if size==0||size>128*1024*1024{return Err("Apple frame budget".into())}let path=CString::new(path.to_str().ok_or("Apple video path UTF8")?).map_err(|_|"Apple video path NUL")?;
   unsafe{let handle=(-2isize) as *mut c_void;let a=dlsym(handle,b"avs_next_apple_direct_open\0".as_ptr().cast());let b=dlsym(handle,b"avs_next_apple_direct_read\0".as_ptr().cast());let c=dlsym(handle,b"avs_next_apple_direct_close\0".as_ptr().cast());if a.is_null()||b.is_null()||c.is_null(){return Err("Apple direct decoder symbols unavailable".into())}
    let open:Open=std::mem::transmute(a);let read_frame:Read=std::mem::transmute(b);let close:Close=std::mem::transmute(c);let native=if let Some(us)=seek{let f=dlsym(handle,b"avs_next_apple_direct_open_at\0".as_ptr().cast());if f.is_null(){return Err("native seek symbol unavailable".into())}let open_at:OpenAt=std::mem::transmute(f);open_at(path.as_ptr(),w,h,us)}else{open(path.as_ptr(),w,h)};if native.is_null(){return Err("Apple direct decoder open failed".into())}Ok(Self{handle:native,read_frame,close,size:size as usize,next:0,accelerated:seek.is_some()})}
  }
  pub(super) fn surface(&mut self)->R<(ApplePixel,u64)>{unsafe{
   type ReadSurface=unsafe extern "C" fn(*mut c_void,*mut *mut c_void,*mut *mut c_void,*mut u64)->i32;
   let handle=(-2isize) as *mut c_void;let f=dlsym(handle,b"avs_next_apple_direct_surface\0".as_ptr().cast());let r=dlsym(handle,b"avs_next_apple_direct_surface_release\0".as_ptr().cast());
   if f.is_null()||r.is_null(){return Err("native surface symbols unavailable".into())}
   let read:ReadSurface=std::mem::transmute(f);let release:unsafe extern "C" fn(*mut c_void)=std::mem::transmute(r);
   let(mut owner,mut surface,mut pts)=(std::ptr::null_mut(),std::ptr::null_mut(),0);
   if read(self.handle,&mut owner,&mut surface,&mut pts)!=1||owner.is_null()||surface.is_null(){if !owner.is_null(){release(owner)}return Err("native decoder surface unavailable".into())}
   Ok((ApplePixel{owner,surface,release},pts))
  }}
  pub(super) fn raw(&mut self,pixels:bool)->R<(Vec<u8>,Option<u64>)>{let mut data=if pixels{vec![0;self.size]}else{Vec::new()};let mut actual=0;let (ptr,len)=if pixels{(data.as_mut_ptr(),data.len())}else{(std::ptr::null_mut(),0)};let rc=unsafe{(self.read_frame)(self.handle,ptr,len,&mut actual)};if rc!=1{return Err("native direct decoder EOF/error".into())}Ok((data,Some(actual)))}
 }
 impl Drop for AppleSession{fn drop(&mut self){unsafe{(self.close)(self.handle)}}}
}
#[cfg(any(target_os="ios",target_os="macos"))]use apple::AppleSession;

// JNI bridge is loaded by the Android runner; do not start a second process.
#[cfg(target_os="android")]
mod android {
 use super::*;use std::ffi::{c_char,c_void,CString};
 type Open=unsafe extern "C" fn(*const c_char,u32,u32)->*mut c_void;
 type OpenAt=unsafe extern "C" fn(*const c_char,u32,u32,u64)->*mut c_void;
 type Read=unsafe extern "C" fn(*mut c_void,*mut u8,usize,*mut u64)->i32;
 type Close=unsafe extern "C" fn(*mut c_void);
 #[link(name="dl")] extern "C"{fn dlopen(name:*const c_char,flags:i32)->*mut c_void;fn dlsym(handle:*mut c_void,name:*const c_char)->*mut c_void;fn dlclose(handle:*mut c_void)->i32;}
 pub(super) struct AndroidSession{library:*mut c_void,handle:*mut c_void,read_frame:Read,close:Close,size:usize,pub(super) next:usize,pub(super) accelerated:bool}
 // The native reader is exclusively owned and serialized by DirectVideo.state.
 unsafe impl Send for AndroidSession{}
 impl AndroidSession {
  pub(super) fn open(path:&Path,w:u32,h:u32)->R<Self>{Self::open_at(path,w,h,None)}
  pub(super) fn open_at(path:&Path,w:u32,h:u32,seek:Option<u64>)->R<Self>{let size=u64::from(w)*u64::from(h)*4;if size==0||size>128*1024*1024{return Err("Android frame budget".into())}let path=CString::new(path.to_str().ok_or("Android video path UTF8")?).map_err(|_|"Android video path NUL")?;
   unsafe{let handle=dlopen(b"libavs_android_video.so\0".as_ptr().cast(),2);if handle.is_null(){return Err("Android JNI decoder library unavailable".into())}let a=dlsym(handle,b"avs_next_android_direct_open\0".as_ptr().cast());let b=dlsym(handle,b"avs_next_android_direct_read\0".as_ptr().cast());let c=dlsym(handle,b"avs_next_android_direct_close\0".as_ptr().cast());if a.is_null()||b.is_null()||c.is_null(){dlclose(handle);return Err("Android direct decoder symbols unavailable".into())}
    let open:Open=std::mem::transmute(a);let read_frame:Read=std::mem::transmute(b);let close:Close=std::mem::transmute(c);let native=if let Some(us)=seek{let f=dlsym(handle,b"avs_next_android_direct_open_at\0".as_ptr().cast());if f.is_null(){dlclose(handle);return Err("native seek symbol unavailable".into())}let open_at:OpenAt=std::mem::transmute(f);open_at(path.as_ptr(),w,h,us)}else{open(path.as_ptr(),w,h)};if native.is_null(){dlclose(handle);return Err("Android direct decoder open failed".into())}Ok(Self{library:handle,handle:native,read_frame,close,size:size as usize,next:0,accelerated:seek.is_some()})}
  }
  pub(super) fn raw(&mut self,pixels:bool)->R<(Vec<u8>,Option<u64>)>{let mut data=if pixels{vec![0;self.size]}else{Vec::new()};let mut actual=0;let (ptr,len)=if pixels{(data.as_mut_ptr(),data.len())}else{(std::ptr::null_mut(),0)};let rc=unsafe{(self.read_frame)(self.handle,ptr,len,&mut actual)};if rc!=1{return Err("native direct decoder EOF/error".into())}Ok((data,Some(actual)))}
 }
 impl Drop for AndroidSession{fn drop(&mut self){unsafe{(self.close)(self.handle);dlclose(self.library);}}}
}
#[cfg(target_os="android")]use android::AndroidSession;

#[cfg(all(test,any(target_os="windows",target_os="linux",target_os="macos")))]
mod tests{
 use super::*;
 #[test]fn direct_sequence_and_backward_seek(){
  if !candidates().iter().any(|p|std::process::Command::new(p).arg("-version").output().is_ok_and(|r|r.status.success())){return}
  let path=PathBuf::from(concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi"));let m=std::fs::metadata(&path).unwrap();
  let mut source=DirectVideo::new(path,m.len(),m.modified().unwrap().duration_since(UNIX_EPOCH).unwrap().as_millis() as u64,0).unwrap();source.hardware_modes=Arc::new(Vec::new());
  let pts=[0,33333,66667,100000,133333];let first=source.frame(0,32,24,&pts).unwrap();let next=source.frame(1,32,24,&pts).unwrap();assert_ne!(first,next);assert_eq!(source.frame(1,32,24,&pts).unwrap(),next);assert_eq!(source.frame(0,32,24,&pts).unwrap(),first);assert_eq!(source.frame(1,32,24,&pts).unwrap(),next);
 }
}

#[cfg(all(test,any(target_os="windows",target_os="linux",target_os="macos")))]
#[test]
fn accelerated_vfr_seek_parity(){
 use std::process::Command;
 let Some(exe)=candidates().into_iter().find(|p|Command::new(p).arg("-version").output().is_ok_and(|r|r.status.success()))else{return};
 let dir=std::env::temp_dir().join(format!("avs-seek247-{}",std::process::id()));let _=std::fs::create_dir(&dir);let path=dir.join("seek.mp4");let _=std::fs::remove_file(&path);
 let status=Command::new(exe).args(["-v","error","-f","lavfi","-i","testsrc2=s=96x64:r=25:d=12","-vf","select='not(eq(mod(n,7),2))'","-fps_mode","vfr","-c:v","mpeg4","-g","25","-threads:v","1"]).arg(&path).status().unwrap();assert!(status.success());
 let pts:Vec<u64>=(0..300u64).filter(|n|n%7!=2).map(|n|n*40000).collect();let m=std::fs::metadata(&path).unwrap();let mut src=DirectVideo::new(path.clone(),m.len(),m.modified().unwrap().duration_since(UNIX_EPOCH).unwrap().as_millis() as u64,0).unwrap();src.hardware_modes=Arc::new(Vec::new());
 let mut reference=Session::open(&path,96,64,0).unwrap();let target=200;let expected=reference.read(target,&pts).unwrap();let actual=src.frame(target,96,64,&pts).unwrap();assert_eq!(actual.as_raw(),&expected);assert!(src.state.lock().unwrap().session.as_ref().unwrap().accelerated());
 let back=100;let mut reference=Session::open(&path,96,64,0).unwrap();assert_eq!(src.frame(back,96,64,&pts).unwrap().as_raw(),&reference.read(back,&pts).unwrap());let f=src.frame(back+1,96,64,&pts).unwrap();assert_eq!(src.frame(back+1,96,64,&pts).unwrap(),f);let cursor=src.state.lock().unwrap().session.as_ref().unwrap().next();let _=src.frame(back,96,64,&pts).unwrap();assert_eq!(src.state.lock().unwrap().session.as_ref().unwrap().next(),cursor);
 drop(src);drop(reference);let _=std::fs::remove_dir_all(dir);
}

#[cfg(all(test,any(target_os="windows",target_os="linux",target_os="macos")))]
#[test]
fn rejected_hardware_mode_retries_cpu_and_is_retired(){
 if !candidates().iter().any(|p|std::process::Command::new(p).arg("-version").output().is_ok_and(|r|r.status.success())){return}
 let path=PathBuf::from(concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi"));let m=std::fs::metadata(&path).unwrap();
 let mut src=DirectVideo::new(path.clone(),m.len(),m.modified().unwrap().duration_since(UNIX_EPOCH).unwrap().as_millis() as u64,0).unwrap();
 src.hardware_modes=Arc::new(vec![vec!["-hwaccel".into(),"avs-invalid-device".into()]]);
 let pts=[0,33333,66667,100000,133333];let mut cpu=Session::open(&path,32,24,0).unwrap();
 for i in 0..3{assert_eq!(src.frame(i,32,24,&pts).unwrap().as_raw(),&cpu.read(i,&pts).unwrap());}
 assert_eq!(src.state.lock().unwrap().hardware_index,1);
}

#[cfg(all(test,any(target_os="windows",target_os="linux",target_os="macos")))]
#[test]fn suspend_and_resize_preserve_exact_frames(){
 if !candidates().iter().any(|p|std::process::Command::new(p).arg("-version").output().is_ok_and(|r|r.status.success())){return}
 let path=PathBuf::from(concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi"));let m=std::fs::metadata(&path).unwrap();
 let mut src=DirectVideo::new(path,m.len(),m.modified().unwrap().duration_since(UNIX_EPOCH).unwrap().as_millis() as u64,0).unwrap();src.hardware_modes=Arc::new(Vec::new());let pts=[0,33333,66667,100000,133333];
 let a=src.frame(0,32,24,&pts).unwrap();let b=src.frame(1,32,24,&pts).unwrap();let small=src.frame(1,16,12,&pts).unwrap();assert_eq!(small.dimensions(),(16,12));assert_eq!(src.frame(1,32,24,&pts).unwrap(),b);
 src.suspend();{let state=src.state.lock().unwrap();assert!(state.session.is_none()&&state.last.is_none()&&state.recent.is_empty());}
 assert_eq!(src.frame(0,32,24,&pts).unwrap(),a);assert_eq!(src.frame(1,32,24,&pts).unwrap(),b);
}

#[cfg(all(test,any(target_os="windows",target_os="linux",target_os="macos")))]
#[test]
fn independent_placement_cursors334(){
 if !candidates().iter().any(|p|std::process::Command::new(p).arg("-version").output().is_ok_and(|r|r.status.success())){return}
 let path=PathBuf::from(concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi"));let m=std::fs::metadata(&path).unwrap();
 let mut a=DirectVideo::new(path.clone(),m.len(),m.modified().unwrap().duration_since(UNIX_EPOCH).unwrap().as_millis() as u64,0).unwrap();a.hardware_modes=Arc::new(Vec::new());let b=a.independent();
 assert!(!Arc::ptr_eq(&a.state,&b.state));assert!(Arc::ptr_eq(&a.hardware_modes,&b.hardware_modes));
 let pts=[0,33333,66667,100000,133333];let mut reference=Session::open(&path,32,24,0).unwrap();let expected:Vec<_>=(0..5).map(|i|reference.read(i,&pts).unwrap()).collect();
 for (i,j) in [(0,2),(1,3),(2,4)]{
  let (x,y)=std::thread::scope(|s|{let x=s.spawn(||a.frame(i,32,24,&pts));let y=s.spawn(||b.frame(j,32,24,&pts));(x.join().unwrap().unwrap(),y.join().unwrap().unwrap())});
  assert_eq!(x.as_raw(),&expected[i]);assert_eq!(y.as_raw(),&expected[j]);
 }
 let cursor=b.state.lock().unwrap().session.as_ref().unwrap().next();a.suspend();assert_eq!(b.state.lock().unwrap().session.as_ref().unwrap().next(),cursor);
 assert_eq!(b.frame(4,32,24,&pts).unwrap().as_raw(),&expected[4]);
}
