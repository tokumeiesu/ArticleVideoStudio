//! Read-only Foundation snapshot importer. Preserve entire input, never write back.
use super::*;
fn arr<'a>(v:&'a Value,k:&str)->R<&'a Vec<Value>>{v.get(k).and_then(Value::as_array).ok_or_else(||format!("missing array {k}"))}
fn s<'a>(v:&'a Value,k:&str)->R<&'a str>{v.get(k).and_then(Value::as_str).filter(|x|!x.is_empty()).ok_or_else(||format!("missing string {k}"))}
fn i(v:&Value,k:&str)->R<i64>{v.get(k).and_then(Value::as_i64).ok_or_else(||format!("missing integer {k}"))}
fn lane_id(index:i64)->String{format!("legacy-lane-{index}")}
fn prefix(k:&str,id:&str)->String{format!("{k}:{id}")}
pub fn import(bundle:Value)->R<Project>{
    let mut p=Project{read_only:true,legacy:bundle.clone(),lanes:vec![],assets:vec![],nodes:vec![],..Project::default()};
    let timeline=bundle.get("vector-timeline-autosave.json").ok_or("missing vector timeline")?;
    p.tick_rate=i(timeline,"tick_rate")?;
    if let Some(tempo)=bundle.get("daw-tempo-map.json"){
        require(tempo.get("schema").and_then(Value::as_u64)==Some(1),"invalid Foundation tempo schema")?;
        p.tempo_points=serde_json::from_value(tempo.get("points").ok_or("missing Foundation tempo points")?.clone()).map_err(|e|format!("Foundation tempo: {e}"))?;
        p.tempo_points.sort_by_key(|p|p.tick);
    }
    let mut lane_ids=HashSet::new();
    for t in arr(&bundle,"tracks.json")?{let index=i(t,"Index")?;require(index>=0,"negative lane")?;let id=lane_id(index);require(lane_ids.insert(id.clone()),"ambiguous duplicate legacy lane index")?;p.lanes.push(Lane{id,name:format!("レイヤー {}",index+1),gain:t.get("Gain362").and_then(Value::as_f64).unwrap_or(1.) as f32,muted:t.get("Muted").and_then(Value::as_bool).unwrap_or(false),pan:t.get("Pan362").and_then(Value::as_f64).unwrap_or(0.) as f32,solo:t.get("Solo362").and_then(Value::as_bool).unwrap_or(false),loop_enabled:t.get("LoopLaneR141f2b").and_then(Value::as_bool).unwrap_or(false),locked:t.get("Locked").and_then(Value::as_bool).unwrap_or(false),legacy:t.clone()});}
    let mut ensure_lane=|p:&mut Project,index:i64|->R<String>{require(index>=0,"negative lane")?;let id=lane_id(index);if lane_ids.insert(id.clone()){p.lanes.push(Lane{id:id.clone(),name:format!("レイヤー {}",index+1),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});}Ok(id)};
    for a in arr(&bundle,"shared-assets.json")?{let id=prefix("asset",s(a,"Id")?);let path=s(a,"FilePath")?.to_owned();let name=a.get("Label").and_then(Value::as_str).filter(|s|!s.is_empty()).unwrap_or(&path).to_owned();p.assets.push(Asset{id,name,kind:s(a,"Kind")?.into(),path,legacy:a.clone()});}
    for n in arr(&bundle,"media-placements.json")?{if n.get("RoughOnly").and_then(Value::as_bool)==Some(true){continue}let asset=prefix("asset",s(n,"AssetId")?);let name=p.assets.iter().find(|a|a.id==asset).ok_or("missing media asset")?.name.clone();let lane=ensure_lane(&mut p,i(n,"TrackIndex")?)?;p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:prefix("media",s(n,"PlacementId")?),name,parent:None,lane,start:i(n,"Start")?,duration:i(n,"Duration")?,source_in:n.get("SourceIn").and_then(Value::as_i64).unwrap_or(0),asset:Some(asset),locked:false,visible:true,legacy:n.clone()});}
    for n in arr(timeline,"placements")?{let id=s(n,"id")?;let asset=prefix("vector-asset",id);let scene=n.get("scene").ok_or("missing vector scene")?;let name=scene.get("name").and_then(Value::as_str).filter(|s|!s.is_empty()).unwrap_or(id).to_owned();p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"vector".into(),path:String::new(),legacy:scene.clone()});let lane=ensure_lane(&mut p,n.get("layer").and_then(Value::as_i64).unwrap_or(0))?;p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:prefix("vector",id),name,parent:None,lane,start:i(n,"start_tick")?,duration:i(scene,"duration_ticks")?,source_in:0,asset:Some(asset),locked:n.get("editor_locked").and_then(Value::as_bool).unwrap_or(false),visible:true,legacy:n.clone()});}
    if let Some(folders)=timeline.get("editor_folders_fix58"){
        let folders=folders.as_array().ok_or("invalid folders")?;
        let mut membership=HashSet::new();
        for f in folders{let id=prefix("folder",s(f,"Id")?);for m in arr(f,"Members")?{let kind=s(m,"Kind")?;require(kind=="media"||kind=="vector","invalid member kind")?;let member=prefix(kind,s(m,"Id")?);require(membership.insert(member.clone()),"duplicate folder membership")?;p.nodes.iter_mut().find(|n|n.id==member).ok_or("missing folder member")?.parent=Some(id.clone());}let lane=ensure_lane(&mut p,f.get("Lane350").and_then(Value::as_i64).unwrap_or(0))?;p.nodes.push(Node{transform_keys:vec![],time_locked:f.get("TimeLocked348").and_then(Value::as_bool).unwrap_or(false),folder_kind:None,transform:visual::Transform::default(),id,name:s(f,"Name")?.into(),parent:f.get("ParentId").and_then(Value::as_str).map(|x|prefix("folder",x)),lane,start:i(f,"Start")?,duration:i(f,"Duration")?,source_in:0,asset:None,locked:false,visible:true,legacy:f.clone()});}
    }
    if p.lanes.is_empty(){ensure_lane(&mut p,0)?;}
    // Foundation OrderedLanes533: legacy kind ordering then descending Index.
    // Next lane vector order is front-to-back; raw array order is not that order.
    p.lanes.sort_by(|a,b|{
        fn kind(l:&Lane)->i32{match l.legacy.get("Kind").and_then(Value::as_str){Some("ベクター")=>0,Some("テキスト")|None=>1,_=>-1}}
        fn index(l:&Lane)->i64{l.id.strip_prefix("legacy-lane-").and_then(|s|s.parse().ok()).unwrap_or(0)}
        kind(a).cmp(&kind(b)).then_with(||index(b).cmp(&index(a)))
    });
    for (i,l) in p.lanes.iter_mut().enumerate(){l.name=format!("レイヤー {}",i+1);}
    p.validate()?;Ok(p)
}
#[cfg(test)] mod tests{use super::*;#[test]fn import_fixture(){let p=import(serde_json::from_str(include_str!("../../../Tests/foundation-fixture.json")).unwrap()).unwrap();assert!(p.read_only);assert_eq!(p.nodes.len(),3);assert_eq!(p.node("media:p1").unwrap().parent.as_deref(),Some("folder:f2"));assert_eq!(p.tick_rate,1000);}}

#[cfg(test)]mod foundation_order_tests{use super::*;
 #[test]fn ordered_lanes_and_mix_metadata(){
  let mut bundle:Value=serde_json::from_str(include_str!("../../../Tests/foundation-fixture.json")).unwrap();
  bundle["tracks.json"]=json!([{"Kind":"テキスト","Index":0,"Gain362":1.0},{"Kind":"テキスト","Index":3,"Gain362":0.5,"Pan362":-0.25,"Solo362":true,"LoopLaneR141f2b":true},{"Kind":"ベクター","Index":1}]);
  let p=import(bundle).unwrap();assert!(p.read_only);assert_eq!(p.lanes.iter().map(|l|l.id.as_str()).collect::<Vec<_>>(),vec!["legacy-lane-1","legacy-lane-3","legacy-lane-0"]);
  let l=&p.lanes[1];assert_eq!(l.pan,-0.25);assert_eq!(l.gain,0.5);assert!(l.solo&&l.loop_enabled);assert_eq!(l.name,"レイヤー 2");
 }
}
