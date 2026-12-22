//! Project-local reusable folder snapshots; media bytes remain external references.
use super::*;
const MAX_LIBRARY: usize = 64;
const MAX_LIBRARY_BYTES: usize = 4 * 1024 * 1024;
#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
pub struct FolderAsset {
    pub id: String, pub name: String, pub tick_rate: i64,
    pub root: String, pub nodes: Vec<Node>, pub assets: Vec<Asset>, pub lanes: Vec<Lane>,
}
impl FolderAsset {
    fn validate(&self, rate: i64) -> R<()> {
        require(valid_name(&self.id)&&valid_name(&self.name)&&self.tick_rate==rate,"folder asset identity / tick rate")?;
        // Validate as an isolated project, not against the mutable source timeline.
        let p=Project {tick_rate:rate,nodes:self.nodes.clone(),assets:self.assets.clone(),lanes:self.lanes.clone(),..Project::default()};
        p.validate()?;
        let root=p.node(&self.root)?;
        require(root.folder()&&root.parent.is_none()&&root.start==0&&p.descendants(&root.id).len()==p.nodes.len(),"invalid folder asset root / subtree")?;
        require(p.nodes.iter().all(|n|!n.locked)&&p.lanes.iter().all(|l|!l.locked),"locked folder asset")?;
        require(p.assets.iter().all(|a|p.nodes.iter().any(|n|n.asset.as_deref()==Some(a.id.as_str())))&&p.lanes.iter().all(|l|p.nodes.iter().any(|n|n.lane==l.id)),"unused folder asset dependencies")?;
        Ok(())
    }
}
pub(super) fn validate_library(p:&Project)->R<()> {
    require(p.folder_assets.len()<=MAX_LIBRARY,"folder asset library limit")?;
    if p.folder_assets.is_empty(){return Ok(())}
    require(p.folder_assets.iter().map(|a|a.nodes.len()).sum::<usize>()<=MAX_ITEMS,"folder asset node limit")?;
    require(serde_json::to_vec(&p.folder_assets).map_err(|e|e.to_string())?.len()<=MAX_LIBRARY_BYTES,"folder asset library byte limit")?;
    let mut ids=HashSet::new();
    for a in &p.folder_assets {
        require(ids.insert(a.id.as_str())&&!p.nodes.iter().any(|n|n.id==a.id)&&!p.assets.iter().any(|n|n.id==a.id)&&!p.lanes.iter().any(|n|n.id==a.id),"duplicate folder asset id")?;
        a.validate(p.tick_rate)?;
    }
    Ok(())
}
pub(super) fn capture(p:&mut Project,id:&str,name:String)->R<()> {
    let root=p.node(id)?.clone();require(root.folder(),"folder required")?;
    let descendants=p.descendants(id);
    let mut nodes:Vec<_>=p.nodes.iter().filter(|n|descendants.contains(&n.id)).cloned().collect();
    for n in &mut nodes {p.editable(&n.id)?;n.start-=root.start;if n.id==id{n.parent=None;}}
    let assets=p.assets.iter().filter(|a|nodes.iter().any(|n|n.asset.as_deref()==Some(a.id.as_str()))).cloned().collect();
    let lanes=p.lanes.iter().filter(|l|nodes.iter().any(|n|n.lane==l.id)).cloned().collect();
    let asset_id=p.id("folder-asset")?;
    p.folder_assets.push(FolderAsset{id:asset_id,name,tick_rate:p.tick_rate,root:id.into(),nodes,assets,lanes});
    Ok(())
}
pub(super) fn rename(p:&mut Project,id:&str,name:String)->R<()> {
    let name=name.trim();require(valid_name(name),"invalid folder asset name")?;
    let a=p.folder_assets.iter_mut().find(|a|a.id==id).ok_or("missing folder asset")?;
    a.name=name.to_owned();Ok(())
}
pub(super) fn import(p:&mut Project,mut asset:FolderAsset)->R<()> {
    asset.validate(p.tick_rate)?;asset.id=p.id("folder-asset")?;p.folder_assets.push(asset);Ok(())
}
pub(super) fn place(p:&mut Project,id:&str,parent:Option<String>,tick:i64,lane:Option<String>)->R<String> {
    let template=p.folder_assets.iter().find(|a|a.id==id).ok_or("missing folder asset")?.clone();
    let root=template.nodes.iter().find(|n|n.id==template.root).ok_or("missing template root")?;
    require(tick>=0&&tick.checked_add(root.duration).is_some_and(|end|end<=MAX_TIME),"folder asset placement time")?;
    require(p.nodes.len()+template.nodes.len()<=MAX_ITEMS&&p.assets.len()+template.assets.len()<=MAX_ITEMS,"folder asset placement size")?;
    // Reuse an unchanged original lane, otherwise restore its settings on a new lane.
    let mut lane_map=HashMap::new();
    for mut lane in template.lanes {
        let old=lane.id.clone();
        if !p.lanes.iter().any(|l|l==&lane) {
            require(p.lanes.len()<256,"folder asset lane limit")?;
            lane.id=p.id("lane")?;p.lanes.push(lane.clone());
        }
        lane_map.insert(old,lane.id);
    }
    let target_lane=lane.unwrap_or(lane_map.get(&root.lane).ok_or("missing root lane")?.clone());
    p.placement_range(&parent,&target_lane,tick,root.duration)?;
    // New asset records isolate later asset edits from the saved snapshot and other instances.
    let mut asset_map=HashMap::new();
    for mut a in template.assets {let old=a.id.clone();a.id=p.id("asset")?;asset_map.insert(old,a.id.clone());p.assets.push(a);}
    let mut node_map=HashMap::new();
    for n in &template.nodes {node_map.insert(n.id.clone(),p.id(if n.folder(){"folder"}else{"placement"})?);}
    let selected=node_map.get(&template.root).ok_or("missing root mapping")?.clone();
    for mut n in template.nodes {
        let old=n.id.clone();n.id=node_map[&old].clone();scene_pose::remap_parent(&mut n,&node_map);deck_connector573::remap(&mut n,&node_map);n.lane=lane_map[&n.lane].clone();
        if old==template.root{n.lane=target_lane.clone();}
        n.parent=if old==template.root{parent.clone()}else{Some(node_map[n.parent.as_ref().ok_or("missing parent mapping")?].clone())};
        n.asset=n.asset.as_ref().map(|a|asset_map[a].clone());n.start=n.start.checked_add(tick).ok_or("folder asset time overflow")?;
        p.nodes.push(n);
    }
    Ok(selected)
}

#[cfg(test)]
mod tests {
    use super::*;
    fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
    fn setup()->(Engine,String){
        let mut e=Engine::default();
        run(&mut e,json!({"op":"add_folder","name":"scene","parent":null,"lane":"lane-1","start":1000,"duration":5000,"folder_kind":"scene"})).unwrap();
        let root=e.selection[0].clone();
        run(&mut e,json!({"op":"add_folder","name":"child","parent":root,"lane":"lane-1","start":1500,"duration":2000})).unwrap();
        let child=e.selection[0].clone();
        run(&mut e,json!({"op":"add_asset","name":"image","kind":"image","path":"source.png"})).unwrap();
        let a=e.project.assets[0].id.clone();
        run(&mut e,json!({"op":"place","asset":a,"parent":child,"lane":"lane-1","start":1600,"duration":1000})).unwrap();
        let rev=e.revision;run(&mut e,json!({"op":"set_lane_loop","id":"lane-1","enabled":true,"expected_revision":rev})).unwrap();
        let rev=e.revision;run(&mut e,json!({"op":"capture_folder_asset","id":root,"name":"Reusable","expected_revision":rev})).unwrap();
        (e,root)
    }
    #[test] fn dropped_folder_uses_target_lane_and_preserves_child_lanes(){
        let (mut e,root)=setup();let id=e.project.folder_assets[0].id.clone();
        run(&mut e,json!({"op":"add_lane","name":"Drop target"})).unwrap();let target=e.project.lanes.last().unwrap().id.clone();
        let rev=e.revision;let before=e.project.clone();
        assert!(run(&mut e,json!({"op":"place_folder_asset","id":id,"parent":null,"lane":"missing","tick":10000,"expected_revision":rev})).is_err());assert_eq!(e.project,before);
        run(&mut e,json!({"op":"place_folder_asset","id":id,"parent":null,"lane":target,"tick":10000,"expected_revision":rev})).unwrap();
        let placed=e.project.node(&e.selection[0]).unwrap();assert_eq!(placed.lane,target);assert_eq!(placed.start,10000);
        let child=e.project.nodes.iter().find(|n|n.parent.as_deref()==Some(placed.id.as_str())).unwrap();assert_eq!(child.lane,"lane-1");assert_eq!(child.start,10500);
        let rev=e.revision;run(&mut e,json!({"op":"duplicate_folder","id":root,"parent":null,"lane":target,"tick":20000,"expected_revision":rev})).unwrap();
        let placed=e.project.node(&e.selection[0]).unwrap();assert_eq!(placed.lane,target);assert_eq!(placed.start,20000);
        let child=e.project.nodes.iter().find(|n|n.parent.as_deref()==Some(placed.id.as_str())).unwrap();assert_eq!(child.lane,"lane-1");assert_eq!(child.start,20500);
    }
    #[test] fn snapshot_survives_original_delete_save_load_and_undo(){
        let (mut e,root)=setup();let template=e.project.folder_assets[0].clone();let id=template.id.clone();
        run(&mut e,json!({"op":"delete","ids":[root]})).unwrap();assert!(e.project.nodes.is_empty());
        let saved=serde_json::to_value(&e.project).unwrap();run(&mut e,json!({"op":"load","project":saved})).unwrap();
        assert_eq!(e.project.folder_assets[0],template);
        let rev=e.revision;run(&mut e,json!({"op":"set_lane_loop","id":"lane-1","enabled":false,"expected_revision":rev})).unwrap();
        let old=e.project.clone();let rev=e.revision;run(&mut e,json!({"op":"place_folder_asset","id":id,"parent":null,"tick":3000,"expected_revision":rev})).unwrap();
        let new_root=e.project.node(&e.selection[0]).unwrap();assert_eq!(new_root.start,3000);assert_eq!(new_root.folder_kind.as_deref(),Some("scene"));
        let leaf=e.project.nodes.iter().find(|n|n.asset.is_some()).unwrap();assert_eq!(leaf.start,3600);assert_ne!(leaf.asset,template.nodes.iter().find(|n|n.asset.is_some()).unwrap().asset);
        assert!(e.project.lanes.iter().find(|l|l.id==leaf.lane).unwrap().loop_enabled);
        assert_eq!(e.project.folder_assets[0],template);
        let rev=e.revision;run(&mut e,json!({"op":"delete_folder_asset","id":id,"expected_revision":rev})).unwrap();assert!(e.project.folder_assets.is_empty());assert_eq!(e.project.nodes.len(),3);
        run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.folder_assets[0],template);
        run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,old.nodes);assert_eq!(e.project.lanes,old.lanes);assert_eq!(e.project.assets,old.assets);
        run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project.nodes.len(),3);
    }
    #[test] fn rename_is_metadata_only_revision_checked_and_undoable(){
        let (mut e,_)=setup();let before=e.project.clone();let id=before.folder_assets[0].id.clone();let rev=e.revision;
        for (name,r) in [("  ".to_owned(),rev),("x".repeat(513),rev),("valid".to_owned(),rev-1)] {
            assert!(run(&mut e,json!({"op":"rename_folder_asset","id":id,"name":name,"expected_revision":r})).is_err());
            assert_eq!(e.project,before);assert_eq!(e.revision,rev);
        }
        assert!(run(&mut e,json!({"op":"rename_folder_asset","id":"missing","name":"valid","expected_revision":rev})).is_err());assert_eq!(e.project,before);
        run(&mut e,json!({"op":"rename_folder_asset","id":id,"name":"  新しい素材  ","expected_revision":rev})).unwrap();
        let mut expected=before.clone();expected.folder_assets[0].name="新しい素材".into();assert_eq!(e.project,expected);
        let renamed=e.project.clone();run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
        run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,renamed);
        let saved=serde_json::to_value(&e.project).unwrap();run(&mut e,json!({"op":"load","project":saved})).unwrap();assert_eq!(e.project,renamed);
    }
    #[test] fn import_remaps_and_invalid_commands_are_atomic(){
        let (e,_)=setup();let mut template=e.project.folder_assets[0].clone();let mut dest=Engine::default();
        let rev=dest.revision;run(&mut dest,json!({"op":"import_folder_asset","asset":template,"expected_revision":rev})).unwrap();
        let id=dest.project.folder_assets[0].id.clone();let before=dest.project.clone();let rev=dest.revision;
        assert!(run(&mut dest,json!({"op":"place_folder_asset","id":id,"parent":null,"tick":MAX_TIME,"expected_revision":rev})).is_err());assert_eq!(dest.project,before);
        assert!(run(&mut dest,json!({"op":"place_folder_asset","id":id,"parent":null,"tick":0,"expected_revision":rev-1})).is_err());assert_eq!(dest.project,before);
        template.nodes[0].parent=Some(template.nodes[0].id.clone());
        assert!(run(&mut dest,json!({"op":"import_folder_asset","asset":template,"expected_revision":rev})).is_err());assert_eq!(dest.project,before);
        run(&mut dest,json!({"op":"place_folder_asset","id":id,"parent":null,"tick":0,"expected_revision":rev})).unwrap();assert_eq!(dest.project.nodes.len(),3);dest.project.validate().unwrap();
    }
}
