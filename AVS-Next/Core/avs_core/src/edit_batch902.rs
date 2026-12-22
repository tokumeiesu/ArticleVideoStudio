
use super::*;

#[derive(Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CaptionBatch902 {
    pub text: String,
    pub path: String,
    pub style: String,
    pub duration: i64,
}

#[derive(Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SpeechBatch902 {
    pub clip: SpeechClip,
    #[serde(default)]
    pub parent: Option<String>,
}

pub(super) fn apply(e: &mut Engine, steps: Vec<video_agent436::AgentStep436>,
    caption: Option<CaptionBatch902>, speech: Option<SpeechBatch902>,
    expected_revision: u64, expected_tick: i64) -> R<()> {
    require(!e.project.read_only && e.revision == expected_revision && e.tick == expected_tick,
        "batch edit context changed")?;
    require(e.selection.len() == 1 && steps.len() == 1 &&
        (caption.is_some() || speech.is_some()), "batch edit requires a cut and caption or narration")?;
    let video_id = &e.selection[0];
    require(steps.iter().all(|s| matches!(s,
        video_agent436::AgentStep436::Split{id,..} | video_agent436::AgentStep436::Trim{id,..}
        if id == video_id)), "batch edit requires split or trim of the selected video")?;
    if let video_agent436::AgentStep436::Split { at,.. } = &steps[0] {
        require(expected_tick.checked_sub(e.project.node(video_id)?.start) == Some(*at),
            "batch split must use the confirmed playhead")?;
    }
    // Commands can fail after earlier steps succeeded. Only the isolated
    // engine is ever modified until all media and target checks have passed.
    let mut stage=Engine { project:e.project.clone(), selection:e.selection.clone(),
        revision:expected_revision, tick:expected_tick, ..Engine::default() };
    stage.run(Command::ApplyVideoAgent436 { steps, expected_revision, expected_tick })?;
    if let Some(c) = caption {
        let rev = stage.revision;
        stage.run(Command::PublishCaption900 { text:c.text, path:c.path, style:c.style, duration:c.duration,
            start:expected_tick, expected_tick, expected_revision:rev })?;
    }
    if let Some(s) = speech {
        let rev = stage.revision;
        stage.run(Command::PublishSpeech{clips:vec![s.clip],parent:s.parent,
            start:expected_tick,gap_ms:0,expected_tick,expected_revision:rev})?;
    }
    e.commit(stage.project)?;
    e.selection=stage.selection;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn batch902_late_speech_failure_drops_cut_and_caption_then_one_undo() {
        let mut e=Engine::default();
        let root=std::env::temp_dir().join(format!("avs-edit-batch902-{}",std::process::id()));
        std::fs::create_dir_all(&root).unwrap();
        let caption=root.join("card.png");
        image::RgbaImage::from_pixel(1280,720,image::Rgba([60,100,200,255])).save(&caption).unwrap();
        let png=caption.to_str().unwrap().to_owned();
        let media=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");
        let opus=std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../Tests/tone4801.opus").canonicalize().unwrap();
        e.run(Command::AddAsset{name:"Base".into(),kind:"video".into(),path:media.into()}).unwrap();
        e.run(serde_json::from_value(json!({"op":"place","asset":e.project.assets[0].id,
            "parent":null,"lane":"lane-1","start":100,"duration":160})).unwrap()).unwrap();
        let video=e.selection[0].clone();
        e.run(Command::Seek{tick:120}).unwrap();
        let initial=e.project.clone();let rev=e.revision;let history=e.undo.len();
        let call=|path:&std::path::Path| json!({"op":"apply_edit_batch902","expected_revision":rev,"expected_tick":120,
            "steps":[{"action":"split","id":video,"at":20}],
            "caption":{"text":"見出し","path":png,"style":"mint","duration":1200},
            "speech":{"clip":{"name":"読み上げ","path":path,"provider":"VOICEVOX","style_id":3,"text":"音声"}}});
        let run=|e:&mut Engine,json:Value| e.run(serde_json::from_value::<Command>(json).unwrap());
        assert!(run(&mut e,call(&root.join("missing.opus"))).is_err());
        assert_eq!((e.project.clone(),e.revision,e.undo.len(),e.selection.clone(),e.tick),
            (initial.clone(),rev,history,vec![video.clone()],120));
        let mut stale=call(&opus);stale["expected_tick"]=json!(119);
        assert!(run(&mut e,stale).is_err());assert_eq!(e.project,initial);
        let mut away=call(&opus);away["steps"][0]["at"]=json!(60);
        assert!(run(&mut e,away).is_err());assert_eq!(e.project,initial);
        let mut too_many=call(&opus);let copy=too_many["steps"][0].clone();
        too_many["steps"].as_array_mut().unwrap().push(copy);
        assert!(run(&mut e,too_many).is_err());assert_eq!(e.project,initial);
        let mut without_insert=call(&opus);without_insert.as_object_mut().unwrap().remove("caption");
        without_insert.as_object_mut().unwrap().remove("speech");
        assert!(run(&mut e,without_insert).is_err());assert_eq!(e.project,initial);
        run(&mut e,call(&opus)).unwrap();
        assert_eq!(e.revision,rev+1);assert_eq!(e.undo.len(),history+1);
        let new=e.project.clone();assert_eq!(new.nodes.len(),4);
        let first=new.node(&video).unwrap();assert_eq!((first.start,first.duration),(100,20));
        assert!(new.nodes.iter().any(|n|n.start==120&&n.duration==140));
        for n in new.nodes.iter().filter(|n|n.start==120&&n.source_in==0) {
            let a=new.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).unwrap();
            assert!(a.legacy.get("speech").is_some()||a.legacy.get("subtitle436").is_some());
        }
        assert_eq!(new.nodes.iter().filter(|n|n.start==120&&n.source_in==0).count(),2);
        e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&initial);
        e.run(Command::Redo).unwrap();assert_eq!(e.project,new);
        let _=std::fs::remove_file(&caption);let _=std::fs::remove_dir(&root);
    }
}



