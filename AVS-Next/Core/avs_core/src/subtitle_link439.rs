//! Linked subtitle timing. The source interval is immutable; only ordinary
//! placement timing/visibility is updated. No media files are rewritten.
use super::*;
const KEY:&str="subtitle_link439";
fn clock(n:&Node)->Value{json!([n.start,n.duration,n.source_in,clip_media430::speed(n)])}
fn placement(n:&Node)->Value{json!([n.start,n.duration,n.source_in,n.visible,n.lane,n.parent])}
pub(super) fn new_link(id:&str,source:&Node,lane:&str,cue:&subtitles436::Cue436)->Value{
 json!({"owner":id,"source":source.id,"asset":source.asset,"begin":cue.source_start,"end":cue.source_end,"clock":clock(source),"last":[cue.start,cue.duration,0,true,lane,source.parent],"status":"linked"})
}
#[derive(Clone)]struct Update{index:usize,start:i64,duration:i64,visible:bool,clock:Value}
/// Root placements and same-slide deck captions follow immutable source time.
/// Manual edits detach links; only explicit slide duplication remaps ownership.
/// Collisions defer the entire affected lane instead of overwriting any clip.
pub(super) fn refresh(p:&mut Project){
 if !p.nodes.iter().any(|n|n.legacy.get(KEY).is_some()){return;}
 let nodes:HashMap<_,_>=p.nodes.iter().enumerate().map(|(i,n)|(n.id.as_str(),i)).collect();
 let lanes:HashMap<_,_>=p.lanes.iter().map(|l|(l.id.as_str(),l)).collect();
 let assets:HashMap<_,_>=p.assets.iter().map(|a|(a.id.as_str(),a.kind.as_str())).collect();
 let mut updates=Vec::<Update>::new();let mut statuses=Vec::<(usize,&str)>::new();
 for (i,n) in p.nodes.iter().enumerate(){
  let Some(link)=n.legacy.get(KEY) else{continue};
  if link["status"]=="manual"{continue;}
  if n.time_locked{continue;}
  // commit runs before project validation: never traverse malformed cycles unbounded.
  let mut ancestor=Some(n);let mut unlocked=false;for _ in 0..32{let Some(v)=ancestor else{break};if v.locked||lanes.get(v.lane.as_str()).is_none_or(|l|l.locked){break}if v.parent.is_none(){unlocked=true;break}ancestor=v.parent.as_deref().and_then(|id|nodes.get(id)).map(|j|&p.nodes[*j]);}if !unlocked{continue;}
  if link["owner"].as_str()!=Some(n.id.as_str()){statuses.push((i,"manual"));continue;}
  let Some(source)=link["source"].as_str().and_then(|id|nodes.get(id)).map(|j|&p.nodes[*j]) else{statuses.push((i,if link["last"]!=placement(n){"manual"}else{"source_unavailable"}));continue;};
  let slide=n.legacy["deckCaption568"].as_bool()==Some(true)&&source.legacy["deckNarration567"].as_bool()==Some(true)&&n.parent.is_some()&&source.parent==n.parent&&n.parent.as_deref().and_then(|id|nodes.get(id)).is_some_and(|j|p.nodes[*j].legacy["deck560"]["role"].as_str()==Some("slide"));
  // Deck ripple and folder moves translate both source and caption together.
  // Keep the link only when the relative placement and every other field agree.
  let current=placement(n);let mut translated=link["last"].clone();
  let together=slide&&link["clock"][0].as_i64().zip(translated[0].as_i64()).is_some_and(|(old_source,old_caption)|{
   if translated.is_array(){translated[0]=json!(old_caption.saturating_add(source.start.saturating_sub(old_source)));}translated==current
  });
  if link["last"]!=current&&!together{statuses.push((i,"manual"));continue;}
  if source.id==n.id||(!slide&&(source.parent.is_some()||n.parent.is_some()))||!matches!(source.asset.as_deref().and_then(|a|assets.get(a).copied()),Some("video"|"audio"))||n.asset.as_deref().and_then(|a|assets.get(a).copied())!=Some("image")||link["asset"].as_str()!=source.asset.as_deref()||lanes.get(source.lane.as_str()).is_none_or(|l|l.loop_enabled)||lanes.get(n.lane.as_str()).is_none_or(|l|l.loop_enabled){statuses.push((i,"source_unavailable"));continue;}
  let next_clock=clock(source);if link["clock"]==next_clock&&matches!(link["status"].as_str(),Some("linked"|"outside")){continue;}
  let (Some(a),Some(b))=(link["begin"].as_f64(),link["end"].as_f64()) else{statuses.push((i,"manual"));continue;};
  if !a.is_finite()||!b.is_finite()||a<0.||b<=a||b>3600.1{statuses.push((i,"manual"));continue;}
  let start=source.start.saturating_add(subtitles436::inverse(source,a*p.tick_rate as f64).round() as i64);
  let end=source.start.saturating_add(subtitles436::inverse(source,b*p.tick_rate as f64).round() as i64);
  let visible=end>start;
  if visible&&(start<0||end>MAX_TIME||n.parent.as_deref().and_then(|id|nodes.get(id)).is_some_and(|j|start<p.nodes[*j].start||p.nodes[*j].end().map_or(true,|v|end>v))){statuses.push((i,"source_unavailable"));continue;}
  updates.push(Update{index:i,start:if visible{start}else{n.start},duration:if visible{end-start}else{n.duration},visible,clock:next_clock});
 }
 // Sweep each affected lane once. Existing overlaps unrelated to a proposed
 // move are not our responsibility. Never erase or overwrite other clips.
 let proposed:HashMap<_,_>=updates.iter().map(|u|(u.index,u)).collect();
 let affected:HashSet<_>=updates.iter().map(|u|{let n=&p.nodes[u.index];(n.parent.as_deref(),n.lane.as_str())}).collect();
 let mut intervals:HashMap<(Option<&str>,&str),Vec<(i64,i64,bool)>>=HashMap::new();
 for (i,n) in p.nodes.iter().enumerate(){let key=(n.parent.as_deref(),n.lane.as_str());if !affected.contains(&key){continue;}
  let (start,duration,visible,changed)=if let Some(u)=proposed.get(&i){(u.start,u.duration,u.visible,u.start!=n.start||u.duration!=n.duration||u.visible!=n.visible)}else{(n.start,n.duration,n.visible,false)};
  if visible{intervals.entry(key).or_default().push((start,start.saturating_add(duration),changed));}
 }
 let mut blocked=HashSet::<(Option<String>,String)>::new();
 for (lane,mut spans) in intervals{spans.sort_unstable();let(mut all_end,mut changed_end)=(i64::MIN,i64::MIN);for (a,b,changed) in spans{if (changed&&all_end>a)||changed_end>a{blocked.insert((lane.0.map(str::to_owned),lane.1.to_owned()));break;}all_end=all_end.max(b);if changed{changed_end=changed_end.max(b);}}}
 drop(proposed);drop(affected);drop(nodes);drop(lanes);drop(assets);
 for (i,status) in statuses{p.nodes[i].legacy[KEY]["status"]=json!(status);}
 for u in updates{let n=&mut p.nodes[u.index];if blocked.contains(&(n.parent.clone(),n.lane.clone())){n.legacy[KEY]["status"]=json!("collision");continue;}
  n.start=u.start;n.duration=u.duration;n.visible=u.visible;let last=placement(n);n.legacy[KEY]["last"]=last;n.legacy[KEY]["clock"]=u.clock;n.legacy[KEY]["status"]=json!(if u.visible{"linked"}else{"outside"});
 }
}

#[cfg(test)]mod tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn fixture()->Engine{
  let mut e=Engine::default();call(&mut e,json!({"op":"add_asset","name":"audio","kind":"audio","path":"sound.wav"})).unwrap();
  e.project.assets[0].legacy=json!({"audio_seconds":20.});let asset=e.project.assets[0].id.clone();call(&mut e,json!({"op":"place","asset":asset,"lane":"lane-1","parent":null,"start":0,"duration":10000})).unwrap();let source=e.project.nodes[0].clone();
  let lane=Lane{id:"subs".into(),name:"字幕".into(),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null};e.project.lanes.insert(0,lane);
  e.project.assets.push(Asset{id:"caption".into(),name:"字幕".into(),kind:"image".into(),path:"test.png".into(),legacy:Value::Null});
  let cue=subtitles436::Cue436{start:2000,duration:2000,text:"字幕".into(),source_start:2.,source_end:4.};let mut n=source.clone();n.id="sub".into();n.lane="subs".into();n.asset=Some("caption".into());n.start=cue.start;n.duration=cue.duration;n.legacy=json!({"subtitle_link439":new_link("sub",&source,"subs",&cue)});e.project.nodes.push(n);e
 }
 #[test]fn follows_move_speed_trim_and_undo(){let mut e=fixture();let id=e.project.nodes[0].id.clone();let before=e.project.clone();
  call(&mut e,json!({"op":"move","ids":[id],"delta":1000})).unwrap();assert_eq!(e.project.node("sub").unwrap().start,3000);
  let rev=e.revision;call(&mut e,json!({"op":"set_clip_media","id":id,"speed_start":2.,"speed_end":2.,"expected_revision":rev})).unwrap();assert_eq!(e.project.node("sub").unwrap().start,2000);assert_eq!(e.project.node("sub").unwrap().duration,1000);
  call(&mut e,json!({"op":"trim","id":id,"start":4000,"duration":2000})).unwrap();assert!(!e.project.node("sub").unwrap().visible);
  call(&mut e,json!({"op":"undo"})).unwrap();assert!(e.project.node("sub").unwrap().visible);call(&mut e,json!({"op":"undo"})).unwrap();call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
 }
 #[test]fn same_slide_caption_follows_source_and_ripple(){
  let mut e=fixture();let mut slide=e.project.nodes[0].clone();slide.id="slide".into();slide.asset=None;slide.duration=20000;slide.legacy=json!({"deck560":{"role":"slide"}});e.project.nodes.push(slide);
  let id=e.project.nodes[0].id.clone();e.project.nodes[0].parent=Some("slide".into());e.project.nodes[0].legacy=json!({"deckNarration567":true});
  let source=e.project.nodes[0].clone();let sub=e.project.nodes.iter_mut().find(|n|n.id=="sub").unwrap();sub.parent=Some("slide".into());sub.legacy=json!({"deckCaption568":true,"subtitle_link439":new_link("sub",&source,"subs",&subtitles436::Cue436{start:2000,duration:2000,text:"字幕".into(),source_start:2.,source_end:4.})});
  e.project.nodes[0].start+=1000;refresh(&mut e.project);assert_eq!(e.project.node("sub").unwrap().start,3000);
  for n in &mut e.project.nodes{n.start+=500;}refresh(&mut e.project);assert_eq!(e.project.node("sub").unwrap().start,3500);assert_eq!(e.project.node("sub").unwrap().legacy[KEY]["status"],"linked");
  let mut copy=e.project.node("sub").unwrap().clone();copy.id="sub-copy".into();copy.parent=Some("slide-copy".into());copy.start+=20000;remap_slide569(&mut copy,&HashMap::from([(id,"voice-copy".into())]),20000);assert_eq!(copy.legacy[KEY]["source"],"voice-copy");assert_eq!(copy.legacy[KEY]["owner"],"sub-copy");assert_eq!(copy.legacy[KEY]["last"],placement(&copy));
 }
 #[test]fn manual_edit_detaches_and_collision_defers(){let mut e=fixture();let id=e.project.nodes[0].id.clone();call(&mut e,json!({"op":"move","ids":["sub"],"delta":100})).unwrap();assert_eq!(e.project.node("sub").unwrap().legacy[KEY]["status"],"manual");call(&mut e,json!({"op":"move","ids":[id],"delta":1000})).unwrap();assert_eq!(e.project.node("sub").unwrap().start,2100);
  let mut e=fixture();let id=e.project.nodes[0].id.clone();let mut other=e.project.node("sub").unwrap().clone();other.id="other".into();other.start=4500;other.legacy=Value::Null;e.project.nodes.push(other.clone());call(&mut e,json!({"op":"move","ids":[id],"delta":2000})).unwrap();assert_eq!(e.project.node("sub").unwrap().start,2000);assert_eq!(e.project.node("sub").unwrap().legacy[KEY]["status"],"collision");assert_eq!(e.project.node("other").unwrap(),&other);
 }
}

/// A slide duplicate owns its own caption link even when raster assets are shared.
pub(super) fn remap_slide569(n:&mut Node,ids:&HashMap<String,String>,delta:i64){
 let last=placement(n);let Some(link)=n.legacy.get_mut(KEY) else{return};
 let Some(source)=link["source"].as_str().and_then(|id|ids.get(id)).cloned() else{link["status"]=json!("manual");return};
 let Some(start)=link["clock"][0].as_i64() else{link["status"]=json!("manual");return};
 if !link["clock"].is_array(){link["status"]=json!("manual");return}
 link["source"]=json!(source);link["owner"]=json!(n.id);link["clock"][0]=json!(start.saturating_add(delta));link["last"]=last;
}
