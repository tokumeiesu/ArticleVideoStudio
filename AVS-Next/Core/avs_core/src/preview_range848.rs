use super::*;
const KEY:&str="preview_range848";
#[derive(Clone,Copy,Debug,PartialEq,serde::Serialize,serde::Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Range{pub start:i64,pub end:i64,pub enabled:bool}
fn check(r:Range)->R<()>{
 require((0..MAX_TIME).contains(&r.start)&&r.end>r.start&&r.end<=MAX_TIME,"invalid preview range")
}
pub(crate) fn read(p:&Project)->R<Option<Range>>{
 let Some(v)=p.legacy.get(KEY) else{return Ok(None)};
 let r:Range=serde_json::from_value(v.clone()).map_err(|_|"invalid preview range metadata")?;
 check(r)?;Ok(Some(r))
}
pub(crate) fn set(p:&mut Project,range:Option<Range>)->R<()>{
 if let Some(r)=range{check(r)?;}
 require(p.legacy.is_null()||p.legacy.is_object(),"unsupported preview range metadata")?;
 if p.legacy.is_null(){
    if range.is_none(){return Ok(())}
    p.legacy=json!({});
 }
 let meta=p.legacy.as_object_mut().unwrap();
 match range{Some(r)=>{meta.insert(KEY.into(),json!(r));},None=>{meta.remove(KEY);}}
 Ok(())
}
#[cfg(test)]
mod tests{
 use super::*;
 #[test]fn preview_range_persists_and_undoes_without_touching_placements(){
   let mut e=Engine::default();let base=e.project.clone();
   let r=Range{start:123,end:957,enabled:true};
   e.run(Command::SetPreviewRange848{range:Some(r),expected_revision:0}).unwrap();
   assert_eq!(read(&e.project).unwrap(),Some(r));
   assert_eq!(e.project.nodes,base.nodes);
   assert_eq!(e.project.lanes,base.lanes);
   assert_eq!(e.tick,0);
   let restored=serde_json::from_str::<Project>(&serde_json::to_string(&e.project).unwrap()).unwrap();
   assert_eq!(read(&restored).unwrap(),Some(r));
   let rev=e.revision;
   assert!(e.run(Command::SetPreviewRange848{range:Some(Range{end:123,..r}),expected_revision:rev}).is_err());
   assert!(e.run(Command::SetPreviewRange848{range:None,expected_revision:0}).is_err());
   e.run(Command::Undo).unwrap();assert!(read(&e.project).unwrap().is_none());
   e.run(Command::Redo).unwrap();assert_eq!(read(&e.project).unwrap(),Some(r));
 }
}

