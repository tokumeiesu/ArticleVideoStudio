
//! Runtime-only rigid preview transaction. Never serialised with Project,
//! copied to Undo/Redo, rendered by export, or included in the live-output planner.
use super::*;

pub(crate) struct Cache{
 pub(crate) revision:u64,
 folder:String,start:i64,end:i64,body_ids:Vec<String>,
 candidate:Project,
}
impl Cache{
 pub(crate) fn prepare(project:&Project,selection:&[String],folder:String,revision:u64,start:i64,end:i64,
     edits:Vec<scene_pose::RigidBakeEdit877>)->R<Self>{
  let mut body_ids=edits.iter().map(|v|v.id.clone()).collect::<Vec<_>>();
  let mut candidate=project.clone();
  scene_pose::rigid_bake_many877(&mut candidate,&folder,selection,start,end,edits)?;
  candidate.validate()?;
  body_ids.sort_unstable();
  Ok(Self{revision,folder,start,end,body_ids,candidate})
 }
 pub(crate) fn metadata(&self)->Value{
  json!({"folder":self.folder,"start_tick":self.start,"end_tick":self.end,"body_count":self.body_ids.len(),"body_ids":self.body_ids})
 }
 pub(crate) fn project_at(&self,tick:i64)->Option<&Project>{
  (self.start..=self.end).contains(&tick).then_some(&self.candidate)
 }
 pub(crate) fn bake(&self,folder:&str,revision:u64,selection:&[String])->R<Project>{
  require(revision==self.revision&&folder==self.folder,"rigid preview folder/revision changed")?;
  let mut ids=selection.iter().map(String::as_str).collect::<Vec<_>>();
  ids.sort_unstable();
  require(ids.iter().copied().eq(self.body_ids.iter().map(String::as_str)),"rigid preview selection changed")?;
  Ok(self.candidate.clone())
 }
}

#[cfg(test)] mod tests{
 use super::*;

 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn fixture()->Engine{
  let mut e=Engine::default();
  let p=std::env::temp_dir().join(format!("avs-rigid-preview882-{}.avsm",std::process::id()));
  // The planner only needs an AVSM extension and native metadata. No user files or GPU required.
  let model=Asset{id:"model".into(),name:"Body".into(),kind:"model3d".into(),path:p.to_string_lossy().into_owned(),legacy:json!({})};
  let n=|id:&str,parent:Option<&str>,asset:Option<&str>,start,duration,source_in|Node{
   transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),
   id:id.into(),name:id.into(),parent:parent.map(str::to_owned),lane:"lane-1".into(),start,duration,source_in,
   asset:asset.map(str::to_owned),locked:false,visible:true,legacy:json!({})
  };
  e.project.nodes=vec![n("scene",None,None,0,4000,0),n("body",Some("scene"),Some("model"),100,3000,200),
   n("other",Some("scene"),Some("model"),100,3000,200)];
  e.project.assets.push(model);
  e.project.validate().unwrap();
  call(&mut e,json!({"op":"select","ids":["body"]})).unwrap();
  call(&mut e,json!({"op":"seek","tick":500})).unwrap();
  e
 }
 fn start(e:&mut Engine)->Value{
  let rev=e.revision;
  call(e,json!({"op":"set_scene_rigid_preview882","folder":"scene","expected_revision":rev,
   "expected_tick":500,"end_tick":1500,"edits":[{"id":"body",
    "settings881":{"shape":"sphere","mass":2,"restitution":0.3,"friction":0.5,
                   "half_extents":[0.2,0.2,0.2],"velocity":[0.,0.,0.]},
    "curves":{"location_z":[{"tick":600,"value":2.,"ease":"linear"},{"tick":1600,"value":-1.,"ease":"linear"}]}}]})).unwrap()
 }
 fn location(v:&Value,field:&str,id:&str)->f64{
  v[field].as_array().unwrap().iter().find(|item|item["id"]==id).unwrap()["scene_pose"]["location"][2].as_f64().unwrap()
 }
 #[test] fn seek_clamps_cache_scope_and_output_is_clean882(){
  let mut e=fixture();let original=e.project.clone();
  let s=start(&mut e);assert_eq!(s["scene_rigid_preview882"]["body_count"],1);
  assert_eq!(s["project"],serde_json::to_value(&original).unwrap());assert_eq!(s["can_undo"],false);
  assert_eq!(location(&s,"preview","body"),2.);
  let rev=e.revision;
  let seek=call(&mut e,json!({"op":"seek_preview","tick":1000,"expected_revision":rev})).unwrap();
  for plan in ["preview","composite_preview","scene_render_preview"]{
   assert_eq!(location(&seek,plan,"body"),0.5);assert_eq!(location(&seek,plan,"other"),0.);
  }
  let output=call(&mut e,json!({"op":"composite_at","tick":1000})).unwrap();
  assert_eq!(location(&output,"composite_preview","body"),0.);
  for (tick,z) in [(499,0.),(1500,-1.),(1501,0.)]{
   let s=call(&mut e,json!({"op":"seek_preview","tick":tick,"expected_revision":rev})).unwrap();
   assert_eq!(location(&s,"preview","body"),z);
  }
  let cleared=call(&mut e,json!({"op":"clear_scene_rigid_preview882"})).unwrap();
  assert!(cleared["scene_rigid_preview882"].is_null());assert_eq!(e.revision,rev);assert_eq!(e.project,original);
 }

 #[test] fn read_only_cannot_stage_or_bake_and_grouped_composite_isolated882(){
  let mut e=fixture();let rev=e.revision;
  scene_pose::set_composite(&mut e.project,"scene",true).unwrap();
  start(&mut e);
  let seek=call(&mut e,json!({"op":"seek_preview","tick":1000,"expected_revision":rev})).unwrap();
  let group=&seek["composite_preview"][0];assert_eq!(group["kind"],"scene");
  assert_eq!(group["scene"]["objects"][0]["pose"]["location"][2],0.5);
  let clean=call(&mut e,json!({"op":"composite_at","tick":1000})).unwrap();
  assert_eq!(clean["composite_preview"][0]["scene"]["objects"][0]["pose"]["location"][2],0.);
  e.project.read_only=true;
  assert!(call(&mut e,json!({"op":"bake_scene_rigid_preview882","folder":"scene","expected_revision":rev})).unwrap_err().contains("read-only"));
  e.tick=500;
  assert!(call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene","edits":[],
    "expected_revision":rev,"expected_tick":500,"end_tick":1500})).unwrap_err().contains("read-only"));
 }
 #[test] fn explicit_bake_at_different_playhead_undo_and_invalidate882(){
  let mut e=fixture();let original=e.project.clone();start(&mut e);
  let rev=e.revision;
  call(&mut e,json!({"op":"seek_preview","tick":1000,"expected_revision":rev})).unwrap();
  call(&mut e,json!({"op":"select","ids":["other"]})).unwrap();
  assert!(call(&mut e,json!({"op":"bake_scene_rigid_preview882","folder":"scene","expected_revision":rev})).is_err());
  call(&mut e,json!({"op":"select","ids":["body"]})).unwrap();
  let baked=call(&mut e,json!({"op":"bake_scene_rigid_preview882","folder":"scene","expected_revision":rev})).unwrap();
  assert!(baked["scene_rigid_preview882"].is_null());assert_eq!(baked["tick"],1000);
  assert_eq!(baked["project"]["nodes"][1]["legacy"]["rigid_body_settings881"]["mass"],2.);
  assert_eq!(location(&baked,"preview","body"),0.5);
  let undo=call(&mut e,json!({"op":"undo"})).unwrap();
  assert!(undo["scene_rigid_preview882"].is_null());assert_eq!(e.project,original);
  call(&mut e,json!({"op":"seek","tick":500})).unwrap();start(&mut e);
  let rev=e.revision;
  let renamed=call(&mut e,json!({"op":"rename_project","name":"Different","expected_revision":rev})).unwrap();
  assert!(renamed["scene_rigid_preview882"].is_null());
  assert!(call(&mut e,json!({"op":"bake_scene_rigid_preview882","folder":"scene","expected_revision":rev})).is_err());
  assert!(call(&mut e,json!({"op":"undo"})).unwrap()["scene_rigid_preview882"].is_null());
  start(&mut e);
  let reload=call(&mut e,json!({"op":"load","project":original})).unwrap();
  assert!(reload["scene_rigid_preview882"].is_null());
 }
}
