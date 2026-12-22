
use super::*;
const LINK:&str="subtitle_link439";

type Range=(i64,i64);
struct Linked{ id:String, first:f64,last:f64, active:bool }
pub(super) struct Plan { raw:Vec<Range>, safe:Vec<Range>, blocked:Vec<Range>, links:Vec<Linked> }
impl Plan{
 pub(super) fn json(&self)->Value{
  json!({"ranges":self.safe.iter().map(|(start,duration)|json!({"start":start,"duration":duration})).collect::<Vec<_>>(),
         "blocked":self.blocked.iter().map(|(start,duration)|json!({"start":start,"duration":duration,"reason":"linked_caption_overlap"})).collect::<Vec<_>>()})
 }
}
pub(super) fn plan(p:&Project,id:&str)->R<Plan>{
 let raw=wave::scan_inner_silence906(p,id,true)?;
 let n=p.node(id)?;
 let source_low=n.source_in as f64;
 let source_high=n.source_in.checked_add(n.duration).ok_or("silence source overflow")? as f64;
 let mut links=Vec::new();
 for c in &p.nodes{
  let Some(link)=c.legacy.get(LINK) else{continue};
  if link["source"].as_str()!=Some(id)||link["status"]=="manual"{continue;}
  let actual=json!([c.start,c.duration,c.source_in,c.visible,c.lane,c.parent]);
  require((link["status"]=="linked"||link["status"]=="outside")&&c.parent.is_none()&&link["last"]==actual
    &&link["owner"].as_str()==Some(c.id.as_str())&&link["asset"].as_str()==n.asset.as_deref()
    &&p.assets.iter().any(|a|Some(&a.id)==c.asset.as_ref()&&a.kind=="image"),"linked caption needs review before removing silence")?;
  let (Some(a),Some(b))=(link["begin"].as_f64(),link["end"].as_f64()) else{return Err("linked caption source time missing".into())};
  require(a.is_finite()&&b.is_finite()&&a>=0.&&b>a&&b<=3600.1,"invalid linked-caption source time")?;
  let first=(a*p.tick_rate as f64).clamp(source_low,source_high);
  let last=(b*p.tick_rate as f64).clamp(source_low,source_high);
  // The same rounding and source clipping as subtitle_link439::refresh.
  let active=last.round()>first.round();
  require((active&&c.visible&&link["status"]=="linked")||(!active&&!c.visible&&link["status"]=="outside"),
    "linked caption is not synchronized with the source")?;
  if active{
   require(c.start==n.start+(first-source_low).round() as i64&&c.duration==(last-source_low).round() as i64-(first-source_low).round() as i64,
     "linked caption timing needs review before removing silence")?;
  }
  p.editable(&c.id)?;p.time_movable(&c.id)?;
  require(p.lanes.iter().any(|l|l.id==c.lane&&!l.loop_enabled),"linked caption lane is looped")?;
  links.push(Linked{id:c.id.clone(),first,last,active});
 }
 let (blocked,safe)=raw.iter().copied().partition(|&(start,duration)|{
  let low=source_low+(start-n.start) as f64;let high=low+duration as f64;
  links.iter().any(|c|c.active&&c.first<high&&c.last>low)
 });
 Ok(Plan{raw,safe,blocked,links})
}

pub(super) fn apply(p:&mut Project,id:&str,ranges:Vec<wave::InnerSilenceRange907>,expected:Vec<wave::InnerSilenceRange907>)->R<()>{
 let current=plan(p,id)?;
 let selected=wave::validate_inner_ranges907(ranges,expected,&current.raw)?;
 require(selected.iter().all(|r|current.safe.contains(r)),"selected silence overlaps a linked caption")?;
 let before=p.nodes.clone();
 let segments=wave::split_inner_ranges907(p,id,selected)?;
 let mut rebind=Vec::new();
 for link in &current.links{
  if !link.active {continue;}
  let target=segments.iter().find_map(|key|{
   let n=p.node(key).ok()?;let lo=n.source_in as f64;let hi=lo+n.duration as f64;
   (link.first>=lo&&link.last<=hi).then(||(key.clone(),
      n.start+(link.first-lo).round() as i64, (link.last-lo).round() as i64-(link.first-lo).round() as i64))
  }).ok_or("linked caption crosses a proposed cut")?;
  rebind.push((link.id.clone(),target));
 }
 for (key,(target,_,_)) in &rebind{
  let c=p.nodes.iter_mut().find(|n|&n.id==key).ok_or("linked caption missing")?;
  c.legacy[LINK]["source"]=json!(target);
  c.legacy[LINK]["clock"]=Value::Null;
 }
 subtitle_link439::refresh(p);
 for (key,(target,start,duration)) in &rebind{
  let c=p.node(key)?;
  require(c.legacy[LINK]["status"]=="linked"&&c.legacy[LINK]["source"]==target.as_str()&&c.visible&&c.start==*start&&c.duration==*duration,
   "linked captions collide after removing silence; no edits applied")?;
 }
 let related:HashSet<_>=current.links.iter().map(|link|link.id.as_str()).collect();
 // Reject instead of incidentally changing an unrelated stale link during global refresh.
 let after:HashMap<_,_>=p.nodes.iter().map(|n|(n.id.as_str(),n)).collect();
 require(before.iter().filter(|old|old.id!=id&&!related.contains(old.id.as_str()))
    .all(|old|after.get(old.id.as_str()).is_some_and(|new|*new==old)),
   "another linked caption needs review; no edits applied")?;
 Ok(())
}

