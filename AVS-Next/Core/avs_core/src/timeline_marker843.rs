
// User-authored timeline markers are project metadata, never clip placements.
use super::*;
const KEY:&str="timeline_markers843";
const MAX:usize=512;

#[derive(Clone,Debug,PartialEq,serde::Serialize,serde::Deserialize)]
#[serde(deny_unknown_fields)]
pub(super) struct Marker {pub id:String,pub name:String,pub tick:i64}
#[derive(Debug,serde::Deserialize)]
#[serde(tag="action",rename_all="snake_case",deny_unknown_fields)]
pub enum Edit {
 Add{tick:i64}, Rename{id:String,name:String}, Move{id:String,tick:i64},
 Delete{id:String}, Duplicate{id:String,tick:i64}
}
pub(super) fn read(p:&Project)->R<Vec<Marker>>{
    let Some(value)=p.legacy.get(KEY) else{return Ok(Vec::new())};
    require(value.as_array().is_some_and(|a|a.len()<=MAX),"invalid timeline marker count")?;
    let rows:Vec<Marker>=serde_json::from_value(value.clone()).map_err(|_|"invalid timeline markers")?;
    let mut ids=HashSet::new();
    require(rows.iter().all(|m| m.id.strip_prefix("marker-").is_some_and(|v|v.parse::<u64>().is_ok()) &&
      !m.name.trim().is_empty()&&m.name.len()<=512&&!m.name.chars().any(char::is_control)&&
      (0..=MAX_TIME).contains(&m.tick)&&ids.insert(&m.id)),"invalid timeline marker")?;
    require(rows.windows(2).all(|w|(&w[0].tick,&w[0].id)<=(&w[1].tick,&w[1].id)),"unordered timeline markers")?;
    Ok(rows)
}
fn allocate(p:&mut Project,rows:&[Marker])->R<String>{
    loop{let id=p.id("marker")?;if !rows.iter().any(|m|m.id==id){return Ok(id)}}
}
pub(super) fn apply(p:&mut Project,edit:Edit)->R<()>{
    require(p.legacy.is_null()||p.legacy.is_object(),"unsupported project marker metadata")?;
    let mut rows=read(p)?;
    let find=|rows:&[Marker],id:&str|rows.iter().position(|m|m.id==id).ok_or("timeline marker no longer exists");
    match edit{
       Edit::Add{tick}=>{
          require(rows.len()<MAX,"timeline marker limit")?;
          let name=(1..=MAX+1).map(|n|format!("Marker {n}")).find(|name|rows.iter().all(|m|m.name!=*name)).unwrap();
          rows.push(Marker{id:allocate(p,&rows)?,tick,name});
       },
       Edit::Rename{id,name}=>{let i=find(&rows,&id)?;rows[i].name=name.trim().to_owned();},
       Edit::Move{id,tick}=>{let i=find(&rows,&id)?;rows[i].tick=tick;},
       Edit::Delete{id}=>{let i=find(&rows,&id)?;rows.remove(i);},
       Edit::Duplicate{id,tick}=>{
          require(rows.len()<MAX,"timeline marker limit")?;
          let i=find(&rows,&id)?;let name=rows[i].name.clone();
          rows.push(Marker{id:allocate(p,&rows)?,tick,name});
       }
    }
    write(p,rows)
}

pub(super) fn insert_named909(p:&mut Project,tick:i64,name:String)->R<String>{
    require(p.legacy.is_null()||p.legacy.is_object(),"unsupported project marker metadata")?;
    require((0..=MAX_TIME).contains(&tick)&&name.len()<=512&&!name.trim().is_empty()&&!name.chars().any(char::is_control),"invalid highlight marker name or time")?;
    let mut rows=read(p)?;
    let name=name.trim().to_owned();
    require(rows.len()<MAX,"timeline marker limit")?;
    require(!rows.iter().any(|m|m.tick==tick&&m.name==name),"this highlight marker already exists")?;
    let id=allocate(p,&rows)?;
    rows.push(Marker{id:id.clone(),name,tick});
    write(p,rows)?;
    Ok(id)
}

fn write(p:&mut Project,mut rows:Vec<Marker>)->R<()>{
    rows.sort_by(|a,b|a.tick.cmp(&b.tick).then(a.id.cmp(&b.id)));
    if p.legacy.is_null(){p.legacy=json!({});}
    let meta=p.legacy.as_object_mut().ok_or("invalid marker storage")?;
    if rows.is_empty(){meta.remove(KEY);}else{meta.insert(KEY.to_owned(),json!(rows));}
    read(p)?;Ok(())
}

#[derive(Debug,serde::Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ChapterTitle915 {pub(super) cue_id:String,pub(super) title:String}


pub(super) fn validate_title915(title:&str)->R<String>{
    let name=title.trim().to_owned();
    require(!name.is_empty()&&title.len()<=512&&name.chars().count()<=120
        &&!title.chars().any(|c|c.is_control()||matches!(c,'\u{2028}'..='\u{202e}'|'\u{2066}'..='\u{2069}')),
        "invalid chapter title")?;
    Ok(name)
}


pub(super) fn check_chapter_slots922(p:&Project,times:&[i64])->R<()>{
    require(p.legacy.is_null()||p.legacy.is_object(),"unsupported project marker metadata")?;
    require((2..=3).contains(&times.len())&&times.iter().all(|t|(0..=MAX_TIME).contains(t))
        &&times.windows(2).all(|w|w[0]<w[1]),"invalid digest chapter timeline order")?;
    let rows=read(p)?;
    require(rows.len().checked_add(times.len()).is_some_and(|n|n<=MAX),"timeline marker limit")?;
    require(!times.iter().any(|tick|rows.iter().any(|m|m.tick==*tick)),"a timeline marker already exists at the chapter start")
}

/// Titles are user-confirmed, but all marker clocks come only from already
/// validated new aliases. No marker ID or time is accepted from the caller.
pub(super) fn insert_chapters915(p:&mut Project,cue_ids:&[String],aliases:&[String],titles:Vec<ChapterTitle915>)->R<Vec<String>>{
    if titles.is_empty(){return Ok(Vec::new());}
    require(p.legacy.is_null()||p.legacy.is_object(),"unsupported project marker metadata")?;
    require((1..=3).contains(&titles.len())&&titles.len()==cue_ids.len()&&titles.len()==aliases.len(),
        "chapter titles must match all approved highlight cues")?;
    let mut rows=read(p)?;
    require(rows.len().checked_add(titles.len()).is_some_and(|n|n<=MAX),"timeline marker limit")?;
    let mut pending=Vec::with_capacity(titles.len());
    let mut names=HashSet::new();
    let mut cues=HashSet::new();
    let mut last=None;
    for ((row,cue_id),alias) in titles.into_iter().zip(cue_ids).zip(aliases){
        require(row.cue_id==*cue_id&&cues.insert(row.cue_id),"chapter cue order or duplicate is invalid")?;
        let name=validate_title915(&row.title)?;
        require(names.insert(name.clone()),"duplicate chapter title")?;
        let node=p.node(alias)?;
        let tick=node.start;
        require(node.parent.is_none()&&(0..=MAX_TIME).contains(&tick)&&last.is_none_or(|prev|prev<tick),
            "invalid chapter timeline order")?;
        require(!rows.iter().any(|m|m.tick==tick),"a timeline marker already exists at the chapter start")?;
        pending.push((tick,name));last=Some(tick);
    }
    let mut ids=Vec::with_capacity(pending.len());
    for (tick,name) in pending{
        let id=allocate(p,&rows)?;
        rows.push(Marker{id:id.clone(),name,tick});
        ids.push(id);
    }
    write(p,rows)?;
    Ok(ids)
}


#[cfg(test)]
mod tests{
 use super::*;
 #[test]fn named_marker_edit_restore_without_changing_timeline_content(){
   let mut e=Engine::default(); let base=e.project.clone();
   let run=|e:&mut Engine,edit|e.run(Command::EditTimelineMarker843{edit,expected_revision:e.revision});
   run(&mut e,Edit::Add{tick:1250}).unwrap();
   let id=read(&e.project).unwrap()[0].id.clone();
   run(&mut e,Edit::Rename{id:id.clone(),name:"カメラ切替".into()}).unwrap();
   run(&mut e,Edit::Duplicate{id:id.clone(),tick:800}).unwrap();
   run(&mut e,Edit::Move{id:id.clone(),tick:2350}).unwrap();
   let saved=e.project.clone();
   assert_eq!(read(&saved).unwrap().iter().map(|m|m.tick).collect::<Vec<_>>(),vec![800,2350]);
   assert_eq!(saved.nodes,base.nodes);assert_eq!(saved.assets,base.assets);assert_eq!(saved.lanes,base.lanes);
   assert_eq!(e.tick,0);
   assert_eq!(serde_json::from_str::<Project>(&serde_json::to_string(&saved).unwrap()).unwrap(),saved);
   assert!(run(&mut e,Edit::Move{id:id.clone(),tick:-1}).is_err());
   assert!(run(&mut e,Edit::Rename{id:id.clone(),name:"\n".into()}).is_err());
   assert!(e.run(Command::EditTimelineMarker843{edit:Edit::Delete{id:id.clone()},expected_revision:1}).is_err());
   assert_eq!(e.project,saved);
   run(&mut e,Edit::Delete{id}).unwrap();assert_eq!(read(&e.project).unwrap().len(),1);
   e.run(Command::Undo).unwrap();assert_eq!(e.project,saved);
   e.run(Command::Redo).unwrap();assert_eq!(read(&e.project).unwrap().len(),1);
 }

 #[test] fn digest_chapter915_atomic_actual_clocks_all_three_recipes(){
    fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).map_err(|e|e.to_string())?)}
    let f=std::env::temp_dir().join(format!("avs-chapters915-{}",std::process::id()));
    std::fs::create_dir_all(&f).unwrap();
    let png=[f.join("x.png"),f.join("y.png")];
    for p in &png{image::RgbaImage::from_pixel(1280,720,image::Rgba([10,50,180,255])).save(p).unwrap();}
    let wav=f.join("intro.wav");
    let mut bytes=b"RIFF".to_vec();bytes.extend_from_slice(&12036u32.to_le_bytes());
    bytes.extend_from_slice(b"WAVEfmt ");bytes.extend_from_slice(&16u32.to_le_bytes());bytes.extend_from_slice(&1u16.to_le_bytes());
    bytes.extend_from_slice(&1u16.to_le_bytes());bytes.extend_from_slice(&24000u32.to_le_bytes());bytes.extend_from_slice(&48000u32.to_le_bytes());
    bytes.extend_from_slice(&2u16.to_le_bytes());bytes.extend_from_slice(&16u16.to_le_bytes());bytes.extend_from_slice(b"data");
    bytes.extend_from_slice(&12000u32.to_le_bytes());bytes.extend_from_slice(&90i16.to_le_bytes().repeat(6000));std::fs::write(&wav,bytes).unwrap();
    let narration=json!({"path":wav,"text":"確認済みの冒頭です。","provider":"VOICEVOX","style_id":3});
    for (preview,application,captioned,intro) in [
      ("preview_transcript_highlight_batch911","apply_transcript_highlight_batch911",false,false),
      ("preview_transcript_highlight_caption_batch912","apply_transcript_highlight_caption_batch912",true,false),
      ("preview_transcript_highlight_intro913","apply_transcript_highlight_intro913",true,true),
    ]{
      let mut e=Engine::default();
      call(&mut e,json!({"op":"add_asset","kind":"audio","name":"saved","path":"chapters915-input.wav"})).unwrap();
      let media=e.project.assets[0].id.clone();let rev=e.revision;
      call(&mut e,json!({"op":"set_media_analysis","id":media,"path":"chapters915-input.wav","analysis":{"duration":9,"peak":0.25,"silence":[],"model":"saved","segments":[{"start":1,"end":3,"text":"前半です。"},{"start":5,"end":8,"text":"後半です。"}]},"expected_revision":rev})).unwrap();
      call(&mut e,json!({"op":"place","asset":media,"parent":null,"lane":"lane-1","start":1000,"duration":9000})).unwrap();
      let source=e.selection[0].clone();let rev=e.revision;let tick=e.tick;
      let q=call(&mut e,json!({"op":"plan_transcript_highlights909","id":source,"expected_revision":rev,"expected_tick":tick})).unwrap();
      let order=[q["cues"][1]["id"].as_str().unwrap().to_owned(),q["cues"][0]["id"].as_str().unwrap().to_owned()];
      let mut preview_req=json!({"op":preview,"id":source,"cue_ids":order,"expected_revision":rev,"expected_tick":tick});
      if intro{preview_req["narration"]=narration.clone();preview_req["caption_style"]=json!("mint");}
      else if captioned{preview_req["style"]=json!("mint");}
      let receipt=call(&mut e,preview_req).unwrap();
      let titles=json!([{"cue_id":order[0],"title":"　二番から  "},{"cue_id":order[1],"title":"一番へ"}]);
      let mut req=json!({"op":application,"id":source,"cue_ids":order,"expected_plan":receipt,"chapter_titles":titles,"expected_revision":rev,"expected_tick":tick});
      if captioned{req["paths"]=json!(png);}
      if intro{req["narration"]=narration.clone();}
      let at=if intro{10250}else{10000};
      apply(&mut e.project,Edit::Add{tick:9000}).unwrap();
      let baseline=e.project.clone();let undo=e.undo.len();
      let mut bad=req.clone();bad["chapter_titles"].as_array_mut().unwrap().swap(0,1);
      assert!(call(&mut e,bad).is_err());
      let mut bad=req.clone();bad["chapter_titles"][1]["title"]=json!(" 二番から ");
      assert!(call(&mut e,bad).is_err());
      let mut bad=req.clone();bad["chapter_titles"][1]["title"]=json!("一番\nへ");
      assert!(call(&mut e,bad).is_err());
      let mut bad=req.clone();bad["chapter_titles"][1]["tick"]=json!(7);
      assert!(call(&mut e,bad).is_err());
      assert_eq!(e.project,baseline);
      apply(&mut e.project,Edit::Add{tick:at+3000}).unwrap();
      let collision=e.project.clone();
      assert!(call(&mut e,req.clone()).is_err());
      assert_eq!(e.project,collision);assert_eq!((e.revision,e.undo.len()),(rev,undo));
      e.project=baseline.clone();
      let result=call(&mut e,req).unwrap();
      let chapter_ids=result["highlight_chapters915"].as_array().unwrap();
      assert_eq!(chapter_ids.len(),2);
      let markers=read(&e.project).unwrap();
      assert_eq!(markers.iter().map(|m|(m.tick,m.name.as_str())).collect::<Vec<_>>(),vec![(9000,"Marker 1"),(at,"二番から"),(at+3000,"一番へ")]);
      assert_eq!(markers[1].id,chapter_ids[0]);assert_eq!(markers[2].id,chapter_ids[1]);
      assert_eq!((e.revision,e.undo.len()),(rev+1,undo+1));
      assert_eq!(e.project.nodes[..baseline.nodes.len()],baseline.nodes);
      let after=e.project.clone();
      e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&baseline);
      e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
      e.run(Command::Load{project:serde_json::from_value(serde_json::to_value(&after).unwrap()).unwrap()}).unwrap();assert_eq!(e.project,after);
      let key=markers[1].id.clone();
      e.run(Command::EditTimelineMarker843{edit:Edit::Rename{id:key,name:"あとから編集".into()},expected_revision:e.revision}).unwrap();
      assert_eq!(read(&e.project).unwrap()[1].name,"あとから編集");
    }
    for p in &png{let _=std::fs::remove_file(p);}
    let _=std::fs::remove_file(wav);let _=std::fs::remove_dir(f);
 }

}
