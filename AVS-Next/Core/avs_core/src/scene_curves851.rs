// Object-location/rotation/scale F-curves overlay existing pose key columns.
const SCENE_CURVES851:&str="scene_curves851";
pub(crate) type CurveMap851=std::collections::BTreeMap<String,Vec<SceneCurveKey851>>;
#[derive(Clone,Debug,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct SceneCurveKey851{
 pub tick:i64,pub value:f64,#[serde(default)] pub ease:visual::Ease,
 #[serde(default,skip_serializing_if="Option::is_none")] pub bezier:Option<[f64;4]>,
 #[serde(default)] pub shortest:bool,
}
fn curve_axis851(channel:&str)->Option<(usize,usize)>{
 let (group,axis)=channel.rsplit_once('_')?;
 Some((match group{"location"=>0,"rotation"=>1,"scale"=>2,_=>return None},match axis{"x"=>0,"y"=>1,"z"=>2,_=>return None}))
}
fn channel_value851(p:Pose,group:usize,axis:usize)->f64{[p.location,p.rotation,p.scale][group][axis]}
fn curve_valid851(curves:&CurveMap851)->R<()>{
 require(curves.len()<=9,"too many scene curves")?;
 for (channel,keys) in curves{
  let (group,_)=curve_axis851(channel).ok_or("unknown scene curve channel")?;
  let (low,high)=[(-1000.,1000.),(-360.,360.),(0.001,100.)][group];
  require(keys.len()<=visual::MAX_KEYS&&keys.windows(2).all(|w|w[0].tick<w[1].tick)&&keys.iter().all(|k|
   (0..=MAX_TIME).contains(&k.tick)&&(low..=high).contains(&k.value)&&(!k.shortest||group==1)&&k.bezier.map_or(true,valid_bezier)),
   "invalid, duplicate or out-of-range scene curve key")?;
 }Ok(())
}
fn curves851(n:&Node)->R<CurveMap851>{
 let c=match n.legacy.get(SCENE_CURVES851){Some(v)=>serde_json::from_value(v.clone()).map_err(|_|"invalid scene curves")?,None=>CurveMap851::new()};
 curve_valid851(&c)?;Ok(c)
}
fn write_curves851(n:&mut Node,curves:&CurveMap851){
 if curves.is_empty(){if let Some(m)=n.legacy.as_object_mut(){m.remove(SCENE_CURVES851);}return}
 if !n.legacy.is_object(){n.legacy=json!({});}
 n.legacy[SCENE_CURVES851]=json!(curves);
}
fn sample_scalar851(keys:&[SceneCurveKey851],tick:i64,base:f64)->f64{
 let i=keys.partition_point(|k|k.tick<=tick);
 if keys.is_empty(){return base}
 if i==0{return keys[0].value}
 if i==keys.len()||keys[i-1].tick==tick{return keys[i-1].value}
 let (a,b)=(&keys[i-1],&keys[i]);let t=(tick-a.tick) as f64/(b.tick-a.tick) as f64;
 let t=a.bezier.map_or_else(||a.ease.progress(t),|h|bezier_progress(h,t));
 if a.shortest{let d=(b.value-a.value+180.).rem_euclid(360.)-180.;(a.value+d*t+180.).rem_euclid(360.)-180.}
 else{a.value+(b.value-a.value)*t}
}
fn with_curves851(n:&Node,mut pose:Pose,tick:i64)->R<Pose>{
 if n.legacy.get(SCENE_CURVES851).is_none(){return Ok(pose)}
 let base=read(n)?;
 for (channel,keys) in curves851(n)?{
  let (group,axis)=curve_axis851(&channel).unwrap();let value=sample_scalar851(&keys,tick,channel_value851(base,group,axis));
  match group{0=>pose.location[axis]=value,1=>pose.rotation[axis]=value,_=>pose.scale[axis]=value}
 }
 Ok(pose)
}
fn has_pose_animation851(n:&Node)->R<bool>{Ok(!pose_keys(n)?.is_empty()||curves851(n)?.values().any(|k|!k.is_empty()))}
pub(crate) fn set_curves851(p:&mut Project,id:&str,curves:CurveMap851)->R<()>{
 p.editable(id)?;
 let n=p.node(id)?;require(native(p,n),"Graph Editor requires an AVSM scene placement")?;
 require(curves.is_empty()||relative_bind(n)?.is_none(),"Graph Editor is not available for relative-to-parent pose keys")?;
 curve_valid851(&curves)?;
 let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();
 write_curves851(n,&curves);Ok(())
}
fn sync_curve_pose851(curves:&mut CurveMap851,tick:i64,pose:Option<Pose>)->R<bool>{
 let mut removed=false;
 for (channel,keys) in curves{
  match (keys.binary_search_by_key(&tick,|k|k.tick),pose){
   (Ok(i),Some(p))=>{let(g,a)=curve_axis851(channel).unwrap();keys[i].value=channel_value851(p,g,a);},
   (Err(i),Some(p))=>{
    require(keys.len()<visual::MAX_KEYS,"scene curve key limit")?;
    let(g,a)=curve_axis851(channel).unwrap();keys.insert(i,SceneCurveKey851{tick,value:channel_value851(p,g,a),ease:visual::Ease::Linear,bezier:None,shortest:false});
   },
   (Ok(i),None)=>{keys.remove(i);removed=true;},(Err(_),None)=>{},
  }
 }
 Ok(removed)
}
#[cfg(test)]
mod graph851_tests{
 use super::*;
 #[test]fn scalar_channels_interpolate_independently(){
  let k=|tick,value,ease|SceneCurveKey851{tick,value,ease,bezier:None,shortest:false};
  assert_eq!(sample_scalar851(&[k(0,2.,visual::Ease::Step),k(2000,8.,visual::Ease::Linear)],1000,0.),2.);
  assert_eq!(sample_scalar851(&[k(0,2.,visual::Ease::Linear),k(2000,8.,visual::Ease::Linear)],1000,0.),5.);
  assert_eq!(sample_scalar851(&[],1000,1.),1.);
  assert!(curve_valid851(&CurveMap851::from([("scale_x".into(),vec![k(50,-1.,visual::Ease::Linear)])])).is_err());
 }
}


/// Blender-style multi-object Bake To Keyframes. All curve inserts share
/// one command, project revision and undo step. Simulation stays outside
/// the timeline engine; an optional descriptor persists the world-bake inputs
/// alongside the evaluated position curves.
#[derive(Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct RigidBakeEdit877{
 pub id:String, pub curves:CurveMap851,
 #[serde(default)] pub settings881:Option<RigidBodySettings881>,
}
const RIGID_BODY_SETTINGS881:&str="rigid_body_settings881";
#[derive(Clone,Copy,Debug,Default,PartialEq,Eq,Serialize,Deserialize)]
#[serde(rename_all="snake_case")]
enum RigidBodyType883{#[default] Active,Passive}
#[derive(Debug,Serialize,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct RigidBodySettings881{
 #[serde(default)] body_type:RigidBodyType883,
 #[serde(default,skip_serializing_if="rigid_false885")] angular_dynamics:bool,
 #[serde(default,skip_serializing_if="rigid_false885")] kinematic:bool,
 shape:String, mass:f64, restitution:f64, friction:f64, half_extents:[f64;3],velocity:[f64;3],
}
fn rigid_false885(v:&bool)->bool{!*v}
impl RigidBodySettings881{
 fn valid(&self)->bool{
  (matches!(self.shape.as_str(),"sphere"|"box")||
   (matches!(self.shape.as_str(),"hull"|"mesh")&&self.body_type==RigidBodyType883::Passive))&&
   (!self.angular_dynamics||(self.shape=="box"&&self.body_type==RigidBodyType883::Active))&&
   (!self.kinematic||self.body_type==RigidBodyType883::Passive)&&
   (0.001..=100000.).contains(&self.mass)&&
   (0.0..=1.).contains(&self.restitution)&&(0.0..=2.).contains(&self.friction)&&
   self.half_extents.iter().all(|x|(0.001..=1000.).contains(x))&&
   self.velocity.iter().all(|x|(-1000.0..=1000.).contains(x))
 }
 fn valid_for_solver883(&self)->bool{
  self.valid()&&self.mass<=10000.&&self.friction<=1.&&
   self.half_extents.iter().all(|x|(0.005..=100.).contains(x))&&
   self.velocity.iter().all(|x|(-100. ..=100.).contains(x))
 }
}
pub(crate) fn deserialize_setup883<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<RigidBodySettings881>,D::Error>{
 Option::<RigidBodySettings881>::deserialize(d)
}
pub(crate) fn rigid_settings883(n:&Node)->R<Option<RigidBodySettings881>>{
 n.legacy.get(RIGID_BODY_SETTINGS881).map(|v|{
  let value=serde_json::from_value::<RigidBodySettings881>(v.clone()).map_err(|_|"invalid rigid body settings")?;
  require(value.valid(),"invalid rigid body settings")?;Ok(value)
 }).transpose()
}
pub(crate) fn set_rigid_body883(p:&mut Project,folder:&str,id:&str,settings:Option<RigidBodySettings881>)->R<()>{
 require(!p.read_only,"Foundation import is read-only")?;
 p.editable(folder)?;p.editable(id)?;
 require(p.node(folder)?.folder()&&folder!=id&&p.descendants(folder).contains(id),
  "rigid body must belong to the selected scene folder")?;
 let n=p.node(id)?;
 require(native(p,n)&&!n.folder(),"rigid body requires a native scene placement")?;
 if let Some(setup)=settings.as_ref(){
  require(setup.valid_for_solver883(),"rigid body settings exceed solver limits")?;
  if setup.body_type==RigidBodyType883::Passive{
   require(parent(n).is_none()&&relative_bind(n)?.is_none()&&
    n.legacy.get("scene_parent_animation_v1").and_then(Value::as_bool)!=Some(true)&&
    n.transform_keys.is_empty()&&!p.lanes.iter().any(|l|l.id==n.lane&&l.loop_enabled),
    "passive rigid body requires an unparented, non-looping placement without 2D transform keys")?;
   require(setup.kinematic||(pose_keys(n)?.is_empty()&&curves851(n)?.values().all(Vec::is_empty)),
    "fixed passive rigid body requires an unanimated placement")?;
  }
 }
 let n=p.nodes.iter_mut().find(|n|n.id==id).ok_or("unknown rigid body")?;
 match settings{
  Some(value)=>{
   if !n.legacy.is_object(){n.legacy=json!({});}
   n.legacy[RIGID_BODY_SETTINGS881]=json!(value);
  },
  None=>{if let Some(legacy)=n.legacy.as_object_mut(){legacy.remove(RIGID_BODY_SETTINGS881);}},
 }
 Ok(())
}
pub(crate) fn rigid_bake_many877(p:&mut Project,folder:&str,selection:&[String],
    start:i64,end:i64,edits:Vec<RigidBakeEdit877>)->R<()>{
 p.editable(folder)?;
 require(p.node(folder)?.folder()&&start>=0&&end>start&&
     end-start<=i64::from(p.tick_rate)*30&&!edits.is_empty()&&edits.len()<=16&&edits.len()==selection.len(),
     "invalid rigid bake range or selection")?;
 let scope=p.descendants(folder);
 let mut seen=HashSet::new();
 let mut all=Vec::with_capacity(edits.len());
 for e in edits{
  require(scope.contains(&e.id)&&selection.contains(&e.id)&&seen.insert(e.id.clone()),
      "rigid bake must cover the current scene selection")?;
  p.editable(&e.id)?;
  let n=p.node(&e.id)?;
  require(rigid_settings883(n)?.is_none_or(|s|s.body_type==RigidBodyType883::Active),
      "passive rigid bodies are collision-only and cannot receive baked keys")?;
  require(native(p,n)&&!n.folder()&&parent(n).is_none()&&relative_bind(n)?.is_none()&&
      n.legacy.get("scene_parent_animation_v1").and_then(Value::as_bool)!=Some(true)&&
      pose_keys(n)?.is_empty()&&!p.lanes.iter().any(|l|l.id==n.lane&&l.loop_enabled),
      "rigid bake requires a native non-looping placement without parent or pose keys")?;
  let mut anc=Some(n);
  while let Some(a)=anc{
   require(start>=a.start&&end<a.end().unwrap_or(-1),"bake time outside active clip or parent range")?;
   anc=a.parent.as_deref().map(|id|p.node(id)).transpose()?;
  }
  let first=n.source_in+start-n.start;
  let last=n.source_in+end-n.start;
  let mut old=curves851(n)?;
  require(!e.curves.is_empty()&&e.curves.keys().any(|k|k=="location_z"),
      "bake requires position curves including Z")?;
  curve_valid851(&e.curves)?;
  let angular=e.settings881.as_ref().is_some_and(|s|s.angular_dynamics);
  let angles=["rotation_x","rotation_y","rotation_z"];
  let has_angles=angles.iter().any(|k|e.curves.contains_key(*k));
  require(angular==has_angles,"rotating bake requires explicit active box settings and all sampled channels")?;
  if angular{
   let ticks=e.curves.get("location_z").ok_or("missing angular bake timeline")?;
   for name in ["location_x","location_y","location_z","rotation_x","rotation_y","rotation_z"]{
    let keys=e.curves.get(name).ok_or("incomplete angular bake channels")?;
    require(keys.len()==ticks.len()&&keys.iter().zip(ticks).all(|(k,t)|k.tick==t.tick)&&
     (!name.starts_with("rotation_")||keys.iter().all(|k|k.shortest)),
     "angular bake channels must share the same sample times")?;
   }
  }
  for (name,keys) in e.curves{
   require((matches!(name.as_str(),"location_x"|"location_y"|"location_z")||
       (angular&&angles.contains(&name.as_str())))&&
       old.get(&name).map_or(true, |k|k.is_empty())&&keys.len()>=2&&
       keys[0].tick==first&&keys.last().unwrap().tick==last,
       "bake curve would overwrite keys or is not in clip source time")?;
   old.insert(name,keys);
  }
  require(e.settings881.as_ref().is_none_or(|s|s.valid()&&s.body_type==RigidBodyType883::Active),
      "invalid rigid body setup")?;
  all.push((e.id,old,e.settings881));
 }
 for (id,curves,setup) in all{
  set_curves851(p,&id,curves)?;
  if let Some(s)=setup{
   let n=p.nodes.iter_mut().find(|n|n.id==id).ok_or("unknown rigid body")?;
   if !n.legacy.is_object(){n.legacy=json!({});}
   n.legacy["rigid_body_settings881"]=json!(s);
  }
 }
 Ok(())
}

#[cfg(test)] mod rigid_setup883_tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn fixture()->Engine{
  let mut e=Engine::default();
  let make=|id:&str,parent:Option<&str>,asset:Option<&str>|Node{
   transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),
   id:id.into(),name:id.into(),parent:parent.map(str::to_owned),lane:"lane-1".into(),start:0,
   duration:4000,source_in:0,asset:asset.map(str::to_owned),locked:false,visible:true,legacy:json!({})
  };
  e.project.nodes=vec![make("scene",None,None),make("other_scene",None,None),
   make("actor",Some("scene"),Some("model")),make("obstacle",Some("scene"),Some("model")),
   make("outside",Some("other_scene"),Some("model"))];
  e.project.assets.push(Asset{id:"model".into(),name:"Body".into(),kind:"model3d".into(),
   path:"fixture-rigid.avsm".into(),legacy:json!({})});
  e.project.validate().unwrap();e
 }
 fn settings(kind:&str)->Value{json!({"body_type":kind,"shape":"box","mass":5.,"restitution":0.1,"friction":0.6,
    "half_extents":[0.5,0.3,0.2],"velocity":[0.,0.,0.]})}
 fn set(e:&mut Engine,id:&str,s:Value)->R<Value>{
  let revision=e.revision;
  call(e,json!({"op":"set_scene_rigid_body883","folder":"scene","id":id,"settings":s,"expected_revision":revision}))
 }
 #[test] fn add_edit_remove_and_reload_rigid_setup_are_independent_of_bake883(){
  let mut e=fixture();
  set(&mut e,"actor",settings("active")).unwrap();
  set(&mut e,"obstacle",settings("passive")).unwrap();
  let project=e.project.clone();
  assert_eq!(rigid_settings883(e.project.node("obstacle").unwrap()).unwrap().unwrap().body_type,RigidBodyType883::Passive);
  assert!(curves851(e.project.node("actor").unwrap()).unwrap().is_empty());
  let json=serde_json::to_value(project).unwrap();let mut reloaded=Engine::default();
  call(&mut reloaded,json!({"op":"load","project":json})).unwrap();
  assert_eq!(rigid_settings883(reloaded.project.node("obstacle").unwrap()).unwrap().unwrap().body_type,RigidBodyType883::Passive);
  let mut old=settings("active");old.as_object_mut().unwrap().remove("body_type");
  reloaded.project.nodes[2].legacy[RIGID_BODY_SETTINGS881]=old;
  reloaded.project.validate().unwrap();
  assert_eq!(rigid_settings883(reloaded.project.node("actor").unwrap()).unwrap().unwrap().body_type,RigidBodyType883::Active);
  let revision=e.revision;
  call(&mut e,json!({"op":"set_scene_curves851","id":"actor","expected_revision":revision,
      "curves":{"location_z":[{"tick":100,"value":4.,"ease":"linear"}]}})).unwrap();
  assert!(set(&mut e,"actor",settings("passive")).is_err());
  set(&mut e,"actor",Value::Null).unwrap();
  assert!(rigid_settings883(e.project.node("actor").unwrap()).unwrap().is_none());
  assert_eq!(curves851(e.project.node("actor").unwrap()).unwrap()["location_z"][0].value,4.);
  call(&mut e,json!({"op":"undo"})).unwrap();assert!(rigid_settings883(e.project.node("actor").unwrap()).unwrap().is_some());
  call(&mut e,json!({"op":"redo"})).unwrap();assert!(rigid_settings883(e.project.node("actor").unwrap()).unwrap().is_none());
 }
 #[test] fn passive_hull_settings_save_load_and_undo_without_touching_legacy_bodies887(){
  let mut e=fixture();
  let mut old=settings("active");old.as_object_mut().unwrap().remove("body_type");
  e.project.nodes[2].legacy[RIGID_BODY_SETTINGS881]=old.clone();
  e.project.validate().unwrap();
  let before=e.project.clone();let rev=e.revision;
  let mut hull=settings("passive");hull["shape"]=json!("hull");
  let mut active=hull.clone();active["body_type"]=json!("active");
  let mut missing_role=hull.clone();missing_role.as_object_mut().unwrap().remove("body_type");
  let mut rotating=hull.clone();rotating["angular_dynamics"]=json!(true);
  for invalid in [active,missing_role,rotating]{
   assert!(set(&mut e,"obstacle",invalid).is_err());
   assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  }
  set(&mut e,"obstacle",hull.clone()).unwrap();
  let stored=rigid_settings883(e.project.node("obstacle").unwrap()).unwrap().unwrap();
  assert_eq!(stored.shape,"hull");assert_eq!(stored.body_type,RigidBodyType883::Passive);
  assert_eq!(e.project.node("actor").unwrap().legacy[RIGID_BODY_SETTINGS881],old);
  assert!(curves851(e.project.node("obstacle").unwrap()).unwrap().is_empty());
  let saved=serde_json::to_value(&e.project).unwrap();
  let mut reloaded=Engine::default();
  call(&mut reloaded,json!({"op":"load","project":saved})).unwrap();
  assert_eq!(reloaded.project.node("obstacle").unwrap().legacy[RIGID_BODY_SETTINGS881],hull);
  assert_eq!(reloaded.project.node("actor").unwrap().legacy[RIGID_BODY_SETTINGS881],old);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
  call(&mut e,json!({"op":"redo"})).unwrap();
  assert_eq!(e.project.node("obstacle").unwrap().legacy[RIGID_BODY_SETTINGS881],hull);
 }
 #[test] fn passive_mesh_settings_persist_and_reject_unsupported_roles888(){
  let mut e=fixture();
  let mut hull=settings("passive");hull["shape"]=json!("hull");
  set(&mut e,"obstacle",hull.clone()).unwrap();
  let before=e.project.clone();let rev=e.revision;
  let mut mesh=settings("passive");mesh["shape"]=json!("mesh");
  let mut active=mesh.clone();active["body_type"]=json!("active");
  let mut missing_role=mesh.clone();missing_role.as_object_mut().unwrap().remove("body_type");
  let mut rotating=mesh.clone();rotating["angular_dynamics"]=json!(true);
  for invalid in [active.clone(),missing_role,rotating]{
   assert!(set(&mut e,"obstacle",invalid).is_err());
   assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  }
  let mut invalid_load=serde_json::to_value(&e.project).unwrap();
  let saved_node=invalid_load["nodes"].as_array_mut().unwrap().iter_mut()
    .find(|n|n["id"]=="obstacle").unwrap();
  saved_node["legacy"][RIGID_BODY_SETTINGS881]=active;
  assert!(call(&mut e,json!({"op":"load","project":invalid_load})).is_err());
  assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  set(&mut e,"obstacle",mesh.clone()).unwrap();
  assert_eq!(rigid_settings883(e.project.node("obstacle").unwrap()).unwrap().unwrap().shape,"mesh");
  assert!(curves851(e.project.node("obstacle").unwrap()).unwrap().is_empty());
  let saved=serde_json::to_value(&e.project).unwrap();
  let mut reloaded=Engine::default();
  call(&mut reloaded,json!({"op":"load","project":saved})).unwrap();
  assert_eq!(reloaded.project.node("obstacle").unwrap().legacy[RIGID_BODY_SETTINGS881],mesh);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
  assert_eq!(e.project.node("obstacle").unwrap().legacy[RIGID_BODY_SETTINGS881],hull);
  call(&mut e,json!({"op":"redo"})).unwrap();
  assert_eq!(e.project.node("obstacle").unwrap().legacy[RIGID_BODY_SETTINGS881],mesh);
 }
 #[test] fn animated_passive_body_requires_supported_primitive_and_invalidates_cache889(){
  let mut e=fixture();
  set(&mut e,"actor",settings("active")).unwrap();
  let rev=e.revision;
  let curves=json!({"location_x":[{"tick":0,"value":0.},{"tick":1200,"value":2.}],
    "rotation_z":[{"tick":0,"value":0.},{"tick":1200,"value":35.}]});
  call(&mut e,json!({"op":"set_scene_curves851","id":"obstacle","expected_revision":rev,"curves":curves})).unwrap();
  let before=e.project.clone();let rev=e.revision;
  for (role,shape) in [("active","box"),("active","hull"),("active","mesh")]{
   let mut invalid=settings(role);invalid["shape"]=json!(shape);invalid["kinematic"]=json!(true);
   assert!(set(&mut e,"obstacle",invalid).is_err());
  }
  let mut no_role=settings("passive");
  no_role.as_object_mut().unwrap().remove("body_type");no_role["kinematic"]=json!(true);
  assert!(set(&mut e,"obstacle",no_role).is_err());
  assert!(set(&mut e,"obstacle",settings("passive")).is_err());
  assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  let mut passive=settings("passive");passive["kinematic"]=json!(true);
  set(&mut e,"obstacle",passive.clone()).unwrap();
  let saved=serde_json::to_value(&e.project).unwrap();
  let mut fresh=Engine::default();
  call(&mut fresh,json!({"op":"load","project":saved})).unwrap();
  let n=fresh.project.node("obstacle").unwrap();
  assert_eq!(n.legacy[RIGID_BODY_SETTINGS881],passive);
  assert!(rigid_settings883(n).unwrap().unwrap().kinematic);
  assert_eq!(curves851(n).unwrap()["rotation_z"][1].value,35.);
  assert!(!rigid_settings883(fresh.project.node("actor").unwrap()).unwrap().unwrap().kinematic);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
  call(&mut e,json!({"op":"redo"})).unwrap();
  call(&mut e,json!({"op":"select","ids":["actor"]})).unwrap();
  let rev=e.revision;
  let edits=json!([{"id":"actor","curves":{"location_z":[{"tick":0,"value":2.},{"tick":1000,"value":1.}]}}]);
  let preview=call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene",
   "expected_revision":rev,"expected_tick":0,"end_tick":1000,"edits":edits})).unwrap();
  assert_eq!(preview["scene_rigid_preview882"]["body_count"],1);
  let edited=call(&mut e,json!({"op":"set_scene_curves851","id":"obstacle","expected_revision":rev,
   "curves":{"location_x":[{"tick":0,"value":0.},{"tick":1200,"value":3.}]}})).unwrap();
  assert!(edited["scene_rigid_preview882"].is_null());
  assert!(call(&mut e,json!({"op":"bake_scene_rigid_preview882","folder":"scene",
   "expected_revision":rev+1})).unwrap_err().contains("no active rigid preview"));
  let mut sphere=passive;sphere["shape"]=json!("sphere");
  set(&mut e,"obstacle",sphere).unwrap();
  let rev=e.revision;
  call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene",
   "expected_revision":rev,"expected_tick":0,"end_tick":1000,"edits":edits})).unwrap();
  call(&mut e,json!({"op":"select","ids":["obstacle"]})).unwrap();
  let keyed=call(&mut e,json!({"op":"set_scene_pose_key","id":"obstacle","expected_revision":rev,
   "expected_tick":0,"pose":{"location":[0.,0.,0.],"rotation":[0.,0.,15.],"scale":[1.,1.,1.]}})).unwrap();
  assert!(keyed["scene_rigid_preview882"].is_null());
  let n=e.project.node("obstacle").unwrap();
  assert_eq!(pose_keys(n).unwrap()[0].pose.rotation[2],15.);
  assert!(rigid_settings883(n).unwrap().unwrap().kinematic);
  assert_eq!(rigid_settings883(e.project.node("obstacle").unwrap()).unwrap().unwrap().shape,"sphere");
 }
 #[test] fn animated_passive_hull_persists_and_pose_keys_invalidate_cache890(){
  let mut e=fixture();
  set(&mut e,"actor",settings("active")).unwrap();
  let rev=e.revision;
  let curves=json!({"location_x":[{"tick":0,"value":0.},{"tick":1200,"value":2.}],
    "rotation_z":[{"tick":0,"value":0.},{"tick":1200,"value":35.}]});
  call(&mut e,json!({"op":"set_scene_curves851","id":"obstacle","expected_revision":rev,"curves":curves})).unwrap();
  let before=e.project.clone();let rev=e.revision;
  for (role,shape) in [("active","hull"),("active","mesh")]{
   let mut invalid=settings(role);invalid["shape"]=json!(shape);invalid["kinematic"]=json!(true);
   assert!(set(&mut e,"obstacle",invalid).is_err());
  }
  let mut no_role=settings("passive");
  no_role.as_object_mut().unwrap().remove("body_type");no_role["kinematic"]=json!(true);
  assert!(set(&mut e,"obstacle",no_role).is_err());
  assert!(set(&mut e,"obstacle",settings("passive")).is_err());
  assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  let mut passive=settings("passive");passive["kinematic"]=json!(true);passive["shape"]=json!("hull");
  set(&mut e,"obstacle",passive.clone()).unwrap();
  let saved=serde_json::to_value(&e.project).unwrap();
  let mut fresh=Engine::default();
  call(&mut fresh,json!({"op":"load","project":saved})).unwrap();
  let n=fresh.project.node("obstacle").unwrap();
  assert_eq!(n.legacy[RIGID_BODY_SETTINGS881],passive);
  assert!(rigid_settings883(n).unwrap().unwrap().kinematic);
  assert_eq!(curves851(n).unwrap()["rotation_z"][1].value,35.);
  assert!(!rigid_settings883(fresh.project.node("actor").unwrap()).unwrap().unwrap().kinematic);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
  call(&mut e,json!({"op":"redo"})).unwrap();
  call(&mut e,json!({"op":"select","ids":["actor"]})).unwrap();
  let rev=e.revision;
  let edits=json!([{"id":"actor","curves":{"location_z":[{"tick":0,"value":2.},{"tick":1000,"value":1.}]}}]);
  let preview=call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene",
   "expected_revision":rev,"expected_tick":0,"end_tick":1000,"edits":edits})).unwrap();
  assert_eq!(preview["scene_rigid_preview882"]["body_count"],1);
  let edited=call(&mut e,json!({"op":"set_scene_curves851","id":"obstacle","expected_revision":rev,
   "curves":{"location_x":[{"tick":0,"value":0.},{"tick":1200,"value":3.}]}})).unwrap();
  assert!(edited["scene_rigid_preview882"].is_null());
  assert!(call(&mut e,json!({"op":"bake_scene_rigid_preview882","folder":"scene",
   "expected_revision":rev+1})).unwrap_err().contains("no active rigid preview"));
  assert_eq!(rigid_settings883(e.project.node("obstacle").unwrap()).unwrap().unwrap().shape,"hull");
  let rev=e.revision;
  call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene",
   "expected_revision":rev,"expected_tick":0,"end_tick":1000,"edits":edits})).unwrap();
  call(&mut e,json!({"op":"select","ids":["obstacle"]})).unwrap();
  let keyed=call(&mut e,json!({"op":"set_scene_pose_key","id":"obstacle","expected_revision":rev,
   "expected_tick":0,"pose":{"location":[0.,0.,0.],"rotation":[0.,0.,15.],"scale":[1.,1.,1.]}})).unwrap();
  assert!(keyed["scene_rigid_preview882"].is_null());
  let n=e.project.node("obstacle").unwrap();
  assert_eq!(pose_keys(n).unwrap()[0].pose.rotation[2],15.);
  assert!(rigid_settings883(n).unwrap().unwrap().kinematic);
 }
 #[test] fn animated_passive_mesh_persists_and_pose_keys_invalidate_cache891(){
  let mut e=fixture();
  set(&mut e,"actor",settings("active")).unwrap();
  let rev=e.revision;
  let curves=json!({"location_x":[{"tick":0,"value":0.},{"tick":1200,"value":2.}],
    "rotation_z":[{"tick":0,"value":0.},{"tick":1200,"value":35.}]});
  call(&mut e,json!({"op":"set_scene_curves851","id":"obstacle","expected_revision":rev,"curves":curves})).unwrap();
  let mut hull=settings("passive");hull["shape"]=json!("hull");hull["kinematic"]=json!(true);
  set(&mut e,"obstacle",hull.clone()).unwrap();
  let before=e.project.clone();let rev=e.revision;
  for (role,shape) in [("active","hull"),("active","mesh")]{
   let mut invalid=settings(role);invalid["shape"]=json!(shape);invalid["kinematic"]=json!(true);
   assert!(set(&mut e,"obstacle",invalid).is_err());
  }
  let mut no_role=settings("passive");
  no_role.as_object_mut().unwrap().remove("body_type");no_role["kinematic"]=json!(true);
  assert!(set(&mut e,"obstacle",no_role).is_err());
  assert!(set(&mut e,"obstacle",settings("passive")).is_err());
  assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  let mut passive=settings("passive");passive["kinematic"]=json!(true);passive["shape"]=json!("mesh");
  let mut spinning=passive.clone();spinning["angular_dynamics"]=json!(true);
  assert!(set(&mut e,"obstacle",spinning).is_err());
  let mut unsafe_project=e.project.clone();unsafe_project.nodes[3].transform_keys.push(visual::TransformKey{tick:0,transform:visual::Transform::default(),channels:None,ease_out:vec![]});
  let mut unsafe_engine=fixture();unsafe_engine.project=unsafe_project.clone();
  assert!(set(&mut unsafe_engine,"obstacle",passive.clone()).is_err());
  assert_eq!(unsafe_engine.project,unsafe_project);
  set(&mut e,"obstacle",passive.clone()).unwrap();
  let saved=serde_json::to_value(&e.project).unwrap();
  let mut fresh=Engine::default();
  call(&mut fresh,json!({"op":"load","project":saved})).unwrap();
  let n=fresh.project.node("obstacle").unwrap();
  assert_eq!(n.legacy[RIGID_BODY_SETTINGS881],passive);
  assert!(rigid_settings883(n).unwrap().unwrap().kinematic);
  assert_eq!(curves851(n).unwrap()["rotation_z"][1].value,35.);
  assert!(!rigid_settings883(fresh.project.node("actor").unwrap()).unwrap().unwrap().kinematic);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
  assert_eq!(e.project.node("obstacle").unwrap().legacy[RIGID_BODY_SETTINGS881],hull);
  call(&mut e,json!({"op":"redo"})).unwrap();
  assert_eq!(e.project.node("obstacle").unwrap().legacy[RIGID_BODY_SETTINGS881],passive);
  call(&mut e,json!({"op":"select","ids":["actor"]})).unwrap();
  let rev=e.revision;
  let edits=json!([{"id":"actor","curves":{"location_z":[{"tick":0,"value":2.},{"tick":1000,"value":1.}]}}]);
  let preview=call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene",
   "expected_revision":rev,"expected_tick":0,"end_tick":1000,"edits":edits})).unwrap();
  assert_eq!(preview["scene_rigid_preview882"]["body_count"],1);
  let edited=call(&mut e,json!({"op":"set_scene_curves851","id":"obstacle","expected_revision":rev,
   "curves":{"location_x":[{"tick":0,"value":0.},{"tick":1200,"value":3.}]}})).unwrap();
  assert!(edited["scene_rigid_preview882"].is_null());
  assert!(call(&mut e,json!({"op":"bake_scene_rigid_preview882","folder":"scene",
   "expected_revision":rev+1})).unwrap_err().contains("no active rigid preview"));
  assert_eq!(rigid_settings883(e.project.node("obstacle").unwrap()).unwrap().unwrap().shape,"mesh");
  let rev=e.revision;
  call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene",
   "expected_revision":rev,"expected_tick":0,"end_tick":1000,"edits":edits})).unwrap();
  call(&mut e,json!({"op":"select","ids":["obstacle"]})).unwrap();
  let keyed=call(&mut e,json!({"op":"set_scene_pose_key","id":"obstacle","expected_revision":rev,
   "expected_tick":0,"pose":{"location":[0.,0.,0.],"rotation":[0.,0.,15.],"scale":[1.,1.,1.]}})).unwrap();
  assert!(keyed["scene_rigid_preview882"].is_null());
  let n=e.project.node("obstacle").unwrap();
  assert_eq!(pose_keys(n).unwrap()[0].pose.rotation[2],15.);
  assert!(rigid_settings883(n).unwrap().unwrap().kinematic);
 }
 #[test] fn animated_passive_mesh_positive_scale_keys_persist_and_invalidate_preview892(){
  let mut e=fixture();
  set(&mut e,"actor",settings("active")).unwrap();
  let mut mesh=settings("passive");mesh["shape"]=json!("mesh");mesh["kinematic"]=json!(true);
  set(&mut e,"obstacle",mesh.clone()).unwrap();
  call(&mut e,json!({"op":"select","ids":["actor"]})).unwrap();
  let rev=e.revision;
  let edits=json!([{"id":"actor","curves":{"location_z":[{"tick":0,"value":2.},{"tick":1000,"value":1.}]}}]);
  call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene","expected_revision":rev,
   "expected_tick":0,"end_tick":1000,"edits":edits})).unwrap();
  let before=e.project.clone();
  for invalid in [0.,-1.]{
   assert!(call(&mut e,json!({"op":"set_scene_curves851","id":"obstacle","expected_revision":rev,
    "curves":{"scale_x":[{"tick":0,"value":invalid}]}})).is_err());
   assert!(call(&mut e,json!({"op":"set_scene_pose_key","id":"obstacle","expected_revision":rev,
    "expected_tick":0,"pose":{"location":[0.,0.,0.],"rotation":[0.,0.,0.],"scale":[1.,invalid,1.]}})).is_err());
   assert_eq!(e.project,before);assert_eq!(e.revision,rev);
   assert!(e.rigid_preview882.is_some());
  }
  let changed=call(&mut e,json!({"op":"set_scene_curves851","id":"obstacle","expected_revision":rev,
   "curves":{"scale_x":[{"tick":0,"value":1.},{"tick":1500,"value":2.}],"scale_y":[{"tick":0,"value":0.5}]}})).unwrap();
  assert!(changed["scene_rigid_preview882"].is_null());
  let rev=e.revision;
  call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene","expected_revision":rev,
   "expected_tick":0,"end_tick":1000,"edits":edits})).unwrap();
  call(&mut e,json!({"op":"select","ids":["obstacle"]})).unwrap();
  let keyed=call(&mut e,json!({"op":"set_scene_pose_key","id":"obstacle","expected_revision":rev,
   "expected_tick":0,"pose":{"location":[0.,0.,0.],"rotation":[0.,0.,0.],"scale":[1.25,0.75,1.5]}})).unwrap();
  assert!(keyed["scene_rigid_preview882"].is_null());
  let saved=serde_json::to_value(&e.project).unwrap();
  let mut fresh=Engine::default();
  call(&mut fresh,json!({"op":"load","project":saved})).unwrap();
  let n=fresh.project.node("obstacle").unwrap();
  assert_eq!(n.legacy[RIGID_BODY_SETTINGS881],mesh);
  assert_eq!(pose_keys(n).unwrap()[0].pose.scale,[1.25,0.75,1.5]);
  assert_eq!(curves851(n).unwrap()["scale_x"].last().unwrap().value,2.);
 }
 #[test] fn malformed_stale_unscoped_and_readonly_edits_are_atomic883(){
  let mut e=fixture();let before=e.project.clone();
  assert!(set(&mut e,"outside",settings("active")).is_err());
  let mut bad=settings("active");bad["friction"]=json!(1.01);
  assert!(set(&mut e,"actor",bad).is_err());
  assert!(call(&mut e,json!({"op":"set_scene_rigid_body883","folder":"scene","id":"actor","settings":settings("active"),"expected_revision":1})).is_err());
  assert!(serde_json::from_value::<Command>(json!({"op":"set_scene_rigid_body883","folder":"scene","id":"actor","expected_revision":0})).is_err());
  assert_eq!(e.project,before);assert_eq!(e.revision,0);
  e.project.read_only=true;
  assert!(set(&mut e,"actor",settings("active")).unwrap_err().contains("read-only"));
 }
 #[test] fn setup_revision_invalidates_preview_and_passive_never_bakes883(){
  let mut e=fixture();set(&mut e,"actor",settings("active")).unwrap();
  call(&mut e,json!({"op":"select","ids":["actor"]})).unwrap();
  let edits=json!([{"id":"actor","curves":{"location_z":[{"tick":0,"value":2.,"ease":"linear"},{"tick":1000,"value":1.,"ease":"linear"}]}}]);
  let rev=e.revision;
  let preview=call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene","expected_revision":rev,
    "expected_tick":0,"end_tick":1000,"edits":edits})).unwrap();
  assert_eq!(preview["scene_rigid_preview882"]["body_count"],1);
  assert!(set(&mut e,"actor",settings("passive")).unwrap()["scene_rigid_preview882"].is_null());
  let rev=e.revision;
  for op in ["set_scene_rigid_preview882","set_scene_rigid_bake877"]{
   let failure=call(&mut e,json!({"op":op,"folder":"scene","expected_revision":rev,"expected_tick":0,"end_tick":1000,"edits":edits}));
   assert!(failure.unwrap_err().contains("collision-only"));
  }
  assert!(curves851(e.project.node("actor").unwrap()).unwrap().is_empty());
 }

 #[test] fn angular_preview_and_bake_sample_all_axes_preserve_keys_and_undo885(){
  let mut e=fixture();
  let mut setup=settings("active");setup["angular_dynamics"]=json!(true);
  let mut invalid=setup.clone();invalid["body_type"]=json!("passive");
  assert!(set(&mut e,"actor",invalid).is_err());
  set(&mut e,"actor",setup.clone()).unwrap();
  call(&mut e,json!({"op":"select","ids":["actor"]})).unwrap();
  let rev=e.revision;
  call(&mut e,json!({"op":"set_scene_curves851","id":"actor","expected_revision":rev,
   "curves":{"scale_y":[{"tick":300,"value":1.75}]}})).unwrap();
  let rev=e.revision;let before=e.project.clone();
  let curves:std::collections::BTreeMap<String,Value>=
    ["location_x","location_y","location_z","rotation_x","rotation_y","rotation_z"].iter().map(|n|{
      let rot=n.starts_with("rotation_");
      ((*n).to_string(),json!([{"tick":0,"value":0.,"shortest":rot},
        {"tick":1000,"value":if *n=="rotation_z"{45.}else{0.},"shortest":rot}]))
    }).collect();
  let mut incomplete=curves.clone();incomplete.remove("rotation_y");
  let incomplete=json!([{"id":"actor","settings881":setup,"curves":incomplete}]);
  assert!(call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene","expected_revision":rev,
     "expected_tick":0,"end_tick":1000,"edits":incomplete})).is_err());
  let edits=json!([{"id":"actor","settings881":setup,"curves":curves}]);
  call(&mut e,json!({"op":"set_scene_rigid_preview882","folder":"scene","expected_revision":rev,
    "expected_tick":0,"end_tick":1000,"edits":edits})).unwrap();
  assert_eq!(e.project,before);
  let s=call(&mut e,json!({"op":"seek_preview","tick":500,"expected_revision":rev})).unwrap();
  let item=s["preview"].as_array().unwrap().iter().find(|n|n["id"]=="actor").unwrap();
  assert!((item["scene_pose"]["rotation"][2].as_f64().unwrap()-22.5).abs()<1e-8);
  call(&mut e,json!({"op":"bake_scene_rigid_preview882","folder":"scene","expected_revision":rev})).unwrap();
  let baked=curves851(e.project.node("actor").unwrap()).unwrap();
  assert_eq!(baked.len(),7);assert_eq!(baked["scale_y"][0].value,1.75);
  let saved=serde_json::to_value(&e.project).unwrap();
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
  call(&mut e,json!({"op":"load","project":saved})).unwrap();
  assert!(rigid_settings883(e.project.node("actor").unwrap()).unwrap().unwrap().angular_dynamics);
  assert_eq!(curves851(e.project.node("actor").unwrap()).unwrap()["rotation_z"][1].value,45.);
 }

 #[test] fn angular_bake_refuses_overwriting_authored_rotation885(){
  let mut e=fixture();call(&mut e,json!({"op":"select","ids":["actor"]})).unwrap();
  call(&mut e,json!({"op":"set_scene_curves851","id":"actor","expected_revision":0,
    "curves":{"rotation_z":[{"tick":200,"value":12.}]}})).unwrap();
  let before=e.project.clone();let rev=e.revision;
  let mut setup=settings("active");setup["angular_dynamics"]=json!(true);
  let curves:std::collections::BTreeMap<String,Value>=
   ["location_x","location_y","location_z","rotation_x","rotation_y","rotation_z"].iter().map(|n|{
     let rot=n.starts_with("rotation_");((*n).to_string(),json!([
      {"tick":0,"value":0.,"shortest":rot},{"tick":1000,"value":20.,"shortest":rot}]))
   }).collect();
  let edits=json!([{"id":"actor","settings881":setup,"curves":curves}]);
  let bad=call(&mut e,json!({"op":"set_scene_rigid_bake877","folder":"scene","expected_revision":rev,
    "expected_tick":0,"end_tick":1000,"edits":edits}));
  assert!(bad.unwrap_err().contains("overwrite keys"));assert_eq!(e.project,before);
 }
}
