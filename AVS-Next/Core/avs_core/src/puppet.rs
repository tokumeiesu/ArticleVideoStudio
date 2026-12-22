use std::{fs::File,io::{Read,Seek,SeekFrom}};
use serde_json::Value;
use crate::{R,require};
/// INP1 container bounds and framing, matching the legacy reader. The native
/// commit compares non-JSON sections in chunks, never duplicates textures in RAM.
fn take(f:&mut File,buf:&mut [u8])->R<()> {f.read_exact(buf).map_err(|e|e.to_string())}
fn word(f:&mut File,max:u32)->R<u32>{let mut b=[0;4];take(f,&mut b)?;let n=u32::from_be_bytes(b);require(n<=max,"INP section limit")?;Ok(n)}
fn skip(f:&mut File,n:u64,size:u64)->R<()>{let pos=f.stream_position().map_err(|e|e.to_string())?;require(n<=size.saturating_sub(pos),"truncated INP section")?;f.seek(SeekFrom::Current(n as i64)).map_err(|e|e.to_string())?;Ok(())}
fn read(path:&str)->R<(File,u64,u64)>{
    let mut f=File::open(path).map_err(|e|e.to_string())?;
    let size=f.metadata().map_err(|e|e.to_string())?.len();require(size>=12&&size<=256*1024*1024,"INP size")?;
    let mut header=[0;8];take(&mut f,&mut header)?;require(&header==b"TRNSRTS\0","INP1 required")?;
    let n=word(&mut f,32*1024*1024)? as usize;require(12+n as u64<=size,"INP JSON size")?;
    let mut json=vec![0;n];take(&mut f,&mut json)?;let root:Value=serde_json::from_slice(&json).map_err(|e|e.to_string())?;require(root.get("nodes").is_some_and(Value::is_object),"INP nodes")?;
    let start=f.stream_position().map_err(|e|e.to_string())?;take(&mut f,&mut header)?;require(&header==b"TEX_SECT","INP texture section")?;
    for _ in 0..word(&mut f,4096)?{let n=word(&mut f,128*1024*1024)?;skip(&mut f,1+n as u64,size)?;}
    if f.stream_position().map_err(|e|e.to_string())?<size{take(&mut f,&mut header)?;require(&header==b"EXT_SECT","INP extension section")?;let mut names=std::collections::HashSet::new();for _ in 0..word(&mut f,4096)?{let n=word(&mut f,65536)? as usize;let mut name=vec![0;n];take(&mut f,&mut name)?;let name=String::from_utf8(name).map_err(|e|e.to_string())?;require(names.insert(name),"duplicate INP extension")?;let n=word(&mut f,128*1024*1024)?;skip(&mut f,n as u64,size)?;}}
    require(f.stream_position().map_err(|e|e.to_string())?==size,"trailing INP bytes")?;f.seek(SeekFrom::Start(start)).map_err(|e|e.to_string())?;Ok((f,start,size-start))
}
pub fn validate_edit(old:&str,new:&str)->R<()> {let (mut a,_,size)=read(old)?;let (mut b,_,other)=read(new)?;require(size==other,"INP texture/extension length changed")?;let mut x=[0u8;65536];let mut y=[0u8;65536];let mut left=size;while left>0{let n=left.min(x.len() as u64) as usize;take(&mut a,&mut x[..n])?;take(&mut b,&mut y[..n])?;require(x[..n]==y[..n],"INP texture/extension payload changed")?;left-=n as u64;}Ok(())}

/// Creating a puppet and adding one part are separate from ordinary edits.
pub fn validate_new(path:&str)->R<()> {read(path).map(|_|())}
fn texture_span(f:&mut File,start:u64)->R<(u32,u64)> {
    f.seek(SeekFrom::Start(start+8)).map_err(|e|e.to_string())?;
    let count=word(f,4096)?;let size=f.metadata().map_err(|e|e.to_string())?.len();
    for _ in 0..count {let n=word(f,128*1024*1024)?;skip(f,1+n as u64,size)?;}
    Ok((count,f.stream_position().map_err(|e|e.to_string())?))
}
fn compare_range(a:&mut File,ap:u64,b:&mut File,bp:u64,len:u64)->R<()> {
    a.seek(SeekFrom::Start(ap)).map_err(|e|e.to_string())?;b.seek(SeekFrom::Start(bp)).map_err(|e|e.to_string())?;
    let(mut x,mut y)=([0u8;65536],[0u8;65536]);let mut left=len;
    while left>0 {let n=left.min(65536) as usize;take(a,&mut x[..n])?;take(b,&mut y[..n])?;require(x[..n]==y[..n],"existing INP payload changed")?;left-=n as u64;}Ok(())
}
pub fn validate_append(old:&str,new:&str)->R<()> {
    let(mut a,ap,asz)=read(old)?;let(mut b,bp,bsz)=read(new)?;
    let(ac,ae)=texture_span(&mut a,ap)?;let(bc,be)=texture_span(&mut b,bp)?;
    require(bc==ac+1,"expected exactly one appended texture")?;
    let old_bytes=ae-ap-12;require(be-bp-12>=old_bytes+13,"appended texture too short")?;
    compare_range(&mut a,ap+12,&mut b,bp+12,old_bytes)?;
    b.seek(SeekFrom::Start(bp+12+old_bytes)).map_err(|e|e.to_string())?;let n=word(&mut b,128*1024*1024)?;
    let mut signature=[0u8;9];take(&mut b,&mut signature)?;require(n>=8&&signature==[0,137,80,78,71,13,10,26,10]&&be==bp+12+old_bytes+5+n as u64,"appended PNG texture required")?;
    let old_ext=ap+asz-ae;require(old_ext==bp+bsz-be,"INP extension length changed")?;compare_range(&mut a,ae,&mut b,be,old_ext)
}

#[cfg(test)]
mod append606_tests {
    use super::*;
    fn model(entries:&[(u8,&[u8])],extension:&[u8])->Vec<u8>{
        let root=br#"{"nodes":{"name":"Root"},"param":[]}"#;
        let mut out=b"TRNSRTS\0".to_vec();out.extend((root.len() as u32).to_be_bytes());out.extend(root);out.extend(b"TEX_SECT");out.extend((entries.len() as u32).to_be_bytes());
        for (kind,bytes) in entries{out.extend((bytes.len() as u32).to_be_bytes());out.push(*kind);out.extend_from_slice(bytes);}
        out.extend(b"EXT_SECT");out.extend(1u32.to_be_bytes());out.extend(1u32.to_be_bytes());out.push(b'x');out.extend((extension.len() as u32).to_be_bytes());out.extend(extension);out
    }
    #[test]fn append_one_png_preserves_all_old_sections(){
        let dir=std::env::temp_dir().join(format!("avs-inp606-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let a=dir.join("a.inx");let b=dir.join("b.inx");let old=b"old";let png=b"\x89PNG\r\n\x1a\n";
        std::fs::write(&a,model(&[(1,old)],b"vendor")).unwrap();std::fs::write(&b,model(&[(1,old),(0,png)],b"vendor")).unwrap();let ap=a.to_str().unwrap();let bp=b.to_str().unwrap();assert!(validate_append(ap,bp).is_ok());assert!(validate_edit(ap,bp).is_err());
        std::fs::write(&b,model(&[(1,b"bad"),(0,png)],b"vendor")).unwrap();assert!(validate_append(ap,bp).is_err());std::fs::write(&b,model(&[(1,old),(0,png)],b"tamper")).unwrap();assert!(validate_append(ap,bp).is_err());std::fs::remove_dir_all(dir).unwrap();
    }
}

/// Placement-only playback selection. The model and its vendor sections are untouched.
pub const ANIMATION648:&str="puppet_animation648";
pub fn animation648(n:&crate::Node)->Option<&str>{n.legacy.get(ANIMATION648).and_then(Value::as_str)}
pub fn valid_animation648(s:&str)->bool{s.len()<=4096&&!s.contains('\0')}
pub fn validate_animation648(path:&str,name:&str)->R<()> {
    require(valid_animation648(name),"invalid puppet animation name")?;
    if name.is_empty(){return Ok(());}
    let mut f=File::open(path).map_err(|e|e.to_string())?;
    let size=f.metadata().map_err(|e|e.to_string())?.len();require(size>=12&&size<=256*1024*1024,"INP size")?;
    let mut header=[0;8];take(&mut f,&mut header)?;require(&header==b"TRNSRTS\0","INP1 required")?;
    let n=word(&mut f,32*1024*1024)? as usize;require(12+n as u64<=size,"INP JSON size")?;
    let mut bytes=vec![0;n];take(&mut f,&mut bytes)?;let root:Value=serde_json::from_slice(&bytes).map_err(|e|e.to_string())?;
    let a=root.get("animations").and_then(|v|v.get(name)).ok_or("missing puppet animation")?;
    require(a.is_object()&&a.get("additive").and_then(Value::as_bool)!=Some(true),"unsupported puppet animation")
}
