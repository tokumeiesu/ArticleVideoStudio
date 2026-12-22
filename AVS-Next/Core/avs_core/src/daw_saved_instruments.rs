//! Inert live instrument bindings. Loading a project never starts a plugin.
use crate::{Project,R,require};
use serde::{Deserialize,Serialize};
use std::collections::HashSet;
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Binding {pub placement:String,pub plugin:String,pub name:String,pub source_hash:String,pub score_hash:String,#[serde(default,skip_serializing_if="Option::is_none")] pub state:Option<String>}
fn hash(s:&str)->bool{s.len()==64&&s.bytes().all(|b|b.is_ascii_digit()||(b'a'..=b'f').contains(&b))}
pub fn validate(entries:&[Binding])->R<()> {
    let mut ids=HashSet::new();let mut total=0usize;
    require(entries.len()<=8,"saved instrument count")?;
    for e in entries {
        require(!e.placement.is_empty()&&e.placement.len()<=256&&ids.insert(&e.placement)&&!e.placement.chars().any(char::is_control),"saved instrument placement")?;
        require(!e.plugin.trim().is_empty()&&e.plugin.len()<=4096&&e.name.len()<=512&&!e.plugin.chars().any(char::is_control)&&!e.name.chars().any(char::is_control),"saved instrument identity")?;
        require(hash(&e.source_hash)&&hash(&e.score_hash),"saved instrument hash")?;
        if let Some(s)=&e.state {
            let trimmed=s.trim_end_matches('=');let padding=s.len()-trimmed.len();
            require(!s.is_empty()&&s.len()<=1_398_104&&s.len()%4==0&&padding<=2&&trimmed.bytes().all(|c|c.is_ascii_alphanumeric()||c==b'+'||c==b'/')&&s.len()/4*3-padding<=1024*1024,"saved instrument state encoding")?;
            total+=s.len();
        }
    } require(total<=2*1024*1024,"saved instrument state budget")
}
pub fn prune(project:&mut Project){let nodes=&project.nodes;project.daw_saved_instruments.retain(|e|nodes.iter().any(|n|n.id==e.placement));}
pub fn set(project:&mut Project,entries:Vec<Binding>)->R<()> {
    validate(&entries)?;
    for e in &entries {require(project.nodes.iter().any(|n|n.id==e.placement&&project.assets.iter().any(|a|Some(a.id.as_str())==n.asset.as_deref()&&a.kind=="midi")),"saved instrument missing MIDI")?;}
    for n in &project.nodes{if n.locked||project.lanes.iter().any(|l|l.id==n.lane&&l.locked){require(project.daw_saved_instruments.iter().filter(|e|e.placement==n.id).eq(entries.iter().filter(|e|e.placement==n.id)),"locked instrument")?;}}
    project.daw_saved_instruments=entries;Ok(())
}
#[cfg(test)] mod tests{use super::*;
#[test] fn inert_binding_bounds(){let e=Binding{placement:"n".into(),plugin:"/not/executed.clap".into(),name:"".into(),source_hash:"a".repeat(64),score_hash:"b".repeat(64),state:None};assert!(validate(&[e.clone()]).is_ok());assert!(validate(&[e.clone(),e.clone()]).is_err());let mut p=Project::default();assert!(set(&mut p,vec![e.clone()]).is_err());p.daw_saved_instruments=vec![e.clone()];let decoded:Project=serde_json::from_value(serde_json::to_value(&p).unwrap()).unwrap();assert_eq!(decoded,p);prune(&mut p);assert!(p.daw_saved_instruments.is_empty());let mut bad=e;bad.source_hash="x".repeat(64);assert!(validate(&[bad]).is_err());}
#[test] fn instrument_state_bounds_and_legacy(){
    let legacy=serde_json::json!({"placement":"n","plugin":"test.clap","name":"","source_hash":"a".repeat(64),"score_hash":"b".repeat(64)});
    let mut e:Binding=serde_json::from_value(legacy.clone()).unwrap();assert!(e.state.is_none());assert_eq!(serde_json::to_value(&e).unwrap(),legacy);
    for bad in ["", "A===", "AAAA!AAA", "A"].iter(){e.state=Some(bad.to_string());assert!(validate(&[e.clone()]).is_err());}
    e.state=Some("A".repeat(1_398_104));assert!(validate(&[e.clone()]).is_err());
    e.state=Some("A".repeat(1_000_000));let mut b=e.clone();b.placement="m".into();let mut c=e.clone();c.placement="o".into();assert!(validate(&[e.clone(),b.clone()]).is_ok());assert!(validate(&[e,b,c]).is_err());
}
#[test] fn binding_command_undo_redo_and_prune(){
    use crate::{Engine,Command,Asset,Node};
    let mut e=Engine::default();
    e.project.assets.push(Asset{id:"a".into(),name:"MIDI".into(),kind:"midi".into(),path:"not-read.mid".into(),legacy:serde_json::Value::Null});
    e.project.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:crate::visual::Transform::default(),id:"n".into(),name:"MIDI".into(),parent:None,lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:Some("a".into()),locked:false,visible:true,legacy:serde_json::Value::Null});
    let binding=Binding{placement:"n".into(),plugin:"/not/executed.clap".into(),name:"".into(),source_hash:"a".repeat(64),score_hash:"b".repeat(64),state:Some("AAAAAA==".into())};
    e.run(Command::SetDawSavedInstruments{entries:vec![binding.clone()],expected_revision:0}).unwrap();
    assert_eq!(e.project.daw_saved_instruments,vec![binding.clone()]);
    e.run(Command::Undo).unwrap();assert!(e.project.daw_saved_instruments.is_empty());
    e.run(Command::Redo).unwrap();assert_eq!(e.project.daw_saved_instruments,vec![binding]);
    e.project.nodes.clear();prune(&mut e.project);assert!(e.project.daw_saved_instruments.is_empty());
}

}
