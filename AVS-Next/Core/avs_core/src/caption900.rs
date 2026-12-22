
use super::*;

#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct CaptionImport942 {
    pub start:i64,
    pub duration:i64,
    pub text:String,
    pub path:String,
}

pub(super) fn style900(style: &str) -> R<()> {
    if let Some(raw)=style.strip_prefix("c945~") {
        use crate::filmcraft_caption_style944::{Appearance,LinearGradient,Shadow,Stroke,StrokeStyle};
        let (base,fx)=raw.split_once('~').ok_or("invalid caption appearance")?;
        require(style.len()<640&&(base.starts_with("c942_")||base.starts_with("c944_")),"invalid caption appearance base")?;
        style900(base)?;
        let min=[0,0,0,0,0,0,0,0,0,0,0,25,0,0,0,0,0];
        let max=[18,u32::MAX,2,u32::MAX,32,80,359,48,48,1024,1024,300,360,100,200,80,1];
        let v: Vec<_>=fx.split('_').take(18).map(|s|u32::from_str_radix(s,16)).collect::<Result<Vec<_>,_>>()
            .map_err(|_|"invalid caption appearance value")?;
        require(v.len()==17 && v.iter().enumerate().all(|(i,x)|*x>=min[i]&&*x<=max[i]),"caption appearance out of range")?;
        let color=|value:u32| [(value>>16&255) as f32/255.,(value>>8&255) as f32/255.,(value&255) as f32/255.,(value>>24) as f32/255.];
        let stroke=StrokeStyle{enabled:v[0]>0,color:color(v[1]),width:v[0] as f32,kind:0};
        let angle=(v[6] as f32-90.).to_radians();
        let layer=Appearance{fill:(v[16]!=0).then_some([1.;4]),
            gradient:Some(LinearGradient{start:[1.;4],end:[1.;4],angle:0.,offset:v[14] as f32-100.}),
            strokes:if stroke.active(){vec![Stroke{style:stroke,runs:vec![]}]}else{vec![]},
            background:None,shadow:Some(Shadow{color:color(v[3]),offset:(angle.cos()*v[5] as f32,angle.sin()*v[5] as f32),size:0.,blur:v[4] as f32})};
        require(layer.gradient.is_some_and(|g|(-100. ..=100.).contains(&g.offset))&&
            layer.shadow.is_some_and(|s|s.offset.0.is_finite()&&s.offset.1.is_finite())&&
            layer.strokes.iter().all(|s|s.style.active()&&s.runs.is_empty()),"caption appearance invalid")?;
        return Ok(());
    }

    if let Some(raw)=style.strip_prefix("c944_") {
        let p:Vec<_>=raw.split('_').take(17).collect();
        require(p.len()==16,"invalid caption font recipe")?;
        let angle=u32::from_str_radix(p[14],16).map_err(|_|"invalid caption gradient angle")?;
        let face=p[15];
        require(angle<=359&&(face=="0"||(2..=240).contains(&face.len())&&face.len()%2==0&&face.bytes().all(|c|c.is_ascii_hexdigit())),
          "invalid caption font or gradient angle")?;
        return style900(&format!("c942_{}",p[..14].join("_")));
    }
    if let Some(params) = style.strip_prefix("c941_").or_else(||style.strip_prefix("c942_")) {
        let parts: Vec<_> = params.split('_').take(15).collect();
        let valid = |i: usize, max: u32| -> bool {
            let p=parts[i];
            !p.is_empty() && p.len()<=8 && p.bytes().all(|x| matches!(x,b'0'..=b'9'|b'a'..=b'f'))
                && u32::from_str_radix(p,16).is_ok_and(|x|x<=max)
        };
        let extended=style.starts_with("c942_");
        let minimum = |i: usize,min:u32| u32::from_str_radix(parts[i],16).is_ok_and(|x|x>=min);
        let filmcraft = crate::filmcraft_caption_style944::CaptionStyle::default();
        let default_spacing = (filmcraft.line_spacing * 100.) as u32;
        let shape=if extended {parts.len()==14 && valid(8,120) && minimum(8,18) &&
            valid(9,2) && valid(10,2) && valid(11,200) && valid(12,default_spacing+95) && minimum(12,default_spacing-45) && valid(13,u32::MAX)}
            else {parts.len()==8};
        if shape && valid(0,u32::MAX) && valid(1,u32::MAX) && valid(2,3)
            && valid(3,8) && valid(4,12) && valid(5,1) && valid(6,u32::MAX) && valid(7,1) {
            return Ok(());
        }
    }
    require(matches!(style, "white" | "mint" | "amber" | "paper" | "caution"),
        "invalid caption style")
}

pub(super) fn publish(p: &mut Project, text: String, path: String, start: i64,
    duration: i64, style: String) -> R<String> {
    require(!p.read_only && p.assets.len() < MAX_ITEMS && p.nodes.len() < MAX_ITEMS,
        "caption project limit")?;
    let text = text.trim().to_owned();
    require(!text.is_empty() && text.len() <= 16000 && !text.contains('\0'),
        "invalid caption text")?;
    style900(&style)?;
    let end = start.checked_add(duration).ok_or("caption time overflow")?;
    require(start >= 0 && duration > 0 && end <= MAX_TIME, "invalid caption timing")?;
    require(std::path::Path::new(&path).is_absolute() &&
        raster::validate_png(&path)? == [1280, 720], "caption canvas size")?;
    // Reuse only the top ordinary lane; a lower lane might put the caption
    // behind an existing layer. Never overwrite clips or use a looping lane.
    let usable_top = p.lanes.first().filter(|l| !l.locked && !l.loop_enabled &&
        !l.muted && l.legacy.is_null() && !p.nodes.iter().any(|n|
            n.parent.is_none() && n.lane == l.id && n.start < end &&
            start < n.end().unwrap_or(MAX_TIME))).map(|l| l.id.clone());
    let lane = if let Some(lane) = usable_top {
        lane
    } else {
        require(p.lanes.len() < 256, "caption lane limit")?;
        let lane = p.id("lane")?;
        p.lanes.insert(0, Lane {
            id: lane.clone(), name: "テロップ".into(), gain: 1., muted: false,
            pan: 0., solo: false, loop_enabled: false, locked: false, legacy: Value::Null,
        });
        lane
    };
    let name = "テロップ".to_owned();
    let asset = p.id("asset")?;
    let id = p.id("placement")?;
    p.assets.push(Asset { id: asset.clone(), name: name.clone(), kind: "image".into(), path,
        legacy: json!({"subtitle436":{"text":text,"style900":style},"width":1280,"height":720}) });
    p.nodes.push(Node { id: id.clone(), name, parent: None, lane, start, duration, source_in: 0,
        asset: Some(asset), locked: false, time_locked: false, visible: true, folder_kind: None,
        transform: visual::Transform::default(), transform_keys: vec![], legacy: Value::Null });
    Ok(id)
}

pub(super) fn edit(p: &mut Project, id: &str, text: String, path: String, style: String) -> R<()> {
    style900(&style)?;
    // The existing subtitle editor copies the selected placement's asset;
    // other placements that share pixels must keep their original image.
    subtitles436::edit_text(p, id, text, path)?;
    let asset = p.node(id)?.asset.clone().ok_or("missing caption asset")?;
    let target = p.assets.iter_mut().find(|a| a.id == asset).ok_or("missing caption asset")?;
    target.legacy["subtitle436"]["style900"] = json!(style);
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn caption_publish_edit_revision_and_normal_lane900() {
        let mut e = Engine::default();
        let dir = std::env::temp_dir().join(format!("avs-caption900-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let paths: Vec<_> = ["initial.png","overlap.png","edited.png","wrong.png"].iter()
            .map(|n| dir.join(n)).collect();
        for (i, p) in paths.iter().enumerate() {
            let dim = if i == 3 {(4,4)} else {(1280,720)};
            image::RgbaImage::from_pixel(dim.0, dim.1, image::Rgba([0,0,0,0]))
                .save(p).unwrap();
        }
        let publish = |e: &mut Engine, i: usize, style: &str, tick: i64, start: i64| {
            e.run(Command::PublishCaption900 { text: "見出し".into(), path: paths[i].to_string_lossy().into_owned(),
                style: style.into(), start, duration: 100, expected_revision: e.revision, expected_tick: tick })
        };
        let initial = e.project.clone();
        assert!(publish(&mut e, 0, "unknown", 0, 0).is_err());
        assert!(publish(&mut e, 0, "white", 0, 1).is_err());
        assert!(publish(&mut e, 0, "white", 1, 1).is_err());
        assert!(publish(&mut e, 3, "white", 0, 0).is_err());
        assert_eq!(e.project, initial);
        publish(&mut e, 0, "mint", 0, 0).unwrap();
        assert_eq!(e.project.lanes.len(), 1);
        let old = e.selection[0].clone();
        let n = e.project.node(&old).unwrap().clone();
        assert_eq!((n.start, n.duration), (0,100));
        assert_eq!(e.project.assets[0].legacy["subtitle436"]["style900"], "mint");
        publish(&mut e, 1, "amber", 0, 0).unwrap();
        assert_eq!(e.project.lanes.len(), 2);
        assert_eq!(e.project.lanes[0].name, "テロップ");
        assert_eq!(e.project.node(&old).unwrap(), &n);
        let top = e.selection[0].clone();
        let before_edit = e.project.clone();
        let rev = e.revision;
        let edit = |id: &str, tick: i64| Command::EditCaption900 { id: id.into(), text: "変更済み".into(),
            path: paths[2].to_string_lossy().into_owned(), style: "paper".into(),
            expected_revision: rev, expected_tick: tick };
        assert!(e.run(edit(&old,0)).is_err());
        assert!(e.run(edit(&top,1)).is_err());
        assert_eq!(e.project,before_edit);
        e.run(edit(&top,0)).unwrap();
        assert_eq!(e.project.node(&old).unwrap(), &n);
        assert_eq!(e.project.assets[1], before_edit.assets[1]);
        let updated = e.project.node(&top).unwrap();
        assert_eq!((updated.start, updated.duration, &updated.lane),
            (before_edit.nodes[1].start, before_edit.nodes[1].duration, &before_edit.nodes[1].lane));
        assert_eq!(e.project.assets.last().unwrap().legacy["subtitle436"], json!({"text":"変更済み","style900":"paper"}));
        e.run(Command::Undo).unwrap();
        crate::assert_restored_project(&e.project,&before_edit);
        let _ = std::fs::remove_dir_all(dir);
    }
}

