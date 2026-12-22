//! Asset-owned reusable local actions, modeled on StudioAssetActionsFix76.
//! Definitions do not seek the project or dispatch runtime effects.
use serde::{Serialize,Deserialize};
use crate::visual::Ease;
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
pub struct Key{pub millisecond:i64,pub value:f64,#[serde(default)]pub ease_out:Ease}
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
pub struct Track{pub property:String,pub keys:Vec<Key>}
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
pub struct Definition{pub id:String,pub name:String,pub event:String,pub duration_ms:i64,pub tracks:Vec<Track>}
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
pub struct Library{pub version:u32,pub actions:Vec<Definition>}
fn text(s:&str)->bool{!s.trim().is_empty()&&s.chars().count()<=128&&!s.chars().any(char::is_control)}
fn value(property:&str,v:f64)->bool{v.is_finite()&&match property{"opacity"|"color.r"|"color.g"|"color.b"|"emission"=>(0.0..=1.0).contains(&v),"rotation.z"=>v.abs()<=36000.,"scale.x"|"scale.y"=>(0.001..=100.).contains(&v),_=>false}}
impl Library{pub fn valid(&self)->bool{
 self.version==1&&self.actions.len()<=32&&self.actions.iter().enumerate().all(|(i,a)|a.id.len()==32&&a.id.bytes().all(|b|b.is_ascii_hexdigit())&&!self.actions[..i].iter().any(|b|b.id==a.id)&&text(&a.name)&&text(&a.event)&&(1..=600000).contains(&a.duration_ms)&&a.tracks.len()<=16&&a.tracks.iter().enumerate().all(|(j,t)|!a.tracks[..j].iter().any(|u|u.property==t.property)&&!t.keys.is_empty()&&t.keys.len()<=256&&t.keys.iter().all(|k|(0..=a.duration_ms).contains(&k.millisecond)&&value(&t.property,k.value))&&t.keys.windows(2).all(|w|w[0].millisecond<w[1].millisecond)))
}}
#[cfg(test)]mod tests{use super::*;#[test]fn validates_sorted_local_keys(){let mut a=Library{version:1,actions:vec![Definition{id:"0123456789abcdef0123456789abcdef".into(),name:"A".into(),event:"OnEvent".into(),duration_ms:1000,tracks:vec![Track{property:"opacity".into(),keys:vec![Key{millisecond:0,value:1.,ease_out:Ease::Linear},Key{millisecond:1000,value:0.,ease_out:Ease::EaseOut}]}]}]};assert!(a.valid());a.actions[0].tracks[0].keys[1].millisecond=0;assert!(!a.valid());}}
