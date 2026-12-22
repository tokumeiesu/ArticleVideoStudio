//! Optional cooperative export control. Only a caller-owned sibling job directory is used.
use std::{fs::{self,File,OpenOptions},io::{Write,Seek,SeekFrom},path::{Path,PathBuf}};
pub(crate) struct Job{dir:Option<PathBuf>,progress:Option<File>}
impl Job{
 pub(crate) fn directory(&self)->Option<&Path>{self.dir.as_deref()}
 pub(crate) fn open(output:&Path,control:Option<&str>)->Result<Self,String>{
  let Some(control)=control else{return Ok(Self{dir:None,progress:None})};
  let dir=Path::new(control);
  if dir.parent()!=output.parent()||!dir.file_name().and_then(|s|s.to_str()).is_some_and(|s|s.starts_with(".export-job-"))||!fs::symlink_metadata(dir).map_err(|e|e.to_string())?.file_type().is_dir(){return Err("invalid export control directory".into())}
  let progress=OpenOptions::new().write(true).create_new(true).open(dir.join("progress.txt")).map_err(|e|e.to_string())?;
  let mut job=Self{dir:Some(dir.to_path_buf()),progress:Some(progress)};job.report(0,0)?;job.check()?;Ok(job)
 }
 pub(crate) fn check(&self)->Result<(),String>{if let Some(dir)=&self.dir{match fs::symlink_metadata(dir.join("cancel")){Ok(_)=>return Err("export cancelled".into()),Err(e) if e.kind()==std::io::ErrorKind::NotFound=>{},Err(e)=>return Err(e.to_string())}}Ok(())}
 pub(crate) fn report(&mut self,done:usize,total:usize)->Result<(),String>{if let Some(file)=&mut self.progress{file.seek(SeekFrom::Start(0)).and_then(|_|file.set_len(0)).and_then(|_|writeln!(file,"{done} {total}")).and_then(|_|file.flush()).map_err(|e|e.to_string())?;}Ok(())}
}
#[cfg(test)]mod tests{use super::*;
 #[test]fn progress_and_cancel(){let root=std::env::temp_dir().join(format!("avs-job-{}-{:?}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));fs::create_dir(&root).unwrap();let dir=root.join(".export-job-test");fs::create_dir(&dir).unwrap();let out=root.join("movie");let mut j=Job::open(&out,dir.to_str()).unwrap();j.report(1,3).unwrap();assert_eq!(fs::read_to_string(dir.join("progress.txt")).unwrap(),"1 3\n");assert!(Job::open(&out,dir.to_str()).is_err());fs::write(dir.join("cancel"),b"").unwrap();assert_eq!(j.check().unwrap_err(),"export cancelled");drop(j);fs::remove_dir_all(root).unwrap();}
}
