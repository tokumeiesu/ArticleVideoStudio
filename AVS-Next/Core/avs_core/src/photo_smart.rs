//! Single-raster embedded smart object. The asset points at immutable, managed
//! PNG content; the placement retains its non-destructive transform. All edits
//! detach the asset from other placements. Nested documents are not supported.
use super::*;
use sha2::{Digest,Sha256};
use std::io::Write;
const KEY:&str="photo_smart_v1";
#[derive(Clone,Debug,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
struct Record { width:u32,height:u32,sha256:String }
fn record(a:&Asset)->R<Option<Record>>{
    let Some(v)=a.legacy.get(KEY) else{return Ok(None)};
    let r:Record=serde_json::from_value(v.clone()).map_err(|_|"invalid embedded smart object")?;
    require(a.kind=="image"&&!a.path.is_empty()&&!live_capture::is_live(&a.path)&&a.legacy.get("photo_effect_385").is_none()&&r.width>0&&r.height>0&&r.width<=raster::MAX_DIMENSION&&r.height<=raster::MAX_DIMENSION&&u64::from(r.width)*u64::from(r.height)<=raster::MAX_PIXELS&&r.sha256.len()==64&&r.sha256.bytes().all(|b|b.is_ascii_hexdigit()),"invalid embedded smart object metadata")?;Ok(Some(r))
}
pub(super) fn validate(a:&Asset)->R<()>{record(a).map(|_|())}
pub(super) fn require_flat(a:&Asset)->R<()>{require(record(a)?.is_none(),"Smart object: convert to layers before direct pixel editing")}
fn content(path:&str)->R<(Record,Vec<u8>)>{
    let [width,height]=raster::validate_png(path)?;
    let mut bytes=Vec::new();
    use std::io::Read;
    std::fs::File::open(path).map_err(|e|e.to_string())?.take(raster::MAX_PNG_BYTES+1).read_to_end(&mut bytes).map_err(|e|e.to_string())?;
    require(!bytes.is_empty()&&bytes.len() as u64<=raster::MAX_PNG_BYTES,"smart object source size limit")?;
    // Decode the exact bytes which are hashed, not only the path checked above.
    let header=image::ImageReader::with_format(std::io::Cursor::new(&bytes),image::ImageFormat::Png).into_dimensions().map_err(|e|e.to_string())?;
    require(header==(width,height),"smart object source changed")?;
    let img=image::load_from_memory_with_format(&bytes,image::ImageFormat::Png).map_err(|e|e.to_string())?;
    require(img.width()==width&&img.height()==height,"smart object source changed")?;
    Ok((Record{width,height,sha256:format!("{:x}",Sha256::digest(&bytes))},bytes))
}
fn checked(a:&Asset)->R<(Record,Vec<u8>)>{let r=record(a)?.ok_or("not a smart object")?;let (actual,bytes)=content(&a.path)?;require(actual.sha256==r.sha256&&actual.width==r.width&&actual.height==r.height,"embedded smart object content changed")?;Ok((r,bytes))}
fn target(p:&Project,id:&str)->R<Asset>{let n=p.node(id)?;require(n.parent.is_some(),"smart object requires a folder layer")?;let a=p.assets.iter().find(|a|Some(a.id.as_str())==n.asset.as_deref()).ok_or("missing smart object asset")?;require(a.kind=="image"&&!live_capture::is_live(&a.path),"smart object requires static image")?;Ok(a.clone())}
fn detach(p:&mut Project,id:&str,mut a:Asset)->R<()>{
    a.id=p.id("asset")?;let meta=asset_meta(&mut a);meta.remove("VisionDescription");meta.remove("VisionModel");
    p.nodes.iter_mut().find(|n|n.id==id).ok_or("missing smart object layer")?.asset=Some(a.id.clone());p.assets.push(a);Ok(())
}
fn fresh(p:&Project,path:&str)->R<()>{require(!path.is_empty()&&!p.assets.iter().any(|a|a.path==path),"smart object needs fresh managed content")}
/// A convert/replace path must already have been staged by the host. No existing
/// content is overwritten, including files retained by undo or reusable assets.
pub(super) fn edit(p:&mut Project,id:&str,action:&str,path:Option<String>)->R<String>{
    p.editable(id)?;let mut a=target(p,id)?;
    match action{
        "convert"=>{photo_effect::require_flat(&a)?;let path=path.ok_or("missing embedded content")?;fresh(p,&path)?;let (original,_)=content(&a.path)?;let (r,_)=content(&path)?;require(original.sha256==r.sha256,"embedded source must match the original")?;a.path=path;asset_meta(&mut a).insert(KEY.into(),json!(r));detach(p,id,a)?;},
        "replace"=>{let (old,_)=checked(&a)?;let path=path.ok_or("missing replacement content")?;fresh(p,&path)?;let (r,_)=content(&path)?;require(old.width==r.width&&old.height==r.height,"replacement PNG must match embedded dimensions")?;a.path=path;asset_meta(&mut a).insert(KEY.into(),json!(r));detach(p,id,a)?;},
        "reset"=>{require(path.is_none(),"unexpected smart object path")?;checked(&a)?;let n=p.nodes.iter_mut().find(|n|n.id==id).ok_or("missing smart object layer")?;require(n.transform_keys.is_empty(),"reset transform requires a non-animated layer")?;let t=n.transform;n.transform=visual::Transform{opacity:t.opacity,blend:t.blend,..Default::default()};},
        "to_layers"=>{require(path.is_none(),"unexpected smart object path")?;checked(&a)?;asset_meta(&mut a).remove(KEY);detach(p,id,a)?;},
        "copy"=>{require(path.is_none(),"unexpected smart object path")?;checked(&a)?;let mut n=p.node(id)?.clone();let at=p.nodes.iter().position(|v|v.id==id).ok_or("missing smart object layer")?;a.id=p.id("asset")?;n.id=p.id("image-layer")?;n.asset=Some(a.id.clone());p.assets.push(a);let next=n.id.clone();p.nodes.insert(at+1,n);return Ok(next);},
        _=>return Err("unknown smart object operation".into()),
    }
    Ok(id.into())
}
pub(super) fn export(p:&Project,id:&str,path:&str)->R<()>{
    let a=target(p,id)?;let (_,bytes)=checked(&a)?;
    require(std::path::Path::new(path).extension().and_then(|e|e.to_str()).is_some_and(|e|e.eq_ignore_ascii_case("png")),"smart object export requires PNG")?;
    let mut out=std::fs::OpenOptions::new().write(true).create_new(true).open(path).map_err(|e|e.to_string())?;
    if let Err(e)=out.write_all(&bytes).and_then(|_|out.sync_all()){drop(out);let _=std::fs::remove_file(path);return Err(e.to_string());}Ok(())
}
#[cfg(test)] mod tests{
    use super::*;
    fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
    #[test] fn edited_contents_replace_preserves_placement_and_old_bytes(){
        let dir=std::env::temp_dir().join(format!("avs-smart-edit-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();
        let src=dir.join("source.png");let embedded=dir.join("embedded.png");let work=dir.join("work.png");let edited=dir.join("edited.png");
        image::RgbaImage::from_pixel(4,3,image::Rgba([10,20,30,255])).save(&src).unwrap();std::fs::copy(&src,&embedded).unwrap();
        let mut e=Engine::default();let rev=e.revision;run(&mut e,json!({"op":"create_photo_document","name":"Smart edit","path":src,"start":0,"duration":1000,"expected_revision":rev})).unwrap();let id=e.selection[0].clone();
        let rev=e.revision;run(&mut e,json!({"op":"photo_smart_edit","id":id,"action":"convert","path":embedded,"expected_revision":rev})).unwrap();
        let rev=e.revision;let t=visual::Transform{x:0.2,y:0.3,scale:1.4,rotation:22.,opacity:0.7,..Default::default()};run(&mut e,json!({"op":"set_transform","id":id,"transform":t,"expected_revision":rev})).unwrap();
        let rev=e.revision;let before=e.project.clone();let placement=e.project.node(&id).unwrap().clone();
        run(&mut e,json!({"op":"export_photo_smart","id":id,"path":work,"expected_revision":rev})).unwrap();assert_eq!(e.project,before);assert_eq!(e.revision,rev);
        image::RgbaImage::from_pixel(4,3,image::Rgba([80,90,100,128])).save(&edited).unwrap();
        run(&mut e,json!({"op":"photo_smart_edit","id":id,"action":"replace","path":edited,"expected_revision":rev})).unwrap();
        let mut now=e.project.node(&id).unwrap().clone();now.asset=placement.asset.clone();assert_eq!(now,placement);assert_eq!(std::fs::read(&embedded).unwrap(),std::fs::read(&work).unwrap());
        run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.assets,before.assets);std::fs::remove_dir_all(dir).unwrap();
    }
    #[test] fn embedded_copy_replace_export_undo(){
        let dir=std::env::temp_dir().join(format!("avs-smart-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();
        let src=dir.join("source.png");let embedded=dir.join("embedded.png");let next=dir.join("replacement.png");let bad=dir.join("wrong.png");let out=dir.join("export.png");
        image::RgbaImage::from_pixel(4,3,image::Rgba([10,20,30,255])).save(&src).unwrap();std::fs::copy(&src,&embedded).unwrap();image::RgbaImage::from_pixel(4,3,image::Rgba([50,60,70,255])).save(&next).unwrap();image::RgbaImage::new(3,3).save(&bad).unwrap();
        let mut e=Engine::default();let rev=e.revision;run(&mut e,json!({"op":"create_photo_document","name":"Smart","path":src,"start":0,"duration":1000,"expected_revision":rev})).unwrap();let id=e.selection[0].clone();let before=e.project.clone();
        let cmd=|id:&str,action:&str,path:Option<&std::path::Path>,rev|json!({"op":"photo_smart_edit","id":id,"action":action,"path":path,"expected_revision":rev});
        let rev=e.revision;assert!(run(&mut e,cmd(&id,"convert",Some(&next),rev)).is_err());assert_eq!(e.project,before);run(&mut e,cmd(&id,"convert",Some(&embedded),rev)).unwrap();assert!(require_flat(&target(&e.project,&id).unwrap()).is_err());
        let rev=e.revision;assert!(run(&mut e,cmd(&id,"copy",None,rev+1)).is_err());let converted=e.project.clone();run(&mut e,cmd(&id,"copy",None,rev)).unwrap();let copy=e.selection[0].clone();assert_ne!(copy,id);assert_ne!(e.project.node(&copy).unwrap().asset,e.project.node(&id).unwrap().asset);
        let rev=e.revision;let copied=e.project.clone();assert!(run(&mut e,cmd(&copy,"replace",Some(&bad),rev)).is_err());assert_eq!(e.project,copied);run(&mut e,cmd(&copy,"replace",Some(&next),rev)).unwrap();assert_eq!(target(&e.project,&id).unwrap().path,embedded.to_str().unwrap());
        let rev=e.revision;let replaced=e.project.clone();run(&mut e,json!({"op":"export_photo_smart","id":copy,"path":out,"expected_revision":rev})).unwrap();assert_eq!(e.project,replaced);assert_eq!(std::fs::read(&next).unwrap(),std::fs::read(&out).unwrap());assert!(export(&e.project,&copy,out.to_str().unwrap()).is_err());
        run(&mut e,cmd(&copy,"to_layers",None,rev)).unwrap();assert!(require_flat(&target(&e.project,&copy).unwrap()).is_ok());run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,replaced.nodes);assert_eq!(e.project.assets,replaced.assets);run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,copied.nodes);assert_eq!(e.project.assets,copied.assets);run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,converted.nodes);
        let rev=e.revision;let t=visual::Transform{x:0.2,y:0.3,scale:2.,rotation:30.,opacity:0.5,blend:visual::Blend::Multiply,..Default::default()};
        run(&mut e,json!({"op":"set_transform","id":id,"transform":t,"expected_revision":rev})).unwrap();let rev=e.revision;run(&mut e,cmd(&id,"reset",None,rev)).unwrap();assert_eq!(e.project.node(&id).unwrap().transform,visual::Transform{opacity:0.5,blend:visual::Blend::Multiply,..Default::default()});
        std::fs::write(&embedded,b"corrupt").unwrap();let rev=e.revision;let before=e.project.clone();assert!(run(&mut e,cmd(&id,"to_layers",None,rev)).is_err());assert_eq!(e.project,before);std::fs::remove_dir_all(dir).unwrap();
    }
}
