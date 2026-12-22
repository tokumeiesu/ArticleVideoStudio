//! Placement-local media controls. No source-file modification.
use super::*;
const KEY:&str="media430";
pub(crate) fn params(n:&Node)->Value {n.legacy.get(KEY).cloned().unwrap_or_else(||json!({}))}
pub(crate) fn put(n:&mut Node,v:Value){if !n.legacy.is_object(){n.legacy=json!({});}n.legacy[KEY]=v;}
pub(crate) fn fades(n:&Node)->(i64,i64){let p=params(n);(p["fade_in"].as_i64().unwrap_or(0).clamp(0,n.duration),p["fade_out"].as_i64().unwrap_or(0).clamp(0,n.duration))}
pub(crate) fn gain(local:f64,duration:f64,fade_in:f64,fade_out:f64)->f32{
 let a=if fade_in>0. {local/fade_in}else{1.};let b=if fade_out>0. {(duration-local)/fade_out}else{1.};a.min(b).clamp(0.,1.) as f32
}
pub(crate) fn audio_disabled(n:&Node)->bool{n.legacy.get(KEY).and_then(|v|v.get("audio_disabled")).and_then(Value::as_bool)==Some(true)}
pub(crate) fn preserve_pitch(n:&Node)->bool{n.legacy.get(KEY).and_then(|v|v.get("preserve_pitch")).and_then(Value::as_bool)==Some(true)}
pub(crate) fn speed(n:&Node)->(f64,f64){let p=params(n);(p["speed_start"].as_f64().unwrap_or(1.).clamp(0.125,8.),p["speed_end"].as_f64().unwrap_or(1.).clamp(0.125,8.))}
pub(crate) fn map(local:f64,duration:f64,s:(f64,f64))->f64{if duration<=0.{return 0.}let t=local.clamp(0.,duration);t*(s.0+(s.1-s.0)*t/(2.*duration))}
pub(crate) fn source_tick(n:&Node,local:i64)->u64{let s=speed(n);if s==(1.,1.){return n.source_in.saturating_add(local) as u64;}n.source_in.saturating_add(map(local as f64,n.duration as f64,s).floor() as i64) as u64}
/// Metadata produced by the same playable-media probe, in project ticks.
pub(crate) fn source_extent(a:&Asset,rate:i64)->Option<i64>{
 if !matches!(a.kind.as_str(),"audio"|"video"){return None;}
 let seconds=a.legacy.get("duration_us").and_then(Value::as_f64).map(|v|v/1_000_000.)
 .or_else(||a.legacy.get("audio_seconds").and_then(Value::as_f64)).or_else(||a.legacy.get("duration_ms").and_then(Value::as_f64).map(|v|v/1000.))?;
 let ticks=(seconds*rate as f64).ceil();if ticks.is_finite()&&ticks>0.&&ticks<=MAX_TIME as f64{Some(ticks as i64)}else{None}
}
pub(crate) fn segment(n:&mut Node,old:&Node,start:i64,end:i64)->R<()> {
 let a=start-old.start;let b=end-old.start;let s=speed(old);let d=old.duration as f64;
 n.source_in=old.source_in.checked_add(if s==(1.,1.){a}else{map(a as f64,d,s).round() as i64}).ok_or("source overflow")?;
 if old.legacy.get(KEY).is_some(){let mut p=params(old);if s!=(1.,1.){p["speed_start"]=json!(s.0+(s.1-s.0)*a as f64/d);p["speed_end"]=json!(s.0+(s.1-s.0)*b as f64/d);}let (fi,fo)=fades(old);p["fade_in"]=json!((fi-a).clamp(0,end-start));p["fade_out"]=json!((fo-(old.duration-b)).clamp(0,end-start));put(n,p);}
 n.start=start;n.duration=end-start;Ok(())
}
pub(crate) fn validate(n:&Node)->R<()> {if let Some(v)=n.legacy.get(KEY){require(v.is_object(),"media controls object")?;if let Some(x)=v.get("preserve_pitch"){require(x.is_boolean(),"preserve_pitch must be boolean")?;}for k in ["speed_start","speed_end"]{if let Some(x)=v.get(k){require(x.as_f64().is_some_and(|x|x.is_finite()&&(0.125..=8.).contains(&x)),"media speed range")?;}}for k in ["fade_in","fade_out"]{if let Some(x)=v.get(k){require(x.as_i64().is_some_and(|x|(0..=MAX_TIME).contains(&x)),"fade range")?;}}}Ok(())}
#[cfg(test)]mod tests{use super::*;#[test]fn ramp_and_fades(){assert_eq!(map(100.,100.,(0.5,1.5)),100.);assert_eq!(map(50.,100.,(0.5,1.5)),37.5);assert_eq!(gain(0.,100.,20.,20.),0.);assert_eq!(gain(10.,100.,20.,20.),0.5);assert_eq!(gain(50.,100.,20.,20.),1.);assert_eq!(gain(90.,100.,20.,20.),0.5);}}

#[cfg(test)]mod transaction_tests{use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn rate_fade_move_and_undo(){let mut e=Engine::default();run(&mut e,json!({"op":"add_asset","name":"audio","kind":"audio","path":"test.wav"})).unwrap();let aid=e.project.assets[0].id.clone();run(&mut e,json!({"op":"place","asset":aid,"parent":null,"lane":"lane-1","start":100,"duration":1000})).unwrap();let id=e.project.nodes[0].id.clone();let rev=e.revision;run(&mut e,json!({"op":"set_clip_media","id":id,"speed_start":2.,"speed_end":2.,"fade_in":100,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&id).unwrap().duration,500);assert_eq!(source_tick(e.project.node(&id).unwrap(),250),500);let rev=e.revision;assert!(run(&mut e,json!({"op":"set_clip_media","id":id,"speed_start":0.,"expected_revision":rev})).is_err());let rev=e.revision;run(&mut e,json!({"op":"move","ids":[id],"delta":0,"new_lane":true,"expected_revision":rev})).unwrap();assert_eq!(e.project.lanes.len(),2);assert_eq!(e.project.nodes.len(),1);run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.lanes.len(),1);assert_eq!(e.project.node(&id).unwrap().duration,500);}
}

/// Continue the existing linear speed curve outside the original interval.
/// Refuse extensions that would change the retained interval or exceed media.
pub(crate) fn extended_segment(n:&mut Node,old:&Node,start:i64,end:i64,limit:i64)->R<()> {
 let (s0,s1)=speed(old);let d=old.duration as f64;let slope=(s1-s0)/d;
 let a=(start-old.start) as f64;let b=(end-old.start) as f64;
 let (sa,sb)=(s0+slope*a,s0+slope*b);
 require((0.125..=8.).contains(&sa)&&(0.125..=8.).contains(&sb),"extended speed range")?;
 let integral=|t:f64|t*(s0+slope*t/2.);
 let source=old.source_in as f64+integral(a);
 require(source>=0.&&source.round()+integral(b)-integral(a)<=limit as f64+1e-7,"trim beyond source")?;
 n.source_in=source.round() as i64;n.start=start;n.duration=end-start;
 let mut p=params(old);p["speed_start"]=json!(sa);p["speed_end"]=json!(sb);let (fi,fo)=fades(old);p["fade_in"]=json!(fi.min(n.duration));p["fade_out"]=json!(fo.min(n.duration));put(n,p);Ok(())
}
