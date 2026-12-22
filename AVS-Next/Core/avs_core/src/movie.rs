//! GPU RGBA frames -> MJPEG/PCM AVI (no intermediate PNG files). Staged privately, published as a directory.
use crate::{avi::Avi,frame_sequence,export_job::Job,wave::{PcmStream,FxExportPcm,quantize},Project};
use std::{fs,io::BufWriter,path::{Path,PathBuf}};
struct Stage{path:PathBuf,done:bool}
impl Drop for Stage{fn drop(&mut self){if !self.done{let _=fs::remove_dir_all(&self.path);}}}
pub fn export(p:&Project,path:&Path,start:i64,duration:i64,fps:u32,width:u32,height:u32,control:Option<&str>,fx_wave:Option<&str>)->Result<usize,String>{
 if ![24,25,30,48,50,60,120].contains(&fps)||width==0||height==0||width>4096||height>4096{return Err("invalid movie settings".into())}
 if path.file_name().is_none()||path.symlink_metadata().is_ok(){return Err("movie output directory already exists or invalid".into())}
 let mut job=Job::open(path,control)?;let plan=frame_sequence::prepare(p,start,duration,fps,width,height,&job)?;let count=plan.len();
 let mut wet=match fx_wave{Some(source)=>{let dir=control.ok_or("FX movie requires an export job")?;if Path::new(source)!=Path::new(dir).join("fx-mix.wav").as_path(){return Err("invalid staged FX WAV path".into())}Some(FxExportPcm::open(p,Path::new(source),start,duration)?)},None=>None};
 let mut pcm=if wet.is_none(){Some(PcmStream::open_export(p,start,duration)?)}else{None};job.check()?;
 let parent=path.parent().ok_or("missing movie output parent")?;let stem=path.file_name().ok_or("missing movie output name")?.to_string_lossy();
 let temp=parent.join(format!(".{stem}.partial"));fs::create_dir(&temp).map_err(|e|e.to_string())?;let mut stage=Stage{path:temp,done:false};
 let movie=stage.path.join("movie.avi");let f=fs::OpenOptions::new().write(true).create_new(true).open(&movie).map_err(|e|e.to_string())?;
 let mut avi=Avi::new(BufWriter::new(f),width,height,fps,count as u32).map_err(|e|e.to_string())?;
 let spf=(48000/fps) as usize;let mut samples=vec![0f32;spf*2];let mut bytes=vec![0u8;spf*4];let mut rng=0x8a7f31cd;let mut jpeg=Vec::new();let mut rgb=vec![0u8;width as usize*height as usize*3];
 let adapter=frame_sequence::walk(p,plan,width,height,&mut job,|index,_,rgba,changed|{
  if changed{
   for (src,dst) in rgba.chunks_exact(4).zip(rgb.chunks_exact_mut(3)){dst.copy_from_slice(&src[..3]);}
   jpeg.clear();image::codecs::jpeg::JpegEncoder::new_with_quality(&mut jpeg,90).encode(&rgb,width,height,image::ExtendedColorType::Rgb8).map_err(|e|e.to_string())?;
  }
  if let Some(wet)=&mut wet{wet.fill(index*spf,&mut samples)?;}else{pcm.as_mut().ok_or("missing movie PCM")?.pull(&mut samples)?;}for (s,b) in samples.iter().zip(bytes.chunks_exact_mut(2)){b.copy_from_slice(&quantize(*s,&mut rng).to_le_bytes());}
  avi.frame(&jpeg,&bytes).map_err(|e|e.to_string())?;Ok(())
 })?;
 let writer=avi.finish().map_err(|e|e.to_string())?;writer.get_ref().sync_all().map_err(|e|e.to_string())?;drop(writer);
 let metadata=serde_json::json!({"schema":1,"file":"movie.avi","video":"MJPEG","audio":"PCM16 stereo","width":width,"height":height,"fps":fps,"frames":count,"sample_rate":48000,"audio_frames":count*spf,"start":start,"requested_duration":duration,"tick_rate":p.tick_rate,"adapter":adapter,"intermediate_png":false,"external_fx":wet.is_some(),"requested_audio_frames":wet.as_ref().map(|v|v.frames())});
 fs::write(stage.path.join("movie.json"),serde_json::to_vec_pretty(&metadata).map_err(|e|e.to_string())?).map_err(|e|e.to_string())?;
 job.check()?;if path.symlink_metadata().is_ok(){return Err("movie output appeared during export".into())}fs::rename(&stage.path,path).map_err(|e|e.to_string())?;stage.done=true;Ok(count)
}
