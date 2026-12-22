//! Opt-in isolated (Normal) folder compositing. Pass-through remains the legacy default.
//! World placement geometry is unchanged; isolated group opacity is applied once at merge.
use super::*;
pub const KEY:&str="photo_isolated_group_v1";
pub const MAX_DEPTH:usize=4;
pub const MAX_BYTES:usize=128*1024*1024;
#[derive(Clone,Debug,PartialEq,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Scope{pub id:String,pub opacity:f32,#[serde(default,skip_serializing_if="is_false")]pub clipping:bool,#[serde(default,skip_serializing_if="Option::is_none")]pub wipe569:Option<[u32;2]>}
fn is_false(v:&bool)->bool{!*v}
pub fn enabled(n:&Node)->bool{n.folder()&&n.legacy.get(KEY).and_then(Value::as_bool)==Some(true)}
pub fn validate(n:&Node)->R<()>{if let Some(v)=n.legacy.get(KEY){require(n.folder()&&v.is_boolean(),"invalid isolated folder flag")?;if enabled(n){require(!scene_pose::composite(n),"isolated folder cannot also be a scene camera group")?;}}Ok(())}
pub fn set(p:&mut Project,id:&str,value:bool)->R<()>{p.editable(id)?;require(p.node(id)?.folder(),"isolated composition requires folder")?;let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}n.legacy.as_object_mut().unwrap().insert(KEY.into(),json!(value));Ok(())}
pub fn scopes(project:&Project,parents:&[&str])->Vec<Scope>{parents.iter().rev().filter_map(|id|project.node(id).ok()).filter(|n|enabled(n)).map(|n|Scope{id:n.id.clone(),opacity:n.transform.opacity,clipping:false,wipe569:None}).collect()}
pub fn prefix(a:&[Scope],b:&[Scope])->usize{a.iter().zip(b).take_while(|(x,y)|x==y).count()}
pub fn local_opacity(world:f32,scopes:&[Scope])->f32{let product=scopes.iter().fold(1f64,|p,s|p*f64::from(s.opacity));if product==0.{0.}else{(f64::from(world)/product).clamp(0.,1.) as f32}}
/// Validate nesting, consistent metadata, contiguous stack intervals and bounded scratch memory.
pub fn validate_plan<'a>(paths:impl IntoIterator<Item=&'a [Scope]>,bytes:usize)->R<usize>{
 let mut prev:&[Scope]=&[];let mut closed=HashSet::new();let mut max_depth=0;
 for path in paths{require(path.len()<=MAX_DEPTH,"isolated group depth limit")?;let mut seen=HashSet::new();for (i,s) in path.iter().enumerate(){require(!s.clipping||(i+1==path.len()&&s.opacity==1.),"invalid clipping scope")?;require(s.wipe569.is_none_or(|[d,q]|!s.clipping&&s.opacity==1.&&(3..=6).contains(&d)&&q<=65535),"invalid slide wipe scope")?;require(valid_name(&s.id)&&!s.id.contains('\0')&&(0.0..=1.0).contains(&s.opacity)&&seen.insert(s.id.as_str()),"invalid isolated group scope")?;}
  let common=prefix(prev,path);for s in &prev[common..]{closed.insert(s.id.as_str());}for s in &path[common..]{require(!closed.contains(s.id.as_str()),"non-contiguous or inconsistent isolated group")?;}max_depth=max_depth.max(path.len());prev=path;
 }require(bytes.checked_mul(max_depth).is_some_and(|v|v<=MAX_BYTES),"isolated group scratch exceeds 128 MiB")?;Ok(max_depth)
}
#[cfg(test)]mod tests{use super::*;
 fn scope(id:&str,opacity:f32)->Scope{Scope{id:id.into(),opacity,clipping:false,wipe569:None}}
 #[test]fn scopes_are_contiguous_and_bounded(){let a=scope("a",0.5);let b=scope("b",0.25);let paths=[vec![a.clone()],vec![a.clone(),b.clone()],vec![a.clone()],vec![]];assert_eq!(validate_plan(paths.iter().map(Vec::as_slice),1024).unwrap(),2);assert!((local_opacity(0.1,&paths[1])-0.8).abs()<1e-6);assert_eq!(local_opacity(0.,&[scope("zero",0.)]),0.);assert!(validate_plan([&paths[1][..]],MAX_BYTES).is_err());assert!(validate_plan([&paths[0][..],&paths[3][..],&paths[0][..]],4).is_err());assert!(validate_plan([&paths[0][..],&[scope("a",0.8)][..]],4).is_err());}
 #[test]fn project_command_undo_and_render_plan(){let mut e=Engine::default();let make=|id:&str,parent:Option<&str>,asset:Option<&str>|Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.into(),name:id.into(),parent:parent.map(str::to_owned),lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:asset.map(str::to_owned),locked:false,visible:true,legacy:Value::Null};e.project.assets.push(Asset{id:"a".into(),name:"a".into(),kind:"image".into(),path:"a.png".into(),legacy:Value::Null});e.project.nodes=vec![make("outside",None,Some("a")),make("f",None,None),make("child",Some("f"),Some("a"))];e.project.nodes[1].transform.opacity=0.5;e.project.validate().unwrap();let rev=e.revision;e.run(Command::SetPhotoGroupIsolation{folder:"f".into(),enabled:true,expected_revision:rev}).unwrap();let plan=preview::composite_plan(&e.project,0);assert!(plan[0].group_scopes.is_empty());assert_eq!(plan[1].group_scopes,vec![scope("f",0.5)]);assert_eq!(preview::render_composite_plan(&e.project,0)[1].group_scopes,plan[1].group_scopes);assert_eq!(plan[1].transform.opacity,0.5);assert!(preview::plan(&e.project,0)[1].group_scopes.is_empty());drop(plan);let saved:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();saved.validate().unwrap();assert!(enabled(saved.node("f").unwrap()));e.run(Command::Undo).unwrap();assert!(!enabled(e.project.node("f").unwrap()));e.run(Command::Redo).unwrap();assert!(enabled(e.project.node("f").unwrap()));}
}
