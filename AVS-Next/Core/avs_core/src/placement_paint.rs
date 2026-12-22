//! Direct paint belongs to a placement, never a new timeline lane. Video ink
//! is applied in source-pixel space before the normal GPU transform and blend.
use super::*;
#[derive(Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Edit { pub id:String,pub source_path:String,pub path:String }
const KEY:&str="video_paint_384";
pub fn at(n:&Node,tick:u64)->Option<&str>{n.legacy.get(KEY)?.as_array()?.iter().find(|v|v["from"].as_u64().is_some_and(|a|a<=tick)&&v["to"].as_u64().is_some_and(|b|tick<b))?["path"].as_str()}
pub fn validate(p:&Project,n:&Node)->R<()> {
    let Some(raw)=n.legacy.get(KEY) else{return Ok(())};
    let spans=raw.as_array().ok_or("invalid video paint intervals")?;
    require(spans.len()<=256&&n.asset.as_ref().is_some_and(|id|p.assets.iter().any(|a|&a.id==id&&a.kind=="video"&&video::is_indexed(&a.path))),"invalid video paint target")?;
    let mut previous=0i64;
    for span in spans {
        let from=span["from"].as_i64().ok_or("invalid video paint start")?;
        let to=span["to"].as_i64().ok_or("invalid video paint end")?;
        let path=span["path"].as_str().ok_or("invalid video paint path")?;
        require(from>=previous&&to>from&&!path.is_empty()&&path.len()<=32768&&std::path::Path::new(path).extension().and_then(|e|e.to_str()).is_some_and(|e|e.eq_ignore_ascii_case("png")),"invalid video paint interval")?;
        previous=to;
    }
    Ok(())
}
pub fn apply(p:&mut Project,tick:i64,duration:i64,edits:Vec<Edit>)->R<()> {
    require(duration>0&&duration<=MAX_TIME&&!edits.is_empty()&&edits.len()<=32,"invalid paint edit batch")?;
    let mut seen=HashSet::new();
    for e in edits {
        require(seen.insert(e.id.clone()),"duplicate paint target")?;p.editable(&e.id)?;
        let n=p.node(&e.id)?.clone();
        require(preview::plan(p,tick).iter().any(|v|v.id==e.id&&v.transform.opacity>0.),"paint target not visible")?;
        let aid=n.asset.clone().ok_or("missing paint asset")?;
        let mut a=p.assets.iter().find(|v|v.id==aid).ok_or("missing paint asset")?.clone();
        require(a.path==e.source_path&&a.path!=e.path,"paint source changed")?;
        match a.kind.as_str(){
            "image"=>{
                crate::photo_effect::require_flat(&a)?;
                let dims=raster::validate_png(&e.path)?;
                let original=image::ImageReader::open(&a.path).map_err(|e|e.to_string())?.with_guessed_format().map_err(|e|e.to_string())?.into_dimensions().map_err(|e|e.to_string())?;
                require(dims==[original.0,original.1],"paint must preserve source dimensions")?;
                a.path=e.path;a.legacy=preserve_asset_label(&a.legacy,json!({"width":dims[0],"height":dims[1]}));
                a.id=p.id("asset")?;p.nodes.iter_mut().find(|v|v.id==e.id).unwrap().asset=Some(a.id.clone());p.assets.push(a);
            },
            "model3d"=>replace_mesh_placement(p,e.id,e.path)?,
            "video"=>{
                require(!live_capture::is_live(&a.path)&&video::is_indexed(&a.path),"indexed video required")?;
                let dims=raster::validate_png(&e.path)?;require(video::dimensions(&a.legacy)==Some(dims),"paint video source dimensions differ")?;
                let local=lane_loop::local_tick(p,&n,tick).ok_or("inactive paint target")?;
                let from=crate::clip_media430::source_tick(&n,local) as i64;
                let to=(crate::clip_media430::source_tick(&n,local+duration.min(n.duration-local)) as i64).max(from+1);
                require(from>=0&&to>from,"empty source paint interval")?;
                let mut spans=n.legacy.get(KEY).and_then(Value::as_array).cloned().unwrap_or_default();
                // Existing overlapping intervals cannot be silently overwritten.
                require(spans.iter().all(|s|{let f=s["from"].as_i64().unwrap_or(-1);let t=s["to"].as_i64().unwrap_or(-1);(f==from&&t==to)||t<=from||f>=to}),"overlapping video paint interval; choose the original interval")?;
                spans.retain(|s|s["from"].as_i64()!=Some(from)||s["to"].as_i64()!=Some(to));
                require(spans.len()<256,"video paint interval limit")?;
                spans.push(json!({"from":from,"to":to,"path":e.path}));
                spans.sort_by_key(|v|v["from"].as_i64().unwrap_or(0));
                let dst=p.nodes.iter_mut().find(|v|v.id==e.id).unwrap();if !dst.legacy.is_object(){dst.legacy=json!({});}dst.legacy[KEY]=json!(spans);
            },
            _=>return Err("direct paint adapter not available for this material".into())
        }
    }
    Ok(())
}

#[cfg(test)] mod tests {
 use super::*;
 #[test] fn source_attached_image_and_video_batch_undo() {
    let dir=std::env::temp_dir().join(format!("avs-paint384-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
    let png=|name:&str,color:[u8;4]|{let f=dir.join(name);image::RgbaImage::from_pixel(4,3,image::Rgba(color)).save(&f).unwrap();f.to_string_lossy().into_owned()};
    let old=png("original.png",[255,255,255,255]);let ink=png("paint.png",[255,0,0,255]);let video_ink=png("video.png",[0,0,255,128]);
    let mut e=Engine::default();let video="fixture.avv".to_owned();
    e.project.assets=vec![Asset{id:"asset-image".into(),name:"Image".into(),kind:"image".into(),path:old.clone(),legacy:Value::Null},Asset{id:"asset-video".into(),name:"Video".into(),kind:"video".into(),path:video.clone(),legacy:json!({"avi_profile":true,"width":4,"height":3})}];
    let make=|id:&str,asset:&str|Node{id:id.into(),name:id.into(),parent:None,lane:"lane-1".into(),start:0,duration:5000,source_in:200,asset:Some(asset.into()),locked:false,visible:true,transform:visual::Transform::default(),transform_keys:vec![],time_locked:false,folder_kind:None,legacy:Value::Null};
    e.project.nodes=vec![make("copy","asset-image"),make("image","asset-image"),make("video","asset-video")];e.project.validate().unwrap();let before=e.project.clone();
    e.run(Command::Seek{tick:300}).unwrap();let rev=e.revision;
    let cmd=json!({"op":"paint_placements","edits":[{"id":"image","source_path":old,"path":ink},{"id":"video","source_path":video,"path":video_ink}],"expected_revision":rev,"expected_tick":300,"duration":1000});
    e.run(serde_json::from_value(cmd.clone()).unwrap()).unwrap();assert_eq!(e.project.nodes.len(),before.nodes.len());assert_eq!(e.project.lanes,before.lanes);assert_eq!(e.project.node("copy").unwrap().asset,before.node("copy").unwrap().asset);assert_ne!(e.project.node("image").unwrap().asset,before.node("image").unwrap().asset);
    let v=e.project.node("video").unwrap();assert!(at(v,499).is_none());assert_eq!(at(v,500),Some(video_ink.as_str()));assert_eq!(at(v,1499),Some(video_ink.as_str()));assert!(at(v,1500).is_none());
    assert_eq!(preview::plan(&e.project,300).iter().find(|v|v.id=="video").unwrap().paint_path,Some(video_ink.as_str()));
    assert!(e.run(serde_json::from_value(cmd).unwrap()).is_err());
    e.run(Command::Undo).unwrap();assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.assets,before.assets);
    e.run(Command::Redo).unwrap();assert!(at(e.project.node("video").unwrap(),500).is_some());
    let _=std::fs::remove_dir_all(dir);
 }
}
