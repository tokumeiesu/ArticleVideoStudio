//! Shared presentation plan, independent of UI and OS. Raster preview is a first consumer.
use super::*;
use serde::Serialize;
#[derive(Clone,Serialize)]
pub struct Visual<'a>{#[serde(skip_serializing_if="Option::is_none")]pub route578:Option<deck_route578::Route>,#[serde(skip_serializing_if="Vec::is_empty")]pub group_scopes:Vec<photo_group::Scope>,pub id:&'a str,pub name:&'a str,pub kind:&'a str,pub path:&'a str,pub parents:Vec<&'a str>,pub transform:visual::Transform,#[serde(skip_serializing_if="Option::is_none")]pub source_time:Option<[u64;2]>,#[serde(skip_serializing_if="Option::is_none")]pub puppet_time647:Option<[u64;2]>,#[serde(skip_serializing_if="Option::is_none")]pub puppet_animation648:Option<&'a str>,#[serde(skip_serializing_if="Option::is_none")]pub source_size:Option<[u32;2]>,#[serde(skip_serializing_if="Option::is_none")]pub scene_pose:Option<scene_pose::Pose>,#[serde(skip_serializing_if="Option::is_none")]pub scene:Option<scene_pose::SceneRequest>,#[serde(skip_serializing_if="Option::is_none")]pub paint_path:Option<&'a str>}
/// Back-to-front order: top lanes in front, with every folder subtree occupying its root placement's stack position.
/// Within a folder the same lane/index rule applies recursively.
/// Only active nodes with active ancestors. Legacy read-only paths are never decoded automatically.
pub fn plan(project:&Project,tick:i64)->Vec<Visual<'_>>{plan_mode(project,tick,false,false)}
pub fn render_plan(project:&Project,tick:i64)->Vec<Visual<'_>>{plan_mode(project,tick,true,false)}
fn plan_mode(project:&Project,tick:i64,render:bool,include_adjustments:bool)->Vec<Visual<'_>>{
    deck_motion566::push_plan(project,tick,static_plan566(project,tick,render,include_adjustments),|at|static_plan566(project,at,render,include_adjustments))
}
fn static_plan566(project:&Project,tick:i64,render:bool,include_adjustments:bool)->Vec<Visual<'_>>{
    if project.read_only{return vec![]}
    let nodes:HashMap<_,_>=project.nodes.iter().map(|n|(n.id.as_str(),n)).collect();
    let lanes:HashMap<_,_>=project.lanes.iter().enumerate().map(|(i,l)|(l.id.as_str(),i)).collect();
    let indices:HashMap<_,_>=project.nodes.iter().enumerate().map(|(i,n)|(n.id.as_str(),i)).collect();
    let assets:HashMap<_,_>=project.assets.iter().map(|a|(a.id.as_str(),a)).collect();
    let active=|n:&Node| n.visible && n.start<=tick && n.end().is_ok_and(|e|tick<e);
    let mut result=Vec::new();
    for (i,n) in project.nodes.iter().enumerate(){
        let Some(local)=lane_loop::local_tick(project,n,tick) else{continue};
        if !n.visible||photo_clip::hidden(project,n){continue}
        let Some(a)=n.asset.as_deref().and_then(|id|assets.get(id).copied()) else{continue};
        if !matches!(a.kind.as_str(),"image"|"video"|"vector"|"model3d"|"text"|"puppet")&&!(include_adjustments&&a.kind==photo_adjustment::KIND){continue}
        // A delayed first video sample must not appear before its original PTS.
        if a.kind=="video"&&a.legacy.get("vfr_profile").and_then(Value::as_bool)==Some(true){
            if let Some(first)=a.legacy.get("first_pts_us").and_then(Value::as_u64){if (clip_media430::source_tick(n,local) as u128)*1_000_000 < u128::from(first)*(project.tick_rate as u128){continue;}}
        }
        let mut parents=Vec::new();let mut p=n.parent.as_deref();let mut visible=true;
        while let Some(id)=p{
            let Some(&parent)=nodes.get(id) else{visible=false;break};
            if !active(parent)||parents.len()>=32{visible=false;break}
            parents.push(id);p=parent.parent.as_deref();
        }
        if visible&&a.kind=="model3d"&&mesh::is_native(&a.path)&&(!scene_pose::object_visible(n,render)||parents.iter().any(|id|!scene_pose::collection_visible(n,nodes[*id],render))){continue;}
        if visible{
            let rank=|node:&Node,index:usize|(std::cmp::Reverse(lanes.get(node.lane.as_str()).copied().unwrap_or(usize::MAX)),index);
            let mut order:Vec<_>=parents.iter().rev().map(|id|rank(nodes[*id],indices[*id])).collect();
            order.push(rank(n,i));
            let pose=parents.iter().rev().fold(folder_pose::Pose::default(),|pose,id|pose.compose(folder_pose::Pose::from_transform(nodes[*id].transform)));
            result.push((order,Visual{route578:None,group_scopes:vec![],id:&n.id,name:&n.name,kind:&a.kind,path:&a.path,parents,transform:{let mut t=folder_pose::evaluate(n,pose,local);if a.kind=="video"{let (fi,fo)=clip_media430::fades(n);t.opacity*=clip_media430::gain(local as f64,n.duration as f64,fi as f64,fo as f64);}t},source_size:if live_capture::is_live(&a.path){Some([live_capture::WIDTH,live_capture::HEIGHT])}else if a.kind=="puppet"{Some([768,432])}else if a.kind=="video"&&video::is_indexed(&a.path){video::dimensions(&a.legacy)}else if a.kind=="vector"&&vector::is_native(&a.path){vector::dimensions(&a.legacy)}else if a.kind=="model3d"&&mesh::is_native(&a.path){mesh::dimensions(&a.legacy)}else{None},scene_pose:if a.kind=="model3d"&&mesh::is_native(&a.path){scene_pose::evaluated(project,n,tick).ok()}else{None},scene:None,paint_path:if a.kind=="video"{crate::placement_paint::at(n,clip_media430::source_tick(n,local))}else{None},puppet_animation648:if a.kind=="puppet"{puppet::animation648(n)}else{None},puppet_time647:(a.kind=="puppet").then(||[clip_media430::source_tick(n,local),project.tick_rate as u64]),source_time:((a.kind=="video"&&video::is_indexed(&a.path))||(a.kind=="model3d"&&mesh::is_native(&a.path)&&(a.legacy.get("shape_key_times853").is_some()||a.legacy.get("bone_animated861").and_then(serde_json::Value::as_bool)==Some(true)))).then(||[clip_media430::source_tick(n,local),project.tick_rate as u64])}));}
    }
    result.sort_by(|a,b|a.0.cmp(&b.0));
    let mut plan:Vec<_>=result.into_iter().map(|(_,v)|v).collect();
    deck_connector573::apply(project,&mut plan);plan
}
#[cfg(test)] mod tests{
 use super::*;
 fn node(id:&str,parent:Option<&str>,lane:&str,asset:Option<&str>,start:i64,duration:i64)->Node{Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.into(),name:id.into(),parent:parent.map(str::to_owned),lane:lane.into(),start,duration,source_in:0,asset:asset.map(str::to_owned),locked:false,visible:true,legacy:Value::Null}}
 #[test]fn active_half_open_and_stack(){let mut p=Project::default();p.lanes.push(Lane{id:"lane-2".into(),name:"2".into(),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});p.assets.push(Asset{id:"a".into(),name:"a".into(),kind:"image".into(),path:"a.png".into(),legacy:Value::Null});p.nodes=vec![node("f",None,"lane-1",None,100,100),node("front",Some("f"),"lane-1",Some("a"),100,100),node("back",None,"lane-2",Some("a"),0,300)];p.validate().unwrap();let v=plan(&p,100);assert_eq!(v.iter().map(|x|x.id).collect::<Vec<_>>(),vec!["back","front"]);assert_eq!(v[1].parents,vec!["f"]);assert_eq!(plan(&p,200).len(),1);p.read_only=true;assert!(plan(&p,100).is_empty());}
}

#[cfg(test)] mod stack_contract_tests {
 use super::*;
 #[test] fn folder_root_layer_dominates_internal_layers_and_reorder(){
   let mut p=Project::default();let mut second=p.lanes[0].clone();second.id="lane-2".into();p.lanes.push(second);
   p.assets.push(Asset{id:"a".into(),name:"image".into(),kind:"image".into(),path:"a.png".into(),legacy:Value::Null});
   let make=|id:&str,parent:Option<&str>,lane:&str,asset:Option<&str>|Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.into(),name:id.into(),parent:parent.map(str::to_owned),lane:lane.into(),start:0,duration:1000,source_in:0,asset:asset.map(str::to_owned),locked:false,visible:true,legacy:Value::Null};
   p.nodes=vec![make("front_folder",None,"lane-1",None),make("front_child",Some("front_folder"),"lane-2",Some("a")),make("back_folder",None,"lane-2",None),make("back_child",Some("back_folder"),"lane-1",Some("a")),make("nested",Some("front_folder"),"lane-1",None),make("nested_child",Some("nested"),"lane-2",Some("a"))];
   p.validate().unwrap();assert_eq!(plan(&p,0).iter().map(|v|v.id).collect::<Vec<_>>(),vec!["back_child","front_child","nested_child"]);
   p.lanes.swap(0,1);assert_eq!(plan(&p,0).iter().map(|v|v.id).collect::<Vec<_>>(),vec!["nested_child","front_child","back_child"]);
 }
}

#[cfg(test)]mod parent_pose_contract_tests{
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn parent_pose_animation_world_edit_and_undo(){
  let mut e=Engine::default();
  e.project.assets.push(Asset{id:"asset-x".into(),name:"Image".into(),kind:"image".into(),path:"x.png".into(),legacy:Value::Null});
  let make=|id:&str,parent:Option<&str>,asset:Option<&str>|Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.into(),name:id.into(),parent:parent.map(str::to_owned),lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:asset.map(str::to_owned),locked:false,visible:true,legacy:Value::Null};
  e.project.nodes=vec![make("outer",None,None),make("inner",Some("outer"),None),make("leaf",Some("inner"),Some("asset-x"))];e.project.validate().unwrap();
  let mut parent=visual::Transform::default();parent.scale=2.;parent.opacity=0.5;parent.x=0.1;
  run(&mut e,json!({"op":"set_transform","id":"outer","transform":parent})).unwrap();
  let mut child=visual::Transform::default();child.x=0.2;child.opacity=0.8;
  run(&mut e,json!({"op":"set_transform","id":"leaf","transform":child})).unwrap();
  let w=plan(&e.project,0)[0].transform;assert!((w.x-0.5).abs()<1e-6);assert!((w.opacity-0.4).abs()<1e-6);assert_eq!(w.scale,2.);
  let mut target=w;target.x=0.7;
  run(&mut e,json!({"op":"set_transform","id":"leaf","transform":target,"world_space":true})).unwrap();
  assert!((e.project.node("leaf").unwrap().transform.x-0.3).abs()<1e-6);
  assert!((plan(&e.project,0)[0].transform.x-0.7).abs()<1e-6);
  let before=e.project.clone();assert!(run(&mut e,json!({"op":"ungroup","id":"outer"})).is_err());assert_eq!(e.project,before);
  run(&mut e,json!({"op":"undo"})).unwrap();assert!((plan(&e.project,0)[0].transform.x-0.5).abs()<1e-6);
  let rev=e.revision;run(&mut e,json!({"op":"set_transform_channel","id":"leaf","tick":0,"channel":"x","value":0.0,"expected_revision":rev})).unwrap();
  let rev=e.revision;run(&mut e,json!({"op":"set_transform_channel","id":"leaf","tick":800,"channel":"x","value":0.4,"expected_revision":rev})).unwrap();
  assert!((plan(&e.project,400)[0].transform.x-0.5).abs()<1e-6);
  let saved:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();saved.validate().unwrap();assert_eq!(plan(&saved,400)[0].transform,plan(&e.project,400)[0].transform);
 }
}

/// Opt-in folder camera layer. All native meshes with the same nearest enabled
/// folder share depth. The layer occupies the topmost member's stack position;
/// non-mesh visuals retain their relative stack order and are never consumed.
/// Original plan remains available to timeline/3D selection.
pub fn static_composite566(project:&Project,tick:i64)->Vec<Visual<'_>>{composite_from(project,static_plan566(project,tick,false,true))}
pub fn composite_plan(project:&Project,tick:i64)->Vec<Visual<'_>>{composite_from(project,plan_mode(project,tick,false,true))}
pub fn render_composite_plan(project:&Project,tick:i64)->Vec<Visual<'_>>{composite_from(project,plan_mode(project,tick,true,true))}
fn composite_from<'a>(project:&'a Project,plan:Vec<Visual<'a>>)->Vec<Visual<'a>>{let mut groups:HashMap<&str,Vec<usize>>=HashMap::new();
 for (i,v) in plan.iter().enumerate(){if v.scene_pose.is_none(){continue}if let Some(id)=v.parents.iter().copied().find(|id|project.node(id).is_ok_and(scene_pose::composite)){groups.entry(id).or_default().push(i);}}
 let mut consumed=HashSet::new();let mut replacements=HashMap::new();
 for (id,indices) in groups{let Ok(folder)=project.node(id) else{continue};let Some(ancestor)=folder_pose::ancestors(project,folder) else{continue};
 let objects=indices.iter().map(|&i|{let v=&plan[i];scene_pose::RenderObject{path:v.path.to_owned(),pose:v.scene_pose.unwrap(),selected:false,shape_time853:v.source_time}}).collect();
 let request=scene_pose::SceneRequest{view_fit:None,objects,yaw:0.,pitch:0.,zoom:1.,material:true,lighting:None,camera:Some(scene_pose::render_settings(folder))};
 // Invalid requests deliberately reach the GPU validation gate rather than silently flattening.
 let top=*indices.last().unwrap();let parents=plan[top].parents.iter().skip_while(|p|**p!=id).skip(1).copied().collect();
 let transform=ancestor.apply(folder.transform);
 consumed.extend(indices);replacements.insert(top,Visual{route578:None,group_scopes:vec![],id:&folder.id,name:&folder.name,kind:"scene",path:&folder.id,parents,transform,source_time:None,puppet_time647:None,puppet_animation648:None,source_size:Some([mesh::WIDTH,mesh::HEIGHT]),scene_pose:None,scene:Some(request),paint_path:None});
 }
 plan.into_iter().enumerate().filter_map(|(i,v)|replacements.remove(&i).or_else(||(!consumed.contains(&i)).then_some(v))).map(|mut v|{let motion_scopes=std::mem::take(&mut v.group_scopes);v.group_scopes=photo_group::scopes(project,&v.parents);v.group_scopes.extend(motion_scopes);if let Some(scope)=photo_clip::scope(project,v.id){v.group_scopes.push(scope);}if v.kind==photo_adjustment::KIND{if let Ok(n)=project.node(v.id){v.transform.opacity=v.group_scopes.iter().fold(n.transform.opacity,|o,s|o*s.opacity);}}v}).collect()
}

#[cfg(test)]mod scene_composite_tests{
 use super::*;
 #[test]fn camera_layer_opt_in_and_animation_share_source_clock(){
  let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  let make=|id:&str,parent:Option<&str>,asset:Option<&str>|Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.into(),name:id.into(),parent:parent.map(str::to_owned),lane:"lane-1".into(),start:100,duration:1000,source_in:50,asset:asset.map(str::to_owned),locked:false,visible:true,legacy:Value::Null};
  e.project.assets=vec![Asset{id:"mesh".into(),name:"mesh".into(),kind:"model3d".into(),path:"mesh.avsm".into(),legacy:Value::Null},Asset{id:"picture".into(),name:"picture".into(),kind:"image".into(),path:"picture.png".into(),legacy:Value::Null}];
  e.project.nodes=vec![make("folder",None,None),make("a",Some("folder"),Some("mesh")),make("pic",Some("folder"),Some("picture")),make("b",Some("folder"),Some("mesh"))];e.project.validate().unwrap();
  assert_eq!(composite_plan(&e.project,100).len(),3);
  run(&mut e,json!({"op":"seek","tick":100})).unwrap();let rev=e.revision;
  run(&mut e,json!({"op":"set_scene_pose_key","id":"a","pose":scene_pose::Pose::default(),"expected_revision":rev,"expected_tick":100})).unwrap();
  run(&mut e,json!({"op":"seek","tick":300})).unwrap();let rev=e.revision;
  run(&mut e,json!({"op":"set_scene_pose_key","id":"a","pose":scene_pose::Pose{location:[4.,0.,0.],..scene_pose::Pose::default()},"expected_revision":rev,"expected_tick":300})).unwrap();let rev=e.revision;
  run(&mut e,json!({"op":"set_scene_composite","folder":"folder","enabled":true,"expected_revision":rev})).unwrap();
  let plan=composite_plan(&e.project,200);assert_eq!(plan.iter().map(|v|v.id).collect::<Vec<_>>(),vec!["pic","folder"]);let scene=plan[1].scene.as_ref().unwrap();assert_eq!(scene.objects.len(),2);assert_eq!(scene.objects[0].pose.location,[2.,0.,0.]);assert!(scene.camera.is_some());assert!(scene.objects.iter().all(|o|!o.selected));assert_eq!(super::plan(&e.project,200).len(),3);
  let saved:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();saved.validate().unwrap();assert_eq!(composite_plan(&saved,200)[1].scene,plan[1].scene);drop(plan);
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(composite_plan(&e.project,200).len(),3);run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(composite_plan(&e.project,200).len(),2);
  let before=e.project.clone();let rev=e.revision;assert!(run(&mut e,json!({"op":"set_scene_pose_key","id":"a","pose":null,"expected_revision":rev,"expected_tick":299})).is_err());assert_eq!(e.project,before);
 }
}

#[cfg(test)] mod puppet_time647_tests {
 use super::*;
 #[test] fn puppet_placement_clock_and_layer_order(){
  let mut p=Project::default();
  p.assets.push(Asset{id:"a".into(),name:"Puppet".into(),kind:"puppet".into(),path:"model.inx".into(),legacy:Value::Null});
  let make=|id:&str,parent:Option<&str>,asset:Option<&str>,start:i64,duration:i64,source_in:i64|Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.into(),name:id.into(),parent:parent.map(str::to_owned),lane:"lane-1".into(),start,duration,source_in,asset:asset.map(str::to_owned),locked:false,visible:true,legacy:Value::Null};
  p.nodes=vec![make("folder",None,None,100,900,0),make("one",Some("folder"),Some("a"),200,300,50),make("two",Some("folder"),Some("a"),300,400,80)];
  let v=composite_plan(&p,350);assert_eq!(v.iter().map(|v|v.id).collect::<Vec<_>>(),vec!["one","two"]);assert_eq!(v[0].puppet_time647,Some([200,p.tick_rate as u64]));assert_eq!(v[1].puppet_time647,Some([130,p.tick_rate as u64]));assert_eq!(v[0].source_size,Some([768,432]));assert!(v[0].source_time.is_none());
  assert!(composite_plan(&p,700).is_empty());
  p.lanes[0].loop_enabled=true;let v=composite_plan(&p,550);assert_eq!(v[0].puppet_time647,Some([100,p.tick_rate as u64]));assert!(composite_plan(&p,1000).is_empty());
 }
}
