//! Foundation RestoreFx387: saved metadata is inert, never a native load request.
use crate::{Project,R,require};
use serde::{Deserialize,Serialize};
use std::collections::{HashMap,HashSet};
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Curve {pub id:u32,pub mode:String,pub points:Vec<(u64,f64)>}
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Insert {pub lane:Option<String>,#[serde(default,skip_serializing_if="Option::is_none")]pub bus:Option<usize>,#[serde(default,skip_serializing_if="Option::is_none")]pub bus_graph:Option<String>,pub plugin:String,pub name:String,pub values:Vec<(u32,f64)>,pub state:Option<String>,pub curve:Option<Curve>}
pub fn validate(project:&Project,entries:&[Insert])->R<()> {
    require(entries.len()<=33,"saved FX count")?;
    let mut counts=HashMap::new();let mut bus_counts=HashMap::new();let mut main=0;let mut total=0;let mut graph_total=0;
    for e in entries {
        if let Some(id)=e.bus {
            require(e.lane.is_none(),"ambiguous saved FX target")?;let raw=e.bus_graph.as_ref().ok_or("saved BUS graph missing")?;
            require(raw.len()<=131072,"saved BUS graph size")?;graph_total+=raw.len();
            let graph:crate::daw_bus::Settings=serde_json::from_str(raw).map_err(|_|"invalid saved BUS graph")?;
            require(id>0&&if id<=32{id<=graph.returns.len()}else{id<=32+graph.groups.len()&&id<=64},"saved BUS target")?;
            *bus_counts.entry(id).or_insert(0usize)+=1;
        }else if let Some(lane)=&e.lane {require(e.bus_graph.is_none(),"unexpected saved BUS graph")?;require(project.lanes.iter().any(|l|&l.id==lane),"saved FX missing lane")?;*counts.entry(lane).or_insert(0usize)+=1;}else{require(e.bus_graph.is_none(),"unexpected saved BUS graph")?;main+=1;}
        require(!e.plugin.trim().is_empty()&&e.plugin.len()<=4096&&e.name.len()<=512&&!e.plugin.chars().any(char::is_control)&&!e.name.chars().any(char::is_control),"saved FX identity")?;
        let mut ids=HashSet::new();require(e.values.len()<=128&&e.values.iter().all(|(id,v)|*id!=u32::MAX&&v.is_finite()&&ids.insert(*id)),"saved FX parameters")?;
        if let Some(s)=&e.state{let trimmed=s.trim_end_matches('=');require(!s.is_empty()&&s.len()<=1_398_104&&s.len()%4==0&&s.len()-trimmed.len()<=2&&trimmed.bytes().all(|c|c.is_ascii_alphanumeric()||c==b'+'||c==b'/'),"saved FX state encoding")?;total+=s.len();}
        if let Some(c)=&e.curve{require(ids.contains(&c.id)&&matches!(c.mode.as_str(),"step"|"linear"|"smooth")&&!c.points.is_empty()&&c.points.len()<=32&&c.points[0].0==0&&c.points.iter().all(|(t,v)|*t<(1u64<<48)&&v.is_finite())&&c.points.windows(2).all(|p|p[0].0<p[1].0),"saved FX curve")?;}
    }
    require(main<=1&&counts.len()<=8&&counts.values().sum::<usize>()<=16&&bus_counts.len()<=8&&bus_counts.values().sum::<usize>()<=16&&bus_counts.values().all(|n|*n<=4)&&graph_total<=2*1024*1024&&counts.values().all(|n|*n<=4)&&total<=2*1024*1024,"saved FX routing/state limit")
}
pub fn set(project:&mut Project,entries:Vec<Insert>)->R<()> {
    validate(project,&entries)?;
    for e in &entries{if let Some(raw)=&e.bus_graph{let graph:crate::daw_bus::Settings=serde_json::from_str(raw).map_err(|_|"invalid saved BUS graph")?;require(graph==project.daw_bus,"saved BUS graph changed")?;}}
    for l in &project.lanes{if l.locked{require(project.daw_saved_fx.iter().filter(|e|e.lane.as_deref()==Some(l.id.as_str())).eq(entries.iter().filter(|e|e.lane.as_deref()==Some(l.id.as_str()))),"locked lane FX")?;}}
    project.daw_saved_fx=entries;Ok(())
}
#[cfg(test)] mod tests{use super::*;use crate::{Engine,Command};use serde_json::json;
#[test] fn inert_saved_fx_roundtrip_and_undo(){let mut e=Engine::default();let fx=json!({"lane":"lane-1","plugin":"/not/executed.clap","name":"","values":[[7,0.5]],"state":null,"curve":{"id":7,"mode":"linear","points":[[0,0.5],[48000,0.8]]}});let cmd=|v|serde_json::from_value::<Command>(v).unwrap();e.run(cmd(json!({"op":"set_daw_saved_fx","entries":[fx],"expected_revision":0}))).unwrap();let p=e.project.clone();assert_eq!(p.daw_saved_fx.len(),1);let encoded=serde_json::to_value(&p).unwrap();let decoded:Project=serde_json::from_value(encoded).unwrap();decoded.validate().unwrap();assert_eq!(p,decoded);e.run(Command::Undo).unwrap();assert!(e.project.daw_saved_fx.is_empty());e.run(Command::Redo).unwrap();assert_eq!(e.project,p);let mut bad=p.daw_saved_fx.clone();bad[0].lane=Some("missing".into());assert!(validate(&p,&bad).is_err());bad=p.daw_saved_fx.clone();bad[0].values.push((7,0.));assert!(validate(&p,&bad).is_err());}
#[test] fn saved_bus_fx_identity_and_stale_graph(){
    let mut p=Project::default();p.daw_bus.groups.push(crate::daw_bus::Group{gain:1.,output:0,fx:None});
    let graph=serde_json::to_string(&p.daw_bus).unwrap();
    let e:Insert=serde_json::from_value(json!({"lane":null,"bus":33,"bus_graph":graph,"plugin":"/test.clap","name":"","values":[[7,0.5]],"state":null,"curve":null})).unwrap();
    set(&mut p,vec![e.clone()]).unwrap();let restored:Project=serde_json::from_value(serde_json::to_value(&p).unwrap()).unwrap();assert_eq!(p,restored);restored.validate().unwrap();
    let mut bad=e.clone();bad.bus=Some(34);assert!(validate(&p,&[bad]).is_err());let mut bad=e.clone();bad.lane=Some("lane-1".into());assert!(validate(&p,&[bad]).is_err());
    assert!(validate(&p,&vec![e.clone();5]).is_err());
    p.daw_bus.groups.clear();p.validate().unwrap();assert!(set(&mut p,vec![e]).is_err());assert_eq!(p.daw_saved_fx.len(),1);set(&mut p,vec![]).unwrap();
}

}
