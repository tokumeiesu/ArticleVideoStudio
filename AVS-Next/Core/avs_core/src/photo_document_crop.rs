//! One atomic document crop. Pixels are staged by the shared canvas before commit.
use super::*;
#[derive(Clone,Debug,Deserialize,Serialize)]
pub struct Edit {pub id:String,pub path:String}

pub(super) fn apply(p:&mut Project,folder:&str,rect:[u32;4],edits:Vec<Edit>)->R<()> {
    p.editable(folder)?;
    let f=p.node(folder)?;
    require(f.folder()&&f.folder_kind.as_deref()==Some("image"),"PhotoCraft document required")?;
    let meta=&f.legacy["photo_document_v1"];
    let w=meta["width"].as_u64().ok_or("missing document width")?;
    let h=meta["height"].as_u64().ok_or("missing document height")?;
    let [x,y,cw,ch]=rect;
    require(cw>0&&ch>0&&u64::from(x)+u64::from(cw)<=w&&u64::from(y)+u64::from(ch)<=h,"crop outside document")?;
    require(x!=0||y!=0||u64::from(cw)!=w||u64::from(ch)!=h,"crop unchanged")?;
    let children:Vec<Node>=p.nodes.iter().filter(|n|n.parent.as_deref()==Some(folder)).cloned().collect();
    require(!children.is_empty()&&children.len()<=32&&edits.len()==children.len(),"crop requires every direct image layer")?;
    let mut by_id=HashMap::new();let mut paths=HashSet::new();
    for e in &edits {require(by_id.insert(e.id.as_str(),e.path.as_str()).is_none()&&paths.insert(e.path.as_str()),"duplicate crop output")?;}
    let mut staged=Vec::new();
    for n in &children {
        p.editable(&n.id)?;require(n.transform_keys.is_empty(),"animated layer cannot be cropped")?;
        let old=n.asset.as_ref().and_then(|id|p.assets.iter().find(|a|&a.id==id)).ok_or("nested or missing crop layer")?;
        require(old.kind=="image"&&!live_capture::is_live(&old.path),"only static image documents can be cropped")?;photo_effect::require_flat(old)?;
        let path=*by_id.get(n.id.as_str()).ok_or("missing crop layer output")?;
        require(!p.assets.iter().any(|a|a.path==path),"crop output must be a new file")?;
        require(raster::validate_png(path)?==[cw,ch],"crop output dimensions differ")?;
        let mut a=old.clone();a.path=path.to_owned();a.legacy=preserve_asset_label(&a.legacy,json!({"paint_layer":true,"width":cw,"height":ch}));
        staged.push((n.id.clone(),a,n.transform.opacity,n.transform.blend));
    }
    // Preserve old assets in the pool and all placements outside this document.
    for (id,mut a,opacity,blend) in staged {
        a.id=p.id("asset")?;
        let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();
        n.asset=Some(a.id.clone());n.transform=visual::Transform{opacity,blend,..Default::default()};p.assets.push(a);
    }
    let f=p.nodes.iter_mut().find(|n|n.id==folder).unwrap();
    f.legacy["photo_document_v1"]["width"]=json!(cw);f.legacy["photo_document_v1"]["height"]=json!(ch);
    Ok(())
}

/// Merge a contiguous block of visible static, normal, document-sized layers.
/// More general transforms/blends and different source intervals are rejected,
/// rather than silently changing the animated composition or flattening hidden layers.
pub(super) fn merge(p:&mut Project,folder:&str,ids:Vec<String>,visible_only:bool,path:String)->R<String>{
 require(!photo_clip::contains(p,folder),"release clipping chains before this operation")?;
    p.editable(folder)?;
    let f=p.node(folder)?;require(f.folder()&&f.folder_kind.as_deref()==Some("image"),"PhotoCraft document required")?;
    let w=f.legacy["photo_document_v1"]["width"].as_u64().ok_or("missing document width")?;
    let h=f.legacy["photo_document_v1"]["height"].as_u64().ok_or("missing document height")?;
    require(w>0&&h>0&&w<=raster::MAX_DIMENSION as u64&&h<=raster::MAX_DIMENSION as u64&&w*h<=raster::MAX_PIXELS,"document size")?;
    let dims=[w as u32,h as u32];
    let lane_rank=|id:&str|p.lanes.iter().position(|l|l.id==id).unwrap_or(usize::MAX);
    let mut children:Vec<(usize,Node)>=p.nodes.iter().enumerate().filter(|(_,n)|n.parent.as_deref()==Some(folder)).map(|(i,n)|(i,n.clone())).collect();
    children.sort_by_key(|(i,n)|(std::cmp::Reverse(lane_rank(&n.lane)),*i));
    require(children.iter().all(|(_,n)|n.asset.as_ref().is_some_and(|a|p.assets.iter().any(|x|&x.id==a&&x.kind=="image"))),"only direct image documents can be merged")?;
    let chosen:HashSet<_>=if visible_only{children.iter().filter(|(_,n)|n.visible).map(|(_,n)|n.id.clone()).collect()}else{let set:HashSet<_>=ids.iter().cloned().collect();require(set.len()==ids.len(),"duplicate merge ids")?;set};
    let selected:Vec<_>=children.iter().filter(|(_,n)|chosen.contains(&n.id)).map(|(_,n)|n).collect();
    require(selected.len()==chosen.len()&&selected.len()>=2&&selected.len()<=32,"select at least two image layers")?;
    require(w*h*selected.len() as u64<=64*1024*1024,"merge exceeds 64 megapixels of source layers")?;
    if !visible_only{let first=children.iter().position(|(_,n)|chosen.contains(&n.id)).unwrap();let last=children.iter().rposition(|(_,n)|chosen.contains(&n.id)).unwrap();require(last-first+1==chosen.len(),"select adjacent layers to merge")?;}
    let anchor=selected.last().unwrap();let top=anchor.id.clone();
    require(std::path::Path::new(&path).extension().and_then(|s|s.to_str()).is_some_and(|s|s.eq_ignore_ascii_case("png"))&&!p.assets.iter().any(|a|a.path==path)&&!std::path::Path::new(&path).exists(),"merge output must be a new PNG")?;
    let mut sources=Vec::new();
    for n in &selected {
        p.editable(&n.id)?;
        let t=n.transform;
        require(n.visible&&n.start==anchor.start&&n.duration==anchor.duration&&n.source_in==anchor.source_in&&n.transform_keys.is_empty()&&t.blend==visual::Blend::Normal&&t.x==0.&&t.y==0.&&t.rotation==0.&&t.scale_x.unwrap_or(t.scale)==1.&&t.scale_y.unwrap_or(t.scale)==1.,"merge requires visible normal untransformed layers with identical time range")?;
        let a=p.assets.iter().find(|a|Some(a.id.as_str())==n.asset.as_deref()).ok_or("missing merge source")?;
        photo_effect::require_flat(a)?;require(!live_capture::is_live(&a.path)&&raster::validate_png(&a.path)?==dims,"merge requires document-sized PNG layers")?;
        sources.push((a.path.clone(),t.opacity));
    }
    let mut output=image::RgbaImage::new(dims[0],dims[1]);
    for (source,opacity) in sources {
        let mut image=image::open(&source).map_err(|e|format!("merge decode: {e}"))?.into_rgba8();
        require(image.dimensions()==(dims[0],dims[1]),"merge source changed")?;
        for px in image.pixels_mut(){px.0[3]=(px.0[3] as f32*opacity).round() as u8;}
        for (dst,src) in output.pixels_mut().zip(image.pixels()){
            let sa=u32::from(src.0[3]);
            if sa==0{continue;}
            let da=u32::from(dst.0[3]);
            if sa==255||da==0{*dst=*src;continue;}
            // Round integer source-over instead of truncating floating point
            // alpha (opaque underlay must stay fully opaque).
            let top=sa*255;let bottom=da*(255-sa);let alpha=top+bottom;
            for chan in 0..3{
                let sum=u32::from(src.0[chan])*top+u32::from(dst.0[chan])*bottom;
                dst.0[chan]=((sum+alpha/2)/alpha) as u8;
            }
            dst.0[3]=((alpha+127)/255) as u8;
        }
    }
    let asset=p.id("asset")?;
    let name=p.node(&top)?.name.clone();
    p.assets.push(Asset{id:asset.clone(),name,kind:"image".into(),path:path.clone(),legacy:json!({"paint_layer":true,"width":dims[0],"height":dims[1]})});
    p.nodes.retain(|n|n.id==top||!chosen.contains(&n.id));
    let n=p.nodes.iter_mut().find(|n|n.id==top).unwrap();n.asset=Some(asset);n.transform=visual::Transform::default();
    p.validate()?;
    let mut file=std::fs::OpenOptions::new().write(true).create_new(true).open(&path).map_err(|e|format!("merge output: {e}"))?;
    let result=image::DynamicImage::ImageRgba8(output).write_to(&mut file,image::ImageFormat::Png).map_err(|e|format!("merge PNG: {e}"));
    drop(file);
    if let Err(e)=result.and_then(|_|raster::validate_png(&path).map(|_|())){let _=std::fs::remove_file(&path);return Err(e);}
    Ok(top)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicU64,Ordering};
    static SEQ:AtomicU64=AtomicU64::new(0);
    #[test]
    fn merge_selected_preserves_hidden_and_undo(){
        let dir=std::env::temp_dir().join(format!("avs-photo392-merge-{}-{}",std::process::id(),SEQ.fetch_add(1,Ordering::Relaxed)));std::fs::create_dir_all(&dir).unwrap();
        let png=|name:&str,color:[u8;4]|{let path=dir.join(name);image::RgbaImage::from_pixel(4,4,image::Rgba(color)).save(&path).unwrap();path.to_string_lossy().into_owned()};
        let a=png("a.png",[255,0,0,255]);let b=png("b.png",[0,0,255,128]);let output=dir.join("merge.png").to_string_lossy().into_owned();
        let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
        run(&mut e,json!({"op":"create_photo_document","name":"Merge","path":a,"start":0,"duration":1000,"expected_revision":0})).unwrap();
        let first=e.selection[0].clone();let folder=e.project.node(&first).unwrap().parent.clone().unwrap();
        run(&mut e,json!({"op":"add_image_layer","name":"second","path":b,"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();let second=e.selection[0].clone();
        run(&mut e,json!({"op":"add_image_layer","name":"hidden","path":a,"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();let hidden=e.selection[0].clone();let rev=e.revision;
        run(&mut e,json!({"op":"set_node_visibility","id":hidden,"visible":false,"expected_revision":rev})).unwrap();
        let rev=e.revision;let before=e.project.clone();
        run(&mut e,json!({"op":"merge_photo_layers","folder":folder,"ids":[first,second],"visible_only":false,"path":output,"expected_revision":rev})).unwrap();
        assert_eq!(e.selection,vec![second]);assert_eq!(e.project.node(&hidden).unwrap(),before.node(&hidden).unwrap());assert!(e.project.node(&first).is_err());
        let pixel=image::open(&output).unwrap().into_rgba8().get_pixel(0,0).0;assert_eq!(pixel[3],255);assert!((126..=128).contains(&pixel[0])&&(127..=129).contains(&pixel[2]));
        run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.assets,before.assets);
        std::fs::remove_dir_all(dir).unwrap();
    }
    #[test]
    fn crop_whole_document_and_lock_are_atomic(){
        let dir=std::env::temp_dir().join(format!("avs-photo392-{}-{}",std::process::id(),SEQ.fetch_add(1,Ordering::Relaxed)));
        std::fs::create_dir_all(&dir).unwrap();
        let png=|name:&str,w,h|{let path=dir.join(name);image::RgbaImage::from_pixel(w,h,image::Rgba([90,20,180,128])).save(&path).unwrap();path.to_string_lossy().into_owned()};
        let a=png("a.png",16,9);let b=png("b.png",16,9);let ac=png("ac.png",8,5);let bc=png("bc.png",8,5);
        let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
        run(&mut e,json!({"op":"create_photo_document","name":"Crop","path":a,"start":0,"duration":1000,"expected_revision":0})).unwrap();
        let first=e.selection[0].clone();let folder=e.project.node(&first).unwrap().parent.clone().unwrap();
        run(&mut e,json!({"op":"add_image_layer","name":"second","path":b,"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();
        let second=e.selection[0].clone();let rev=e.revision;
        run(&mut e,json!({"op":"set_photo_layer_lock","id":second,"locked":true,"expected_revision":rev})).unwrap();
        let rev=e.revision;let locked=e.project.clone();
        let request=|rev|json!({"op":"crop_photo_document","folder":folder,"rect":[3,2,8,5],"edits":[{"id":first,"path":ac},{"id":second,"path":bc}],"expected_revision":rev});
        assert!(run(&mut e,request(rev)).is_err());assert_eq!(e.project,locked);assert_eq!(e.revision,rev);
        run(&mut e,json!({"op":"set_photo_layer_lock","id":second,"locked":false,"expected_revision":rev})).unwrap();
        let rev=e.revision;let before=e.project.clone();let mut missing=request(rev);missing["edits"]=json!([{"id":first,"path":ac}]);
        assert!(run(&mut e,missing).is_err());assert_eq!(e.project,before);
        run(&mut e,request(rev)).unwrap();assert_eq!(e.revision,rev+1);
        assert_eq!(e.project.node(&folder).unwrap().legacy["photo_document_v1"]["width"],8);
        assert_eq!(e.project.node(&folder).unwrap().legacy["photo_document_v1"]["height"],5);
        assert_eq!(e.project.nodes.len(),before.nodes.len());assert_eq!(e.project.assets.len(),before.assets.len()+2);
        assert_eq!(e.project.node(&first).unwrap().start,before.node(&first).unwrap().start);
        run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.assets,before.assets);
        run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project.node(&folder).unwrap().legacy["photo_document_v1"]["width"],8);
        std::fs::remove_dir_all(dir).unwrap();
    }
}
