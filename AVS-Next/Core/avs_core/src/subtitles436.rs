//! Convert saved ASR source intervals to timeline intervals, independently of GUI.
use super::*;
#[derive(Debug,Clone,Serialize,PartialEq)]
pub struct Cue436 {pub start:i64,pub duration:i64,pub text:String,pub source_start:f64,pub source_end:f64}
pub(crate) fn inverse(n:&Node,source:f64)->f64 {
    let d=n.duration as f64;let speed=clip_media430::speed(n);let target=(source-n.source_in as f64).clamp(0.,clip_media430::map(d,d,speed));
    let(mut lo,mut hi)=(0.,d);for _ in 0..48{let mid=(lo+hi)*0.5;if clip_media430::map(mid,d,speed)<target{lo=mid;}else{hi=mid;}}(lo+hi)*0.5
}
pub(super) fn plan(p:&Project,id:&str)->R<Vec<Cue436>>{
    require(!p.read_only,"read-only project")?;p.editable(id)?;let n=p.node(id)?;
    require(n.parent.is_none()&&!p.lanes.iter().any(|l|l.id==n.lane&&l.loop_enabled),"subtitles currently require a root non-loop clip")?;
    let a=p.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()&&matches!(a.kind.as_str(),"video"|"audio")).ok_or("audio or video clip required")?;
    let rows=a.legacy["MediaAnalysis"]["segments"].as_array().ok_or("save the transcript first")?;
    require(rows.len()<=6000,"transcript limit")?;
    let mut out=Vec::<Cue436>::new();let mut prev=n.start;let mut prev_source=0_f64;
    for row in rows{
        let a=row["start"].as_f64().ok_or("invalid transcript start")?;let b=row["end"].as_f64().ok_or("invalid transcript end")?;
        let text=row["text"].as_str().ok_or("invalid transcript text")?;
        require(a.is_finite()&&b.is_finite()&&a>=0.&&b>a&&b<=3600.1&&text.len()<=16000&&!text.trim().is_empty()&&!text.contains('\0'),"invalid transcript interval")?;
        let a=a.max(prev_source);if b<=a{continue;}prev_source=b;
        let start=(n.start+inverse(n,a*p.tick_rate as f64).round() as i64).max(prev);
        let end=n.start+inverse(n,b*p.tick_rate as f64).round() as i64;
        if end<=start{continue;}
        out.push(Cue436{start,duration:end-start,text:text.to_owned(),source_start:a,source_end:b});prev=end;
    }
    require(!out.is_empty(),"no transcript within this clip")?;Ok(out)
}
fn batch438(cues:Vec<Cue436>,offset:Option<usize>)->R<Vec<Cue436>>{
    let start=offset.unwrap_or(0);
    require(start<cues.len()&&start%200==0&&(offset.is_some()||cues.len()<=200),"select a valid subtitle batch")?;
    Ok(cues.into_iter().skip(start).take(200).collect())
}
pub(super) fn publish(p:&mut Project,id:&str,paths:Vec<String>,offset:Option<usize>)->R<()> {
    let cues=batch438(plan(p,id)?,offset)?;
    publish_cues904(p,id,cues,paths,offset.unwrap_or(0),None)
}
pub(super) fn publish_selection904(p:&mut Project,id:&str,offset:usize,count:usize,paths:Vec<String>,style:&str)->R<()> {
    require((1..=8).contains(&count)&&paths.len()==count,"transcript cue count must be 1..8")?;
    caption900::style900(style)?;
    let plan=plan(p,id)?;
    require(offset.checked_add(count).is_some_and(|end|end<=plan.len()),"transcript cue range outside selected clip")?;
    publish_cues904(p,id,plan.into_iter().skip(offset).take(count).collect(),paths,offset,Some(style))
}
fn publish_cues904(p:&mut Project,id:&str,cues:Vec<Cue436>,paths:Vec<String>,offset:usize,style:Option<&str>)->R<()> {
    require(cues.len()==paths.len()&&p.lanes.len()<256&&p.assets.len()+cues.len()<=MAX_ITEMS&&p.nodes.len()+cues.len()<=MAX_ITEMS,"subtitle batch count or project limit")?;
    let headings:HashSet<_>=p.assets.iter().filter(|a|a.legacy["subtitle436"]["heading916"]==true).map(|a|a.id.as_str()).collect();
    let existing:HashSet<_>=p.nodes.iter().filter(|n|p.assets.iter().any(|a|Some(&a.id)==n.asset.as_ref()&&!headings.contains(a.id.as_str())&&a.legacy["subtitle436"]["source_placement"].as_str()==Some(id))).map(|n|(n.start,n.duration)).collect();
    let linked:HashSet<_>=p.nodes.iter().filter_map(|n|{if n.asset.as_deref().is_some_and(|id|headings.contains(id)){return None;}let v=n.legacy.get("subtitle_link439")?;if v["source"].as_str()!=Some(id)||v["owner"].as_str()!=Some(n.id.as_str()){return None;}Some((v["begin"].as_f64()?.to_bits(),v["end"].as_f64()?.to_bits()))}).collect();
    require(!cues.iter().any(|cue|existing.contains(&(cue.start,cue.duration))||linked.contains(&(cue.source_start.to_bits(),cue.source_end.to_bits()))),"subtitle interval already placed; remove the old subtitle or select another batch")?;
    let mut seen=HashSet::new();for path in &paths{require(std::path::Path::new(path).is_absolute()&&seen.insert(path),"invalid subtitle PNG path")?;require(raster::validate_png(path)?==[1280,720],"subtitle canvas size")?;}
    let source=p.node(id)?.clone();let lane=p.id("lane")?;p.lanes.insert(0,Lane{id:lane.clone(),name:"字幕".into(),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});
    for (i,(cue,path)) in cues.into_iter().zip(paths).enumerate(){let name=format!("字幕 {:03}",offset+i+1);let asset=p.id("asset")?;let placement=p.id("placement")?;
        let mut meta=json!({"subtitle436":{"source_placement":id,"text":cue.text},"width":1280,"height":720});
        if let Some(style)=style{meta["subtitle436"]["style900"]=json!(style);}
        p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"image".into(),path,legacy:meta});
        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:placement.clone(),name,parent:None,lane:lane.clone(),start:cue.start,duration:cue.duration,source_in:0,asset:Some(asset),locked:false,visible:true,legacy:json!({"subtitle_link439":crate::subtitle_link439::new_link(&placement,&source,&lane,&cue)})});
    }Ok(())
}
pub(super) fn append_linked_caption912(p:&mut Project,source:&Node,lane:&str,cue:Cue436,path:String,index:usize,style:&str)->R<String>{
 // Same persisted subtitle metadata and portable asset as the saved-ASR publisher.
 let name=format!("見どころ字幕 {:03}",index+1);let asset=p.id("asset")?;let placement=p.id("placement")?;
 let legacy=json!({"subtitle436":{"source_placement":source.id,"text":cue.text,"style900":style},"width":1280,"height":720});
 let link=crate::subtitle_link439::new_link(&placement,source,lane,&cue);
 p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"image".into(),path,legacy});
 p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:placement.clone(),name,
  parent:None,lane:lane.into(),start:cue.start,duration:cue.duration,source_in:0,asset:Some(asset),locked:false,visible:true,
  legacy:json!({"subtitle_link439":link})});
 Ok(placement)
}


pub(super) fn append_linked_heading916(p:&mut Project,source:&Node,lane:&str,cue:Cue436,path:String,index:usize,style:&str)->R<String>{
 let id=append_linked_caption912(p,source,lane,cue,path,index,style)?;
 let node=p.nodes.last_mut().ok_or("chapter heading placement missing")?;
 let asset=p.assets.last_mut().ok_or("chapter heading asset missing")?;
 require(node.id==id&&node.asset.as_deref()==Some(asset.id.as_str()),"chapter heading placement/asset mismatch")?;
 let name=format!("章見出し {:03}",index+1);
 node.name=name.clone();asset.name=name;
 asset.legacy["subtitle436"]["heading916"]=json!(true);
 Ok(id)
}


/// Non-destructive single placement edit; retain the prior asset for Undo and other users.
pub(super) fn edit_text(p:&mut Project,id:&str,text:String,path:String)->R<()> {
    p.editable(id)?;
    let raw_text=text;
    let text=raw_text.trim().to_owned();require(!text.is_empty()&&text.len()<=16000&&!text.contains('\0'),"invalid subtitle text")?;
    let asset_id=p.node(id)?.asset.clone().ok_or("missing subtitle asset")?;
    let mut a=p.assets.iter().find(|a|a.id==asset_id).ok_or("missing subtitle asset")?.clone();
    require(a.kind=="image"&&a.legacy["subtitle436"]["text"].is_string()&&a.path!=path,"requires subtitle image")?;
    let text=if a.legacy["subtitle436"]["heading916"]==true{timeline_marker843::validate_title915(&raw_text)?}else{text};
    photo_effect::require_flat(&a)?;
    require(std::path::Path::new(&path).is_absolute()&&raster::validate_png(&path)?==[1280,720],"subtitle canvas size")?;
    require(p.assets.len()<MAX_ITEMS,"asset limit")?;
    a.id=p.id("asset")?;a.path=path;a.legacy["subtitle436"]["text"]=json!(text);
    if let Some(m)=a.legacy.as_object_mut(){m.remove("VisionDescription");m.remove("VisionModel");}
    p.nodes.iter_mut().find(|n|n.id==id).ok_or("missing subtitle placement")?.asset=Some(a.id.clone());p.assets.push(a);Ok(())
}
#[cfg(test)]mod tests{use super::*;
 #[test]fn inverse_ramp_matches_source_map(){let mut n=Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:"x".into(),name:"x".into(),parent:None,lane:"lane-1".into(),start:3000,duration:10000,source_in:2000,asset:None,locked:false,visible:true,legacy:Value::Null};
 for (a,b) in [(1.,1.),(0.125,8.),(8.,0.125),(0.5,2.)]{clip_media430::put(&mut n,json!({"speed_start":a,"speed_end":b}));for t in (0..=10000).step_by(50){let src=2000.+clip_media430::map(t as f64,10000.,(a,b));assert!((inverse(&n,src)-t as f64).abs()<1e-6);}}}
}

#[cfg(test)]mod edit_tests437{use super::*;
 #[test]fn subtitle_edit_is_placement_specific_and_undoable(){
 let mut e=Engine::default();let dir=std::env::temp_dir().join(format!("avs-subtitle437-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let first=dir.join("original.png");let second=dir.join("updated.png");
 for path in [&first,&second]{image::RgbaImage::from_pixel(1280,720,image::Rgba([0,0,0,0])).save(path).unwrap();}
 let a=Asset{id:"subtitle-asset".into(),name:"字幕".into(),kind:"image".into(),path:first.to_string_lossy().into_owned(),legacy:json!({"subtitle436":{"source_placement":"video","text":"原文"},"width":1280,"height":720})};e.project.assets.push(a);
 for (id,start) in [("subtitle-a",0),("subtitle-b",5000)]{e.project.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.into(),name:"字幕".into(),parent:None,lane:"lane-1".into(),start,duration:1000,source_in:0,asset:Some("subtitle-asset".into()),locked:false,visible:true,legacy:Value::Null});}
 e.selection=vec!["subtitle-a".into()];let before=e.project.clone();let revision=e.revision;
 let command=|text:&str|Command::EditSubtitle437{id:"subtitle-a".into(),text:text.into(),path:second.to_string_lossy().into_owned(),expected_revision:revision};
 assert!(e.run(command(" ")).is_err());assert_eq!(e.project,before);e.run(command("修正した字幕")).unwrap();assert_eq!(e.project.nodes[1],before.nodes[1]);assert_eq!(e.project.assets[0],before.assets[0]);assert_eq!(e.project.assets[1].legacy["subtitle436"]["text"],"修正した字幕");assert_eq!(e.project.nodes[0].duration,1000);e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);let _=std::fs::remove_dir_all(dir);
 }
}

#[cfg(test)]mod batch_tests438{use super::*;
 #[test]fn explicit_pages_cover_cues_without_loss(){let cues:Vec<_>=(0..451).map(|i|Cue436{start:i,duration:1,text:i.to_string(),source_start:i as f64,source_end:i as f64+1.}).collect();assert!(batch438(cues.clone(),None).is_err());assert!(batch438(cues.clone(),Some(1)).is_err());assert!(batch438(cues.clone(),Some(600)).is_err());let mut combined=vec![];for offset in [0,200,400]{combined.extend(batch438(cues.clone(),Some(offset)).unwrap());}assert_eq!(combined,cues);}
}

/// Manually timed lyrics do not depend on a media asset or ASR provider.
#[derive(Debug,Deserialize,Serialize,Clone)]
pub struct ManualCue831{pub start:i64,pub duration:i64,pub text:String,pub path:String}
pub(super) fn publish_manual831(p:&mut Project,rows:Vec<ManualCue831>)->R<()>{
    require(!p.read_only&&!rows.is_empty()&&rows.len()<=200&&p.lanes.len()<256&&
        p.assets.len()+rows.len()<=MAX_ITEMS&&p.nodes.len()+rows.len()<=MAX_ITEMS,"manual subtitle limits")?;
    let mut prev=0;let mut seen=HashSet::new();
    for row in &rows {
        let end=row.start.checked_add(row.duration).ok_or("subtitle time overflow")?;
        require(row.start>=prev&&row.duration>0&&end<=MAX_TIME&&row.text.len()<=16000&&
            !row.text.trim().is_empty()&&!row.text.contains('\0'),"manual subtitle timing/text")?;
        prev=end;
        require(std::path::Path::new(&row.path).is_absolute()&&seen.insert(row.path.as_str()),"invalid subtitle PNG path")?;
        require(raster::validate_png(&row.path)?==[1280,720],"subtitle canvas size")?;
        require(!p.nodes.iter().any(|n| n.start==row.start&&n.duration==row.duration&&
            p.assets.iter().any(|a|Some(&a.id)==n.asset.as_ref()&&
                a.legacy["jizura_manual831"].as_bool()==Some(true)&&
                a.legacy["subtitle436"]["text"].as_str()==Some(row.text.as_str()))),"manual subtitle interval already placed")?;
    }
    let lane=p.id("lane")?;
    p.lanes.insert(0,Lane{id:lane.clone(),name:"JIZURA".into(),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});
    for (i,row) in rows.into_iter().enumerate(){
        let name=format!("JIZURA {:03}",i+1);let asset=p.id("asset")?;let id=p.id("placement")?;
        p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"image".into(),path:row.path,
            legacy:json!({"jizura_manual831":true,"subtitle436":{"text":row.text},"width":1280,"height":720})});
        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),
            id,name,parent:None,lane:lane.clone(),start:row.start,duration:row.duration,source_in:0,
            asset:Some(asset),locked:false,visible:true,legacy:Value::Null});
    }
    Ok(())
}
#[cfg(test)]
mod manual831_tests{
 use super::*;
 #[test]
 fn manual_lyrics_publish_without_audio_validate_and_undo(){
    let mut e=Engine::default();
    let dir=std::env::temp_dir().join(format!("avs-jizura831-{}",std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();let a=dir.join("title.png");let b=dir.join("other.png");
    for f in [&a,&b]{image::RgbaImage::from_pixel(1280,720,image::Rgba([0,0,0,0])).save(f).unwrap();}
    let rows=vec![
        ManualCue831{start:500,duration:1000,text:"夜明け".into(),path:a.to_string_lossy().into_owned()},
        ManualCue831{start:2000,duration:500,text:"一行目".into(),path:b.to_string_lossy().into_owned()},
    ];
    let before=e.project.clone();let rev=e.revision;
    let mut overlap=rows.clone();overlap[1].start=900;
    assert!(e.run(Command::PublishJizura831{rows:overlap,expected_revision:rev}).is_err());
    assert_eq!(e.project,before);
    e.run(Command::PublishJizura831{rows:rows.clone(),expected_revision:rev}).unwrap();
    assert_eq!(e.project.nodes.iter().map(|n|(n.start,n.duration)).collect::<Vec<_>>(),[(500,1000),(2000,500)]);
    let rev=e.revision;
    assert!(e.run(Command::PublishJizura831{rows,expected_revision:rev}).is_err());
    e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
    let _=std::fs::remove_dir_all(dir);
 }
}

// Native editable clip hierarchy; preview and final render both use these
// regular timeline image placements and transform keyframes after commit.
#[derive(Debug,Deserialize)]
pub struct MvCut833{pub start:i64,pub duration:i64,pub text:String,pub background:String,pub foreground:String,pub keys:Vec<visual::TransformKey>}

pub(super) fn publish_mv833(p:&mut Project,cuts:Vec<MvCut833>,sound_asset:Option<String>)->R<String>{
    let lane_count=if sound_asset.is_some(){4}else{3};
    require(!p.read_only&&!cuts.is_empty()&&cuts.len()<=600&&p.lanes.len()+lane_count<=256&&
        p.assets.len()+cuts.len()*2<=MAX_ITEMS&&p.nodes.len()+cuts.len()*2+2<=MAX_ITEMS,"JIZURA MV project limit")?;
    let start=cuts[0].start;
    let mut end=0;
    let mut seen=HashSet::new();
    for cut in &cuts{
        let next=cut.start.checked_add(cut.duration).ok_or("JIZURA MV time overflow")?;
        require(cut.start>=end&&cut.duration>0&&next<=MAX_TIME&&!cut.text.trim().is_empty()&&
            !cut.text.contains('\0')&&cut.text.len()<=16000,"JIZURA MV cut")?;
        end=next;
        require(cut.keys.len()==2&&visual::valid_keys(&cut.keys)&&cut.keys[0].tick==0&&
           cut.keys[1].tick<=cut.duration,"JIZURA MV motion")?;
        for path in [&cut.background,&cut.foreground]{
            require(std::path::Path::new(path).is_absolute()&&seen.insert(path),"JIZURA MV image path")?;
            require(raster::validate_png(path)?==[1280,720],"JIZURA MV image size")?;
        }
    }
    let duration=end-start;
    let sound=if let Some(id)=sound_asset{
       let a=p.assets.iter().find(|a|a.id==id&&a.kind=="audio").ok_or("JIZURA MV audio missing")?;
       let (kind,source_duration,_)=media_source::probe(&a.path,p.tick_rate)?;
       require(kind=="audio"&&source_duration>0,"JIZURA MV audio invalid")?;
       Some((id,a.name.clone(),source_duration.min(duration)))
    }else{None};
    fn lane(p:&mut Project,name:&str,i:usize)->R<String>{
        let id=p.id("lane")?;
        p.lanes.insert(i,Lane{id:id.clone(),name:name.into(),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});Ok(id)
    }
    fn node(id:String,name:String,parent:Option<String>,lane:String,start:i64,duration:i64,asset:Option<String>,keys:Vec<visual::TransformKey>,legacy:Value)->Node{
        Node{transform_keys:keys,time_locked:false,folder_kind:None,transform:visual::Transform::default(),id,name,parent,lane,start,duration,source_in:0,asset,locked:false,visible:true,legacy}
    }
    let track=lane(p,"JIZURA MV",0)?;let fg=lane(p,"JIZURA Lyrics",1)?;let bg=lane(p,"JIZURA Background",2)?;
    let root=p.id("folder")?;
    p.nodes.push(node(root.clone(),"JIZURA MV".into(),None,track,start,duration,None,vec![],json!({"jizura833":{"role":"mv"}})));
    if let Some((asset,name,ds))=sound{
        let lane=lane(p,"JIZURA Audio",3)?;let id=p.id("placement")?;
        p.nodes.push(node(id,name,Some(root.clone()),lane,start,ds,Some(asset),vec![],json!({"jizura833":{"role":"audio"}})));
    }
    for (i,cut) in cuts.into_iter().enumerate(){
        for (path,label,track,keys,role) in [
            (cut.foreground,format!("JIZURA {:03}",i+1),fg.clone(),cut.keys,"lyrics"),
            (cut.background,format!("JIZURA BG {:03}",i+1),bg.clone(),vec![],"background")
        ]{
            let asset=p.id("asset")?;let id=p.id("placement")?;
            p.assets.push(Asset{id:asset.clone(),name:label.clone(),kind:"image".into(),path,
                legacy:json!({"width":1280,"height":720,"jizura833":{"role":role,"lyric":cut.text,"cut":i}})});
            p.nodes.push(node(id,label,Some(root.clone()),track,cut.start,cut.duration,Some(asset),keys,json!({"jizura833":{"role":role}})));
        }
    }
    Ok(root)
}

#[cfg(test)]
mod mv833_tests{
 use super::*;
 #[test]
 fn animated_mv_folder_is_composited_and_undoable(){
    let mut e=Engine::default();
    let tmp=std::env::temp_dir().join(format!("avs-jizura833-{}",std::process::id()));
    std::fs::create_dir_all(&tmp).unwrap();
    let fg=tmp.join("fg.png");let bg=tmp.join("bg.png");
    for x in [&fg,&bg]{image::RgbaImage::from_pixel(1280,720,image::Rgba([30,120,60,255])).save(x).unwrap();}
    let keys=vec![visual::TransformKey{tick:0,transform:visual::Transform{x:-0.2,opacity:0.15,..Default::default()},channels:None,ease_out:vec![]},
      visual::TransformKey{tick:300,transform:visual::Transform::default(),channels:None,ease_out:vec![]}];
    let before=e.project.clone();
    let r=e.revision;
    let make=|start|vec![MvCut833{start,duration:1200,text:"motion lyric".into(),background:bg.to_string_lossy().into(),foreground:fg.to_string_lossy().into(),keys:keys.clone()}];
    assert!(e.run(Command::PublishJizura833{cuts:make(-1),sound_asset:None,expected_revision:r}).is_err());
    e.run(Command::PublishJizura833{cuts:make(500),sound_asset:None,expected_revision:r}).unwrap();
    let node=e.project.nodes.iter().find(|p|p.legacy["jizura833"]["role"]=="lyrics").unwrap();
    let root=e.project.node(node.parent.as_deref().unwrap()).unwrap();
    assert!(root.folder());assert_eq!(root.duration,1200);
    assert!(visual::sample(node.transform,&node.transform_keys,150).x < -0.09);
    assert_eq!(visual::sample(node.transform,&node.transform_keys,900).opacity,1.);
    assert_eq!(e.project.nodes.iter().filter(|n|n.parent.as_deref()==Some(&root.id)).count(),2);
    for tick in [500,650,800]{
       let plan=preview::composite_plan(&e.project,tick);
       let export=preview::render_composite_plan(&e.project,tick);
       assert_eq!(plan.len(),2);assert_eq!(export.len(),2);
       let lyr=plan.iter().find(|v|v.id==node.id).unwrap();
       let rendered=export.iter().find(|v|v.id==node.id).unwrap();
       assert_eq!(lyr.transform,rendered.transform);
       assert_eq!(lyr.transform.x,visual::sample(node.transform,&node.transform_keys,tick-500).x);
    }
    e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
    let _=std::fs::remove_dir_all(tmp);
 }
}


#[derive(serde::Deserialize, Debug)]
pub struct Movie838{pub path:String,pub count:usize,pub fps:u32,pub start:i64}

fn publish_movie838(p:&mut Project,movie:Movie838,sound:Option<String>)->R<String>{
    let Movie838{path,count,fps,start}=movie;
    require(!p.read_only&&start>=0&&fps==24&&count>0&&count<=86400&&
        p.lanes.len()+3<=256&&p.nodes.len()+3<=MAX_ITEMS&&p.assets.len()+1<=MAX_ITEMS&&
        std::path::Path::new(&path).is_absolute()&&std::path::Path::new(&path).extension().and_then(|x|x.to_str())==Some("avi"),"JIZURA movie path or limits")?;
    let (kind,duration,info)=media_source::probe(&path,p.tick_rate)?;
    let stream=video::AviSource::open(&path)?;
    let path_len=std::fs::metadata(&path).map_err(|e|e.to_string())?.len();
    require(kind=="video"&&stream.frame_count()==count&&duration>0&&path_len<=1024*1024*1024+2_000_000&&
       start.checked_add(duration).is_some_and(|x|x<=MAX_TIME)&&video::dimensions(&info)==Some([1280,720]),
       "invalid JIZURA indexed frames")?;
    let sound=if let Some(id)=sound{
        let a=p.assets.iter().find(|a|a.id==id&&a.kind=="audio").ok_or("JIZURA MV audio missing")?;
        let (k,d,_)=media_source::probe(&a.path,p.tick_rate)?;
        require(k=="audio"&&d>0,"JIZURA MV audio invalid")?;
        Some((id,a.name.clone(),d.min(duration)))
    }else{None};
    fn lane(p:&mut Project,name:&str,i:usize)->R<String>{
        let id=p.id("lane")?;
        p.lanes.insert(i,Lane{id:id.clone(),name:name.into(),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});Ok(id)
    }
    let root_track=lane(p,"JIZURA MV",0)?;let video_track=lane(p,"JIZURA Motion",1)?;
    let root=p.id("folder")?;let asset=p.id("asset")?;
    let placement=p.id("placement")?;
    let node=|id:String, name:&str, parent:Option<String>, lane:String, asset:Option<String>, role:&str, duration:i64|
        Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),
        id,name:name.into(),parent,lane,start,duration,source_in:0,asset,locked:false,visible:true,
        legacy:json!({"jizura833":{"role":role}})};
    p.nodes.push(node(root.clone(),"JIZURA MV",None,root_track,None,"mv",duration));
    p.assets.push(Asset{id:asset.clone(),name:"JIZURA Motion".into(),kind:kind.into(),path,legacy:info});
    p.nodes.push(node(placement,"JIZURA Motion",Some(root.clone()),video_track,Some(asset),"background",duration));
    if let Some((id,name,len))=sound{
        let track=lane(p,"JIZURA Audio",2)?;
        let placement=p.id("placement")?;
        p.nodes.push(node(placement,&name,Some(root.clone()),track,Some(id),"audio",len));
    }
    Ok(root)
}

#[cfg(test)]
pub(super) fn sync_mv835(p:&mut Project,folder:Option<String>,cuts:Vec<MvCut833>,sound:Option<String>,config:Value)->R<Option<String>>{
    sync_mv838(p,folder,cuts,sound,config,None)
}

pub(super) fn sync_mv838(p:&mut Project,folder:Option<String>,cuts:Vec<MvCut833>,sound:Option<String>,config:Value,movie:Option<Movie838>)->R<Option<String>>{
    require(config.is_object()&&serde_json::to_vec(&config).map_err(|e|e.to_string())?.len()<=128*1024,"invalid JIZURA MV recipe")?;
    let old=if let Some(id)=folder.as_deref(){
        p.editable(id)?;let n=p.node(id)?.clone();
        require(n.parent.is_none()&&n.folder()&&!n.time_locked&&n.legacy["jizura833"]["role"]=="mv","an editable root JIZURA MV is required")?;
        Some(n)
    }else{None};
    if cuts.is_empty()&&movie.is_none(){
        if let Some(n)=old{
            let id=n.id.clone();
            let mut assets=HashSet::new();
            p.nodes.retain(|x|{
                let generated=x.parent.as_deref()==Some(id.as_str())&&matches!(x.legacy["jizura833"]["role"].as_str(),Some("lyrics"|"background"|"audio"));
                if generated&&x.legacy["jizura833"]["role"]!="audio"{assets.extend(x.asset.iter().cloned());}
                !generated
            });
            p.assets.retain(|a|!assets.contains(&a.id)||p.nodes.iter().any(|n|n.asset.as_deref()==Some(a.id.as_str())));
            p.nodes.iter_mut().find(|v|v.id==id).unwrap().legacy["jizura835"]=config;
            return Ok(Some(id));
        }
        return Ok(None)
    }
    let old_lane_ids:HashSet<_>=p.lanes.iter().map(|l|l.id.clone()).collect();
    let fresh=if let Some(m)=movie{publish_movie838(p,m,sound)?}else{publish_mv833(p,cuts,sound)?};
    if let Some(mut root)=old{
        let id=root.id.clone();let active=p.node(&fresh)?.clone();
        let mut assets=HashSet::new();let mut lanes=HashMap::new();
        for n in &p.nodes{
            if n.parent.as_deref()!=Some(id.as_str()){continue;}
            if let Some(role) = n.legacy["jizura833"]["role"].as_str().filter(|v|matches!(*v,"lyrics"|"background"|"audio")){
                lanes.insert(role.to_owned(),n.lane.clone());
                if role!="audio"{assets.extend(n.asset.iter().cloned());}
            }
        }
        p.nodes.retain(|n|n.id!=id&&n.id!=fresh&&!(
            n.parent.as_deref()==Some(id.as_str())&&matches!(n.legacy["jizura833"]["role"].as_str(),Some("lyrics"|"background"|"audio"))));
        // Keep this folder's identity, user-added children, lane, name and transform.
        for n in &mut p.nodes{
            if n.parent.as_deref()==Some(fresh.as_str()){
                n.parent=Some(id.clone());
                if let Some(lane)=n.legacy["jizura833"]["role"].as_str().and_then(|role|lanes.get(role)){n.lane=lane.clone();}
            }
        }
        let mut start=active.start;let mut end=active.end()?;
        for n in p.nodes.iter().filter(|n|n.parent.as_deref()==Some(id.as_str())){start=start.min(n.start);end=end.max(n.end()?);}
        root.start=start;root.duration=end-start;root.legacy["jizura835"]=config;
        p.nodes.push(root);
        p.assets.retain(|a|!assets.contains(&a.id)||p.nodes.iter().any(|n|n.asset.as_deref()==Some(a.id.as_str())));
        p.lanes.retain(|l|old_lane_ids.contains(&l.id)||p.nodes.iter().any(|n|n.lane==l.id));
        Ok(Some(id))
    }else{
        p.nodes.iter_mut().find(|n|n.id==fresh).unwrap().legacy["jizura835"]=config;
        Ok(Some(fresh))
    }
}


#[cfg(test)]
mod live835_tests{
 use super::*;
 #[test]fn live_mv_updates_same_folder_saves_and_undoes_without_duplicate_composite(){
    let mut e=Engine::default();
    let tmp=std::env::temp_dir().join(format!("avs-jizura835-{}",std::process::id()));std::fs::create_dir_all(&tmp).unwrap();
    let fg=tmp.join("text.png");let bg=tmp.join("bg.png");
    for f in [&fg,&bg]{image::RgbaImage::from_pixel(1280,720,image::Rgba([70,100,90,255])).save(f).unwrap();}
    let key=|tick|visual::TransformKey{tick,transform:visual::Transform::default(),channels:None,ease_out:vec![]};
    let cuts=|text:&str,start:i64|vec![MvCut833{start,duration:950,text:text.into(),background:bg.to_string_lossy().into(),foreground:fg.to_string_lossy().into(),keys:vec![key(0),key(250)]}];
    let first=e.run(Command::SyncJizura835{movie:None,folder:None,cuts:cuts("one",340),sound_asset:None,config:json!({"anchor":340,"rows":[{"text":"one","start":340,"duration":950}]}),expected_revision:e.revision}).unwrap();
    let id=first["jizura_folder835"].as_str().unwrap().to_owned();let lanes=e.project.lanes.len();
    e.run(Command::SyncJizura835{movie:None,folder:Some(id.clone()),cuts:cuts("two",340),sound_asset:None,config:json!({"anchor":340,"rows":[{"text":"two","start":340,"duration":950}]}),expected_revision:e.revision}).unwrap();
    assert_eq!(e.project.nodes.iter().filter(|n|n.folder()).count(),1);
    assert_eq!(e.project.lanes.len(),lanes);
    assert_eq!(e.project.node(&id).unwrap().legacy["jizura835"]["rows"][0]["text"],"two");
    let encoded=serde_json::to_string(&e.project).unwrap();let reloaded:Project=serde_json::from_str(&encoded).unwrap();
    reloaded.validate().unwrap();
    assert_eq!(reloaded.node(&id).unwrap().legacy["jizura835"]["rows"][0]["text"],"two");
    assert_eq!(preview::composite_plan(&reloaded,500).len(),2);assert_eq!(preview::render_composite_plan(&reloaded,500).len(),2);
    e.run(Command::Undo).unwrap();assert_eq!(e.project.node(&id).unwrap().legacy["jizura835"]["rows"][0]["text"],"one");
    e.run(Command::SyncJizura835{movie:None,folder:None,cuts:cuts("separate",2000),sound_asset:None,config:json!({"anchor":2000}),expected_revision:e.revision}).unwrap();
    assert_eq!(e.project.nodes.iter().filter(|n|n.folder()).count(),2);
    e.run(Command::SyncJizura835{movie:None,folder:Some(id.clone()),cuts:vec![],sound_asset:None,config:json!({"rows":[]}),expected_revision:e.revision}).unwrap();
    assert!(preview::composite_plan(&e.project,500).is_empty());assert_eq!(preview::composite_plan(&e.project,2100).len(),2);
    let _=std::fs::remove_dir_all(tmp);
 }
}


#[cfg(test)]
mod motion838_tests{
 use super::*;
 #[test] fn indexed_motion838_uses_shared_preview_and_export(){
   let path=std::env::var("AVS_JIZURA838_MOVIE").ok();
   let default=std::env::temp_dir().join(format!("avs-motion838-{}.avi",std::process::id()));
   let generated=path.is_none();
   let path=path.unwrap_or_else(||default.to_string_lossy().into_owned());
   if generated{
    let mut writer=crate::avi::Avi::new(std::fs::File::create(&path).unwrap(),1280,720,24,3).unwrap();
    for rgb in [[240,30,20],[30,40,245],[20,215,40]]{
     let image=image::RgbImage::from_pixel(1280,720,image::Rgb(rgb));
     let mut jpeg=Vec::new();image::codecs::jpeg::JpegEncoder::new(&mut jpeg).encode_image(&image).unwrap();
     writer.frame(&jpeg,&[0;8000]).unwrap();
    }
    writer.finish().unwrap();
   }
   let stream=crate::video::AviSource::open(&path).unwrap();
   let mut e=Engine::default();
   let root=sync_mv838(&mut e.project,None,vec![],None,json!({"rows":[]}),Some(Movie838{
    path:path.clone(),count:stream.frame_count(),fps:24,start:200
   })).unwrap().unwrap();
   let end=e.project.nodes.iter().filter(|n|n.parent.is_none()).map(|n|n.start+n.duration).max().unwrap();
   let sample=e.run(Command::SeekPreview{tick:end-1,expected_revision:e.revision}).unwrap();
   let final_view=e.run(Command::SeekPreview{tick:end,expected_revision:e.revision}).unwrap();
   assert_eq!(final_view["tick"],end);
   assert_eq!(final_view["composite_preview"],sample["composite_preview"]);
   assert_eq!(final_view["composite_preview"].as_array().unwrap().len(),1);
   let outside=e.run(Command::SeekPreview{tick:end+1,expected_revision:e.revision}).unwrap();
   assert!(outside["composite_preview"].as_array().unwrap().is_empty());
   let p=&e.project;p.validate().unwrap();
   let rate=p.tick_rate as u64;
   for (time,index) in [(200,0),(200+(rate as i64+23)/24,1),(200+(2*rate as i64+23)/24,2)]{
    let pre=crate::preview::composite_plan(p,time);let out=crate::preview::render_composite_plan(p,time);
    assert_eq!(pre.len(),1);assert_eq!(out.len(),1);
    assert_eq!(pre[0].path,path);assert_eq!(pre[0].source_time,out[0].source_time);
    assert_eq!(pre[0].parents,vec![root.as_str()]);
    assert_eq!(stream.frame_index(out[0].source_time.unwrap()).unwrap(),index);
   }
   assert_ne!(stream.rgba(&path,0).unwrap(),stream.rgba(&path,2).unwrap());
   if std::env::var_os("AVS_JIZURA841_LIVE_RENDER").is_some(){
    let mut frames=Vec::new();
    for time in [200,200+(rate as i64+23)/24,200+(2*rate as i64+23)/24]{
     let visuals=crate::preview::composite_plan(p,time);
     let layers:Vec<_>=visuals.into_iter().map(|v|json!({"path":v.path,"source_time":v.source_time,
       "stream_id":v.id,"transform":v.transform,"group_scopes":v.group_scopes})).collect();
     let req:crate::gpu::FrameRequest=serde_json::from_value(json!({
       "width":320,"height":180,"preview_decode":true,"layers":layers
     })).unwrap();
     let mut rgba=vec![0;req.bytes().unwrap()];
     let info=crate::gpu::render_with_lookahead(&req,&mut rgba,true).unwrap();
     let lit=rgba.chunks_exact(4).filter(|v|v[..3].iter().any(|c|*c>24)).count();
     eprintln!("real preview adapter={} tick={} visible_pixels={}",info.adapter,time,lit);
     assert!(lit>100);
     frames.push(rgba);
    }
    assert!(frames[0]!=frames[1]&&frames[1]!=frames[2],"moving frames repeated");
   }

   let saved:Project=serde_json::from_slice(&serde_json::to_vec(p).unwrap()).unwrap();
   saved.validate().unwrap();assert_eq!(crate::preview::render_composite_plan(&saved,200).len(),1);
   let same=sync_mv838(&mut e.project,Some(root.clone()),vec![],None,json!({"rows":[]}),Some(Movie838{
    path:path.clone(),count:stream.frame_count(),fps:24,start:200
   })).unwrap().unwrap();
   assert_eq!(same,root);
   assert_eq!(crate::preview::composite_plan(&e.project,200).len(),1);
   if let Some(dest)=std::env::var_os("AVS_JIZURA838_EXPORT"){
    let dest=std::path::PathBuf::from(dest);
    let total=(3*rate as i64)/24;
    let count=crate::frame_sequence::export(&e.project,&dest,200,total,24,320,180,None).unwrap();
    assert_eq!(count,3);
    let a=std::fs::read(dest.join("frame-000000.png")).unwrap();
    let c=std::fs::read(dest.join("frame-000002.png")).unwrap();
    assert_ne!(a,c);
   }
   if generated{std::fs::remove_file(path).unwrap();}
 }
}


#[cfg(test)] mod transcript_selection904_tests {
    use super::*;
    #[test] fn exact_trimmed_speed_subset_linked_atomic_undo_904() {
        let mut e=Engine::default();
        let root=std::env::temp_dir().join(format!("avs-transcript904-{}",std::process::id()));
        std::fs::create_dir_all(&root).unwrap();
        let paths=[root.join("cue2.png"),root.join("cue3.png")];
        for path in &paths {
            image::RgbaImage::from_pixel(1280,720,image::Rgba([20,130,220,255])).save(path).unwrap();
        }
        let wrong=root.join("wrong.png");
        image::RgbaImage::from_pixel(16,16,image::Rgba([0,0,0,0])).save(&wrong).unwrap();
        let a="transcript-asset".to_owned();let id="transcribed".to_owned();
        e.project.assets.push(Asset{id:a.clone(),name:"Real media fixture".into(),kind:"video".into(),
            path:concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi").into(),
            legacy:json!({"MediaAnalysis":{"segments":[{"start":1.,"end":2.,"text":"A"},{"start":2.,"end":3.,"text":"B"},
                {"start":3.,"end":4.,"text":"C"},{"start":4.,"end":5.,"text":"D"}]}})});
        let mut video=Node{id:id.clone(),name:"Source".into(),parent:None,lane:"lane-1".into(),start:2000,
            duration:2000,source_in:1000,asset:Some(a),locked:false,visible:true,time_locked:false,
            folder_kind:None,transform:visual::Transform::default(),transform_keys:vec![],legacy:Value::Null};
        clip_media430::put(&mut video,json!({"speed_start":2.,"speed_end":2.}));
        e.project.nodes.push(video.clone());e.selection=vec![id.clone()];e.tick=2700;
        let before=e.project.clone();let rev=e.revision;
        let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value::<Command>(v).unwrap());
        let req=json!({"op":"publish_transcript_selection904","id":id,"offset":1,"count":2,"paths":paths,
            "style":"mint","expected_revision":rev,"expected_tick":2700});
        for (key,val) in [("expected_tick",json!(2701)),("expected_revision",json!(rev+1)),("offset",json!(usize::MAX)),
            ("count",json!(9)),("style",json!("wrong")),("paths",json!([paths[0],wrong]))] {
            let mut bad=req.clone();bad[key]=val;assert!(run(&mut e,bad).is_err());assert_eq!(e.project,before);
        }
        e.selection.clear();assert!(run(&mut e,req.clone()).is_err());assert_eq!(e.project,before);
        e.selection=vec![id.clone()];run(&mut e,req.clone()).unwrap();
        assert_eq!((e.revision,e.undo.len()),(rev+1,1));
        assert_eq!(e.selection,vec![id.clone()]);
        assert_eq!(e.project.nodes[0],video);
        assert_eq!(e.project.nodes[1..].iter().map(|n|(n.start,n.duration)).collect::<Vec<_>>(),[(2500,500),(3000,500)]);
        assert_eq!(e.project.assets[1].legacy["subtitle436"],json!({"source_placement":id,"text":"B","style900":"mint"}));
        let link=&e.project.nodes[1].legacy["subtitle_link439"];
        assert_eq!((link["begin"].as_f64(),link["end"].as_f64()),(Some(2.),Some(3.)));
        let published=e.project.clone();
        let mut duplicate=req;duplicate["expected_revision"]=json!(e.revision);
        assert!(run(&mut e,duplicate).is_err());assert_eq!(e.project,published);
        e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
        e.run(Command::Redo).unwrap();assert_eq!(e.project,published);
        let mut reopened=Engine::default();reopened.run(Command::Load{project:published}).unwrap();
        assert_eq!(reopened.project.assets[2].legacy["subtitle436"]["style900"],"mint");
        let rev=reopened.revision;
        reopened.run(Command::Move{ids:vec![id],delta:600,lane_delta:0,expected_revision:Some(rev),overwrite:false,new_lane:false}).unwrap();
        assert_eq!(reopened.project.nodes[1..].iter().map(|n|(n.start,n.duration)).collect::<Vec<_>>(),[(3100,500),(3600,500)]);
        for path in paths.iter().chain(std::iter::once(&wrong)){let _=std::fs::remove_file(path);}
        let _=std::fs::remove_dir(root);
    }
}

