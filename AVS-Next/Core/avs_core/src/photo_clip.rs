//! Clipping chains: a normal raster base owns the alpha of consecutive siblings.
//! Store the base placement identity, never a pixel copy or an asset identity.
use super::*;
pub const KEY:&str="photo_clip_base_v1";
pub fn base(n:&Node)->Option<&str>{n.legacy.get(KEY).and_then(Value::as_str)}
fn kind<'a>(p:&'a Project,n:&Node)->Option<&'a Asset>{p.assets.iter().find(|a|Some(a.id.as_str())==n.asset.as_deref())}
fn eligible(p:&Project,n:&Node,base_only:bool)->bool{n.transform.blend==visual::Blend::Normal&&n.transform_keys.is_empty()&&kind(p,n).is_some_and(|a|(a.kind=="image"&&!live_capture::is_live(&a.path))||(!base_only&&a.kind==photo_adjustment::KIND))}
fn siblings<'a>(p:&'a Project,parent:&str)->Vec<&'a Node>{let mut v:Vec<_>=p.nodes.iter().enumerate().filter(|(_,n)|n.parent.as_deref()==Some(parent)).collect();v.sort_by_key(|(i,n)|(std::cmp::Reverse(p.lanes.iter().position(|l|l.id==n.lane).unwrap_or(usize::MAX)),*i));v.into_iter().map(|(_,n)|n).collect()}
fn same_interval(a:&Node,b:&Node)->bool{a.lane==b.lane&&a.start==b.start&&a.duration==b.duration}
/// Structural edits cannot silently rebind a clipping chain to another base.
pub fn validate(p:&Project)->R<()>{
 for n in &p.nodes{if let Some(v)=n.legacy.get(KEY){let id=v.as_str().ok_or("invalid clipping base")?;let parent=n.parent.as_deref().ok_or("clipping requires document")?;let f=p.node(parent)?;require(f.folder_kind.as_deref()==Some("image"),"clipping requires image document")?;let b=p.node(id)?;
  require(eligible(p,n,false)&&eligible(p,b,true)&&base(b).is_none()&&b.parent==n.parent&&same_interval(n,b),"clipping requires normal static image base and matching time/lane")?;
  let stack=siblings(p,parent);let i=stack.iter().position(|x|x.id==n.id).unwrap();let j=stack.iter().position(|x|x.id==b.id).ok_or("clipping base outside document")?;
  require(j<i&&stack[j+1..=i].iter().all(|x|base(x)==Some(id)),"clipping chain must be contiguous; release before structural edit")?;
  let mut depth=1;let mut at=Some(f);while let Some(x)=at{if photo_group::enabled(x){depth+=1;}require(!scene_pose::composite(x),"clipping cannot be inside scene camera composite")?;at=x.parent.as_deref().and_then(|id|p.node(id).ok());}require(depth<=photo_group::MAX_DEPTH,"clipping group depth limit")?;
 }} Ok(())
}
pub fn set(p:&mut Project,id:&str,enabled:bool)->R<()>{
 p.editable(id)?;let n=p.node(id)?;let parent=n.parent.as_deref().ok_or("clipping requires image document")?;let stack=siblings(p,parent);let i=stack.iter().position(|n|n.id==id).ok_or("missing layer")?;
 if enabled{require(base(n).is_none()&&i>0,"select layer above clipping base")?;let below=stack[i-1];let target=base(below).unwrap_or(&below.id).to_owned();require(!stack.iter().any(|v|base(v)==Some(id)),"release existing clipping chain first")?;
  let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();if !n.legacy.is_object(){n.legacy=json!({});}n.legacy.as_object_mut().unwrap().insert(KEY.into(),json!(target));
 }else{let target=base(n).ok_or("layer is not clipped")?;let ids:Vec<_>=stack[i..].iter().take_while(|n|base(n)==Some(target)).map(|n|n.id.clone()).collect();for id in &ids{p.editable(id)?;}for n in p.nodes.iter_mut().filter(|n|ids.contains(&n.id)){n.legacy.as_object_mut().unwrap().remove(KEY);}}
 validate(p)
}
pub fn scope(p:&Project,id:&str)->Option<photo_group::Scope>{let n=p.node(id).ok()?;let id=base(n).or_else(||p.nodes.iter().any(|x|base(x)==Some(id)).then_some(id))?;Some(photo_group::Scope{id:id.to_owned(),opacity:1.,clipping:true,wipe569:None})}
pub fn hidden(p:&Project,n:&Node)->bool{base(n).is_some_and(|id|p.node(id).map_or(true,|b|!b.visible))}
/// Explicit base deletion releases surviving clipped members, not a rebind to a lower layer.
pub fn release_deleted(p:&mut Project,deleted:&HashSet<String>)->R<()>{let ids:Vec<_>=p.nodes.iter().filter(|n|!deleted.contains(&n.id)&&base(n).is_some_and(|b|deleted.contains(b))).map(|n|n.id.clone()).collect();for id in &ids{p.editable(id)?;}for n in p.nodes.iter_mut().filter(|n|ids.contains(&n.id)){n.legacy.as_object_mut().unwrap().remove(KEY);}Ok(())}
pub fn contains(p:&Project,folder:&str)->bool{p.nodes.iter().any(|n|n.parent.as_deref()==Some(folder)&&base(n).is_some())}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn clipping_chain_scope_hidden_release_and_history(){
  let mut e=Engine::default();let make=|id:&str,parent:Option<&str>,asset:Option<&str>|Node{id:id.into(),name:id.into(),parent:parent.map(str::to_owned),lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:asset.map(str::to_owned),locked:false,visible:true,legacy:Value::Null,transform:Default::default(),transform_keys:vec![],time_locked:false,folder_kind:None};
  e.project.assets.push(Asset{id:"a".into(),name:"a".into(),kind:"image".into(),path:"a.png".into(),legacy:Value::Null});
  e.project.nodes=vec![make("outside",None,Some("a")),make("doc",None,None),make("base",Some("doc"),Some("a")),make("c1",Some("doc"),Some("a")),make("c2",Some("doc"),Some("a")),make("top",Some("doc"),Some("a"))];e.project.nodes[1].folder_kind=Some("image".into());e.project.nodes[1].legacy=json!({"photo_isolated_group_v1":true});e.project.validate().unwrap();
  let call=|e:&mut Engine,id:&str,enabled:bool|{let rev=e.revision;e.run(Command::SetPhotoClipping{id:id.into(),enabled,expected_revision:rev})};
  call(&mut e,"c1",true).unwrap();call(&mut e,"c2",true).unwrap();let before=e.project.clone();let v=preview::composite_plan(&e.project,0);assert_eq!(v.len(),5);assert_eq!(v[1].group_scopes.len(),2);assert_eq!(v[1].group_scopes,v[2].group_scopes);assert_eq!(v[2].group_scopes,v[3].group_scopes);assert_eq!(v[4].group_scopes.len(),1);assert!(v[1].group_scopes[1].clipping);drop(v);
  let mut hidden=before.clone();hidden.nodes[2].visible=false;assert_eq!(preview::composite_plan(&hidden,0).iter().map(|x|x.id).collect::<Vec<_>>(),vec!["outside","top"]);
  let mut invalid=before.clone();invalid.nodes.swap(3,5);assert!(invalid.validate().is_err());
  let mut invalid=before.clone();invalid.nodes.remove(2);assert!(invalid.validate().is_err());
  let saved:Project=serde_json::from_value(serde_json::to_value(&before).unwrap()).unwrap();saved.validate().unwrap();assert_eq!(saved,before);
  call(&mut e,"c1",false).unwrap();assert!(base(e.project.node("c1").unwrap()).is_none()&&base(e.project.node("c2").unwrap()).is_none());e.run(Command::Undo).unwrap();assert_eq!(e.project,before);e.run(Command::Redo).unwrap();assert!(base(e.project.node("c2").unwrap()).is_none());
  e.run(Command::Undo).unwrap();e.run(Command::Delete{ids:vec!["base".into()]}).unwrap();assert!(base(e.project.node("c1").unwrap()).is_none()&&base(e.project.node("c2").unwrap()).is_none());e.run(Command::Undo).unwrap();assert_eq!(e.project,before);
 }
}
