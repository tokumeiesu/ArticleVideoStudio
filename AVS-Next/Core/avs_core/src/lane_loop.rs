//! Placement-local repeat on an ordinary lane. No duplicate nodes or wall-clock state.
use super::*;
fn repeating(p:&Project,n:&Node)->bool {
    !n.folder() && p.lanes.iter().any(|l|l.id==n.lane&&l.loop_enabled)
}
/// Half-open right bound: normal clips and repeats are clipped by every ancestor.
/// A root repeat still extends to the caller's finite render/transport range.
pub fn effective_end(p:&Project,n:&Node)->i64 {
    let mut end=if repeating(p,n){MAX_TIME}else{n.end().unwrap_or(n.start)};
    let mut parent=n.parent.as_deref();
    for _ in 0..32 {
        let Some(id)=parent else{return end};
        let Ok(f)=p.node(id) else{return n.start};
        end=end.min(f.end().unwrap_or(f.start));parent=f.parent.as_deref();
    }
    if parent.is_some(){n.start}else{end}
}
/// Left bound of the intersection. Preserve the original placement for source phase.
pub fn effective_start(p:&Project,n:&Node)->i64 {
    let mut start=n.start;let mut parent=n.parent.as_deref();
    for _ in 0..32 {
        let Some(id)=parent else{return start};
        let Ok(f)=p.node(id) else{return MAX_TIME};
        start=start.max(f.start);parent=f.parent.as_deref();
    }
    if parent.is_some(){MAX_TIME}else{start}
}
pub fn local_tick(p:&Project,n:&Node,tick:i64)->Option<i64>{
    if n.duration<=0||tick<effective_start(p,n)||tick>=effective_end(p,n){return None}
    let elapsed=tick-n.start;
    Some(if repeating(p,n){elapsed%n.duration}else{elapsed})
}
/// Source sample index at a 48 kHz output frame, using the exact rational cycle
/// boundary instead of rounding the period to a fixed sample count (no drift).
pub fn audio_source_frame(frame:i64,start:i64,duration:i64,source_in:i64,rate:i64)->i64{
    let hz=crate::audio::RATE as i128;let rate=rate as i128;
    let phase=(frame as i128*rate-start as i128*hz).rem_euclid(duration as i128*hz);
    ((source_in as i128*hz+phase+rate-1).div_euclid(rate)) as i64
}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn rational_phase_and_offsets(){assert_eq!(audio_source_frame(4800,0,100,20,1000),960);assert_eq!(audio_source_frame(4799,0,100,20,1000),5759);assert_eq!(audio_source_frame(4800*12345,0,100,20,1000),960);let r=1001;let d=7;for t in 0..10000 {let j=audio_source_frame(t,0,d,0,r);assert!((0..=336).contains(&j));}}
 #[test]fn persisted_undo_and_folder_bound(){let mut e=Engine::default();let call=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  // Build via the same JSON commands as Flutter.
  let _=call(&mut e,json!({"op":"add_folder","name":"F","parent":null,"lane":"lane-1","start":100,"duration":500})).unwrap();
  let f=e.selection[0].clone();let _=call(&mut e,json!({"op":"add_asset","name":"A","kind":"image","path":"a.png"})).unwrap();let a=e.project.assets[0].id.clone();
  let _=call(&mut e,json!({"op":"place","asset":a,"parent":f,"lane":"lane-1","start":200,"duration":100})).unwrap();
  let rev=e.revision;assert!(call(&mut e,json!({"op":"set_lane_loop","id":"lane-1","enabled":true,"expected_revision":rev+1})).is_err());
  call(&mut e,json!({"op":"set_lane_loop","id":"lane-1","enabled":true,"expected_revision":rev})).unwrap();
  let n=&e.project.nodes[1];assert_eq!(local_tick(&e.project,n,199),None);assert_eq!(local_tick(&e.project,n,300),Some(0));assert_eq!(local_tick(&e.project,n,599),Some(99));assert_eq!(local_tick(&e.project,n,600),None);assert_eq!(preview::plan(&e.project,300).len(),1);assert!(preview::plan(&e.project,600).is_empty());
  let round:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();assert!(round.lanes[0].loop_enabled);
  call(&mut e,json!({"op":"undo"})).unwrap();assert!(!e.project.lanes[0].loop_enabled);assert!(preview::plan(&e.project,300).is_empty());call(&mut e,json!({"op":"redo"})).unwrap();assert!(e.project.lanes[0].loop_enabled);
  let mut old=serde_json::to_value(&e.project).unwrap();old["lanes"][0].as_object_mut().unwrap().remove("loop_enabled");assert!(!serde_json::from_value::<Project>(old).unwrap().lanes[0].loop_enabled);
 }
}
