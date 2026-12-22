use super::*;

#[derive(Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct StoryScene926 {title:String,line:String,path:String,duration:i64}

pub(super) fn publish(e:&mut Engine,name:String,scenes:Vec<StoryScene926>,audio:Option<String>,revision:u64,tick:i64)->R<()>{
    require(e.revision==revision&&e.tick==tick&&!e.project.read_only&&e.project.nodes.is_empty()&&e.selection.is_empty(),"story project or playback position changed")?;
    require(valid_name(&name)&&(2..=4).contains(&scenes.len()),"invalid story structure")?;
    let mut p=e.project.clone();
    require(p.lanes.len()+2<=256&&p.assets.len()+scenes.len()+1<=MAX_ITEMS,"story project limit")?;
    let visual=add_lane(&mut p,"AIストーリー")?;
    let mut paths=HashSet::new();
    let mut selected=vec![];
    let mut at=0;
    for scene in scenes{
        require(valid_name(&scene.title)&&scene.title.chars().count()<=20&&
            !scene.line.trim().is_empty()&&scene.line.chars().count()<=38&&
            scene.line.chars().all(|v|!v.is_control())&&scene.duration>=p.tick_rate*2&&scene.duration<=p.tick_rate*6,
            "invalid scene caption or duration")?;
        require(std::path::Path::new(&scene.path).is_absolute()&&paths.insert(scene.path.clone())&&
                raster::validate_png(&scene.path)?==[1280,720],"invalid story scene image")?;
        let legacy=json!({"story926":{"title":scene.title,"line":scene.line},"width":1280,"height":720});
        selected.push(add_clip(&mut p,scene.title,"image",scene.path,&visual,at,scene.duration,legacy)?);
        at=at.checked_add(scene.duration).ok_or("story length overflow")?;
    }
    if let Some(path)=audio{
        let f=std::path::Path::new(&path);
        require(f.is_absolute()&&f.extension().and_then(|s|s.to_str())==Some("wav")&&wave::media_duration(f,p.tick_rate)?==at,
            "invalid story music or duration")?;
        let lane=add_lane(&mut p,"AI BGM")?;
        add_clip(&mut p,"AI BGM".into(),"audio",path,&lane,0,at,Value::Null)?;
    }
    e.commit(p)?;
    e.selection=selected;
    Ok(())
}

fn add_lane(p:&mut Project,name:&str)->R<String>{
    let lane=p.id("lane")?;
    p.lanes.push(Lane{id:lane.clone(),name:name.into(),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});
    Ok(lane)
}
fn add_clip(p:&mut Project,name:String,kind:&str,path:String,lane:&str,start:i64,duration:i64,legacy:Value)->R<String>{
    let asset=p.id("asset")?;let id=p.id("placement")?;
    p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:kind.into(),path,legacy});
    let keys=if kind=="image"{
        let first=visual::Transform::default();
        let last=visual::Transform{scale:1.06,..first};
        vec![visual::TransformKey{tick:0,transform:first,channels:None,ease_out:vec![]},
            visual::TransformKey{tick:duration-1,transform:last,channels:None,ease_out:vec![]}]
    }else{vec![]};
    p.nodes.push(Node{id:id.clone(),name,parent:None,lane:lane.into(),start,duration,source_in:0,asset:Some(asset),locked:false,
        time_locked:false,visible:true,folder_kind:None,transform:visual::Transform::default(),transform_keys:keys,legacy:Value::Null});
    Ok(id)
}

#[cfg(test)]
mod tests{
 use super::*;
 #[test]
 fn story926_commits_empty_project_only_and_undoes_together(){
   let dir=std::env::temp_dir().join(format!("avs-story926-rust-{}",std::process::id()));
   std::fs::create_dir_all(&dir).unwrap();
   let one=dir.join("one.png");let two=dir.join("two.png");let bad=dir.join("bad.png");
   image::RgbaImage::from_pixel(1280,720,image::Rgba([20,40,80,255])).save(&one).unwrap();
   image::RgbaImage::from_pixel(1280,720,image::Rgba([60,20,80,255])).save(&two).unwrap();
   image::RgbaImage::from_pixel(4,4,image::Rgba([0,0,0,255])).save(&bad).unwrap();
   let scene=|title:&str,path:&std::path::Path|StoryScene926{title:title.into(),line:"text".into(),path:path.to_string_lossy().into(),duration:3000};
   let mut e=Engine::default();let before=e.project.clone();let rev=e.revision;
   assert!(publish(&mut e,"story".into(),vec![scene("a",&one),scene("b",&bad)],None,rev,0).is_err());
   assert_eq!(e.project,before);
   assert!(publish(&mut e,"story".into(),vec![scene("a",&one),scene("b",&two)],None,rev+1,0).is_err());
   publish(&mut e,"story".into(),vec![scene("a",&one),scene("b",&two)],None,rev,0).unwrap();
   assert_eq!(e.project.nodes.iter().map(|n|(n.start,n.duration)).collect::<Vec<_>>(),vec![(0,3000),(3000,3000)]);
   assert!(e.project.nodes.iter().all(|n|n.transform_keys.len()==2&&n.transform_keys[1].transform.scale>1.));
   let now=e.revision;
   assert!(publish(&mut e,"story".into(),vec![scene("a",&one),scene("b",&two)],None,now,0).is_err());
   e.run(Command::Undo).unwrap();
   let mut restored=e.project.clone();restored.next_id=before.next_id;assert_eq!(restored,before);
 }
}
