//! Slide transitions and ordinary source-clock animation keys. No second timeline.
use super::*;
use visual::{Channel,ChannelEase,Ease,Transform,TransformKey};
const KEY:&str="push566";
#[derive(Clone,Copy,Debug,Deserialize,Serialize,PartialEq,Eq)]
#[serde(rename_all="snake_case")]
pub enum Direction{Left,Right,Up,Down,Crossfade,WipeLeft,WipeRight,WipeUp,WipeDown}
#[derive(Clone,Copy,Debug,Deserialize,Serialize)]
#[serde(deny_unknown_fields)]
pub struct Push{pub direction:Direction,pub ticks:i64}
fn role(n:&Node,r:&str)->bool{n.folder()&&n.legacy.get("deck560").and_then(|v|v.get("role")).and_then(Value::as_str)==Some(r)}
fn stored(n:&Node)->Option<Push>{serde_json::from_value(n.legacy.get("deck560")?.get(KEY)?.clone()).ok()}
pub fn validate(n:&Node)->R<()> {if let Some(v)=n.legacy.get("deck560").and_then(|m|m.get(KEY)){if !v.is_null(){let t:Push=serde_json::from_value(v.clone()).map_err(|_|"invalid deck transition")?;require(role(n,"slide")&&(1..=MAX_TIME).contains(&t.ticks),"invalid deck transition")?;}}Ok(())}
fn previous<'a>(p:&'a Project,s:&Node)->Option<&'a Node>{let d=p.node(s.parent.as_deref()?).ok()?;if !role(d,"deck"){return None}let mut candidates=p.nodes.iter().filter(|n|n.parent==s.parent&&role(n,"slide")&&n.end().ok()==Some(s.start));let prev=candidates.next()?;if candidates.next().is_some(){return None}Some(prev)}
// Restrict the push effect to ordinary 2D slides. Unsupported nested/3D/live/video
// composition uses a cut, including when a later edit changes a slide's contents.
fn simple(p:&Project,s:&Node)->bool{
 let Some(d)=s.parent.as_deref().and_then(|id|p.node(id).ok()) else{return false};
 if d.parent.is_some()||d.transform!=Transform::default()||s.transform!=Transform::default()||!s.visible||!d.visible||photo_group::enabled(d)||photo_group::enabled(s)||scene_pose::composite(d)||scene_pose::composite(s){return false}
 p.nodes.iter().filter(|n|n.parent.as_deref()==Some(s.id.as_str())).all(|n|photo_clip::scope(p,&n.id).is_none()&&n.asset.as_ref().and_then(|id|p.assets.iter().find(|a|&a.id==id)).is_some_and(|a|matches!(a.kind.as_str(),"image"|"vector"|"audio"|"midi")&&!live_capture::is_live(&a.path)))
}
pub(super) fn set_push(p:&mut Project,id:&str,push:Option<Push>)->R<()> {
 p.editable(id)?;let s=p.node(id)?;require(role(s,"slide"),"slide folder required")?;
 if let Some(t)=push{let old=previous(p,s).ok_or("push requires preceding contiguous slide")?;require(t.ticks>0&&t.ticks<s.duration&&t.ticks<=p.tick_rate*10,"transition duration outside slide")?;require(simple(p,s)&&simple(p,old),"push supports ordinary 2D slides only")?;if grouped569(t.direction){require(opaque569(p,s)&&opaque569(p,old),"fade/wipe requires ordinary opaque slide backgrounds")?;}}
 p.nodes.iter_mut().find(|n|n.id==id).unwrap().legacy["deck560"][KEY]=json!(push);Ok(())
}
fn offset(direction:Direction,f:f32)->(f32,f32){match direction{Direction::Left=>(f,0.),Direction::Right=>(-f,0.),Direction::Up=>(0.,f),Direction::Down=>(0.,-f),_=>(0.,0.)}}
fn grouped569(d:Direction)->bool{matches!(d,Direction::Crossfade|Direction::WipeLeft|Direction::WipeRight|Direction::WipeUp|Direction::WipeDown)}
// Normal source-over on an opaque, full-slide background gives an exact
// crossfade when the incoming slide is isolated and merged once.
fn opaque569(p:&Project,s:&Node)->bool{
 let ordinary=p.nodes.iter().filter(|n|n.parent.as_deref()==Some(s.id.as_str()));
 if !ordinary.clone().all(|n|n.transform.blend==visual::Blend::Normal){return false}
 ordinary.filter(|n|n.visible&&n.start==s.start&&n.duration==s.duration&&n.transform_keys.is_empty()).any(|n|{
  let t=n.transform;let centered=t.x==0.&&t.y==0.&&t.rotation==0.&&t.opacity==1.&&t.scale_x.unwrap_or(t.scale)==1.&&t.scale_y.unwrap_or(t.scale)==1.;
  centered&&n.asset.as_ref().and_then(|id|p.assets.iter().find(|a|&a.id==id)).is_some_and(|a|{let r=&a.legacy["deck560"];a.kind=="image"&&r["kind"].as_str()==Some("background")&&r["w"].as_u64()==Some(1280)&&r["h"].as_u64()==Some(720)&&r["fill"].as_u64().is_some_and(|v|v>>24==255)})
 })
}
fn merge_scope569(id:&str,d:Direction,progress:f32)->photo_group::Scope{
 let direction=match d{Direction::WipeLeft=>4,Direction::WipeRight=>3,Direction::WipeUp=>6,Direction::WipeDown=>5,_=>0};
 photo_group::Scope{id:id.to_owned(),opacity:if d==Direction::Crossfade{progress}else{1.},clipping:false,wipe569:(direction!=0).then_some([direction,(progress*65535.).round() as u32])}
}
// Reuse the normal static plan at the previous final tick. This guarantees
// source validation and lane ordering match the regular preview/export engine.
pub(super) fn push_plan<'a>(p:&'a Project,tick:i64,mut plan:Vec<preview::Visual<'a>>,static_at:impl Fn(i64)->Vec<preview::Visual<'a>>)->Vec<preview::Visual<'a>>{
 for s in p.nodes.iter().filter(|n|role(n,"slide")&&n.start<=tick&&n.end().is_ok_and(|e|tick<e)){
  let Some(t)=stored(s) else{continue};let length=t.ticks.min(s.duration-1);if length<=0||tick-s.start>=length{continue}
  let Some(old)=previous(p,s) else{continue};if !simple(p,s)||!simple(p,old){continue}
  let belongs=|v:&preview::Visual<'_>,id:&str|v.parents.contains(&id);
  let Some(first)=plan.iter().position(|v|belongs(v,&s.id)) else{continue};
  let mut outgoing:Vec<_>=static_at(s.start-1).into_iter().filter(|v|belongs(v,&old.id)).collect();if outgoing.is_empty(){continue}
  // Do not exceed the established 32-layer preview/export limit due to overlap.
  if plan.len()+outgoing.len()>32{continue}
  let progress=(tick-s.start) as f32/length as f32;
  if grouped569(t.direction){
   if !opaque569(p,s)||!opaque569(p,old){continue}
   let count=plan.iter().filter(|v|belongs(v,&s.id)).count();
   if plan[first..first+count].iter().any(|v|!belongs(v,&s.id)){continue}
   let scope=merge_scope569(&s.id,t.direction,progress);
   for v in plan.iter_mut().filter(|v|belongs(v,&s.id)){v.transform.opacity*=scope.opacity;v.group_scopes.push(scope.clone());}
  }else{
   let (ix,iy)=offset(t.direction,1.-progress);let (ox,oy)=offset(t.direction,-progress);
   for v in &mut outgoing{v.transform.x+=ox;v.transform.y+=oy;}
   for v in plan.iter_mut().filter(|v|belongs(v,&s.id)){v.transform.x+=ix;v.transform.y+=iy;}
  }
  drop(plan.splice(first..first,outgoing));
 }plan
}
#[derive(Clone,Copy,Debug,Deserialize)]
#[serde(rename_all="snake_case")]
pub enum Animation{FadeIn,FadeOut,FlyIn,FlyOut,ZoomIn}
fn visual_asset<'a>(p:&'a Project,n:&Node)->Option<&'a Asset>{let a=p.assets.iter().find(|a|Some(a.id.as_str())==n.asset.as_deref())?; (a.kind=="image"&&!live_capture::is_live(&a.path)||a.kind=="vector"&&vector::is_native(&a.path)||a.kind=="video"&&video::is_indexed(&a.path)).then_some(a)}
fn keys(n:&Node,a:Transform,b:Transform,from:i64,to:i64,channels:Vec<Channel>)->R<Vec<TransformKey>>{
 require(n.transform_keys.is_empty(),"existing keyframes: use common keyframe editor or Undo")?;require(from>=0&&to>from&&to<n.duration,"animation duration outside clip")?;
 let result=vec![TransformKey{tick:n.source_in.checked_add(from).ok_or("key time overflow")?,transform:a,channels:Some(channels.clone()),ease_out:channels.iter().map(|&channel|ChannelEase{channel,mode:Ease::EaseInOut}).collect()},TransformKey{tick:n.source_in.checked_add(to).ok_or("key time overflow")?,transform:b,channels:Some(channels),ease_out:vec![]}];require(visual::valid_keys(&result),"animation transform outside bounds")?;Ok(result)
}
pub(super) fn animate(p:&mut Project,id:&str,animation:Animation,ticks:i64)->R<()> {
 p.editable(id)?;let n=p.node(id)?;let s=p.node(n.parent.as_deref().ok_or("slide object required")?)?;require(role(s,"slide")&&visual_asset(p,n).is_some()&&n.start>=s.start&&n.end()?<=s.end()?,"supported slide visual required")?;
 require(ticks>0&&ticks<n.duration,"animation duration outside clip")?;let base=n.transform;let mut a=base;let mut b=base;let mut from=0;let mut to=ticks;
 let channels=match animation{Animation::FadeIn=>{a.opacity=0.;vec![Channel::Opacity]},Animation::FadeOut=>{b.opacity=0.;from=n.duration-1-ticks;to=n.duration-1;vec![Channel::Opacity]},Animation::FlyIn=>{a.x=(base.x-1.).max(-4.);vec![Channel::X]},Animation::FlyOut=>{b.x=(base.x+1.).min(4.);from=n.duration-1-ticks;to=n.duration-1;vec![Channel::X]},Animation::ZoomIn=>{a.scale_x=Some((Channel::ScaleX.value(base)*0.5).max(0.05));a.scale_y=Some((Channel::ScaleY.value(base)*0.5).max(0.05));vec![Channel::ScaleX,Channel::ScaleY]}};
 let k=keys(n,a,b,from,to,channels)?;p.nodes.iter_mut().find(|n|n.id==id).unwrap().transform_keys=k;Ok(())
}
#[derive(Clone,Copy,Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct TimedAnimation571{pub animation:Animation,pub delay:i64,pub ticks:i64}
/// Atomic sequence with sparse source-clock channels. Same-channel entrance/exit
/// may be paired, but overlapping or repeated entrances/exits are rejected.
pub(super) fn sequence571(p:&mut Project,id:&str,effects:Vec<TimedAnimation571>)->R<()> {
 p.editable(id)?;let n=p.node(id)?;let slide=p.node(n.parent.as_deref().ok_or("slide object required")?)?;
 require(role(slide,"slide")&&visual_asset(p,n).is_some()&&n.start>=slide.start&&n.end()?<=slide.end()?,"supported slide visual required")?;
 require(n.transform_keys.is_empty()&&!effects.is_empty()&&effects.len()<=5&&clip_media430::speed(n)==(1.,1.),"sequence requires unanimated normal-speed visual / 1-5 effects")?;
 let base=n.transform;let mut tracks:Vec<(Channel,i64,i64,f32,f32,bool)>=vec![];
 for e in effects {let end=e.delay.checked_add(e.ticks).ok_or("animation time overflow")?;require(e.delay>=0&&e.ticks>0&&end<n.duration,"animation interval outside clip")?;
 let values=match e.animation{
 Animation::FadeIn=>vec![(Channel::Opacity,0.,base.opacity,true)],Animation::FadeOut=>vec![(Channel::Opacity,base.opacity,0.,false)],
 Animation::FlyIn=>vec![(Channel::X,(base.x-1.).max(-4.),base.x,true)],Animation::FlyOut=>vec![(Channel::X,base.x,(base.x+1.).min(4.),false)],
 Animation::ZoomIn=>vec![(Channel::ScaleX,(Channel::ScaleX.value(base)*0.5).max(0.05),Channel::ScaleX.value(base),true),(Channel::ScaleY,(Channel::ScaleY.value(base)*0.5).max(0.05),Channel::ScaleY.value(base),true)]};
 for (ch,a,b,entry) in values {tracks.push((ch,e.delay,end,a,b,entry));}}
 let mut result:Vec<TransformKey>=vec![];
 for ch in Channel::ALL{let mut track:Vec<_>=tracks.iter().filter(|v|v.0==ch).collect();track.sort_by_key(|v|v.1);
 require(track.len()<=2&&track.windows(2).all(|w|w[0].5&&!w[1].5&&w[0].2<w[1].1&&w[0].4==w[1].3),"overlapping or incompatible effects on one channel")?;
 for v in track{for (time,value,mode) in [(v.1,v.3,Ease::EaseInOut),(v.2,v.4,Ease::Linear)]{let tick=n.source_in.checked_add(time).ok_or("key time overflow")?;
 let i=match result.binary_search_by_key(&tick,|k|k.tick){Ok(i)=>i,Err(i)=>{result.insert(i,TransformKey{tick,transform:base,channels:Some(vec![]),ease_out:vec![]});i}};
 let k=&mut result[i];ch.set(&mut k.transform,value);k.channels.as_mut().unwrap().push(ch);k.set_mode(ch,mode);
 }}}
 require(visual::valid_keys(&result),"invalid sequence keys")?;p.nodes.iter_mut().find(|n|n.id==id).unwrap().transform_keys=result;Ok(())
}
/// Morph only geometry of uniquely named, same-kind slide objects. Source
/// content is not interpolated; unmatched objects remain normal cuts.
pub(super) fn morph(p:&mut Project,id:&str,ticks:i64)->R<()> {
 p.editable(id)?;let s=p.node(id)?;require(role(s,"slide")&&ticks>0&&ticks<s.duration,"morph duration outside slide")?;let old=previous(p,s).ok_or("morph requires preceding contiguous slide")?;
 require(s.transform==old.transform,"morph requires matching folder poses")?;require(stored(s).is_none(),"remove the push transition before applying Morph")?;
 let incoming:Vec<_>=p.nodes.iter().filter(|n|n.parent.as_deref()==Some(id)&&visual_asset(p,n).is_some()&&n.start==s.start&&n.visible).collect();
 let outgoing:Vec<_>=p.nodes.iter().filter(|n|n.parent.as_deref()==Some(old.id.as_str())&&visual_asset(p,n).is_some()&&n.visible&&n.end().ok()==Some(s.start)).collect();let mut updates=vec![];
 for n in &incoming{if incoming.iter().filter(|x|x.name==n.name).count()!=1{continue}let mut matches=outgoing.iter().filter(|x|x.name==n.name&&visual_asset(p,x).map(|a|&a.kind)==visual_asset(p,n).map(|a|&a.kind));let Some(o)=matches.next() else{continue};if matches.next().is_some(){continue}
  // Background is not a moving object. Avoid importing source opacity/rotation for it.
  if visual_asset(p,n).and_then(|a|a.legacy.get("deck560")).and_then(|v|v.get("kind")).and_then(Value::as_str)==Some("background"){continue}
  let source=o.source_in.checked_add(o.duration-1).ok_or("key time overflow")?;let a=visual::sample(o.transform,&o.transform_keys,source);let b=n.transform;if a==b{continue}p.editable(&n.id)?;updates.push((n.id.clone(),keys(n,a,b,0,ticks,Channel::ALL.to_vec())?));
 }
 require(!updates.is_empty(),"no unique matching changed slide objects")?;for (id,k) in updates{p.nodes.iter_mut().find(|n|n.id==id).unwrap().transform_keys=k;}Ok(())
}
#[cfg(test)]mod tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn fixture()->(Engine,String,String,String,String){
  let mut e=Engine::default();call(&mut e,json!({"op":"import_deck560","name":"D","start":0,"slides":[{"name":"A","duration":1000,"elements":[]},{"name":"B","duration":1000,"elements":[]}],"expected_revision":0,"expected_tick":0})).unwrap();
  let a=e.project.nodes[1].clone();let b=e.project.nodes[2].clone();e.project.assets.push(Asset{id:"motion-test-asset".into(),name:"Box".into(),kind:"image".into(),path:"box.png".into(),legacy:Value::Null});
  let make=|s:&Node,id:&str,x:f32|{let mut n=s.clone();n.id=id.into();n.name="Box".into();n.parent=Some(s.id.clone());n.asset=Some("motion-test-asset".into());n.transform.x=x;n.legacy=Value::Null;n};
  e.project.nodes.extend([make(&a,"motion-a",0.),make(&b,"motion-b",0.4)]);e.project.validate().unwrap();(e,a.id,b.id,"motion-a".into(),"motion-b".into())
 }
 #[test]fn delayed_combination_and_exit_share_native_keys(){
  let(mut e,_,_,_,id)=fixture();let before=e.project.clone();let rev=e.revision;
  call(&mut e,json!({"op":"animate_deck_sequence571","id":id,"effects":[{"animation":"fade_in","delay":100,"ticks":200},{"animation":"zoom_in","delay":100,"ticks":200},{"animation":"fade_out","delay":700,"ticks":200}],"expected_revision":rev})).unwrap();
  let n=e.project.node(&id).unwrap();assert_eq!(n.transform_keys.len(),4);assert_eq!(n.transform_keys[0].tick,100);assert_eq!(n.transform_keys[0].channels.as_ref().unwrap().len(),3);
  let sample=|t|visual::sample(n.transform,&n.transform_keys,t);assert_eq!(sample(0).opacity,0.);assert!((sample(200).opacity-0.5).abs()<1e-6);assert_eq!(sample(500).opacity,1.);assert_eq!(sample(950).opacity,0.);assert!((Channel::ScaleX.value(sample(200))-0.75).abs()<1e-6);
  let committed=e.project.clone();let rev=e.revision;assert!(call(&mut e,json!({"op":"animate_deck_sequence571","id":id,"effects":[{"animation":"fly_in","delay":0,"ticks":100}],"expected_revision":rev})).is_err());assert_eq!(e.project,committed);call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
 }
 #[test]fn sequence_rejects_same_channel_overlap_and_out_of_range(){let(mut e,_,_,_,id)=fixture();let before=e.project.clone();for effects in [json!([{"animation":"fade_in","delay":0,"ticks":300},{"animation":"fade_out","delay":200,"ticks":300}]),json!([{"animation":"fly_in","delay":900,"ticks":100}]),json!([{"animation":"zoom_in","delay":-1,"ticks":100}])]{let rev=e.revision;assert!(call(&mut e,json!({"op":"animate_deck_sequence571","id":id,"effects":effects,"expected_revision":rev})).is_err());assert_eq!(e.project,before);}}
 #[test]fn push_uses_same_preview_and_export_and_static_is_stable(){let(mut e,_,b,aobj,bobj)=fixture();let rev=e.revision;let before=e.project.clone();call(&mut e,json!({"op":"set_deck_push566","id":b,"push":{"direction":"left","ticks":500},"expected_revision":rev})).unwrap();let plan=preview::composite_plan(&e.project,1250);assert_eq!(plan.len(),2);assert_eq!(plan[0].id,aobj);assert_eq!(plan[1].id,bobj);assert!((plan[0].transform.x+0.5).abs()<1e-6);assert!((plan[1].transform.x-0.9).abs()<1e-6);assert_eq!(preview::render_composite_plan(&e.project,1250)[1].transform,plan[1].transform);assert_eq!(preview::static_composite566(&e.project,1250).len(),1);assert_eq!(preview::render_plan(&e.project,1500).len(),1);drop(plan);call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);}
 #[test]fn grouped_fade_wipe_preserve_static_plan(){
  let(mut e,a,b,_,_)=fixture();let mut background=visual::Transform::default();background.scale_x=Some(1.);background.scale_y=Some(1.);
  e.project.assets[0].legacy=json!({"deck560":{"kind":"background","w":1280,"h":720,"fill":4294967295u64}});
  for n in e.project.nodes.iter_mut().filter(|n|n.parent.as_deref()==Some(a.as_str())||n.parent.as_deref()==Some(b.as_str())){n.transform=background;}
  for (direction,mask) in [("crossfade",None),("wipe_left",Some([4,32768])),("wipe_right",Some([3,32768])),("wipe_up",Some([6,32768])),("wipe_down",Some([5,32768]))]{
   let rev=e.revision;call(&mut e,json!({"op":"set_deck_push566","id":b,"push":{"direction":direction,"ticks":500},"expected_revision":rev})).unwrap();
   let plan=preview::composite_plan(&e.project,1250);assert_eq!(plan.len(),2);assert_eq!(plan[1].group_scopes[0].wipe569,mask);assert_eq!(plan[1].group_scopes[0].opacity,if mask.is_none(){0.5}else{1.});
   assert_eq!(preview::render_composite_plan(&e.project,1250)[1].group_scopes,plan[1].group_scopes);assert!(preview::static_composite566(&e.project,1250)[0].group_scopes.is_empty());
   assert!(photo_group::validate_plan(plan.iter().map(|v|v.group_scopes.as_slice()),1280*720*4).is_ok());
   assert_eq!(preview::render_plan(&e.project,1500).len(),1);
  }
 }
 #[test]fn native_keys_morph_and_preset_refuse_existing(){let(mut e,_,b,_,obj)=fixture();let rev=e.revision;let before=e.project.clone();call(&mut e,json!({"op":"morph_deck566","id":b,"ticks":500,"expected_revision":rev})).unwrap();let n=e.project.node(&obj).unwrap();assert_eq!(n.transform_keys.len(),2);assert!((visual::sample(n.transform,&n.transform_keys,250).x-0.2).abs()<1e-6);let saved=e.project.clone();let rev=e.revision;assert!(call(&mut e,json!({"op":"animate_deck_object566","id":obj,"animation":"fade_in","ticks":250,"expected_revision":rev})).is_err());assert_eq!(e.project,saved);call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);let rev=e.revision;call(&mut e,json!({"op":"animate_deck_object566","id":obj,"animation":"fade_out","ticks":250,"expected_revision":rev})).unwrap();let n=e.project.node(&obj).unwrap();assert_eq!(n.transform_keys[0].tick,749);assert_eq!(n.transform_keys[1].tick,999);assert_eq!(visual::sample(n.transform,&n.transform_keys,999).opacity,0.);}
}
