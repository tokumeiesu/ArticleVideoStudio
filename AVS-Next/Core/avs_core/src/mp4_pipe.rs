//! Port of Foundation ContinuousFrameOutputV12431's bounded stdin producer.
//! Use the common GPU frame walker, not a second timeline or PNG sequence.
use crate::{frame_sequence,export_job::Job,Project};
use std::{fs,path::Path};
#[cfg(any(target_os="windows",target_os="linux",target_os="macos"))]
pub(crate) fn export(p:&Project,path:&Path,audio:&Path,exe:&str,codec:&str,hevc:bool,start:i64,duration:i64,fps:u32,w:u32,h:u32,control:&str)->Result<usize,String>{
 use std::{io::{Read,Write},process::{Command,Stdio},sync::{Arc,Mutex,atomic::{AtomicBool,Ordering}},thread,time::{Duration,Instant}};
 let allowed=if hevc { &["libx265","hevc_nvenc","hevc_qsv","hevc_amf","hevc_videotoolbox","hevc_vaapi"][..] } else { &["libx264","h264_nvenc","h264_qsv","h264_amf","h264_videotoolbox","h264_vaapi"][..] };
 let dir=Path::new(control);
 if !allowed.contains(&codec)||w%2!=0||h%2!=0||path!=dir.join("movie.partial.mp4")||!(audio==dir.join("mix.wav")||audio==dir.join("fx-mix.wav"))||path.symlink_metadata().is_ok()||!audio.is_file(){return Err("invalid MP4 pipe settings".into())}
 let parent=dir.parent().ok_or("MP4 job parent")?;let mut job=Job::open(&parent.join("mp4-pipe"),Some(control))?;
 let plan=frame_sequence::prepare(p,start,duration,fps,w,h,&job)?;let count=plan.len();
 let mut cmd=Command::new(exe);
 // Foundation Linux Fix35: initialize VAAPI, upload NV12 instead of handing
 // a CPU yuv420p frame to a hardware-surface-only encoder.
 let vaapi=matches!(codec,"h264_vaapi"|"hevc_vaapi");
 if vaapi{let node=crate::video_hardware::render_nodes().into_iter().next().ok_or("VAAPI render device unavailable")?;cmd.arg("-vaapi_device").arg(node);}
 cmd.args(["-hide_banner","-loglevel","error","-nostdin","-xerror","-n","-f","rawvideo","-pixel_format","rgba","-video_size",&format!("{w}x{h}"),"-framerate",&fps.to_string(),"-i","pipe:0","-protocol_whitelist","file","-i"]).arg(audio).args(["-map","0:v:0","-map","1:a:0","-c:v",codec]);
 if matches!(codec,"libx264"|"libx265"){cmd.args(["-preset","veryfast","-crf","20"]);}else{let b=((w as u64*h as u64*fps as u64/5) as f64*if hevc{0.65}else{1.}).round() as u64;cmd.args(["-b:v",&b.clamp(500000,100000000).to_string()]);}
 if vaapi{cmd.args(["-vf","format=nv12,hwupload"]);}else{cmd.args(["-pix_fmt","yuv420p"]);}if hevc{cmd.args(["-tag:v","hvc1"]);}
 cmd.args(["-c:a","aac","-b:a","192k","-ar","48000","-ac","2","-af","apad","-frames:v",&count.to_string(),"-t",&format!("{:.9}",count as f64/fps as f64),"-movflags","+faststart","-f","mp4"]).arg(path).stdin(Stdio::piped()).stdout(Stdio::null()).stderr(Stdio::piped());
 #[cfg(target_os="windows")]{use std::os::windows::process::CommandExt;cmd.creation_flags(0x08000000);}
 let mut child=cmd.spawn().map_err(|e|e.to_string())?;let mut input=child.stdin.take().unwrap();let mut stderr=child.stderr.take().unwrap();
 let diagnostics=thread::spawn(move||{let mut result=Vec::new();let mut b=[0u8;4096];while let Ok(n)=stderr.read(&mut b){if n==0{break}let take=n.min(8192usize.saturating_sub(result.len()));result.extend_from_slice(&b[..take]);}result});
 let child=Arc::new(Mutex::new(child));let stop=Arc::new(AtomicBool::new(false));let last=Arc::new(Mutex::new(Instant::now()));let timed=Arc::new(AtomicBool::new(false));
 let watch={let child=child.clone();let stop=stop.clone();let last=last.clone();let timed=timed.clone();let cancel=dir.join("cancel");thread::spawn(move||{while !stop.load(Ordering::Acquire){if cancel.exists()||last.lock().unwrap().elapsed()>Duration::from_secs(120){timed.store(true,Ordering::Release);let _=child.lock().unwrap().kill();break}thread::sleep(Duration::from_millis(100));}})};
 let result=frame_sequence::walk(p,plan,w,h,&mut job,|_,_,rgba,_|{*last.lock().unwrap()=Instant::now();input.write_all(rgba).map_err(|e|e.to_string())?;*last.lock().unwrap()=Instant::now();Ok(())});drop(input);
 if result.is_err(){let _=child.lock().unwrap().kill();}
 *last.lock().unwrap()=Instant::now();
 // Never wait while holding the child mutex: the watchdog can kill a stalled encoder.
 let status=loop{let state=child.lock().unwrap().try_wait();match state{Ok(Some(s))=>break Ok(s),Ok(None)=>thread::sleep(Duration::from_millis(50)),Err(e)=>{let _=child.lock().unwrap().kill();break Err(e.to_string())}}};
 stop.store(true,Ordering::Release);let _=watch.join();let err=diagnostics.join().unwrap_or_default();
 let checked:Result<usize,String>=(||{job.check()?;if timed.load(Ordering::Acquire){return Err("MP4 encoder stalled".into())}result?;if !status?.success(){return Err(format!("MP4 encoder: {}",String::from_utf8_lossy(&err)))}if fs::metadata(path).map_err(|e|e.to_string())?.len()<32{return Err("empty MP4".into())}Ok(count)})();
 if checked.is_err(){let _=fs::remove_file(path);}checked
}
#[cfg(not(any(target_os="windows",target_os="linux",target_os="macos")))]
pub(crate) fn export(_: &Project,_:&Path,_:&Path,_:&str,_:&str,_:bool,_:i64,_:i64,_:u32,_:u32,_:u32,_:&str)->Result<usize,String>{Err("desktop MP4 pipe unavailable".into())}
