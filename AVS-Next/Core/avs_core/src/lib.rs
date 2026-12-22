mod timeline_marker843;
mod chapter_overlay916;
mod digest_export917;
mod transcript_highlights909;
mod transcript_extract910;
mod transcript_digest_captions912;
mod transcript_intro913;
mod preview_range848;
mod rigid_preview882;
pub mod subtitles436;
mod caption900;
mod filmcraft_caption_style944;
mod storyboard926;
pub mod edit_batch902;
mod subtitle_link439;
mod inner_silence908;
pub mod video_agent436;
mod strip_cache433;
mod resample;
pub mod lane_loop;
pub mod folder_asset;
mod media_source;
pub mod live_capture;
pub mod scene_pose;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::{HashMap, HashSet};
pub mod legacy;
pub mod docks;
pub mod audio;
pub mod preview;
mod placement_paint;
pub mod frame_sequence;
mod export_job;
mod puppet_export649;
pub mod puppet_raster651;
pub mod puppet_mesh653;
mod gpu_puppet653;
mod gpu_skin672;
mod gpu_deform_stream745;
pub mod inp2_bc7;
mod gpu_physics639;
mod gpu_physics742;
mod gpu_physics_state743;
mod gpu_path_physics740;
mod gpu_path_physics741;
mod avi;
mod video;
mod direct_video;
mod video_hardware;
mod video_seek;
mod vector;
mod mesh;
mod mesh_environment;
mod mesh_shader_graph;
mod raster;
mod photo_graphic930;
mod photo_effect;
pub mod photo_group;
pub mod photo_adjustment;
mod photo_psd;
mod photo_smart;
mod puppet;
mod movie;
mod mp4_pipe;
pub mod visual;
pub mod asset_actions;
pub mod daw_tempo;
pub mod daw_bus;
mod daw_freeze;
mod daw_chord_follow;
mod daw_stretch;
mod clip_pitch442;
pub mod daw_lane_fx;
pub mod daw_saved_fx;
pub mod daw_saved_instruments;
pub mod midi;
pub mod deck560;
mod deck_connector573;
mod deck_route578;
pub mod deck_motion566;
pub mod folder_pose;
pub mod wave;
mod clip_media430;
mod opus_audio;
const MAX_TIME: i64 = 3_600_000_000;
const MAX_ITEMS: usize = 4096;
type R<T> = Result<T, String>;
fn clip_speed_default()->f64{1.}
#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
pub struct Lane { pub id: String, pub name: String, pub gain: f32, pub muted: bool, #[serde(default)] pub pan: f32, #[serde(default)] pub solo: bool, #[serde(default)] pub loop_enabled: bool, pub locked: bool, #[serde(default)] pub legacy: Value }
#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
pub struct Asset { pub id: String, pub name: String, pub kind: String, pub path: String, #[serde(default)] pub legacy: Value }
// Semantic fields follow the legacy shared-assets names, not decoder metadata.
fn preserve_asset_label(old:&Value,mut next:Value)->Value {
    for key in ["Label","Description","Mood","Usage","Tags","Source","Labeled","LabelAuthor","GeneralPurpose","ReferenceProvenance","asset_actions","midi_voice_provider","midi_voice_model592","midi_daw_settings","midi_default_channel"] {
        if let Some(v)=old.get(key){if let Some(map)=next.as_object_mut(){map.insert(key.into(),v.clone());}}
    }
    if let (Some(rows),Some(notes))=(old.get("midi_expression600").and_then(Value::as_object),next.pointer("/midi_score/notes").and_then(Value::as_array)) {
        let keys:HashSet<String>=notes.iter().filter_map(|n|serde_json::from_value::<midi::Note>(n.clone()).ok()).map(|n|expression_key600(&n)).collect();
        let keep:serde_json::Map<String,Value>=rows.iter().filter(|(k,v)|keys.contains(*k)&&valid_expression600(v)).map(|(k,v)|(k.clone(),v.clone())).collect();
        if !keep.is_empty(){next["midi_expression600"]=Value::Object(keep);}
    }
    next
}
fn expression_key600(n:&midi::Note)->String{format!("{}:{}:{}:{}:{}",n.track,n.channel,n.start,n.length,n.pitch)}
// Map by the current edit command's note IDs before the MIDI encoder renumbers them.
fn migrate_expression600(a:&mut Asset,old:&[midi::Note],new:&[midi::Note]){
    let Some(rows)=a.legacy.get("midi_expression600").and_then(Value::as_object) else{return};
    let by_id:std::collections::HashMap<u32,&Value>=old.iter().filter_map(|n|rows.get(&expression_key600(n)).map(|v|(n.id,v))).collect();
    let moved:serde_json::Map<String,Value>=new.iter().filter_map(|n|by_id.get(&n.id).filter(|v|valid_expression600(v)).map(|v|(expression_key600(n),(**v).clone()))).collect();
    if moved.is_empty(){asset_meta(a).remove("midi_expression600");}else{asset_meta(a).insert("midi_expression600".into(),Value::Object(moved));}
}
fn valid_expression600(v:&Value)->bool{
    let Some(m)=v.as_object() else{return false};
    let bounded=|k:&str,lo:i64,hi:i64|m.get(k).and_then(Value::as_i64).is_some_and(|x|(lo..=hi).contains(&x));
    if m.len()!=6||!bounded("startCents",-200,200)||!bounded("endCents",-200,200)||!bounded("depthCents",0,100)||!bounded("periodMs",80,500)||!bounded("lengthPercent",0,100){return false;}
    let Some(points)=m.get("curve").and_then(Value::as_array) else{return false};
    if !(2..=64).contains(&points.len()){return false;}
    let mut previous=-1;
    for p in points{let Some(at)=p.get("at").and_then(Value::as_i64) else{return false};if p.as_object().map_or(0,|x|x.len())!=2||at<=previous||at>1000||!p.get("cents").and_then(Value::as_i64).is_some_and(|x|(-200..=200).contains(&x)){return false;}previous=at;}
    points[0]["at"]==json!(0)&&points[0]["cents"]==v["startCents"]&&points.last().unwrap()["at"]==json!(1000)&&points.last().unwrap()["cents"]==v["endCents"]
}
fn asset_meta(a:&mut Asset)->&mut serde_json::Map<String,Value>{
    if !a.legacy.is_object(){a.legacy=json!({});}a.legacy.as_object_mut().unwrap()
}
fn default_visible() -> bool { true }
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SpeechClip { pub name:String, pub path:String, pub provider:String, pub style_id:u32, pub text:String }
#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
pub struct Node { #[serde(default,skip_serializing_if="Vec::is_empty")] pub transform_keys: Vec<visual::TransformKey>, #[serde(default)] pub time_locked: bool, #[serde(default,skip_serializing_if="Option::is_none")] pub folder_kind: Option<String>, #[serde(default)] pub transform: visual::Transform, pub id: String, pub name: String, pub parent: Option<String>, pub lane: String, pub start: i64, pub duration: i64, pub source_in: i64, pub asset: Option<String>, pub locked: bool, #[serde(default = "default_visible")] pub visible: bool, #[serde(default)] pub legacy: Value }
impl Node { pub fn end(&self)->R<i64>{self.start.checked_add(self.duration).ok_or("time overflow".into())} pub fn folder(&self)->bool{self.asset.is_none()} }
#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
pub struct Project { #[serde(default,skip_serializing_if="Vec::is_empty")] pub daw_saved_instruments:Vec<daw_saved_instruments::Binding>, #[serde(default,skip_serializing_if="Vec::is_empty")] pub daw_saved_fx:Vec<daw_saved_fx::Insert>, #[serde(default)] pub daw_bus:daw_bus::Settings, #[serde(default="default_project_name")] pub name:String, #[serde(default="daw_tempo::defaults")] pub tempo_points: Vec<daw_tempo::Point>, pub schema: u32, pub tick_rate: i64, pub lanes: Vec<Lane>, pub assets: Vec<Asset>, pub nodes: Vec<Node>, pub next_id: u64, #[serde(default,skip_serializing_if="Vec::is_empty")] pub folder_assets: Vec<folder_asset::FolderAsset>, #[serde(default)] pub legacy: Value, #[serde(default)] pub read_only: bool }
fn default_project_name()->String{"新規プロジェクト".into()}
// Undo/redo retains the allocator high-water mark so a stale document
// reference can never resolve to a newly allocated asset or placement.
#[cfg(test)]
fn assert_restored_project(actual:&Project,prior:&Project){
    assert!(actual.next_id>=prior.next_id,"history lowered the allocator high-water mark");
    let mut expected=prior.clone();
    expected.next_id=actual.next_id;
    assert_eq!(actual,&expected);
}
impl Default for Project {fn default()->Self{Self{daw_saved_instruments:vec![],daw_saved_fx:vec![],daw_bus:daw_bus::Settings::default(),name:default_project_name(),tempo_points:daw_tempo::defaults(),schema:1,tick_rate:1000,lanes:vec![Lane{id:"lane-1".into(),name:"レイヤー 1".into(),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null}],assets:vec![],nodes:vec![],next_id:2,folder_assets:vec![],legacy:Value::Null,read_only:false}}}
fn require(ok:bool,msg:&str)->R<()> {if ok {Ok(())} else {Err(msg.into())}}
fn valid_name(s:&str)->bool{!s.trim().is_empty() && s.len()<=512}
impl Project {
    pub fn validate(&self)->R<()> {
        require(valid_name(&self.name),"invalid project name")?;
        require(self.schema==1 && (1..=1_000_000).contains(&self.tick_rate),"project schema / tick_rate")?;
        require(!self.lanes.is_empty() && self.lanes.len()<=256 && self.assets.len()<=MAX_ITEMS && self.nodes.len()<=MAX_ITEMS,"project size")?;
        preview_range848::read(self)?;
        let marker_rows843=timeline_marker843::read(self)?;
        require(daw_tempo::valid(&self.tempo_points),"invalid tempo map")?;self.daw_bus.validate(self)?;daw_saved_fx::validate(self,&self.daw_saved_fx)?;daw_saved_instruments::validate(&self.daw_saved_instruments)?;
        let mut ids=HashSet::new();
        for marker in &marker_rows843{require(ids.insert(marker.id.as_str()),"duplicate marker ID")?;}
        for l in &self.lanes { require(valid_name(&l.id)&&ids.insert(l.id.as_str())&&valid_name(&l.name)&&l.gain.is_finite()&&(0.0..=4.0).contains(&l.gain)&&(-1.0..=1.0).contains(&l.pan),"invalid lane")?; daw_lane_fx::read(l)?; }
        for a in &self.assets {photo_adjustment::validate_asset(a)?;photo_effect::validate(a)?;photo_graphic930::validate(a)?;photo_smart::validate(a)?;if live_capture::is_live(&a.path){require(a.kind=="image"&&matches!(a.legacy.get("live_capture_v1").and_then(Value::as_str),Some("display"|"web"|"puppet607"))&&a.path.strip_prefix(live_capture::PREFIX).is_some_and(live_capture::valid_id),"invalid live capture asset")?;}daw_freeze::binding(a)?;if let Some(v)=a.legacy.get("midi_daw_settings"){require(a.kind=="midi"&&serde_json::from_value::<midi::DawSettings>(v.clone()).is_ok_and(|s|s.valid()),"invalid MIDI DAW settings")?;}require(valid_name(&a.id)&&ids.insert(a.id.as_str())&&valid_name(&a.name)&&valid_name(&a.kind)&&photo_adjustment::source_length_valid(&a.path),"invalid asset")?;if let Some(v)=a.legacy.get("asset_actions"){require(serde_json::from_value::<asset_actions::Library>(v.clone()).map_or(false,|l|l.valid()),"invalid asset action library")?;}}
        require(self.nodes.iter().map(|n|n.transform_keys.len()).sum::<usize>()<=65536,"project transform key limit")?;
        let map:HashMap<_,_>=self.nodes.iter().map(|n|(n.id.as_str(),n)).collect();
        for n in &self.nodes {
            require(valid_name(&n.id)&&ids.insert(n.id.as_str())&&valid_name(&n.name)&&(n.start>=0||n.parent.is_some()&&n.start>=-MAX_TIME)&&n.duration>0&&n.duration<=MAX_TIME&&n.end()?<=MAX_TIME&&n.source_in>=0,"invalid node/time/id")?;
            require(self.lanes.iter().any(|l|l.id==n.lane),"missing lane")?;
            require(n.transform.valid(),"invalid transform")?;daw_chord_follow::validate(n)?;placement_paint::validate(self,n)?;clip_media430::validate(n)?;
            scene_pose::validate(self,n)?; scene_pose::validate_render(n)?; scene_pose::validate_cursor(n)?; scene_pose::validate_composite(n)?; photo_group::validate(n)?; deck_motion566::validate(n)?; photo_adjustment::validate_node(self,n)?;
            if let Some(v)=n.legacy.get(puppet::ANIMATION648){require(v.as_str().is_some_and(puppet::valid_animation648)&&n.asset.as_ref().is_some_and(|id|self.assets.iter().any(|a|&a.id==id&&a.kind=="puppet")),"invalid puppet placement animation")?;}
            if n.folder(){require(folder_pose::Pose::valid_local(n.transform),"invalid folder pose")?;}
            require(visual::valid_keys(&n.transform_keys)&&(!n.folder()||n.transform_keys.is_empty()),"invalid transform keys")?;
            require(!n.time_locked||n.folder(),"time lock requires folder")?;
            require(n.folder_kind.as_deref().map_or(true,|k|n.folder()&&matches!(k,"image"|"scene")),"invalid folder kind")?;
            if let Some(a)=&n.asset {require(self.assets.iter().any(|x|&x.id==a),"missing asset")?;}
            let mut cur=n; let mut seen=HashSet::from([n.id.as_str()]);
            let mut isolated=photo_group::enabled(n) as usize;
            let mut pose=n.folder().then(||folder_pose::Pose::from_transform(n.transform));
            while let Some(parent)=cur.parent.as_deref(){let p=*map.get(parent).ok_or("missing parent")?;require(p.folder()&&seen.insert(parent)&&seen.len()<=32,"cycle / non-folder parent / nesting limit")?; if let Some(child)=pose{pose=Some(folder_pose::Pose::from_transform(p.transform).compose(child));}if isolated>0{require(!scene_pose::composite(p),"scene camera cannot consume an isolated subgroup")?;}isolated+=photo_group::enabled(p) as usize;cur=p;}
            require(isolated<=photo_group::MAX_DEPTH,"isolated group nesting limit")?;
            if let Some(pose)=pose{require(pose.valid_world(),"folder world pose outside limits")?;}
        }
        photo_clip::validate(self)?; scene_pose::validate_links(self)?; folder_asset::validate_library(self)?; Ok(())
    }
    fn id(&mut self,prefix:&str)->R<String>{loop{let id=format!("{}-{}",prefix,self.next_id);self.next_id=self.next_id.checked_add(1).ok_or("id overflow")?;if !self.lanes.iter().any(|l|l.id==id)&&!self.assets.iter().any(|a|a.id==id)&&!self.nodes.iter().any(|n|n.id==id)&&!self.folder_assets.iter().any(|a|a.id==id){return Ok(id)}}}
    fn node(&self,id:&str)->R<&Node>{self.nodes.iter().find(|n|n.id==id).ok_or("node not found".into())}
    fn descendants(&self,id:&str)->HashSet<String>{let mut result=HashSet::from([id.to_owned()]);loop{let size=result.len();for n in &self.nodes{if n.parent.as_ref().is_some_and(|p|result.contains(p)){result.insert(n.id.clone());}}if result.len()==size{return result;}}}
    fn editable(&self,id:&str)->R<()> {let mut n=self.node(id)?;loop{require(!n.locked&&!self.lanes.iter().any(|l|l.id==n.lane&&l.locked),"locked node or lane")?;match &n.parent{Some(p)=>n=self.node(p)?,None=>return Ok(())}}}
    // Time lock is not a general edit lock: children may move within a fixed parent.
    fn time_movable(&self,id:&str)->R<()> {require(!self.node(id)?.time_locked,"folder time locked")}
    fn expand_move_parents(&mut self,id:&str,expanded:&mut HashSet<String>)->R<()> {
        let mut child=id.to_owned();
        while let Some(parent)=self.node(&child)?.parent.clone(){
            let n=self.node(&child)?;let f=self.node(&parent)?;
            let start=f.start.min(n.start);let end=f.end()?.max(n.end()?);
            if start!=f.start||end!=f.end()?{
                self.time_movable(&parent)?;self.editable(&parent)?;
                require((start>=0||f.parent.is_some()&&start>=-MAX_TIME)&&end<=MAX_TIME&&end-start<=MAX_TIME,"expanded folder outside timeline")?;
                let f=self.nodes.iter_mut().find(|n|n.id==parent).unwrap();f.start=start;f.duration=end-start;
                expanded.insert(parent.clone());
            }
            child=parent;
        }Ok(())
    }
    // Validate expansion before committing the cloned project. Existing non-expanding
    // edits retain their original overlap semantics.
    fn validate_expanded_roots(&self,expanded:&HashSet<String>)->R<()> {
        for id in expanded{let f=self.node(id)?;if f.parent.is_none(){
            let end=f.end()?;
            for other in &self.nodes{if other.id!=f.id&&other.parent.is_none()&&other.lane==f.lane{
                require(!(other.start<end&&f.start<other.end()?),"expanded folder overlaps another root placement")?;
            }}
        }}Ok(())
    }
    // Keep a full-length MIDI placement synchronized with its immutable score revision.
    // Preserve explicit placement bounds when a MIDI score is edited.
    fn resize_midi_score(&mut self,id:&str,old_duration:i64,new_duration:i64)->R<()> {
        if old_duration==new_duration{return Ok(())}
        let n=self.node(id)?.clone();
        // Explicit clip bounds are independent of the score. Only automatically
        // sized placements follow score length changes; padded/trimmed clips keep their bounds.
        if n.source_in!=0||n.duration!=old_duration{
            require(self.assets.iter().any(|a|Some(&a.id)==n.asset.as_ref()&&a.kind=="midi"),"trimmed audio duration change is unsupported")?;return Ok(())
        }
        let end=n.start.checked_add(new_duration).ok_or("MIDI duration overflow")?;
        require(end<=MAX_TIME,"MIDI duration outside timeline")?;
        if new_duration>old_duration{require(!self.nodes.iter().any(|v|v.id!=n.id&&v.parent==n.parent&&v.lane==n.lane&&v.start<end&&n.start<v.end().unwrap_or(MAX_TIME)),"MIDI extension overlaps another clip")?;}
        self.placement_range(&n.parent,&n.lane,n.start,new_duration)?;
        self.nodes.iter_mut().find(|v|v.id==id).unwrap().duration=new_duration;
        Ok(())
    }
    // Port of Avalonia TimelineEditPlanner.Retain: half-open interval subtraction.
    fn overwrite_placements(&mut self, active:&HashSet<String>)->R<()> {
        let masks:Vec<Node>=self.nodes.iter().filter(|n|active.contains(&n.id)).cloned().collect();
        let originals=self.nodes.clone();
        for old in originals {
            if active.contains(&old.id)||self.node(&old.id).is_err(){continue;}
            let mut spans:Vec<(i64,i64)>=masks.iter().filter(|n|n.parent==old.parent&&n.lane==old.lane).map(|n|Ok((n.start,n.end()?))).collect::<R<_>>()?;
            spans.sort_unstable();let end=old.end()?;let mut cursor=old.start;let mut pieces=vec![];
            for (a,b) in spans {if b<=cursor||a>=end{continue;}if a>cursor{pieces.push((cursor,a));}cursor=end.min(cursor.max(b));}
            if cursor<end{pieces.push((cursor,end));}
            if pieces==[(old.start,end)]{continue;}
            let subtree=self.descendants(&old.id);
            for id in &subtree{self.editable(id)?;self.time_movable(id)?;}
            require(!subtree.iter().any(|id|active.contains(id)),"overwrite intersects selected subtree")?;
            if pieces.is_empty(){self.nodes.retain(|n|!subtree.contains(&n.id));continue;}
            let template:Vec<_>=self.nodes.iter().filter(|n|subtree.contains(&n.id)).cloned().collect();
            for (index,(a,b)) in pieces.into_iter().enumerate(){
                if index==0{let n=self.nodes.iter_mut().find(|n|n.id==old.id).unwrap();n.start=a;n.duration=b-a;if !n.folder(){clip_media430::segment(n,&old,a,b)?;}continue;}
                require(self.nodes.len()+template.len()<=MAX_ITEMS,"overwrite project size")?;
                let mut remap=HashMap::new();for n in &template{remap.insert(n.id.clone(),self.id(if n.folder(){"folder"}else{"placement"})?);}
                for mut n in template.iter().cloned(){let root=n.id==old.id;n.id=remap[&n.id].clone();if scene_pose::parent(&n).is_some_and(|id|remap.contains_key(id)){scene_pose::remap_parent(&mut n,&remap);}deck_connector573::remap(&mut n,&remap);
                    if root{n.start=a;n.duration=b-a;if !n.folder(){clip_media430::segment(&mut n,&old,a,b)?;}}
                    else{n.parent=n.parent.as_ref().and_then(|id|remap.get(id)).cloned();}
                    self.nodes.push(n);
                }
            }
        }Ok(())
    }
    // Scale the complete nested placement geometry once from the old root to the requested root.
    // Source offsets remain unchanged (this is not audio/video speed conversion).
    fn scale_folder(&mut self,id:&str,start:Option<i64>,duration:i64)->R<()> {
        let root=self.node(id)?.clone();require(root.folder()&&duration>0&&duration<=MAX_TIME,"invalid folder scale")?;
        let start=start.unwrap_or(root.start);
        require((start>=0||root.parent.is_some()&&start>=-MAX_TIME)&&start.checked_add(duration).is_some_and(|end|end<=MAX_TIME),"folder scale outside timeline")?;
        let ids=self.descendants(id);for child in &ids{self.editable(child)?;self.time_movable(child)?;}
        let map=|tick:i64|->R<i64>{let value=start as i128+((tick as i128-root.start as i128)*duration as i128).div_euclid(root.duration as i128);i64::try_from(value).map_err(|_|"folder scale overflow".into())};
        for n in &mut self.nodes{if ids.contains(&n.id){let start=map(n.start)?;let end=map(n.end()?)?;require(end>start,"folder scale below one tick")?;n.start=start;n.duration=end-start;}}
        let mut expanded=HashSet::new();self.expand_move_parents(id,&mut expanded)?;
        let mut active=ids;active.extend(expanded);self.overwrite_placements(&active)?;Ok(())
    }
    fn auto_lane(&mut self,parent:&Option<String>,start:i64,duration:i64)->R<String>{
        let end=start.checked_add(duration).ok_or("placement overflow")?;require(start>=0&&duration>0&&end<=MAX_TIME,"placement outside timeline")?;
        if let Some(l)=self.lanes.iter().find(|l|!l.locked&&!self.nodes.iter().any(|n|&n.parent==parent&&n.lane==l.id&&n.start<end&&n.end().unwrap_or(MAX_TIME)>start)){return Ok(l.id.clone())}
        require(self.lanes.len()<256,"lane limit")?;let id=self.id("lane")?;let name=format!("レイヤー {}",self.lanes.len()+1);
        self.lanes.insert(0,Lane{id:id.clone(),name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});Ok(id)
    }
    fn placement_range(&mut self,parent:&Option<String>,lane:&str,start:i64,duration:i64)->R<()> {
        require(self.lanes.iter().any(|l|l.id==lane&&!l.locked),"missing/locked lane")?;
        let end=start.checked_add(duration).ok_or("placement time overflow")?;
        require(start>=0&&duration>0&&end<=MAX_TIME,"placement outside timeline")?;
        if let Some(id)=parent{
            self.editable(id)?;let f=self.node(id)?;require(f.folder(),"parent must be a folder")?;
            let new_start=f.start.min(start);let new_end=f.end()?.max(end);
            if new_start!=f.start||new_end!=f.end()?{
                self.time_movable(id)?;
                let f=self.nodes.iter_mut().find(|n|&n.id==id).unwrap();f.start=new_start;f.duration=new_end-new_start;
                let mut expanded=HashSet::from([id.clone()]);self.expand_move_parents(id,&mut expanded)?;
                self.validate_expanded_roots(&expanded)?;
            }
        }Ok(())
    }
    fn range(&self,parent:&Option<String>,lane:&str,start:i64,duration:i64)->R<()> {require(self.lanes.iter().any(|l|l.id==lane&&!l.locked),"missing/locked lane")?;if let Some(p)=parent{self.editable(p)?;let f=self.node(p)?;require(f.folder()&&start>=f.start&&start.checked_add(duration).is_some_and(|e|e<=f.end().unwrap_or(-1)),"outside folder")?;}Ok(())}
}
#[derive(Debug,Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MeshPlacementEdit{pub id:String,pub path:String}
fn replace_mesh_placement(p:&mut Project,id:String,path:String)->R<()>{
p.editable(&id)?;
                        let old_id=p.node(&id)?.asset.clone().ok_or("missing mesh placement")?;
                        let mut a=p.assets.iter().find(|a|a.id==old_id).ok_or("missing mesh asset")?.clone();
                        require(a.kind=="model3d"&&mesh::is_native(&a.path)&&mesh::is_native(&path)&&a.path!=path,"requires a new native mesh file")?;
                        let shared=p.nodes.iter().filter(|n|n.asset.as_deref()==Some(old_id.as_str())).count()>1||a.legacy.get("GeneralPurpose").and_then(Value::as_bool)==Some(true);
                        // Folder presets may also reference this asset; preserve their source.
                        let preset=p.folder_assets.iter().any(|f|f.assets.iter().any(|a|a.id==old_id));
                        a.legacy=preserve_asset_label(&a.legacy,mesh::metadata(&path)?);a.path=path;
                        if shared||preset{a.id=p.id("asset")?;p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(a.id.clone());p.assets.push(a);}else{*p.assets.iter_mut().find(|x|x.id==old_id).unwrap()=a;}
    Ok(())
}
#[derive(Deserialize, Debug)]
#[serde(tag="op",rename_all="snake_case")]
pub enum Command {
    State, New, RenameProject{name:String,expected_revision:u64}, Load{project:Project}, ImportLegacy{bundle:Value}, Select{ids:Vec<String>}, SelectPreview{ids:Vec<String>,expected_revision:u64}, Seek{tick:i64}, SeekPreview{tick:i64,expected_revision:u64}, CompositeAt{tick:i64}, DeckStaticAt566{tick:i64}, Undo, Redo, CopySelection, CutSelection, PasteSelection{parent:Option<String>,tick:i64,expected_revision:u64},
    ImportDeck560{name:String,start:i64,slides:Vec<deck560::Slide>,expected_revision:u64,expected_tick:i64},
    AppendDeckSlide560{deck:String,slide:deck560::Slide,expected_revision:u64},
    AddDeckObject560{slide:String,element:deck560::Element,expected_revision:u64},
    UpdateDeckObject560{id:String,path:String,recipe:Value,expected_revision:u64},
    EditDeckBatch561{slide:String,steps:Vec<deck560::SlideStep561>,expected_revision:u64,expected_tick:i64},
    FitDeck568{deck:String,duration:i64,expected_revision:u64,expected_tick:i64},
    EditDeckMany567{deck:String,batches:Vec<deck560::SlideBatch567>,expected_revision:u64,expected_tick:i64},
    ImportDeckNarrated567{name:String,start:i64,slides:Vec<deck560::Slide>,narrations:Vec<Option<deck560::Narration567>>,#[serde(default)] fit_duration570:Option<i64>,expected_revision:u64,expected_tick:i64},
    SetDeckMaster563{deck:String,master:deck560::Master563,updates:Vec<deck560::ThemeUpdate563>,expected_revision:u64},
    MoveDeckSlide562{id:String,index:usize,expected_revision:u64},
    DuplicateDeckSlide562{id:String,expected_revision:u64},
    SetDeckPush566{id:String,push:Option<deck_motion566::Push>,expected_revision:u64},
    AnimateDeckObject566{id:String,animation:deck_motion566::Animation,ticks:i64,expected_revision:u64},
    AnimateDeckSequence571{id:String,effects:Vec<deck_motion566::TimedAnimation571>,expected_revision:u64},
    MorphDeck566{id:String,ticks:i64,expected_revision:u64},
    SetDeckConnector573{id:String,from:Option<String>,to:Option<String>,expected_revision:u64},
    SetDeckSection565{id:String,section:Option<String>,expected_revision:u64},
    SetDeckNotes560{id:String,notes:String,expected_revision:u64},
    SetDeckDuration560{id:String,duration:i64,expected_revision:u64},
    SyncJizura835{folder:Option<String>,cuts:Vec<subtitles436::MvCut833>,sound_asset:Option<String>,config:Value,expected_revision:u64,movie:Option<subtitles436::Movie838>},
    PublishJizura833{cuts:Vec<subtitles436::MvCut833>,sound_asset:Option<String>,expected_revision:u64},
    PublishJizura831{rows:Vec<subtitles436::ManualCue831>,expected_revision:u64},
    PreviewTranscriptHighlightIntro913{id:String,cue_ids:Vec<String>,#[serde(default)] caption_style:Option<String>,narration:transcript_intro913::Narration913,expected_revision:u64,expected_tick:i64},
    ApplyTranscriptHighlightIntro913{id:String,cue_ids:Vec<String>,narration:transcript_intro913::Narration913,expected_plan:transcript_intro913::Receipt913,paths:Vec<String>,expected_revision:u64,expected_tick:i64,#[serde(default)] chapter_titles:Vec<timeline_marker843::ChapterTitle915>,#[serde(default)] chapter_overlays:Vec<chapter_overlay916::ChapterOverlay916>},
    PreviewTranscriptHighlightCaptionBatch912{id:String,cue_ids:Vec<String>,style:String,expected_revision:u64,expected_tick:i64},
    ApplyTranscriptHighlightCaptionBatch912{id:String,cue_ids:Vec<String>,expected_plan:transcript_digest_captions912::DigestCaptionReceipt912,paths:Vec<String>,expected_revision:u64,expected_tick:i64,#[serde(default)] chapter_titles:Vec<timeline_marker843::ChapterTitle915>,#[serde(default)] chapter_overlays:Vec<chapter_overlay916::ChapterOverlay916>},
    PreviewTranscriptHighlightBatch911{id:String,cue_ids:Vec<String>,expected_revision:u64,expected_tick:i64},
    ApplyTranscriptHighlightBatch911{id:String,cue_ids:Vec<String>,expected_plan:transcript_extract910::BatchReceipt911,expected_revision:u64,expected_tick:i64,#[serde(default)] chapter_titles:Vec<timeline_marker843::ChapterTitle915>,#[serde(default)] chapter_overlays:Vec<chapter_overlay916::ChapterOverlay916>},
    PreviewTranscriptHighlightExtract910{id:String,cue_id:String,expected_revision:u64,expected_tick:i64},
    ApplyTranscriptHighlightExtract910{id:String,cue_id:String,expected_plan:transcript_extract910::Receipt910,expected_revision:u64,expected_tick:i64},
    PlanDigestExport917{id:String,expected_revision:u64,expected_tick:i64},
    PrepareDigestExport918{id:String,expected_revision:u64,expected_tick:i64},
    PrepareDigestSidecars919{id:String,expected_revision:u64,expected_tick:i64},
    PlanMultiDigestCues920{ids:Vec<String>,expected_revision:u64,expected_tick:i64},
    PreviewMultiDigestCaptions921{items:Vec<transcript_extract910::Item920>,style:String,expected_revision:u64,expected_tick:i64},
    PreviewMultiDigestChapters922{items:Vec<transcript_extract910::Item920>,chapter_titles:Vec<transcript_digest_captions912::MultiTitle922>,#[serde(default)] style:Option<String>,expected_revision:u64,expected_tick:i64},
    ApplyMultiDigestChapters922{items:Vec<transcript_extract910::Item920>,chapter_titles:Vec<transcript_digest_captions912::MultiTitle922>,expected_plan:transcript_digest_captions912::Receipt922,paths:Vec<String>,expected_revision:u64,expected_tick:i64},
    ApplyMultiDigestCaptions921{items:Vec<transcript_extract910::Item920>,expected_plan:transcript_digest_captions912::Receipt921,paths:Vec<String>,expected_revision:u64,expected_tick:i64},
    PreviewMultiDigest920{items:Vec<transcript_extract910::Item920>,expected_revision:u64,expected_tick:i64},
    ApplyMultiDigest920{items:Vec<transcript_extract910::Item920>,expected_plan:transcript_extract910::Receipt920,expected_revision:u64,expected_tick:i64},
    PlanTranscriptHighlights909{id:String,expected_revision:u64,expected_tick:i64},
    ApplyTranscriptHighlightMarker909{id:String,cue_id:String,name:String,expected_revision:u64,expected_tick:i64},
    PlanSubtitles436{id:String,expected_revision:u64},
    PublishSubtitles436{id:String,paths:Vec<String>,expected_revision:u64,#[serde(default)] offset:Option<usize>},
    PublishTranscriptSelection904{id:String,offset:usize,count:usize,paths:Vec<String>,style:String,expected_revision:u64,expected_tick:i64},
    ApplyInnerSilence907{id:String,ranges:Vec<wave::InnerSilenceRange907>,expected_ranges:Vec<wave::InnerSilenceRange907>,expected_revision:u64,expected_tick:i64},
    PlanInnerSilence908{id:String,expected_revision:u64,expected_tick:i64},
    ApplyInnerSilence908{id:String,ranges:Vec<wave::InnerSilenceRange907>,expected_ranges:Vec<wave::InnerSilenceRange907>,expected_revision:u64,expected_tick:i64},
    PlanInnerSilence906{id:String,expected_revision:u64,expected_tick:i64},
    ApplyInnerSilence906{id:String,start:i64,duration:i64,expected_revision:u64,expected_tick:i64},
    PlanEdgeSilence905{id:String,expected_revision:u64,expected_tick:i64},
    ApplyEdgeSilence905{id:String,head:i64,tail:i64,expected_revision:u64,expected_tick:i64},
    ApplyVideoAgent436{steps:Vec<video_agent436::AgentStep436>,expected_revision:u64,expected_tick:i64},
    PreviewVideoAgent437{steps:Vec<video_agent436::AgentStep436>,expected_revision:u64,expected_tick:i64},
    ReviewVideoAgent446{steps:Vec<video_agent436::AgentStep436>,expected_revision:u64,expected_tick:i64},
    EditSubtitle437{id:String,text:String,path:String,expected_revision:u64},
    PublishStoryboard926{name:String,scenes:Vec<storyboard926::StoryScene926>,audio:Option<String>,expected_revision:u64,expected_tick:i64},
    MergeCaptions942{ids:Vec<String>,text:String,path:String,style:String,expected_revision:u64},
    RetimeCaption942{id:String,start:i64,duration:i64,expected_revision:u64},
    ImportCaptions942{cues:Vec<caption900::CaptionImport942>,style:String,expected_revision:u64},
    PublishCaption900{text:String,path:String,start:i64,duration:i64,style:String,expected_revision:u64,expected_tick:i64},
    ApplyEditBatch902{steps:Vec<video_agent436::AgentStep436>,caption:Option<edit_batch902::CaptionBatch902>,
        speech:Option<edit_batch902::SpeechBatch902>,expected_revision:u64,expected_tick:i64},
    EditCaption900{id:String,text:String,path:String,style:String,expected_revision:u64,expected_tick:i64},
    SetClipMedia{id:String,#[serde(default)] fade_in:Option<i64>,#[serde(default)] fade_out:Option<i64>,#[serde(default)] display:Option<String>,#[serde(default)] speed_start:Option<f64>,#[serde(default)] speed_end:Option<f64>,#[serde(default)] preserve_pitch:Option<bool>,expected_revision:u64},
    SeparateVideoAudio{id:String,expected_revision:u64},
    VisionFrames458{path:String},
    VisionFrames462{path:String,start_us:u64,end_us:u64},
    InspectClipStrip{path:String,kind:String,source_in:i64,duration:i64,rate:i64,thumbs:usize,bins:usize,#[serde(default)] thumb_from:usize,#[serde(default)] thumb_limit:Option<usize>,#[serde(default="clip_speed_default")] speed_start:f64,#[serde(default="clip_speed_default")] speed_end:f64,#[serde(default)] cache_dir:Option<String>},
    AddLane{name:String}, InsertLane{anchor:String,above:bool,expected_revision:u64}, SetLaneLock{id:String,locked:bool,expected_revision:u64}, RemoveLaneContents{id:String,expected_revision:u64}, RenameLane{id:String,name:String}, DeleteLane{id:String}, SetMix{id:String,gain:f32,muted:bool}, SetLaneBalance{id:String,pan:f32,solo:bool}, SetLaneLoop{id:String,enabled:bool,expected_revision:u64},
    SetDawSavedInstruments{entries:Vec<daw_saved_instruments::Binding>,expected_revision:u64},
    SetDawSavedFx{entries:Vec<daw_saved_fx::Insert>,expected_revision:u64},
    SetDawLaneFx{id:String,settings:daw_lane_fx::Settings,expected_revision:u64},
    SetDawBus{settings:daw_bus::Settings,expected_revision:u64}, SetDawLaneRoute{id:String,route:daw_bus::LaneRoute,expected_revision:u64},
    SetPreviewRange848{range:Option<preview_range848::Range>,expected_revision:u64},
    EditTimelineMarker843{edit:timeline_marker843::Edit,expected_revision:u64},
    SetTempoPoint{point:daw_tempo::Point,expected_revision:u64}, RemoveTempoPoint{tick:i64,expected_revision:u64},
    PublishTetoScore{name:String,path:String,parent:Option<String>,start:i64,expected_revision:u64,expected_tick:i64},
    PublishDawMidiRecording{name:String,path:String,start:i64,expected_revision:u64,#[serde(default)] expected_tick:Option<i64>},
    PublishDawRecording{name:String,path:String,start:i64,expected_revision:u64,#[serde(default)] expected_tick:Option<i64>},
    AddMediaSource{name:String,path:String,start:i64,loop_enabled:bool,expected_revision:u64,#[serde(default)] original_path:Option<String>},
    AddCaptureSource{name:String,source_id:String,start:i64,expected_revision:u64},
    AddWebSource{name:String,source_id:String,start:i64,expected_revision:u64},
    AddPuppetLiveSource607{name:String,source_id:String,model_asset:String,start:i64,expected_revision:u64},
    AddPoolMediaSource{asset:String,start:i64,expected_revision:u64,expected_tick:i64},
    ReorderLane{id:String,delta:i32,expected_revision:u64},
    AddFolder{name:String,parent:Option<String>,lane:String,start:i64,duration:i64,#[serde(default)] folder_kind:Option<String>},
    SetFolderTimeLock{id:String,locked:bool,expected_revision:u64},
    SetFolderKind{id:String,folder_kind:Option<String>,expected_revision:u64},
    CreatePuppetPlacement606{name:String,path:String,parent:String,start:i64,duration:i64,expected_revision:u64,expected_tick:i64},
    ImportPuppetPsd617{name:String,source:String,path:String,parent:String,start:i64,duration:i64,expected_revision:u64,expected_tick:i64},
    CreateMeshPlacement{name:String,path:String,parent:Option<String>,start:i64,duration:i64,expected_revision:u64,expected_tick:i64},
    CreateVectorPlacement{name:String,path:Option<String>,parent:Option<String>,start:i64,duration:i64,expected_revision:u64,expected_tick:i64},
    CreateMidiPlacement{name:String,path:String,parent:Option<String>,start:i64,bpm:f64,#[serde(default)] new_lane_bottom:bool,#[serde(default)] program:Option<(u8,u8)>,#[serde(default)] lane:Option<String>,#[serde(default)] voice:Option<String>,#[serde(default)] chords:Option<Vec<Option<midi::Chord>>>,expected_revision:u64,expected_tick:i64},
    InspectDawSoundFont{path:String},
    AuditionDawNote{settings:midi::DawSettings,pitch:u8,channel:u8,program:u8},
    ReplaceDawStretch{id:String,path:String,source_sha256:String,output_frames:usize,expected_revision:u64},
    ReplaceDawPitch{id:String,path:String,source_sha256:String,expected_revision:u64},
    SetDawChordFollow{id:String,enabled:bool,expected_revision:u64},
    SetMidiPluginRender{id:String,path:Option<String>,source_sha256:Option<String>,label:Option<String>,expected_revision:u64},
    SetMidiDawSettings{id:String,settings:midi::DawSettings,expected_revision:u64},
    SetMidiVoice585{id:String,voice:String,expected_revision:u64},
    SetMidiVoiceModel592{id:String,model:Option<Value>,expected_revision:u64},
    SetMidiExpression600{id:String,note_id:u32,expression:Option<Value>,expected_revision:u64},
    EditMidiPlacement{id:String,path:String,notes:Vec<midi::Note>,#[serde(default)] program:Option<(u8,u8)>,expected_revision:u64},
    EditMidiAsset{id:String,path:String,notes:Vec<midi::Note>,#[serde(default)] program:Option<(u8,u8)>,expected_revision:u64},
    PublishSpeech{clips:Vec<SpeechClip>,parent:Option<String>,start:i64,gap_ms:u32,expected_revision:u64,expected_tick:i64},
    InspectPlayableMedia{path:String}, MuxMobileVideo{source:String,audio:Option<String>,path:String}, MuxDirectVideo{source:String,audio:Option<String>,original:String,path:String}, AddPlayableMedia{name:String,kind:String,path:String,original_path:String,expected_revision:u64}, RepairPlayableMedia{id:String,old_path:String,path:String,expected_revision:u64},
    AddAsset{name:String,kind:String,path:String}, Place{asset:String,parent:Option<String>,lane:String,start:i64,duration:i64,#[serde(default)] expected_revision:Option<u64>,#[serde(default)] overwrite:bool}, ScaleFolder{id:String,#[serde(default)] start:Option<i64>,duration:i64,expected_revision:u64}, PlaceAuto{asset:String,parent:Option<String>,start:i64,duration:i64,expected_revision:u64},
    AddReferenceImage{name:String,path:String,provenance:Value,expected_revision:u64},
    PrepareMediaAnalysis{source:String,kind:String,path:String},
    MeasureDeckNarration571{path:String,rate:i64},
    AddGeneratedMusic463{name:String,path:String,prompt_id:String,prompt:String,bpm:u16,bars:u8,program:u8,notes:Vec<[u64;4]>,#[serde(default)] parts464:Option<Vec<Vec<[u64;4]>>>,#[serde(default)] split465:bool,expected_revision:u64,#[serde(default)] lane:Option<String>,#[serde(default)] parent:Option<String>,#[serde(default)] start:Option<i64>},
    AddGeneratedVideo443{name:String,path:String,prompt_id:String,prompt:String,expected_revision:u64,#[serde(default)] lane:Option<String>,#[serde(default)] parent:Option<String>,#[serde(default)] start:Option<i64>},
    AddGeneratedAudio470{name:String,path:String,prompt_id:String,prompt:String,expected_revision:u64,#[serde(default)] lane:Option<String>,#[serde(default)] parent:Option<String>,#[serde(default)] start:Option<i64>},
    AddGeneratedImage{name:String,path:String,prompt_id:String,prompt:String,expected_revision:u64,#[serde(default)] lane:Option<String>,#[serde(default)] parent:Option<String>,#[serde(default)] start:Option<i64>},
    SetMediaAnalysis{id:String,path:String,analysis:Value,expected_revision:u64},
    SetVideoVision458{id:String,path:String,description:String,model:String,frames:Value,#[serde(default)] source_stamp462:Option<String>,expected_revision:u64},
    SetVisionDescription{id:String,path:String,description:String,model:String,expected_revision:u64},
    SetAssetActions{id:String,library:asset_actions::Library,expected_revision:u64},
    SetAssetLabel{id:String,label:String,description:String,mood:String,usage:String,tags:String,source:String,generic:bool,expected_revision:u64},
    RemovePoolAsset{id:String,expected_revision:u64},
    SetAssetGeneric{id:String,generic:bool,expected_revision:u64},
    ClearAssetLabel{id:String,expected_revision:u64},
    ReplaceVector{id:String,path:String,expected_revision:u64},
    ReplaceMesh{id:String,path:String,expected_revision:u64},
    ReplaceMeshPlacement{id:String,path:String,expected_revision:u64},
    ReplaceMeshPlacements{folder:String,edits:Vec<MeshPlacementEdit>,expected_revision:u64},
    ImportPhotoPsd{name:String,source:String,output:String,start:i64,duration:i64,expected_revision:u64},
    PhotoSmartEdit{id:String,action:String,#[serde(default)] path:Option<String>,expected_revision:u64},
    ExportPhotoSmart{id:String,path:String,expected_revision:u64},
    ExportPhotoPsd{folder:String,path:String,expected_revision:u64},
    ExportPhotoFlat929{folder:String,path:String,format:String,quality:u8,expected_revision:u64},
    CreatePhotoDocument{name:String,path:String,start:i64,duration:i64,expected_revision:u64},
    CropPhotoDocument{folder:String,rect:[u32;4],edits:Vec<photo_document_crop::Edit>,expected_revision:u64},
    SetPhotoLayerLock{id:String,locked:bool,expected_revision:u64},
    MergePhotoLayers{folder:String,ids:Vec<String>,visible_only:bool,path:String,expected_revision:u64},
    AddImageLayer{name:String,path:String,parent:String,lane:String,start:i64,duration:i64,#[serde(default)] gradient:Option<photo_effect::Recipe>,#[serde(default)] rendered_path:Option<String>,#[serde(default)] expected_revision:Option<u64>,#[serde(default)] graphic930:Option<photo_graphic930::Recipe>},
    AddCompositePaint{path:String,expected_revision:u64,expected_tick:i64,duration:i64},
    PaintPlacements{edits:Vec<placement_paint::Edit>,expected_revision:u64,expected_tick:i64,duration:i64},
    ReplacePuppetPlacement{id:String,path:String,expected_revision:u64,#[serde(default)] append_texture:bool},
    ReplaceImage{id:String,path:String,expected_revision:u64},
    ReplaceImageLayer{id:String,path:String,expected_revision:u64,#[serde(default)] graphic930:Option<photo_graphic930::Recipe>},
    SetPhotoEffect{id:String,source_path:String,path:String,recipe:photo_effect::Recipe,expected_revision:u64},
    PhotoEffectState{id:String,action:String,expected_revision:u64},
    SwapImageLayers{id:String,other:String,expected_revision:u64},
    ReorderImageLayer{id:String,target:String,above:bool,expected_revision:u64},
    SetNodeVisibility{id:String,visible:bool,#[serde(default)] expected_revision:Option<u64>},
    Delete{ids:Vec<String>}, Rename{id:String,name:String}, Move{ids:Vec<String>,delta:i64,#[serde(default)] lane_delta:i64,#[serde(default)] expected_revision:Option<u64>,#[serde(default)] overwrite:bool,#[serde(default)] new_lane:bool}, Trim{id:String,start:i64,duration:i64,#[serde(default)] expected_revision:Option<u64>}, Reparent{id:String,parent:Option<String>,#[serde(default)] expected_revision:Option<u64>,#[serde(default)] expand:bool,#[serde(default)] lane:Option<String>,#[serde(default)] tick:Option<i64>,#[serde(default)] overwrite:bool},
    Split{ids:Vec<String>,tick:i64,#[serde(default)] expected_revision:Option<u64>},
    DuplicateClips{ids:Vec<String>,tick:i64,#[serde(default)] expected_revision:Option<u64>},
    DuplicateFolder{id:String,parent:Option<String>,tick:i64,expected_revision:u64,lane:Option<String>,#[serde(default)] overwrite:bool,#[serde(default)] auto_lane:bool},
    CaptureFolderAsset{id:String,name:String,expected_revision:u64},
    ImportFolderAsset{asset:folder_asset::FolderAsset,expected_revision:u64},
    PlaceFolderAsset{id:String,parent:Option<String>,tick:i64,expected_revision:u64,lane:Option<String>,#[serde(default)] overwrite:bool,#[serde(default)] auto_lane:bool},
    RenameFolderAsset{id:String,name:String,expected_revision:u64},
    DeleteFolderAsset{id:String,expected_revision:u64},
    MoveLane{ids:Vec<String>,lane:String,#[serde(default)] expected_revision:Option<u64>},
    Group{ids:Vec<String>,name:String}, Ungroup{id:String},
    TransformSceneGroup{folder:String,ids:Vec<String>,operation:String,amount:f64,#[serde(default)] vector:Option<[f64;3]>,expected_revision:u64,#[serde(default)] pivot:scene_pose::Pivot,#[serde(default)] cursor:[f64;3],#[serde(default)] local:bool},
    SceneViewFit{folder:String,expected_revision:u64,expected_tick:i64},
    SceneGroupPreview{folder:String,ids:Vec<String>,operation:String,amount:f64,#[serde(default)] vector:Option<[f64;3]>,expected_revision:u64,expected_tick:i64,#[serde(default)] pivot:scene_pose::Pivot,#[serde(default)] cursor:[f64;3],#[serde(default)] local:bool},
    PickSceneElement{folder:String,expected_revision:u64,expected_tick:i64,yaw:f64,pitch:f64,zoom:f64,x:f64,y:f64,material:bool,mode:String,camera:bool,#[serde(default)] view_fit:Option<scene_pose::SceneViewFit>},
    PickScene{folder:String,expected_revision:u64,expected_tick:i64,yaw:f64,pitch:f64,zoom:f64,x:f64,y:f64,material:bool,multi:bool,cursor:bool,#[serde(default)] measure879:bool,#[serde(default)] snap_mode:String,#[serde(default)] camera:bool,#[serde(default)] view_fit:Option<scene_pose::SceneViewFit>},
    SetSceneCursor{folder:String,cursor:[f64;3],expected_revision:u64},
    ImportSceneMeshes{folder:String,entries:Vec<scene_pose::ImportedSceneMesh>,settings:scene_pose::SceneRender,#[serde(default)] camera_presets:Vec<scene_pose::RenderPreset>,expected_revision:u64},
    EditSceneCamera{folder:String,name:String,action:String,#[serde(default)] new_name:Option<String>,#[serde(default)] settings:Option<scene_pose::SceneRender>,expected_revision:u64},
    EditSceneRenderPreset{folder:String,name:String,action:String,expected_revision:u64},
    SetSceneSnap{folder:String,ids:Vec<String>,operation:String,expected_revision:u64},
    SetSceneRelativeKeySpace{id:String,enabled:bool,expected_revision:u64},
    SetSceneParentAnimation{id:String,enabled:bool,expected_revision:u64},
    SetSceneCurves851{id:String,curves:scene_pose::CurveMap851,expected_revision:u64},
    SetSceneRigidPreview882{folder:String,edits:Vec<scene_pose::RigidBakeEdit877>,expected_revision:u64,expected_tick:i64,end_tick:i64},
    ClearSceneRigidPreview882,
    BakeSceneRigidPreview882{folder:String,expected_revision:u64},
    SetSceneRigidBody883{folder:String,id:String,#[serde(deserialize_with="scene_pose::deserialize_setup883")] settings:Option<scene_pose::RigidBodySettings881>,expected_revision:u64},
    SetSceneRigidBake877{folder:String,edits:Vec<scene_pose::RigidBakeEdit877>,expected_revision:u64,expected_tick:i64,end_tick:i64},
    SetScenePoseEase{id:String,ease:visual::Ease,expected_revision:u64,expected_tick:i64},
    EditScenePoseKey{id:String,old_tick:i64,new_tick:i64,pose:scene_pose::Pose,ease:visual::Ease,#[serde(default)] bezier:Option<[f64;4]>,expected_revision:u64},
    EditSceneCollection{folder:String,action:String,path:String,#[serde(default)] next:String,expected_revision:u64},
    SetSceneObjectVisibility{folder:String,ids:Vec<String>,visible:bool,render:bool,expected_revision:u64},
    SetSceneMemberships{folder:String,ids:Vec<String>,paths:Vec<String>,expected_revision:u64,#[serde(default)] mode:String},
    EditSceneViewLayer{folder:String,action:String,#[serde(default)] name:String,#[serde(default)] index:usize,expected_revision:u64},
    SetSceneLayerMask{folder:String,paths:Vec<String>,render:bool,expected_revision:u64},
    SetSceneHiddenCollections{folder:String,paths:Vec<String>,expected_revision:u64},
    SetScenePoseKey{id:String,pose:Option<scene_pose::Pose>,expected_revision:u64,expected_tick:i64},
    SetSceneComposite{folder:String,enabled:bool,expected_revision:u64},
    CreatePhotoAdjustment{folder:String,above:Option<String>,mode:String,a:i32,b:i32,expected_revision:u64},
    EditPhotoAdjustment{id:String,mode:String,a:i32,b:i32,expected_revision:u64},
    CreatePhotoLookup{folder:String,above:Option<String>,size:i32,linear:bool,hex:String,expected_revision:u64},
    EditPhotoLookup{id:String,size:i32,linear:bool,hex:String,expected_revision:u64},
    CreatePhotoSelectiveAdjustment{folder:String,above:Option<String>,relative:bool,rows:[[i32;4];9],expected_revision:u64},
    EditPhotoSelectiveAdjustment{id:String,relative:bool,rows:[[i32;4];9],expected_revision:u64},
    CreatePhotoCurvePoints{folder:String,above:Option<String>,points:[[i32;16];4],expected_revision:u64},
    EditPhotoCurvePoints{id:String,points:[[i32;16];4],expected_revision:u64},
    CreatePhotoChannelAdjustment{folder:String,above:Option<String>,mode:String,a:i32,b:i32,channels:[[i32;2];3],expected_revision:u64},
    EditPhotoChannelAdjustment{id:String,mode:String,a:i32,b:i32,channels:[[i32;2];3],expected_revision:u64},
    SetPhotoAdjustmentMask{id:String,mask:Option<photo_adjustment::Mask>,expected_revision:u64},
    SetPhotoClipping{id:String,enabled:bool,expected_revision:u64},
    SetPhotoGroupIsolation{folder:String,enabled:bool,expected_revision:u64},
    SetSceneOutput{folder:String,settings:scene_pose::SceneOutput,expected_revision:u64},
    SetSceneRender{folder:String,settings:scene_pose::SceneRender,expected_revision:u64},
    SetSceneParent{folder:String,ids:Vec<String>,parent:Option<String>,expected_revision:u64},
    SetScenePoses{folder:String,edits:Vec<scene_pose::Edit>,expected_revision:u64},
    SetSceneManualLock880{folder:String,ids:Vec<String>,channel:String,axis:usize,locked:bool,expected_revision:u64},
    SetPuppetAnimation648{id:String,animation:Option<String>,expected_revision:u64},
    SetTransform{id:String,transform:visual::Transform,#[serde(default)] expected_revision:Option<u64>,#[serde(default)] world_space:bool},
    ResetPreviewPositionScale{ids:Vec<String>,expected_revision:u64},
    SetTransformKey{id:String,tick:i64,transform:visual::Transform,expected_revision:u64},
    DeleteTransformKey{id:String,tick:i64,expected_revision:u64},
    SetTransformChannel{id:String,tick:i64,channel:visual::Channel,value:f32,expected_revision:u64,#[serde(default)] expected_tick:Option<i64>},
    MoveTransformChannel{id:String,channel:visual::Channel,from:i64,to:i64,#[serde(default)] copy:bool,expected_revision:u64},
    SetTransformEase{id:String,channel:visual::Channel,tick:i64,mode:visual::Ease,expected_revision:u64},
    DeleteTransformChannel{id:String,tick:i64,channel:visual::Channel,expected_revision:u64,#[serde(default)] expected_tick:Option<i64>},
    RenderWave{path:String,start:i64,duration:i64,#[serde(default)] preview_pcm16:bool},
    RenderMovie{path:String,start:i64,duration:i64,fps:u32,width:u32,height:u32,#[serde(default)] control:Option<String>,#[serde(default)] fx_wave:Option<String>},
    RenderMp4Pipe{path:String,audio:String,ffmpeg:String,codec:String,hevc:bool,start:i64,duration:i64,fps:u32,width:u32,height:u32,control:String},
    RenderRawQueue{path:String,start:i64,duration:i64,fps:u32,width:u32,height:u32,control:String},
    RenderSequence{path:String,start:i64,duration:i64,fps:u32,width:u32,height:u32,#[serde(default)] control:Option<String>},
    InspectDawStretch{source:String},
    RenderDawStretch{source:String,path:String,source_sha256:String,map:daw_stretch::Warp,preserve_pitch:bool},
    PrepareDawPitch{source:String,path:String},
    RenderOpus{path:String,start:i64,duration:i64}, RenderFxOpus{path:String,source:String,start:i64,duration:i64}, ConvertOpus{source:String,path:String,#[serde(default)] warm_preview602:bool},
    RegisterDock{manifest:Value}, ReplaceExternalDocks{manifests:Vec<Value>}, Transfer{from:String,to:String,asset:String},
}
pub struct Engine {pub project:Project, undo:Vec<Project>,redo:Vec<Project>,selection:Vec<String>,clipboard:Vec<Node>,tick:i64,revision:u64, pub docks:docks::Registry, message:String, rigid_preview882:Option<rigid_preview882::Cache>}
impl Default for Engine{fn default()->Self{Self{project:Project::default(),undo:vec![],redo:vec![],selection:vec![],clipboard:vec![],tick:0,revision:0,docks:docks::Registry::default(),message:String::new(),rigid_preview882:None}}}
impl Engine {
    fn selection_properties(&self)->Value{let selected:HashSet<_>=self.selection.iter().map(String::as_str).collect();let properties:std::collections::BTreeMap<_,_>=self.project.nodes.iter().filter(|n|selected.contains(n.id.as_str())).map(|n|{
        let local=lane_loop::local_tick(&self.project,n,self.tick);let pose=local.map_or(n.transform,|t|visual::sample(n.transform,&n.transform_keys,n.source_in.saturating_add(t)));(n.id.clone(),pose)
    }).collect();json!(properties)}
    fn presentation_project882(&self,tick:i64)->&Project{
        self.rigid_preview882.as_ref().filter(|v|v.revision==self.revision)
            .and_then(|v|v.project_at(tick)).unwrap_or(&self.project)
    }
    fn preview_snapshot(&self)->Value{
        // Timeline intervals are half-open. The playhead may legitimately sit on
        // the exact right boundary, but the monitor should show the last sample.
        // Keep export, the playhead, and deliberately seeking past the end unchanged.
        let end=self.project.nodes.iter().filter(|n|n.parent.is_none()).map(|n|n.start+n.duration).max().unwrap_or(0);
        let sample=if end>0&&self.tick==end{end-1}else{self.tick};
        let cache=self.rigid_preview882.as_ref().filter(|v|v.revision==self.revision);
        let presentation=cache.and_then(|v|v.project_at(sample)).unwrap_or(&self.project);
        json!({"selection_properties":self.selection_properties(),"tick":self.tick,"revision":self.revision,"preview":preview::plan(presentation,sample),"composite_preview":preview::composite_plan(presentation,sample),"scene_render_preview":preview::render_plan(presentation,sample),"scene_rigid_preview882":cache.map(|v|v.metadata()),"message":self.message})}
    pub fn snapshot(&self)->Value{let mut v=self.preview_snapshot();let fields=v.as_object_mut().unwrap();if let Value::Object(static_fields)=json!({"project":self.project,"selection":self.selection,"can_undo":!self.undo.is_empty(),"can_redo":!self.redo.is_empty(),"docks":self.docks.list()}){fields.extend(static_fields);}v}
    fn prune(&mut self){let p=&self.project;self.selection.retain(|id|p.nodes.iter().any(|n|&n.id==id));}
    fn commit(&mut self,mut p:Project)->R<()> {subtitle_link439::refresh(&mut p);scene_pose::detach_invalid(&mut p);daw_saved_instruments::prune(&mut p);p.validate()?;if p!=self.project{self.undo.push(std::mem::replace(&mut self.project,p));if self.undo.len()>64{self.undo.remove(0);}self.redo.clear();self.revision+=1;self.rigid_preview882=None;self.prune();}Ok(())}
    fn replace(&mut self,mut p:Project)->R<()> {p.validate()?;
        // Upgrade 00.18 AVI metadata once on load; missing/invalid files do not prevent opening projects.
        // Never probe paths from a read-only Foundation import.
        if !p.read_only{for a in &mut p.assets{if a.kind=="video"&&video::is_indexed(&a.path)&&a.legacy.get("avi_profile").and_then(Value::as_bool)==Some(true)&&video::dimensions(&a.legacy).is_none(){if let Ok(v)=video::AviSource::open(&a.path){if let Some(meta)=a.legacy.as_object_mut(){if let Some(updated)=v.metadata().as_object(){meta.extend(updated.clone());}}}}}}
        if !p.read_only{for a in &mut p.assets{if a.kind=="midi"{
            // Loading a document (including the detached playback Core) is not a MIDI edit.
            // Keep the verified render binding only when its immutable source still matches.
            let mut recovery_reason=None;
            let render=daw_freeze::binding(a)?.filter(|r|{
                if let Err(e)=daw_freeze::verify_source(a,r){recovery_reason=Some(e);return false;}
                if !std::path::Path::new(&r.path).is_file(){recovery_reason=Some(format!("render file missing: {}",r.path));return false;}
                true
            });
            a.legacy=preserve_asset_label(&a.legacy,midi::metadata(&a.path));
            if let Some(r)=render{asset_meta(a).insert(daw_freeze::KEY.into(),serde_json::to_value(r).map_err(|e|e.to_string())?);}
            if let Some(reason)=recovery_reason{asset_meta(a).insert("midi_render_recovery601".into(),json!(reason));}
        }}}
        self.project=p;self.undo.clear();self.redo.clear();self.selection.clear();self.clipboard.clear();self.docks.clear_inbox();self.tick=0;self.revision+=1;self.rigid_preview882=None;Ok(())}
    fn copy_selection(&mut self,cut:bool)->R<()> {
        require(!self.project.read_only&&!self.selection.is_empty(),"empty/read-only selection")?;
        let mut ids=HashSet::new();for id in &self.selection{ids.extend(self.project.descendants(id));}
        let mut clips:Vec<Node>=self.project.nodes.iter().filter(|n|ids.contains(&n.id)).cloned().collect();
        for n in &mut clips{if cut{self.project.editable(&n.id)?;}if n.parent.as_ref().is_some_and(|id|!ids.contains(id)){n.parent=None;}scene_pose::retain_parent(n,&ids);}
        if cut{let mut p=self.project.clone();p.nodes.retain(|n|!ids.contains(&n.id));self.commit(p)?;}
        self.clipboard=clips;Ok(())
    }
    fn paste_selection(&mut self,parent:Option<String>,tick:i64,revision:u64)->R<()> {
        require(!self.project.read_only&&revision==self.revision&&!self.clipboard.is_empty(),"clipboard empty or edit revision changed")?;
        let mut p=self.project.clone();require(p.nodes.len()+self.clipboard.len()<=MAX_ITEMS,"clipboard project limit")?;
        let origin=self.clipboard.iter().filter(|n|n.parent.is_none()).map(|n|n.start).min().ok_or("missing clipboard root")?;
        require((0..=MAX_TIME).contains(&tick),"paste range")?;let delta=tick-origin;
        let mut remap=HashMap::new();for n in &self.clipboard{remap.insert(n.id.clone(),p.id(if n.folder(){"folder"}else{"placement"})?);}
        let mut roots=Vec::new();
        for original in &self.clipboard{let mut n=original.clone();n.id=remap[&original.id].clone();scene_pose::remap_parent(&mut n,&remap);deck_connector573::remap(&mut n,&remap);n.start=n.start.checked_add(delta).ok_or("paste time overflow")?;
            require(p.lanes.iter().any(|l|l.id==n.lane&&!l.locked),"missing or locked clipboard lane")?;
            if let Some(old)=&original.parent{n.parent=Some(remap.get(old).ok_or("clipboard parent missing")?.clone());}else{n.parent=parent.clone();p.placement_range(&parent,&n.lane,n.start,n.duration)?;roots.push(n.id.clone());}
            p.nodes.push(n);
        }self.commit(p)?;self.selection=roots;Ok(())
    }
    pub fn run(&mut self, c:Command)->R<Value>{
        self.message.clear();
        match c {
            Command::SyncJizura835{folder,cuts,sound_asset,config,expected_revision,movie}=>{require(expected_revision==self.revision,"JIZURA project changed")?;let mut p=self.project.clone();let id=subtitles436::sync_mv838(&mut p,folder,cuts,sound_asset,config,movie)?;self.commit(p)?;let mut state=self.snapshot();state["jizura_folder835"]=json!(id);return Ok(state);},
            Command::PublishJizura833{cuts,sound_asset,expected_revision}=>{require(expected_revision==self.revision,"JIZURA MV project changed")?;let mut p=self.project.clone();let id=subtitles436::publish_mv833(&mut p,cuts,sound_asset)?;self.commit(p)?;self.selection=vec![id];},
            Command::PublishJizura831{rows,expected_revision}=>{require(expected_revision==self.revision,"manual subtitle project changed")?;let mut p=self.project.clone();subtitles436::publish_manual831(&mut p,rows)?;self.commit(p)?;},
            Command::PreviewTranscriptHighlightIntro913{id,cue_ids,caption_style,narration,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"highlight target, time or project changed")?;
                return Ok(json!(transcript_intro913::preview(&self.project,&id,&cue_ids,caption_style.as_deref(),&narration)?));
            },
            Command::ApplyTranscriptHighlightIntro913{id,cue_ids,narration,expected_plan,paths,expected_revision,expected_tick,chapter_titles,chapter_overlays}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"highlight target, time or project changed")?;
                let mut p=self.project.clone();
                let (aliases,captions,intro)=transcript_intro913::apply(&mut p,&id,&cue_ids,narration,expected_plan,paths)?;
                let headings=chapter_overlay916::insert(&mut p,&cue_ids,&aliases,&captions,chapter_overlays,&chapter_titles)?;
                let chapters=timeline_marker843::insert_chapters915(&mut p,&cue_ids,&aliases,chapter_titles)?;
                digest_export917::attach(&mut p,&aliases,Some(intro.as_str()),&captions,&headings,&chapters)?;
                self.commit(p)?;
                self.selection=aliases.clone();
                let mut state=self.snapshot();
                if !headings.is_empty(){state["highlight_overlays916"]=json!(headings);}
                if !chapters.is_empty(){state["highlight_chapters915"]=json!(chapters);}
                state["highlight_clips911"]=json!(aliases);state["highlight_captions912"]=json!(captions);
                state["highlight_intro913"]=json!(intro);return Ok(state);
            },
            Command::PreviewTranscriptHighlightCaptionBatch912{id,cue_ids,style,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"highlight target, time or project changed")?;
                return Ok(json!(transcript_digest_captions912::preview(&self.project,&id,&cue_ids,&style)?));
            },
            Command::ApplyTranscriptHighlightCaptionBatch912{id,cue_ids,expected_plan,paths,expected_revision,expected_tick,chapter_titles,chapter_overlays}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"highlight target, time or project changed")?;
                let mut p=self.project.clone();
                let (aliases,captions)=transcript_digest_captions912::apply(&mut p,&id,&cue_ids,expected_plan,paths)?;
                let headings=chapter_overlay916::insert(&mut p,&cue_ids,&aliases,&captions,chapter_overlays,&chapter_titles)?;
                let chapters=timeline_marker843::insert_chapters915(&mut p,&cue_ids,&aliases,chapter_titles)?;
                digest_export917::attach(&mut p,&aliases,None,&captions,&headings,&chapters)?;
                self.commit(p)?;
                self.selection=aliases.clone();
                let mut state=self.snapshot();
                if !headings.is_empty(){state["highlight_overlays916"]=json!(headings);}
                if !chapters.is_empty(){state["highlight_chapters915"]=json!(chapters);}
                state["highlight_clips911"]=json!(aliases);state["highlight_captions912"]=json!(captions);
                return Ok(state);
            },
            Command::PreviewTranscriptHighlightBatch911{id,cue_ids,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"highlight target, time or project changed")?;
                return Ok(json!(transcript_extract910::preview_batch911(&self.project,&id,&cue_ids)?));
            },
            Command::ApplyTranscriptHighlightBatch911{id,cue_ids,expected_plan,expected_revision,expected_tick,chapter_titles,chapter_overlays}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"highlight target, time or project changed")?;
                let mut p=self.project.clone();
                let added=transcript_extract910::apply_batch911(&mut p,&id,&cue_ids,expected_plan)?;
                let headings=chapter_overlay916::insert(&mut p,&cue_ids,&added,&[],chapter_overlays,&chapter_titles)?;
                let chapters=timeline_marker843::insert_chapters915(&mut p,&cue_ids,&added,chapter_titles)?;
                digest_export917::attach(&mut p,&added,None,&[],&headings,&chapters)?;
                self.commit(p)?;
                self.selection=added.clone();
                let mut state=self.snapshot();
                if !headings.is_empty(){state["highlight_overlays916"]=json!(headings);}
                if !chapters.is_empty(){state["highlight_chapters915"]=json!(chapters);}state["highlight_clips911"]=json!(added);return Ok(state);
            },
            Command::PreviewTranscriptHighlightExtract910{id,cue_id,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"highlight target, time or project changed")?;
                return Ok(json!(transcript_extract910::preview(&self.project,&id,&cue_id)?));
            },
            Command::ApplyTranscriptHighlightExtract910{id,cue_id,expected_plan,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"highlight target, time or project changed")?;
                let mut p=self.project.clone();
                let added=transcript_extract910::apply(&mut p,&id,&cue_id,expected_plan)?;
                self.commit(p)?;
                self.selection=vec![added.clone()];
                let mut state=self.snapshot();state["highlight_clip910"]=json!(added);return Ok(state);
            },
            Command::PreviewMultiDigestChapters922{items,chapter_titles,style,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"mixed digest chapter preview is stale")?;
                return Ok(json!(transcript_digest_captions912::preview922(&self.project,&items,&self.selection,&chapter_titles,style.as_deref())?));
            },
            Command::ApplyMultiDigestChapters922{items,chapter_titles,expected_plan,paths,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"mixed digest chapter approval is stale")?;
                let mut p=self.project.clone();
                let (aliases,captions,markers)=transcript_digest_captions912::apply922(&mut p,&items,&self.selection,&chapter_titles,expected_plan,paths)?;
                self.commit(p)?;self.selection=aliases.clone();
                let mut state=self.snapshot();state["highlight_clips911"]=json!(aliases);state["highlight_captions912"]=json!(captions);state["highlight_chapters915"]=json!(markers);return Ok(state);
            },
            Command::PreviewMultiDigestCaptions921{items,style,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"mixed digest caption preview is stale")?;
                return Ok(json!(transcript_digest_captions912::preview921(&self.project,&items,&self.selection,&style)?));
            },
            Command::ApplyMultiDigestCaptions921{items,expected_plan,paths,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"mixed digest caption approval is stale")?;
                let mut p=self.project.clone();
                let (aliases,captions)=transcript_digest_captions912::apply921(&mut p,&items,&self.selection,expected_plan,paths)?;
                self.commit(p)?;self.selection=aliases.clone();
                let mut state=self.snapshot();state["highlight_clips911"]=json!(aliases);state["highlight_captions912"]=json!(captions);return Ok(state);
            },
            Command::PlanMultiDigestCues920{ids,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"multi-source digest selection changed")?;
                return Ok(json!(transcript_extract910::sources920(&self.project,&ids,&self.selection)?));
            },
            Command::PreviewMultiDigest920{items,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"multi-source digest preview is stale")?;
                return Ok(json!(transcript_extract910::preview920(&self.project,&items,&self.selection)?));
            },
            Command::ApplyMultiDigest920{items,expected_plan,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"multi-source digest approval is stale")?;
                let mut p=self.project.clone();
                let aliases=transcript_extract910::apply920(&mut p,&items,&self.selection,expected_plan)?;
                self.commit(p)?;self.selection=aliases.clone();
                let mut state=self.snapshot();state["highlight_clips911"]=json!(aliases);return Ok(state);
            },
            Command::PrepareDigestSidecars919{id,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"digest sidecar preview is stale")?;
                return digest_export917::sidecars919(&self.project,&id,&self.selection);
            },
            Command::PrepareDigestExport918{id,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"digest export preview is stale")?;
                return digest_export917::prepare_isolated918(&self.project,&id,&self.selection);
            },
            Command::PlanDigestExport917{id,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"digest export preview is stale")?;
                return Ok(json!(digest_export917::plan(&self.project,&id,&self.selection)?));
            },
            Command::PlanTranscriptHighlights909{id,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"highlight target, time or project changed")?;
                return Ok(json!(transcript_highlights909::plan(&self.project,&id)?));
            },
            Command::ApplyTranscriptHighlightMarker909{id,cue_id,name,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"highlight target, time or project changed")?;
                let mut p=self.project.clone();
                let marker=transcript_highlights909::add_marker(&mut p,&id,&cue_id,name)?;
                self.commit(p)?;
                let mut state=self.snapshot();state["highlight_marker909"]=json!(marker);return Ok(state);
            },
            Command::PlanSubtitles436{id,expected_revision}=>{require(expected_revision==self.revision&&self.selection==vec![id.clone()],"subtitle target changed")?;let cues=subtitles436::plan(&self.project,&id)?;let mut result=self.snapshot();result["subtitle_plan436"]=json!(cues);return Ok(result);},
            Command::PublishSubtitles436{id,paths,expected_revision,offset}=>{require(expected_revision==self.revision&&self.selection==vec![id.clone()],"subtitle target changed")?;let mut p=self.project.clone();subtitles436::publish(&mut p,&id,paths,offset)?;self.commit(p)?;},
            Command::PublishTranscriptSelection904{id,offset,count,paths,style,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"transcript target, time or project changed")?;
                let mut p=self.project.clone();
                subtitles436::publish_selection904(&mut p,&id,offset,count,paths,&style)?;
                self.commit(p)?;
            },
            Command::ApplyVideoAgent436{steps,expected_revision,expected_tick}=>video_agent436::apply(self,steps,expected_revision,expected_tick)?,
            Command::ApplyInnerSilence907{id,ranges,expected_ranges,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"silence target, time or project changed")?;
                let mut p=self.project.clone();
                wave::apply_inner_silence907(&mut p,&id,ranges,expected_ranges)?;
                self.commit(p)?;
            },
            Command::PlanInnerSilence908{id,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"silence target, time or project changed")?;
                return Ok(inner_silence908::plan(&self.project,&id)?.json());
            },
            Command::ApplyInnerSilence908{id,ranges,expected_ranges,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"silence target, time or project changed")?;
                let mut p=self.project.clone();
                inner_silence908::apply(&mut p,&id,ranges,expected_ranges)?;
                self.commit(p)?;
            },
            Command::PlanInnerSilence906{id,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"silence target, time or project changed")?;
                let ranges:Vec<_>=wave::plan_inner_silence906(&self.project,&id)?.into_iter()
                  .map(|(start,duration)|json!({"start":start,"duration":duration})).collect();
                return Ok(json!({"ranges":ranges}));
            },
            Command::ApplyInnerSilence906{id,start,duration,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"silence target, time or project changed")?;
                let mut p=self.project.clone();
                wave::apply_inner_silence906(&mut p,&id,start,duration)?;
                self.commit(p)?;
            },
            Command::PlanEdgeSilence905{id,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"silence target, time or project changed")?;
                let (head,tail)=wave::plan_edge_silence905(&self.project,&id)?;
                return Ok(json!({"head":head,"tail":tail}));
            },
            Command::ApplyEdgeSilence905{id,head,tail,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"silence target, time or project changed")?;
                require(wave::plan_edge_silence905(&self.project,&id)?==(head,tail),"silence boundaries changed; create a new draft")?;
                let n=self.project.node(&id)?;
                let start=n.start.checked_add(head).ok_or("silence trim overflow")?;
                let duration=n.duration-head-tail;
                return self.run(Command::Trim{id,start,duration,expected_revision:Some(expected_revision)});
            },
            Command::ApplyEditBatch902{steps,caption,speech,expected_revision,expected_tick}=>
                edit_batch902::apply(self,steps,caption,speech,expected_revision,expected_tick)?,
            Command::PreviewVideoAgent437{steps,expected_revision,expected_tick}=>return video_agent436::preview(self,steps,expected_revision,expected_tick),
            Command::ReviewVideoAgent446{steps,expected_revision,expected_tick}=>return video_agent436::review(self,steps,expected_revision,expected_tick),
            Command::EditSubtitle437{id,text,path,expected_revision}=>{require(expected_revision==self.revision&&self.selection==vec![id.clone()],"subtitle target changed")?;let mut p=self.project.clone();subtitles436::edit_text(&mut p,&id,text,path)?;self.commit(p)?;},
            Command::PublishStoryboard926{name,scenes,audio,expected_revision,expected_tick}=>storyboard926::publish(self,name,scenes,audio,expected_revision,expected_tick)?,
            Command::MergeCaptions942{ids,text,path,style,expected_revision}=>{
                require(expected_revision==self.revision&&(2..=32).contains(&ids.len())&&!self.project.read_only,
                    "caption merge selection changed")?;
                let mut p=self.project.clone();
                let set:HashSet<_>=ids.iter().collect();
                require(set.len()==ids.len() && self.selection.len()==ids.len() &&
                    self.selection.iter().all(|id|set.contains(id)),"caption merge selection changed")?;
                for id in &ids {p.editable(id)?;}
                let mut rows:Vec<_>=ids.iter().map(|id|p.node(id)).collect::<R<Vec<_>>>()?;
                rows.sort_by_key(|n|n.start);
                let first=rows[0];let start=first.start;let lane=&first.lane;
                let mut end=start;
                for n in &rows {
                    require(n.parent.is_none() && &n.lane==lane && !n.time_locked && n.transform_keys.is_empty() &&
                        n.start==end && n.asset.as_ref().is_some_and(|id|p.assets.iter().any(|a|
                           &a.id==id && a.legacy["subtitle436"]["text"].is_string())), "captions must adjoin on one lane")?;
                    end=n.end()?;
                }
                require(!p.nodes.iter().any(|n|!set.contains(&n.id)&&n.parent.is_none()&&&n.lane==lane&&
                    n.start<end&&start<n.end().unwrap_or(MAX_TIME)),"caption merge intersects another clip")?;
                let keep=first.id.clone();
                caption900::edit(&mut p,&keep,text,path,style)?;
                p.nodes.retain(|n|n.id==keep||!set.contains(&n.id));
                let n=p.nodes.iter_mut().find(|n|n.id==keep).ok_or("missing merged caption")?;
                n.duration=end-start;n.source_in=0;
                self.commit(p)?;self.selection=vec![keep];
            },
            Command::RetimeCaption942{id,start,duration,expected_revision}=>{
                require(expected_revision==self.revision&&self.selection==vec![id.clone()]&&!self.project.read_only,
                    "caption time target changed")?;
                require(start>=0&&duration>0&&start.checked_add(duration).is_some_and(|end|end<=MAX_TIME),"invalid caption timing")?;
                let mut p=self.project.clone();
                p.editable(&id)?;
                let old=p.node(&id)?;
                require(old.parent.is_none()&&!old.time_locked&&old.transform_keys.is_empty(),"caption is timed by a folder or keyframes")?;
                let asset_id=old.asset.as_ref().ok_or("missing caption asset")?;
                require(p.assets.iter().any(|a|&a.id==asset_id&&a.legacy["subtitle436"]["text"].is_string()),"not a caption")?;
                let end=start+duration;
                require(!p.nodes.iter().any(|n|n.id!=id&&n.parent.is_none()&&n.lane==old.lane&&n.start<end&&
                    start<n.end().unwrap_or(MAX_TIME)),"caption timing overlaps another clip on its lane")?;
                let n=p.nodes.iter_mut().find(|n|n.id==id).ok_or("missing caption")?;
                n.start=start;n.duration=duration;n.source_in=0;
                self.commit(p)?;
            },
            Command::ImportCaptions942{cues,style,expected_revision}=>{
                require(expected_revision==self.revision && !cues.is_empty() && cues.len()<=400,"caption import limits or revision")?;
                let mut p=self.project.clone();
                let mut last=0;
                let mut id=None;
                for cue in cues {
                    require(cue.start>=last,"caption import overlap or order")?;
                    last=cue.start.checked_add(cue.duration).ok_or("caption time overflow")?;
                    id=Some(caption900::publish(&mut p,cue.text,cue.path,cue.start,cue.duration,style.clone())?);
                }
                self.commit(p)?;
                if let Some(id)=id{self.selection=vec![id];}
            },
            Command::PublishCaption900{text,path,start,duration,style,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&start==expected_tick,"caption time or project changed")?;
                let mut p=self.project.clone();
                let id=caption900::publish(&mut p,text,path,start,duration,style)?;
                self.commit(p)?;self.selection=vec![id];
            },
            Command::EditCaption900{id,text,path,style,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&self.selection==vec![id.clone()],"caption target or time changed")?;
                let mut p=self.project.clone();caption900::edit(&mut p,&id,text,path,style)?;self.commit(p)?;
            },
            Command::State=>{},Command::New=>self.replace(Project::default())?,Command::Load{project}=>self.replace(project)?,Command::ImportLegacy{bundle}=>self.replace(legacy::import(bundle)?)?,
            Command::SelectPreview{ids,expected_revision}=>{require(expected_revision==self.revision,"selection revision changed")?;let valid:HashSet<_>=self.project.nodes.iter().map(|n|n.id.as_str()).collect();require(ids.iter().all(|id|valid.contains(id.as_str())),"invalid selection")?;let mut seen=HashSet::new();self.selection=ids.into_iter().filter(|id|seen.insert(id.clone())).collect();return Ok(json!({"selection":self.selection,"selection_properties":self.selection_properties(),"revision":self.revision,"tick":self.tick,"message":self.message}));},
            Command::Select{ids}=>{require(ids.iter().all(|i|self.project.node(i).is_ok()),"invalid selection")?;let mut seen=HashSet::new();self.selection=ids.into_iter().filter(|x|seen.insert(x.clone())).collect();},
            Command::SceneGroupPreview{folder,ids,operation,amount,vector,expected_revision,expected_tick,pivot,cursor,local}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick&&!self.project.read_only,"scene preview revision/time changed")?;
                let mut draft=self.project.clone();scene_pose::group_edit(&mut draft,&folder,ids,&operation,amount,pivot,cursor,local,vector)?;
                draft.validate()?;
                let poses:HashMap<_,_>=preview::plan(&draft,self.tick).into_iter().filter(|v|v.kind=="model3d"&&v.parents.contains(&folder.as_str())).filter_map(|v|v.scene_pose.map(|pose|(v.id.to_owned(),pose))).collect();
                return Ok(json!({"scene_group_preview":poses}))
            },
            Command::SceneViewFit{folder,expected_revision,expected_tick}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"scene fit revision/time changed")?;
                let fit=scene_pose::view_fit(self.presentation_project882(self.tick),&folder,self.tick)?;
                let mut result=self.snapshot();result["scene_view_fit"]=fit;return Ok(result)
            },
            Command::PickSceneElement{folder,expected_revision,expected_tick,yaw,pitch,zoom,x,y,material,mode,camera,view_fit}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"scene element revision/time changed")?;
                let hit=scene_pose::pick_element(self.presentation_project882(self.tick),&folder,self.tick,yaw,pitch,zoom,x,y,material,&mode,camera,view_fit)?;
                let mut result=self.snapshot();result["scene_element_hit"]=hit.map_or(Value::Null,|(id,element)|json!({"id":id,"element":element}));return Ok(result)
            },
            Command::PickScene{folder,expected_revision,expected_tick,yaw,pitch,zoom,x,y,material,multi,cursor,measure879,snap_mode,camera,view_fit}=>{
                require(expected_revision==self.revision&&expected_tick==self.tick,"scene pick revision/time changed")?;
                let hit=scene_pose::pick(self.presentation_project882(self.tick),&folder,self.tick,yaw,pitch,zoom,x,y,material,&snap_mode,camera,view_fit)?;
                if measure879 {
                    let mut snapshot=self.snapshot();
                    snapshot["scene_measure_hit879"]=hit.map_or(Value::Null,|(id,point)|json!({"id":id,"point":point}));
                    return Ok(snapshot);
                }
                if cursor{let point=match hit{Some((_,point))=>Some(point),None if !camera=>scene_pose::cursor_plane(self.presentation_project882(self.tick),&folder,self.tick,yaw,pitch,zoom,x,y,material,view_fit)?,None=>None};if let Some(point)=point{require(!self.project.read_only,"Foundation import is read-only")?;let mut p=self.project.clone();scene_pose::set_cursor(&mut p,&folder,point)?;self.commit(p)?;}else{self.message="3Dカーソル：表面がありません".into();}}
                else if let Some((id,_))=hit{if multi{if self.selection.contains(&id){self.selection.retain(|s|s!=&id);}else{self.selection.push(id);}}else{self.selection=vec![id];}}else if !multi{self.selection.clear();}
            },
            Command::CopySelection=>self.copy_selection(false)?,Command::CutSelection=>self.copy_selection(true)?,Command::PasteSelection{parent,tick,expected_revision}=>self.paste_selection(parent,tick,expected_revision)?,
            Command::DeckStaticAt566{tick}=>{require((0..=MAX_TIME).contains(&tick),"composite time range")?;return Ok(json!({"composite_preview":preview::static_composite566(&self.project,tick)}));},
            Command::SetSceneRigidPreview882{folder,edits,expected_revision,expected_tick,end_tick}=>{
                require(!self.project.read_only,"Foundation import is read-only")?;
                require(expected_revision==self.revision&&expected_tick==self.tick,"rigid preview revision/time changed")?;
                // Run the same compatibility and project validation as the durable .877 bake.
                // Install only after validation, so a rejected candidate cannot replace a good cache.
                let cache=rigid_preview882::Cache::prepare(&self.project,&self.selection,folder,
                    self.revision,expected_tick,end_tick,edits)?;
                self.rigid_preview882=Some(cache);
            },
            Command::ClearSceneRigidPreview882=>{self.rigid_preview882=None;},
            Command::BakeSceneRigidPreview882{folder,expected_revision}=>{
                require(!self.project.read_only,"Foundation import is read-only")?;
                require(expected_revision==self.revision,"rigid preview revision changed")?;
                let cache=self.rigid_preview882.as_ref().ok_or("no active rigid preview to bake")?;
                let candidate=cache.bake(&folder,self.revision,&self.selection)?;
                self.commit(candidate)?;
                self.rigid_preview882=None;
            },
            Command::CompositeAt{tick}=>{require((0..=MAX_TIME).contains(&tick),"composite time range")?;return Ok(json!({"composite_preview":preview::composite_plan(&self.project,tick)}));},
            Command::Seek{tick}=>{require((0..=MAX_TIME).contains(&tick),"seek range")?;self.tick=tick;},
            // Transport-only command: immutable project state remains in the UI.
            Command::SeekPreview{tick,expected_revision}=>{require(expected_revision==self.revision&&(0..=MAX_TIME).contains(&tick),"preview seek revision/range")?;self.tick=tick;return Ok(self.preview_snapshot());},
            Command::Undo=>{self.rigid_preview882=None;if let Some(mut p)=self.undo.pop(){p.next_id=p.next_id.max(self.project.next_id);self.redo.push(std::mem::replace(&mut self.project,p));self.revision+=1;self.rigid_preview882=None;self.prune();}},
            Command::Redo=>{self.rigid_preview882=None;if let Some(mut p)=self.redo.pop(){p.next_id=p.next_id.max(self.project.next_id);self.undo.push(std::mem::replace(&mut self.project,p));self.revision+=1;self.rigid_preview882=None;self.prune();}},
            Command::MuxMobileVideo{source,audio,path}=>{let count=wave::mux_mobile_video(std::path::Path::new(&source),audio.as_deref().map(std::path::Path::new),std::path::Path::new(&path))?;return Ok(json!({"frames":count}));},
            Command::MuxDirectVideo{source,audio,original,path}=>{let count=wave::mux_direct_video(std::path::Path::new(&source),audio.as_deref().map(std::path::Path::new),std::path::Path::new(&original),std::path::Path::new(&path))?;return Ok(json!({"frames":count}));},
            Command::VisionFrames458{path}=>return video::vision_frames458(&path),
            Command::VisionFrames462{path,start_us,end_us}=>return video::vision_frames462(&path,Some([start_us,end_us])),
            Command::InspectClipStrip{path,kind,source_in,duration,rate,thumbs,bins,thumb_from,thumb_limit,speed_start,speed_end,cache_dir}=>return wave::inspect_clip_strip(&path,&kind,source_in,duration,rate,thumbs,bins,(speed_start,speed_end),cache_dir.as_deref(),thumb_from,thumb_limit),
            Command::InspectPlayableMedia{path}=>{let (kind,duration,metadata)=media_source::probe(&path,self.project.tick_rate)?;return Ok(json!({"kind":kind,"duration":duration,"metadata":metadata}));},
            Command::InspectDawSoundFont{path}=>return Ok(json!({"sha256":midi::inspect_soundfont(&path)?})),
            Command::AuditionDawNote{settings,pitch,channel,program}=>return Ok(json!({"pcm":midi::audition(&settings,pitch,channel,program)?})),
            Command::InspectDawStretch{source}=>return wave::inspect_stretch(std::path::Path::new(&source)),
            Command::RenderDawStretch{source,path,source_sha256,map,preserve_pitch}=>return wave::render_stretch(std::path::Path::new(&source),std::path::Path::new(&path),&source_sha256,map,preserve_pitch),
            Command::PrepareDawPitch{source,path}=>return wave::prepare_pitch(std::path::Path::new(&source),std::path::Path::new(&path)),
            Command::MeasureDeckNarration571{path,rate}=>{let file=std::path::Path::new(&path);require((1..=1_000_000).contains(&rate)&&file.extension().and_then(|s|s.to_str())==Some("opus"),"invalid narration probe")?;return Ok(json!({"duration":wave::media_duration(file,rate)?}));},
            Command::PrepareMediaAnalysis{source,kind,path}=>{return wave::prepare_analysis(&source,&kind,std::path::Path::new(&path));},
            Command::ExportPhotoSmart{id,path,expected_revision}=>{require(expected_revision==self.revision,"smart object export revision changed")?;photo_smart::export(&self.project,&id,&path)?;return Ok(json!({"path":path}));},
            Command::ExportPhotoFlat929{folder,path,format,quality,expected_revision}=>{
                require(expected_revision==self.revision,"image export revision changed")?;
                let [width,height]=photo_psd::export_flat929(&self.project,&folder,&path,&format,quality)?;
                return Ok(json!({"width":width,"height":height,"path":path,"format":format}));
            }
            Command::ExportPhotoPsd{folder,path,expected_revision}=>{require(expected_revision==self.revision,"PSD export revision changed")?;let count=photo_psd::export(&self.project,&folder,&path)?;return Ok(json!({"layers":count,"path":path}));},
            Command::RenderWave{path,start,duration,preview_pcm16}=>{require(!self.project.read_only,"Foundation import is read-only")?;let count=wave::render(&self.project,std::path::Path::new(&path),start,duration,preview_pcm16)?;self.message=format!("WAV: {} frames / {}",count,path);},
            Command::RenderMovie{path,start,duration,fps,width,height,control,fx_wave}=>{let count=movie::export(&self.project,std::path::Path::new(&path),start,duration,fps,width,height,control.as_deref(),fx_wave.as_deref())?;self.message=format!("AVI: {} frames / {}/movie.avi",count,path);},
            Command::RenderMp4Pipe{path,audio,ffmpeg,codec,hevc,start,duration,fps,width,height,control}=>{let count=mp4_pipe::export(&self.project,std::path::Path::new(&path),std::path::Path::new(&audio),&ffmpeg,&codec,hevc,start,duration,fps,width,height,&control)?;self.message=format!("MP4 pipe: {} frames",count);},
            Command::RenderRawQueue{path,start,duration,fps,width,height,control}=>{let count=frame_sequence::export_raw_queue(&self.project,std::path::Path::new(&path),start,duration,fps,width,height,&control)?;self.message=format!("RGBA queue: {} frames",count);},
            Command::RenderSequence{path,start,duration,fps,width,height,control}=>{let count=frame_sequence::export(&self.project,std::path::Path::new(&path),start,duration,fps,width,height,control.as_deref())?;self.message=format!("PNG sequence: {} frames / {}",count,path);},
            Command::RenderOpus{path,start,duration}=>{let count=wave::render_opus(&self.project,std::path::Path::new(&path),start,duration)?;self.message=format!("Opus: {} frames / {}",count,path);},
            Command::RenderFxOpus{path,source,start,duration}=>{let count=wave::render_fx_opus(&self.project,std::path::Path::new(&source),std::path::Path::new(&path),start,duration)?;self.message=format!("FX Opus: {} frames / {}",count,path);},
            Command::ConvertOpus{source,path,warm_preview602}=>{require(!self.project.read_only,"Foundation import is read-only")?;let count=wave::convert_opus(std::path::Path::new(&source),std::path::Path::new(&path))?;if warm_preview602{wave::warm_plugin_preview602(std::path::Path::new(&path),count)?;}self.message=format!("Opus: {} frames / {}",count,path);},
            Command::RegisterDock{manifest}=>{self.docks.register(manifest)?;},
            Command::ReplaceExternalDocks{manifests}=>{self.docks.replace_external(manifests)?;},
            Command::Transfer{from,to,asset}=>{let a=self.project.assets.iter().find(|a|a.id==asset).ok_or("missing asset")?;self.docks.transfer(&from,&to,&a.kind,&a.id)?;self.message="素材参照を受信箱へ転送しました".into();},
            c=>{
                require(!self.project.read_only,"Foundation import is read-only")?;
                let mut p=self.project.clone();let mut selected=None;let mut duplicate_selection=None;
                match c{
                    Command::TransformSceneGroup{folder,ids,operation,amount,vector,expected_revision,pivot,cursor,local}=>{require(expected_revision==self.revision,"scene edit revision changed")?;scene_pose::group_edit(&mut p,&folder,ids,&operation,amount,pivot,cursor,local,vector)?;},
                    Command::SetSceneCursor{folder,cursor,expected_revision}=>{require(expected_revision==self.revision,"scene edit revision changed")?;scene_pose::set_cursor(&mut p,&folder,cursor)?;},
                    Command::ImportSceneMeshes{folder,entries,settings,camera_presets,expected_revision}=>{require(expected_revision==self.revision,"scene import revision changed")?;duplicate_selection=Some(scene_pose::import_scene(&mut p,&folder,entries,settings)?);scene_pose::merge_camera_presets(&mut p,&folder,camera_presets)?;},
                    Command::EditSceneCamera{folder,name,action,new_name,settings,expected_revision}=>{require(expected_revision==self.revision,"scene edit revision changed")?;scene_pose::edit_camera_bank(&mut p,&folder,name,&action,new_name,settings)?;},
                    Command::EditSceneRenderPreset{folder,name,action,expected_revision}=>{require(expected_revision==self.revision,"scene edit revision changed")?;scene_pose::edit_render_preset(&mut p,&folder,name,&action)?;},
                    Command::SetSceneSnap{folder,ids,operation,expected_revision}=>{require(expected_revision==self.revision,"scene edit revision changed")?;scene_pose::snap(&mut p,&folder,ids,&operation)?;},
                    Command::SetSceneRelativeKeySpace{id,enabled,expected_revision}=>{require(expected_revision==self.revision,"scene key target changed")?;scene_pose::set_relative_key_space(&mut p,&id,enabled)?;},
                    Command::SetSceneParentAnimation{id,enabled,expected_revision}=>{require(expected_revision==self.revision,"scene edit revision changed")?;scene_pose::set_parent_animation(&mut p,&id,enabled)?;},
                    Command::EditScenePoseKey{id,old_tick,new_tick,pose,ease,bezier,expected_revision}=>{require(expected_revision==self.revision,"scene key target changed")?;scene_pose::edit_pose_key(&mut p,&id,old_tick,new_tick,pose,ease,bezier)?;},
                    Command::SetSceneRigidBody883{folder,id,settings,expected_revision}=>{
                        require(expected_revision==self.revision,"rigid body target revision changed")?;
                        scene_pose::set_rigid_body883(&mut p,&folder,&id,settings)?;
                    },
                    Command::SetSceneRigidBake877{folder,edits,expected_revision,expected_tick,end_tick}=>{
                        require(expected_revision==self.revision&&expected_tick==self.tick,"rigid bake time or target changed")?;
                        scene_pose::rigid_bake_many877(&mut p,&folder,&self.selection,expected_tick,end_tick,edits)?;
                    },
                    Command::SetSceneCurves851{id,curves,expected_revision}=>{require(expected_revision==self.revision,"scene curve target changed")?;scene_pose::set_curves851(&mut p,&id,curves)?;},
                    Command::SetScenePoseEase{id,ease,expected_revision,expected_tick}=>{require(expected_revision==self.revision&&expected_tick==self.tick,"scene key target changed")?;scene_pose::set_pose_ease(&mut p,&id,self.tick,ease)?;},
                    Command::EditSceneCollection{folder,action,path,next,expected_revision}=>{require(expected_revision==self.revision,"scene collection revision changed")?;scene_pose::edit_collection(&mut p,&folder,&action,path,next)?;},
                    Command::SetSceneObjectVisibility{folder,ids,visible,render,expected_revision}=>{require(expected_revision==self.revision,"scene visibility revision changed")?;scene_pose::set_object_visibility(&mut p,&folder,ids,visible,render)?;},
                    Command::SetSceneMemberships{folder,ids,paths,expected_revision,mode}=>{require(expected_revision==self.revision,"scene edit revision changed")?;scene_pose::set_memberships(&mut p,&folder,ids,paths,&mode)?;},
                    Command::EditSceneViewLayer{folder,action,name,index,expected_revision}=>{require(expected_revision==self.revision,"scene layer revision changed")?;scene_pose::edit_view_layer(&mut p,&folder,&action,name,index)?;},
                    Command::SetSceneLayerMask{folder,paths,render,expected_revision}=>{require(expected_revision==self.revision,"scene layer revision changed")?;scene_pose::set_layer_mask(&mut p,&folder,paths,render)?;},
                    Command::SetSceneHiddenCollections{folder,paths,expected_revision}=>{require(expected_revision==self.revision,"scene edit revision changed")?;scene_pose::set_hidden_collections(&mut p,&folder,paths)?;},
                    Command::SetScenePoseKey{id,pose,expected_revision,expected_tick}=>{require(expected_revision==self.revision&&expected_tick==self.tick,"scene key target changed")?;scene_pose::set_pose_key(&mut p,&id,self.tick,pose)?;},
                    Command::CreatePhotoAdjustment{folder,above,mode,a,b,expected_revision}=>{require(expected_revision==self.revision,"adjustment revision changed")?;selected=Some(photo_adjustment::create(&mut p,&folder,above.as_deref(),photo_adjustment::Recipe::new(&mode,a,b)?)?);},
                    Command::CreatePhotoLookup{folder,above,size,linear,hex,expected_revision}=>{require(expected_revision==self.revision,"adjustment revision changed")?;selected=Some(photo_adjustment::create(&mut p,&folder,above.as_deref(),photo_adjustment::Recipe::new("lookup",size,if linear{1}else{0})?.with_lookup(hex)?)?);},
                    Command::EditPhotoLookup{id,size,linear,hex,expected_revision}=>{require(expected_revision==self.revision,"adjustment revision changed")?;photo_adjustment::edit(&mut p,&id,photo_adjustment::Recipe::new("lookup",size,if linear{1}else{0})?.with_lookup(hex)?)?;},
                    Command::CreatePhotoSelectiveAdjustment{folder,above,relative,rows,expected_revision}=>{require(expected_revision==self.revision,"adjustment revision changed")?;selected=Some(photo_adjustment::create(&mut p,&folder,above.as_deref(),photo_adjustment::Recipe::new("selective_color",if relative{1}else{0},0)?.with_selective(rows)?)?);},
                    Command::EditPhotoSelectiveAdjustment{id,relative,rows,expected_revision}=>{require(expected_revision==self.revision,"adjustment revision changed")?;photo_adjustment::edit(&mut p,&id,photo_adjustment::Recipe::new("selective_color",if relative{1}else{0},0)?.with_selective(rows)?)?;},
                    Command::CreatePhotoCurvePoints{folder,above,points,expected_revision}=>{require(expected_revision==self.revision,"adjustment revision changed")?;selected=Some(photo_adjustment::create(&mut p,&folder,above.as_deref(),photo_adjustment::Recipe::new("curves",85*257,170*257)?.with_points(points)?)?);},
                    Command::EditPhotoCurvePoints{id,points,expected_revision}=>{require(expected_revision==self.revision,"adjustment revision changed")?;photo_adjustment::edit(&mut p,&id,photo_adjustment::Recipe::new("curves",85*257,170*257)?.with_points(points)?)?;},
                    Command::CreatePhotoChannelAdjustment{folder,above,mode,a,b,channels,expected_revision}=>{require(expected_revision==self.revision,"adjustment revision changed")?;selected=Some(photo_adjustment::create(&mut p,&folder,above.as_deref(),photo_adjustment::Recipe::new(&mode,a,b)?.with_channels(channels)?)?);},
                    Command::EditPhotoChannelAdjustment{id,mode,a,b,channels,expected_revision}=>{require(expected_revision==self.revision,"adjustment revision changed")?;photo_adjustment::edit(&mut p,&id,photo_adjustment::Recipe::new(&mode,a,b)?.with_channels(channels)?)?;},
                    Command::SetPhotoAdjustmentMask{id,mask,expected_revision}=>{require(expected_revision==self.revision,"adjustment revision changed")?;photo_adjustment::set_mask(&mut p,&id,mask)?;},
                    Command::EditPhotoAdjustment{id,mode,a,b,expected_revision}=>{require(expected_revision==self.revision,"adjustment revision changed")?;photo_adjustment::edit(&mut p,&id,photo_adjustment::Recipe::new(&mode,a,b)?)?;},
                    Command::SetPhotoClipping{id,enabled,expected_revision}=>{require(expected_revision==self.revision,"clipping revision changed")?;photo_clip::set(&mut p,&id,enabled)?;},
                    Command::SetPhotoGroupIsolation{folder,enabled,expected_revision}=>{require(expected_revision==self.revision,"isolated group revision changed")?;photo_group::set(&mut p,&folder,enabled)?;},
                    Command::SetSceneComposite{folder,enabled,expected_revision}=>{require(expected_revision==self.revision,"scene composition revision changed")?;scene_pose::set_composite(&mut p,&folder,enabled)?;},
                    Command::SetSceneOutput{folder,settings,expected_revision}=>{require(expected_revision==self.revision,"scene output revision changed")?;scene_pose::set_output(&mut p,&folder,settings)?;},
                    Command::SetSceneRender{folder,settings,expected_revision}=>{require(expected_revision==self.revision,"scene edit revision changed")?;scene_pose::set_render(&mut p,&folder,settings)?;},
                    Command::SetSceneParent{folder,ids,parent,expected_revision}=>{require(expected_revision==self.revision,"scene edit revision changed")?;scene_pose::set_parent(&mut p,&folder,ids,parent)?;},
                    Command::SetSceneManualLock880{folder,ids,channel,axis,locked,expected_revision}=>{
                        require(expected_revision==self.revision,"scene lock revision changed")?;
                        scene_pose::set_manual_lock880(&mut p,&folder,ids,&channel,axis,locked)?;
                    },
                    Command::SetScenePoses{folder,edits,expected_revision}=>{require(expected_revision==self.revision,"scene edit revision changed")?;scene_pose::edit(&mut p,&folder,edits)?;},
                    Command::RenameProject{name,expected_revision}=>{require(expected_revision==self.revision&&valid_name(&name),"invalid project name / revision")?;p.name=name;},
                    Command::SetDawSavedInstruments{entries,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;daw_saved_instruments::set(&mut p,entries)?;},
                    Command::SetDawSavedFx{entries,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;daw_saved_fx::set(&mut p,entries)?;},
                    Command::SetDawLaneFx{id,settings,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;let l=p.lanes.iter_mut().find(|l|l.id==id).ok_or("missing lane")?;daw_lane_fx::set(l,settings)?;},
                    Command::SetDawBus{settings,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;settings.validate(&p)?;for l in &p.lanes{if l.locked{require(settings.routes.get(&l.id)==p.daw_bus.routes.get(&l.id),"locked lane route")?;}}p.daw_bus=settings;},
                    Command::SetDawLaneRoute{id,route,expected_revision}=>{require(expected_revision==self.revision&&p.lanes.iter().any(|l|l.id==id&&!l.locked),"locked or missing lane / revision changed")?;p.daw_bus.routes.insert(id,route);},
                    Command::SetPreviewRange848{range,expected_revision}=>{require(expected_revision==self.revision,"preview range target changed")?;preview_range848::set(&mut p,range)?;},
                    Command::EditTimelineMarker843{edit,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;timeline_marker843::apply(&mut p,edit)?;},
                    Command::SetTempoPoint{point,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;p.tempo_points.retain(|x|x.tick!=point.tick);p.tempo_points.push(point);p.tempo_points.sort_by_key(|x|x.tick);},
                    Command::RemoveTempoPoint{tick,expected_revision}=>{require(expected_revision==self.revision&&tick>0,"initial tempo cannot be removed / edit revision changed")?;require(p.tempo_points.iter().any(|x|x.tick==tick),"missing tempo point")?;p.tempo_points.retain(|x|x.tick!=tick);},
                    Command::AddLane{name}=>{let id=p.id("lane")?;p.lanes.push(Lane{id,name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});},
                    Command::InsertLane{anchor,above,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        let index=p.lanes.iter().position(|l|l.id==anchor).ok_or("missing lane")?;
                        let loop_enabled=p.lanes[index].loop_enabled;
                        let id=p.id("lane")?;let name=format!("レイヤー {}",p.lanes.len()+1);
                        p.lanes.insert(index+if above {0}else{1},Lane{id,name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled,locked:false,legacy:Value::Null});
                    },
                    Command::SetLaneLock{id,locked,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        p.lanes.iter_mut().find(|l|l.id==id).ok_or("missing lane")?.locked=locked;
                    },
                    Command::RemoveLaneContents{id,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        require(p.lanes.len()>1&&p.lanes.iter().any(|l|l.id==id&&!l.locked),"last or locked lane")?;
                        // Like the legacy operation, never silently delete a folder tree.
                        require(!p.nodes.iter().any(|n|n.lane==id&&(n.folder()||n.parent.is_some()||n.locked)),"move folders, nested or locked clips before removing lane")?;
                        p.nodes.retain(|n|n.lane!=id);p.lanes.retain(|l|l.id!=id);p.daw_bus.routes.remove(&id);p.daw_saved_fx.retain(|e|e.lane.as_deref()!=Some(id.as_str()));
                    },
                    Command::RenameLane{id,name}=>{p.lanes.iter_mut().find(|l|l.id==id).ok_or("missing lane")?.name=name;},
                    Command::DeleteLane{id}=>{require(p.lanes.len()>1&&!p.nodes.iter().any(|n|n.lane==id)&&p.lanes.iter().any(|l|l.id==id&&!l.locked),"only empty unlocked lanes can be removed")?;p.lanes.retain(|l|l.id!=id);p.daw_bus.routes.remove(&id);},
                    Command::SetMix{id,gain,muted}=>{let l=p.lanes.iter_mut().find(|l|l.id==id).ok_or("missing lane")?;l.gain=gain;l.muted=muted;},
                    Command::SetLaneBalance{id,pan,solo}=>{let l=p.lanes.iter_mut().find(|l|l.id==id).ok_or("missing lane")?;l.pan=pan;l.solo=solo;},
                    Command::SetLaneLoop{id,enabled,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;let l=p.lanes.iter_mut().find(|l|l.id==id).ok_or("missing lane")?;require(!l.locked,"locked lane")?;l.loop_enabled=enabled;},
                    Command::PublishTetoScore{name,path,parent,start,expected_revision,expected_tick}=>{
                        require(expected_revision==self.revision&&expected_tick==self.tick&&start==expected_tick,"Teto draft target changed")?;
                        require(valid_name(&name)&&p.assets.len()<MAX_ITEMS&&p.nodes.len()<MAX_ITEMS&&std::path::Path::new(&path).is_absolute()&&std::path::Path::new(&path).extension().and_then(|x|x.to_str())==Some("mid"),"managed Teto MIDI required")?;
                        let file=std::fs::symlink_metadata(&path).map_err(|e|e.to_string())?;require(file.is_file()&&file.len()<=65536,"Teto draft file limit")?;
                        let score=midi::Score::read(&path)?;score.validate_teto_draft()?;
                        let duration=score.duration(p.tick_rate);let end=start.checked_add(duration).ok_or("Teto draft time overflow")?;
                        require(start>=0&&end<=MAX_TIME,"Teto draft placement range")?;
                        // Same ordinary non-loop lane selection as CreateMidiPlacement.
                        let lane=p.lanes.iter().find(|l|!l.locked&&!l.loop_enabled&&!p.nodes.iter().any(|n|n.parent==parent&&n.lane==l.id&&n.start<end&&start<n.end().unwrap_or(MAX_TIME))).map(|l|l.id.clone());
                        let lane=match lane{Some(id)=>id,None=>{require(p.lanes.len()<256,"lane limit")?;let id=p.id("lane")?;let name=format!("レイヤー {}",p.lanes.len()+1);p.lanes.insert(0,Lane{id:id.clone(),name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});id}};
                        p.placement_range(&parent,&lane,start,duration)?;
                        let asset=p.id("asset")?;let id=p.id("placement")?;
                        let mut legacy=score.metadata();legacy["midi_voice_provider"]=json!("OpenUtau");
                        p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"midi".into(),path,legacy});
                        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(asset),locked:false,visible:true,legacy:Value::Null});selected=Some(id);
                    },
                    Command::PublishDawMidiRecording{name,path,start,expected_revision,expected_tick}=>{
                        require(expected_revision==self.revision&&expected_tick.unwrap_or(start)==self.tick,"MIDI recording target changed")?;
                        selected=Some(media_source::add_midi_recording(&mut p,name,path,start)?);
                    },
                    Command::PublishDawRecording{name,path,start,expected_revision,expected_tick}=>{
                        require(expected_revision==self.revision&&expected_tick.unwrap_or(start)==self.tick,"recording target changed")?;
                        require(std::path::Path::new(&path).extension().and_then(|v|v.to_str())==Some("opus"),"recording must be Opus")?;
                        let id=media_source::add(&mut p,name,path,start,false)?;
                        let asset=p.node(&id)?.asset.clone().ok_or("missing recording")?;
                        let duration=p.node(&id)?.duration;let seconds=duration as f64/p.tick_rate as f64;
                        p.nodes.iter_mut().find(|n|n.id==id).unwrap().legacy=json!({"daw_recording":true});
                        let a=p.assets.iter_mut().find(|a|a.id==asset).unwrap();asset_meta(a).insert("audio_seconds".into(),json!(seconds));selected=Some(id);
                    },
                    Command::AddMediaSource{name,path,start,loop_enabled,expected_revision,original_path}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        let id=media_source::add(&mut p,name,path,start,loop_enabled)?;
                        if let Some(original)=original_path{require(original.len()<=32768,"media original path too long")?;let asset=p.node(&id)?.asset.clone().ok_or("missing media asset")?;let a=p.assets.iter_mut().find(|a|a.id==asset).ok_or("missing media asset")?;if original!=a.path{asset_meta(a).insert("media_original_path".into(),json!(original));}}
                        selected=Some(id);
                    },
                    Command::AddCaptureSource{name,source_id,start,expected_revision}=>{
                        require(expected_revision==self.revision&&start==self.tick,"capture placement target changed")?;
                        selected=Some(media_source::add_capture(&mut p,name,source_id,start)?);
                    },
                    Command::AddPuppetLiveSource607{name,source_id,model_asset,start,expected_revision}=>{
                        require(expected_revision==self.revision&&start==self.tick,"puppet live placement target changed")?;
                        let model=p.assets.iter().find(|a|a.id==model_asset&&a.kind=="puppet").ok_or("missing puppet asset")?;
                        puppet::validate_new(&model.path)?;
                        let id=media_source::add_capture(&mut p,name,source_id,start)?;
                        let asset=p.node(&id)?.asset.clone().ok_or("missing puppet live asset")?;
                        let a=p.assets.iter_mut().find(|a|a.id==asset).ok_or("missing puppet live asset")?;
                        asset_meta(a).insert("live_capture_v1".into(),json!("puppet607"));
                        asset_meta(a).insert("puppet_model_asset607".into(),json!(model_asset));selected=Some(id);
                    },
                    Command::AddWebSource{name,source_id,start,expected_revision}=>{
                        require(expected_revision==self.revision&&start==self.tick,"web placement target changed")?;
                        let id=media_source::add_capture(&mut p,name,source_id,start)?;
                        let asset=p.node(&id)?.asset.clone().ok_or("missing web asset")?;
                        let a=p.assets.iter_mut().find(|a|a.id==asset).ok_or("missing web asset")?;
                        asset_meta(a).insert("live_capture_v1".into(),json!("web"));selected=Some(id);
                    },
                    Command::AddPoolMediaSource{asset,start,expected_revision,expected_tick}=>{
                        require(expected_revision==self.revision&&expected_tick==self.tick&&start==expected_tick,"source placement target changed")?;
                        selected=Some(media_source::add_from_pool(&mut p,&asset,start)?);
                    },
                    Command::ReorderLane{id,delta,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        media_source::reorder_lane(&mut p,&id,delta)?;
                    },
                    Command::AddFolder{name,parent,lane,start,duration,folder_kind}=>{p.placement_range(&parent,&lane,start,duration)?;let id=p.id("folder")?;p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind,transform:visual::Transform::default(),id:id.clone(),name,parent,lane,start,duration,source_in:0,asset:None,locked:false,visible:true,legacy:Value::Null});selected=Some(id);},
                    Command::CreatePuppetPlacement606{name,path,parent,start,duration,expected_revision,expected_tick}=>{
                        require(expected_revision==self.revision&&expected_tick==self.tick,"puppet creation target changed")?;p.editable(&parent)?;require(p.node(&parent)?.folder(),"parent must be a folder")?;puppet::validate_new(&path)?;
                        let parent=Some(parent);let lane=p.auto_lane(&parent,start,duration)?;p.placement_range(&parent,&lane,start,duration)?;
                        let asset=p.id("asset")?;let id=p.id("placement")?;p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"puppet".into(),path,legacy:Value::Null});
                        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(asset),locked:false,visible:true,legacy:Value::Null});selected=Some(id);
                    },
                    Command::ImportPuppetPsd617{name,source,path,parent,start,duration,expected_revision,expected_tick}=>{
                        require(expected_revision==self.revision&&expected_tick==self.tick,"PSD puppet creation target changed")?;p.editable(&parent)?;require(p.node(&parent)?.folder(),"parent must be a folder")?;
                        let parent=Some(parent);let lane=p.auto_lane(&parent,start,duration)?;p.placement_range(&parent,&lane,start,duration)?;
                        photo_psd::convert_puppet617(&source,&path,&name)?;
                        let asset=p.id("asset")?;let id=p.id("placement")?;p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"puppet".into(),path,legacy:Value::Null});
                        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(asset),locked:false,visible:true,legacy:Value::Null});selected=Some(id);
                    },
                    Command::CreateMeshPlacement{name,path,mut parent,start,duration,expected_revision,expected_tick}=>{
                        require(expected_revision==self.revision&&expected_tick==self.tick&&mesh::is_native(&path),"mesh creation target changed / native mesh required")?;
                        let metadata=mesh::metadata(&path)?;let end=start.checked_add(duration).ok_or("mesh placement overflow")?;
                        require(start>=0&&duration>0&&end<=MAX_TIME,"mesh placement range")?;
                        if let Some(id)=&parent{p.editable(id)?;require(p.node(id)?.folder(),"parent must be a folder")?;}
                        if parent.is_none(){
                            let lane=p.auto_lane(&None,start,duration)?;
                            p.placement_range(&None,&lane,start,duration)?;
                            let id=p.id("folder")?;
                            // The same ordinary, mixed-material folder as the timeline uses.
                            let mut settings=scene_pose::SceneRender::default();
                            settings.light_strength=0.;
                            settings.extra_lights[0]=scene_pose::SceneLight{kind:scene_pose::LightKind::Point,location:[3.,-1.,2.5],strength:1.,..scene_pose::SceneLight::default()};
                            p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:Some("scene".into()),transform:visual::Transform::default(),id:id.clone(),name:"Scene".into(),parent:None,lane,start,duration,source_in:0,asset:None,locked:false,visible:true,legacy:json!({"scene_render_v1":settings})});
                            parent=Some(id);
                        }
                        let lane=p.auto_lane(&parent,start,duration)?;
                        p.placement_range(&parent,&lane,start,duration)?;
                        let asset=p.id("asset")?;let id=p.id("placement")?;p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"model3d".into(),path,legacy:metadata});
                        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(asset),locked:false,visible:true,legacy:Value::Null});selected=Some(id);
                    },
                    Command::ImportDeck560{name,start,slides,expected_revision,expected_tick}=>{require(expected_revision==self.revision&&expected_tick==self.tick,"deck import target changed")?;selected=Some(deck560::import(&mut p,name,start,slides)?);},
                    Command::AppendDeckSlide560{deck,slide,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;selected=Some(deck560::append(&mut p,&deck,slide)?);},
                    Command::AddDeckObject560{slide,element,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;selected=Some(deck560::add_object(&mut p,&slide,element)?);},
                    Command::UpdateDeckObject560{id,path,recipe,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;deck560::update_object(&mut p,&id,path,recipe)?;},
                    Command::SetDeckDuration560{id,duration,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;deck560::duration(&mut p,&id,duration)?;},
                    Command::EditDeckBatch561{slide,steps,expected_revision,expected_tick}=>{require(expected_revision==self.revision&&expected_tick==self.tick,"slide edit target changed")?;deck560::batch561(&mut p,&slide,steps)?;},
                    Command::FitDeck568{deck,duration,expected_revision,expected_tick}=>{require(expected_revision==self.revision&&expected_tick==self.tick,"deck fit target changed")?;deck560::fit568(&mut p,&deck,duration)?;},
                    Command::EditDeckMany567{deck,batches,expected_revision,expected_tick}=>{require(expected_revision==self.revision&&expected_tick==self.tick,"deck edit target changed")?;deck560::batch_many567(&mut p,&deck,batches)?;},
                    Command::ImportDeckNarrated567{name,start,slides,narrations,fit_duration570,expected_revision,expected_tick}=>{require(expected_revision==self.revision&&expected_tick==self.tick,"deck import target changed")?;selected=Some(deck560::import_narrated567(&mut p,name,start,slides,narrations,fit_duration570)?);},
                    Command::SetDeckMaster563{deck,master,updates,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;deck560::master563(&mut p,&deck,master,updates)?;},
                    Command::MoveDeckSlide562{id,index,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;deck560::move_slide562(&mut p,&id,index)?;selected=Some(id);},
                    Command::DuplicateDeckSlide562{id,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;selected=Some(deck560::duplicate_slide562(&mut p,&id)?);},
                    Command::SetDeckPush566{id,push,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;deck_motion566::set_push(&mut p,&id,push)?;},
                    Command::AnimateDeckSequence571{id,effects,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;deck_motion566::sequence571(&mut p,&id,effects)?;},
                    Command::AnimateDeckObject566{id,animation,ticks,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;deck_motion566::animate(&mut p,&id,animation,ticks)?;},
                    Command::MorphDeck566{id,ticks,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;deck_motion566::morph(&mut p,&id,ticks)?;},
                    Command::SetDeckConnector573{id,from,to,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;deck_connector573::set(&mut p,&id,from,to)?;},
                    Command::SetDeckSection565{id,section,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;deck560::section565(&mut p,&id,section)?;},
                    Command::SetDeckNotes560{id,notes,expected_revision}=>{require(expected_revision==self.revision,"deck edit revision changed")?;deck560::notes(&mut p,&id,notes)?;},
                    Command::CreateVectorPlacement{name,path,parent,start,duration,expected_revision,expected_tick}=>{
                        require(expected_revision==self.revision&&expected_tick==self.tick,"creation target changed")?;
                        let end=start.checked_add(duration).ok_or("creation time overflow")?;
                        require(start>=0&&duration>0&&end<=MAX_TIME,"creation time outside timeline")?;
                        if let Some(ref id)=parent{p.editable(id)?;require(p.node(id)?.folder(),"parent must be a folder")?;}
                        // All lanes are generic. Prefer an unlocked non-loop lane with
                        // room in this scope; if none exists, add a normal layer atomically.
                        let lane=p.lanes.iter().find(|l|!l.locked&&!l.loop_enabled&&!p.nodes.iter().any(|n|n.parent==parent&&n.lane==l.id&&n.start<end&&start<n.end().unwrap_or(MAX_TIME))).map(|l|l.id.clone());
                        let lane=match lane{Some(id)=>id,None=>{let id=p.id("lane")?;let name=format!("レイヤー {}",p.lanes.len()+1);p.lanes.insert(0,Lane{id:id.clone(),name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});id}};
                        p.placement_range(&parent,&lane,start,duration)?;
                        let asset=if let Some(path)=path{require(vector::is_native(&path),"native vector required")?;let legacy=vector::metadata(&path)?;let id=p.id("asset")?;p.assets.push(Asset{id:id.clone(),name:name.clone(),kind:"vector".into(),path,legacy});Some(id)}else{None};
                        let id=p.id(if asset.is_some(){"placement"}else{"folder"})?;
                        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name,parent,lane,start,duration,source_in:0,asset,locked:false,visible:true,legacy:Value::Null});selected=Some(id);
                    },
                    Command::CreateMidiPlacement{name,path,parent,start,bpm,program,lane,voice,chords,new_lane_bottom,expected_revision,expected_tick}=>{
                        require(expected_revision==self.revision&&expected_tick==self.tick,"creation target changed")?;
                        require(bpm.is_finite()&&(20.0..=300.0).contains(&bpm),"MIDI BPM range")?;
                        let mut score=if let Some(ref c)=chords{require(program.is_none()&&voice.is_none(),"chord score requires a melodic instrument")?;midi::chord_score(c,bpm)?}else{midi::Score::empty(bpm)};if let Some((ch,pg))=program{if ch!=9{score.set_program(ch,pg)?;}else{require(pg==0,"invalid drum program")?;}}let duration=score.duration(p.tick_rate);let end=start.checked_add(duration).ok_or("MIDI time overflow")?;
                        require(start>=0&&end<=MAX_TIME,"MIDI placement range")?;
                        require(!new_lane_bottom||lane.is_none(),"new lane conflicts with explicit lane")?;
                        let lane=if new_lane_bottom{None}else{lane.or_else(||p.lanes.iter().find(|l|!l.locked&&!l.loop_enabled&&!p.nodes.iter().any(|n|n.parent==parent&&n.lane==l.id&&n.start<end&&start<n.end().unwrap_or(MAX_TIME))).map(|l|l.id.clone()))};
                        let lane=match lane{Some(id)=>id,None=>{require(p.lanes.len()<256,"lane limit")?;let id=p.id("lane")?;let name=format!("レイヤー {}",p.lanes.len()+1);let entry=Lane{id:id.clone(),name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null};if new_lane_bottom{p.lanes.push(entry);}else{p.lanes.insert(0,entry);}id}};
                        require(!p.nodes.iter().any(|n|n.parent==parent&&n.lane==lane&&n.start<end&&start<n.end().unwrap_or(MAX_TIME)),"MIDI placement overlaps another clip")?;
                        p.placement_range(&parent,&lane,start,duration)?;
                        let asset=p.id("asset")?;let id=p.id("placement")?;
                        p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"midi".into(),path:path.clone(),legacy:{let mut m=score.metadata();if chords.is_some(){let mut d=midi::DawSettings::default();d.chord_track=true;m["midi_daw_settings"]=serde_json::to_value(d).map_err(|e|e.to_string())?;}if program==Some((9,0)){m["midi_default_channel"]=json!(9);}if let Some(v)=voice{require(matches!(v.as_str(),"OpenUtau"|"VOICEVOX"|"AivisSpeech"),"unknown voice provider")?;m["midi_voice_provider"]=json!(v);}m}});
                        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(asset),locked:false,visible:true,legacy:Value::Null});
                        p.validate()?;score.write_new(&path)?;selected=Some(id);
                    },
                    Command::ReplaceDawStretch{id,path,source_sha256,output_frames,expected_revision}=>{
                        require(expected_revision==self.revision&&self.selection.len()==1&&self.selection[0]==id,"warp edit selection or revision changed")?;p.editable(&id)?;p.time_movable(&id)?;
                        let n=p.node(&id)?.clone();require(n.source_in==0&&n.parent.is_none()&&!p.lanes.iter().any(|l|l.id==n.lane&&l.loop_enabled),"warp requires untrimmed non-loop root placement")?;
                        let old=n.asset.clone().ok_or("missing audio")?;let a=p.assets.iter().find(|a|a.id==old&&a.kind=="audio").ok_or("warp requires audio")?.clone();
                        let dst=std::path::Path::new(&path);require(dst.is_absolute()&&dst.extension().and_then(|x|x.to_str())==Some("opus"),"managed Opus output required")?;
                        wave::validate_stretch(std::path::Path::new(&a.path),dst,&source_sha256,output_frames)?;
                        let original=wave::media_duration(std::path::Path::new(&a.path),p.tick_rate)?;require(n.duration==original&&p.assets.len()<MAX_ITEMS,"warp requires full duration / asset limit")?;
                        let duration=media_source::duration_ticks(output_frames,48000,p.tick_rate)?;p.resize_midi_score(&id,original,duration)?;
                        let asset=p.id("asset")?;p.assets.push(Asset{id:asset.clone(),name:a.name,kind:"audio".into(),path,legacy:json!({"audio_seconds":output_frames as f64/48000.,"daw_stretch_parent":old,"GeneralPurpose":false})});p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(asset);selected=Some(id);
                    },
                    Command::ReplaceDawPitch{id,path,source_sha256,expected_revision}=>{
                        require(expected_revision==self.revision&&self.selection.len()==1&&self.selection[0]==id,"pitch edit selection or revision changed")?;p.editable(&id)?;
                        let n=p.node(&id)?;require(n.source_in==0&&n.parent.is_none(),"pitch edit requires untrimmed root placement")?;let old=n.asset.clone().ok_or("missing audio")?;let duration=n.duration;
                        let a=p.assets.iter().find(|a|a.id==old&&a.kind=="audio").ok_or("pitch edit requires audio")?.clone();
                        require(std::path::Path::new(&path).is_absolute()&&std::path::Path::new(&path).extension().and_then(|x|x.to_str())==Some("opus"),"managed Opus output required")?;
                        let frames=wave::validate_pitch_replacement(std::path::Path::new(&a.path),std::path::Path::new(&path),&source_sha256)?;
                        require(duration==wave::media_duration(std::path::Path::new(&a.path),p.tick_rate)?&&p.assets.len()<MAX_ITEMS,"pitch edit requires full duration / asset limit")?;
                        let asset=p.id("asset")?;p.assets.push(Asset{id:asset.clone(),name:a.name,kind:"audio".into(),path,legacy:json!({"audio_seconds":frames as f64/48000.,"daw_pitch_parent":old,"GeneralPurpose":false})});p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(asset);selected=Some(id);
                    },
                    Command::SetDawChordFollow{id,enabled,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;daw_chord_follow::set(&mut p,&id,enabled)?;},
                    Command::SetMidiPluginRender{id,path,source_sha256,label,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;let render=match (path,source_sha256,label){(Some(p),Some(h),Some(l))=>Some((p,h,l)),(None,None,None)=>None,_=>return Err("incomplete MIDI plugin render".into())};daw_freeze::set(&mut p,&id,render)?;
                    },
                    Command::SetMidiVoice585{id,voice,expected_revision}=>{
                        require(expected_revision==self.revision&&matches!(voice.as_str(),"OpenUtau"|"VOICEVOX"|"AivisSpeech"),"invalid vocal instrument / revision")?;
                        p.editable(&id)?;let old=p.node(&id)?.asset.clone().ok_or("missing MIDI placement")?;
                        let mut a=p.assets.iter().find(|a|a.id==old&&a.kind=="midi").ok_or("missing MIDI asset")?.clone();
                        let score=midi::Score::read(&a.path)?;require(score.notes.iter().all(|n|n.channel!=9)&&a.legacy.get("midi_default_channel").and_then(Value::as_u64)!=Some(9),"percussion cannot be a vocal instrument")?;
                        daw_chord_follow::set(&mut p,&id,false)?;
                        let fork=a.legacy.get("GeneralPurpose").and_then(Value::as_bool)==Some(true)||p.nodes.iter().any(|n|n.id!=id&&n.asset.as_deref()==Some(old.as_str()));
                        asset_meta(&mut a).remove(daw_freeze::KEY);asset_meta(&mut a).remove("midi_daw_settings");asset_meta(&mut a).remove("midi_voice_model592");if voice!="OpenUtau"{asset_meta(&mut a).remove("midi_expression600");}asset_meta(&mut a).insert("midi_voice_provider".into(),json!(voice));
                        if fork{require(p.assets.len()<MAX_ITEMS,"asset limit")?;a.id=p.id("asset")?;a.legacy["GeneralPurpose"]=json!(false);p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(a.id.clone());p.assets.push(a);}else{*p.assets.iter_mut().find(|v|v.id==old).unwrap()=a;}
                        selected=Some(id);
                    },
                    Command::SetMidiVoiceModel592{id,model,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;
                        let old=p.node(&id)?.asset.clone().ok_or("missing MIDI placement")?;
                        let mut a=p.assets.iter().find(|a|a.id==old&&a.kind=="midi").ok_or("missing MIDI asset")?.clone();
                        let provider=a.legacy.get("midi_voice_provider").and_then(Value::as_str).ok_or("not a vocal instrument")?;
                        require(matches!(provider,"VOICEVOX"|"AivisSpeech"|"OpenUtau"),"invalid vocal provider")?;
                        if let Some(m)=&model{
                            let fields=m.as_object().ok_or("invalid vocal model")?;
                            require(m.get("provider").and_then(Value::as_str)==Some(provider),"vocal provider mismatch")?;
                            if provider=="OpenUtau"{
                                require(fields.len()==4&&m.get("digest").and_then(Value::as_str).is_some_and(|h|h.len()==64&&h.bytes().all(|b|b.is_ascii_digit()||(b'a'..=b'f').contains(&b)))&&["singer","phonemizer"].iter().all(|k|m.get(*k).and_then(Value::as_str).is_some_and(|v|!v.is_empty()&&v.len()<=1024&&!v.chars().any(char::is_control))),"invalid UTAU model")?;
                            }else{
                                require(fields.len()==4&&m.get("id").and_then(Value::as_u64).is_some_and(|v|v<=u32::MAX as u64)&&m.get("name").and_then(Value::as_str).is_some_and(|v|!v.is_empty()&&v.chars().count()<=256&&!v.chars().any(char::is_control))&&m.get("native592").and_then(Value::as_bool).is_some_and(|v|!v||provider=="VOICEVOX"),"invalid speech model")?;
                            }
                        }
                        let fork=a.legacy.get("GeneralPurpose").and_then(Value::as_bool)==Some(true)||p.nodes.iter().any(|n|n.id!=id&&n.asset.as_deref()==Some(old.as_str()));
                        asset_meta(&mut a).remove(daw_freeze::KEY);asset_meta(&mut a).remove("midi_voice_model592");
                        if let Some(m)=model{asset_meta(&mut a).insert("midi_voice_model592".into(),m);}
                        if fork{require(p.assets.len()<MAX_ITEMS,"asset limit")?;a.id=p.id("asset")?;a.legacy["GeneralPurpose"]=json!(false);p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(a.id.clone());p.assets.push(a);}else{*p.assets.iter_mut().find(|v|v.id==old).unwrap()=a;}
                        selected=Some(id);
                    },
                    Command::SetMidiExpression600{id,note_id,expression,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;
                        let old=p.node(&id)?.asset.clone().ok_or("missing MIDI placement")?;
                        let mut a=p.assets.iter().find(|a|a.id==old&&a.kind=="midi").ok_or("missing MIDI asset")?.clone();
                        require(a.legacy.get("midi_voice_provider").and_then(Value::as_str)==Some("OpenUtau"),"OpenUtau expression only")?;
                        let score=midi::Score::read(&a.path)?;let note=score.notes.iter().find(|n|n.id==note_id).ok_or("missing expression note")?;
                        let key=expression_key600(note);let mut rows=a.legacy.get("midi_expression600").and_then(Value::as_object).cloned().unwrap_or_default();
                        if let Some(v)=expression{require(valid_expression600(&v),"invalid vocal expression")?;rows.insert(key,v);}else{rows.remove(&key);}
                        require(rows.len()<=1024,"expression note limit")?;
                        asset_meta(&mut a).remove(daw_freeze::KEY);if rows.is_empty(){asset_meta(&mut a).remove("midi_expression600");}else{asset_meta(&mut a).insert("midi_expression600".into(),Value::Object(rows));}
                        let fork=a.legacy.get("GeneralPurpose").and_then(Value::as_bool)==Some(true)||p.nodes.iter().any(|n|n.id!=id&&n.asset.as_deref()==Some(old.as_str()));
                        if fork{require(p.assets.len()<MAX_ITEMS,"asset limit")?;a.id=p.id("asset")?;a.legacy["GeneralPurpose"]=json!(false);p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(a.id.clone());p.assets.push(a);}else{*p.assets.iter_mut().find(|v|v.id==old).unwrap()=a;}
                        selected=Some(id);
                    },
                    Command::SetMidiDawSettings{id,settings,expected_revision}=>{
                        require(expected_revision==self.revision&&settings.valid(),"invalid DAW settings / revision")?;
                        for n in p.nodes.iter().filter(|n|n.asset.as_deref()==Some(id.as_str())){p.editable(&n.id)?;}
                        if let Some(path)=&settings.soundfont{midi::validate_soundfont(path,settings.soundfont_sha256.as_deref().ok_or("missing SF2 hash")?)?;}
                        let a=p.assets.iter_mut().find(|a|a.id==id&&a.kind=="midi").ok_or("missing MIDI asset")?;
                        asset_meta(a).remove(daw_freeze::KEY);
                        asset_meta(a).insert("midi_daw_settings".into(),serde_json::to_value(settings).map_err(|e|e.to_string())?);
                    },
                    Command::EditMidiPlacement{id,path,notes,program,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;
                        let old=p.node(&id)?.asset.clone().ok_or("missing MIDI placement")?;
                        let mut a=p.assets.iter().find(|a|a.id==old).ok_or("missing MIDI asset")?.clone();
                        require(a.kind=="midi"&&a.path!=path,"new MIDI file required")?;
                        let mut score=midi::Score::read(&a.path)?;let old_duration=score.duration(p.tick_rate);migrate_expression600(&mut a,&score.notes,&notes);score.notes=notes;if let Some((ch,program))=program{score.set_program(ch,program)?;}
                        let reparsed=midi::Score::parse(&score.bytes()?)?;
                        p.resize_midi_score(&id,old_duration,reparsed.duration(p.tick_rate))?;
                        let fork=a.legacy.get("GeneralPurpose").and_then(Value::as_bool)==Some(true)||p.nodes.iter().any(|n|n.id!=id&&n.asset.as_deref()==Some(old.as_str()));
                        let voice=a.legacy.get("midi_voice_provider").cloned();a.legacy=preserve_asset_label(&a.legacy,reparsed.metadata());if let Some(v)=voice{a.legacy["midi_voice_provider"]=v;}a.path=path.clone();
                        if fork{a.id=p.id("asset")?;a.legacy["GeneralPurpose"]=json!(false);p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(a.id.clone());p.assets.push(a);}else{*p.assets.iter_mut().find(|v|v.id==old).unwrap()=a;}
                        // Immutable versioned files remain available to Undo/Redo; only the asset record changes.
                        p.validate()?;score.write_new(&path)?;
                    },
                    Command::EditMidiAsset{id,path,notes,program,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        for n in p.nodes.iter().filter(|n|n.asset.as_deref()==Some(id.as_str())){p.editable(&n.id)?;}
                        let mut a=p.assets.iter().find(|a|a.id==id).ok_or("missing MIDI asset")?.clone();
                        require(a.kind=="midi"&&a.path!=path,"new MIDI file required")?;
                        let mut score=midi::Score::read(&a.path)?;let old_duration=score.duration(p.tick_rate);migrate_expression600(&mut a,&score.notes,&notes);score.notes=notes;if let Some((ch,pg))=program{score.set_program(ch,pg)?;}
                        let reparsed=midi::Score::parse(&score.bytes()?)?;let ids:Vec<String>=p.nodes.iter().filter(|n|n.asset.as_deref()==Some(id.as_str())).map(|n|n.id.clone()).collect();for node_id in ids{p.resize_midi_score(&node_id,old_duration,reparsed.duration(p.tick_rate))?;}let voice=a.legacy.get("midi_voice_provider").cloned();a.legacy=preserve_asset_label(&a.legacy,reparsed.metadata());if let Some(v)=voice{a.legacy["midi_voice_provider"]=v;}a.path=path.clone();*p.assets.iter_mut().find(|v|v.id==id).unwrap()=a;p.validate()?;score.write_new(&path)?;
                    },
                    Command::PublishSpeech{clips,parent,start,gap_ms,expected_revision,expected_tick}=>{
                        require(expected_revision==self.revision&&expected_tick==self.tick,"speech placement target changed")?;
                        require(!clips.is_empty()&&clips.len()<=100&&gap_ms<=5000&&start>=0,"speech batch range")?;
                        require(clips.iter().map(|c|c.text.chars().count()).sum::<usize>()<=12000,"speech script limit")?;
                        let gap=(i64::from(gap_ms)*p.tick_rate+999)/1000;
                        let mut at=start;let mut prepared=Vec::new();let mut paths=HashSet::new();let mut total=0i64;
                        for c in clips{
                            require(valid_name(&c.name)&&!c.text.trim().is_empty()&&matches!(c.provider.as_str(),"VOICEVOX"|"AivisSpeech"|"重音テト（話し声風）")&&c.path.len()<=32768&&paths.insert(c.path.clone()),"invalid speech clip")?;
                            let file=std::path::Path::new(&c.path);
                            require(file.extension().and_then(|v|v.to_str())==Some("opus"),"speech output must be Opus")?;
                            let duration=wave::media_duration(file,p.tick_rate)?;
                            total=total.checked_add(duration).ok_or("speech duration overflow")?;require(total<=p.tick_rate*300,"speech audio exceeds 300 seconds")?;
                            let end=at.checked_add(duration).ok_or("speech time overflow")?;require(end<=MAX_TIME,"speech outside timeline")?;
                            prepared.push((c,at,duration));at=end.checked_add(gap).ok_or("speech gap overflow")?;
                        }
                        let end=at-gap;let duration=end-start;
                        let lane=p.lanes.iter().find(|l|!l.locked&&!l.loop_enabled&&!p.nodes.iter().any(|n|n.parent==parent&&n.lane==l.id&&n.start<end&&start<n.end().unwrap_or(MAX_TIME))).map(|l|l.id.clone());
                        let lane=match lane{Some(id)=>id,None=>{let id=p.id("lane")?;let name=format!("レイヤー {}",p.lanes.len()+1);p.lanes.insert(0,Lane{id:id.clone(),name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});id}};
                        p.placement_range(&parent,&lane,start,duration)?;
                        for (c,at,duration) in prepared{
                            let asset=p.id("asset")?;let id=p.id("placement")?;
                            p.assets.push(Asset{id:asset.clone(),name:c.name.clone(),kind:"audio".into(),path:c.path,legacy:json!({"speech":{"provider":c.provider,"style_id":c.style_id,"text":c.text},"audio_seconds":duration as f64/p.tick_rate as f64})});
                            p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name:c.name,parent:parent.clone(),lane:lane.clone(),start:at,duration,source_in:0,asset:Some(asset),locked:false,visible:true,legacy:Value::Null});selected=Some(id);
                        }
                    },
                    Command::AddPlayableMedia{name,kind,path,original_path,expected_revision}=>{
                        require(expected_revision==self.revision&&valid_name(&name)&&matches!(kind.as_str(),"video"|"audio")&&original_path.len()<=32768,"media import target changed")?;
                        let (actual,_,mut legacy)=media_source::probe(&path,p.tick_rate)?;require(actual==kind.as_str(),"media kind mismatch")?;
                        legacy["media_import_revision"]=json!(if legacy["direct_backend"]==3 {250}else if legacy["direct_backend"]==2 {246}else if legacy["direct_backend"]==1 {245}else if legacy["direct_profile"]==true {244}else{242});if path!=original_path{legacy["media_original_path"]=json!(original_path);}
                        let id=p.id("asset")?;p.assets.push(Asset{id,name,kind,path,legacy});
                    },
                    Command::RepairPlayableMedia{id,old_path,path,expected_revision}=>{
                        require(expected_revision==self.revision,"media repair target changed")?;
                        let (actual,_,metadata)=media_source::probe(&path,p.tick_rate)?;
                        let a=p.assets.iter_mut().find(|a|a.id==id).ok_or("missing asset")?;
                        require(a.path==old_path&&matches!(actual,"video"|"audio")&&a.kind==actual,"media repair target changed")?;
                        let mut meta=a.legacy.as_object().cloned().unwrap_or_default();if let Some(v)=metadata.as_object(){meta.extend(v.clone());}
                        if path!=old_path{meta.entry("media_original_path".to_owned()).or_insert(json!(old_path));if meta.remove("VisionFrames458").is_some(){meta.remove("VisionDescription");meta.remove("VisionModel");meta.remove("VisionSourceStamp462");}}
                        let import_revision=if meta.get("direct_backend")==Some(&json!(3)){250}else if meta.get("direct_backend")==Some(&json!(2)){246}else if meta.get("direct_backend")==Some(&json!(1)){245}else if meta.get("direct_profile")==Some(&json!(true)){244}else{242};meta.insert("media_import_revision".into(),json!(import_revision));a.path=path;a.legacy=Value::Object(meta);
                    },
                    Command::AddAsset{name,kind,path}=>{require(docks::KINDS.contains(&kind.as_str())&&kind!="folder"&&!path.is_empty(),"unsupported asset kind/path")?;let id=p.id("asset")?;let legacy=if kind=="video"&&video::is_indexed(&path){let v=video::AviSource::open(&path)?;v.metadata()}else if kind=="vector"&&vector::is_native(&path){vector::metadata(&path)?}else if kind=="model3d"&&mesh::is_native(&path){mesh::metadata(&path)?}else if kind=="midi"{midi::metadata(&path)}else{Value::Null};p.assets.push(Asset{id,name,kind,path,legacy});},
                    Command::AddGeneratedMusic463{name,path,prompt_id,prompt,bpm,bars,program,notes,parts464,split465,expected_revision,lane,parent,start}=>{
                        require(expected_revision==self.revision&&valid_name(&name)&&valid_name(&prompt_id)&&!prompt.trim().is_empty()&&prompt.len()<=8192,"invalid generated MIDI / revision")?;
                        let dst=std::path::Path::new(&path);require(dst.is_absolute()&&dst.extension().and_then(|v|v.to_str())==Some("mid"),"managed MIDI output required")?;
                        if split465{
                            require(notes.is_empty()&&parent.is_none(),"split arrangement requires root timeline or pool")?;
                            let parts=parts464.as_ref().ok_or("split arrangement requires multiple parts")?;
                            let scores=midi::Score::generated_parts465(bpm,bars,program,parts)?;
                            let duration=scores[0].duration(p.tick_rate);
                            let mut lanes=Vec::new();
                            match (&lane,start){
                                (Some(anchor),Some(at))=>{
                                    let index=p.lanes.iter().position(|l|&l.id==anchor&&!l.locked&&!l.loop_enabled).ok_or("invalid arrangement lane")?;
                                    let end=at.checked_add(duration).ok_or("placement overflow")?;
                                    require(at>=0&&end<=MAX_TIME,"placement outside timeline")?;
                                    require(!p.nodes.iter().any(|n|&n.lane==anchor&&n.parent.is_none()&&n.start<end&&n.end().unwrap_or(MAX_TIME)>at),"generated MIDI would overlap a clip")?;
                                    require(p.lanes.len()+scores.len()-1<=256,"lane limit")?;
                                    lanes.push(anchor.clone());
                                    for i in 1..scores.len(){let id=p.id("lane")?;p.lanes.insert(index+i,Lane{id:id.clone(),name:["主旋律","ベース","ドラム"][i].into(),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});lanes.push(id);}
                                },(None,None)=>{},_=>return Err("incomplete arrangement placement".into())
                            }
                            let mut outputs=Vec::new();let mut ids=Vec::new();
                            for (i,score) in scores.iter().enumerate(){
                                let role=["主旋律","ベース","ドラム"][i];let part_name=format!("{}・{}",name,role);
                                let output=if i==0{path.clone()}else{dst.with_file_name(["score.mid","bass.mid","drums.mid"][i]).to_str().ok_or("invalid arrangement path")?.to_owned()};
                                require(!outputs.contains(&output)&&!p.assets.iter().any(|a|a.path==output)&&!std::path::Path::new(&output).exists(),"arrangement output already exists")?;
                                let mut legacy=score.metadata();legacy["midi_default_channel"]=json!([0,1,9][i]);
                                legacy["GenerationProvenance"]=json!({"provider":"AVS local LLM MIDI","prompt_id":prompt_id,"prompt":prompt,"arrangement_parts":scores.len(),"arrangement_part465":i,"arrangement_role465":role});
                                let id=p.id("asset")?;p.assets.push(Asset{id:id.clone(),name:part_name.clone(),kind:"midi".into(),path:output.clone(),legacy});outputs.push(output);
                                if let Some(at)=start{let lane=lanes[i].clone();p.placement_range(&None,&lane,at,duration)?;let placement=p.id("placement")?;p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:placement.clone(),name:part_name,parent:None,lane,start:at,duration,source_in:0,asset:Some(id),locked:false,visible:true,legacy:Value::Null});ids.push(placement);}
                            }
                            p.validate()?;
                            // create_new never replaces an existing file; undo retains successful media for redo.
                            let mut written=Vec::<String>::new();
                            for (score,output) in scores.iter().zip(outputs.iter()){
                                if let Err(err)=score.write_new(output){for file in written{let _=std::fs::remove_file(file);}return Err(err)}written.push(output.clone());
                            }
                            if !ids.is_empty(){duplicate_selection=Some(ids);}
                        }else{
                        let score=if let Some(parts)=&parts464{require(notes.is_empty(),"ambiguous generated MIDI parts")?;midi::Score::generated464(bpm,bars,program,parts)?}else{midi::Score::generated463(bpm,bars,program,&notes)?};let duration=score.duration(p.tick_rate);let mut legacy=score.metadata();
                        legacy["GenerationProvenance"]=json!({"provider":"AVS local LLM MIDI","prompt_id":prompt_id,"prompt":prompt,"arrangement_parts":parts464.as_ref().map_or(1,|p|p.len())});
                        let id=p.id("asset")?;p.assets.push(Asset{id:id.clone(),name:name.clone(),kind:"midi".into(),path:path.clone(),legacy});
                        match (lane,start){(Some(lane),Some(start))=>{
                            require(p.lanes.iter().any(|l|l.id==lane&&!l.loop_enabled),"generated MIDI requires non-loop lane")?;
                            p.placement_range(&parent,&lane,start,duration)?;let end=start.checked_add(duration).ok_or("placement overflow")?;
                            require(!p.nodes.iter().any(|n|n.lane==lane&&n.parent==parent&&n.start<end&&n.end().unwrap_or(MAX_TIME)>start),"generated MIDI would overlap a clip")?;
                            let placement=p.id("placement")?;p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:placement.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(id),locked:false,visible:true,legacy:Value::Null});selected=Some(placement);
                        },(None,None)=>require(parent.is_none(),"missing drop target")?,_=>return Err("incomplete generated MIDI placement".into())}
                        p.validate()?;score.write_new(&path)?;
                        }
                    },
                    Command::AddGeneratedVideo443{name,path,prompt_id,prompt,expected_revision,lane,parent,start}=>{
                        require(expected_revision==self.revision&&valid_name(&name)&&valid_name(&prompt_id)&&prompt.len()<=8192,"invalid generated video / revision")?;
                        let (actual,duration,mut legacy)=media_source::probe(&path,p.tick_rate)?;require(actual=="video","generated video format mismatch")?;
                        legacy["GenerationProvenance"]=json!({"provider":"AVS native diffusion video","prompt_id":prompt_id,"prompt":prompt});
                        let id=p.id("asset")?;p.assets.push(Asset{id:id.clone(),name:name.clone(),kind:"video".into(),path,legacy});
                        match(lane,start){(Some(lane),Some(start))=>{p.placement_range(&parent,&lane,start,duration)?;let end=start.checked_add(duration).ok_or("placement overflow")?;require(!p.nodes.iter().any(|n|n.lane==lane&&n.parent==parent&&n.start<end&&n.end().unwrap_or(MAX_TIME)>start),"generated video would overlap a clip")?;let placement=p.id("placement")?;p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:placement.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(id),locked:false,visible:true,legacy:Value::Null});selected=Some(placement);},(None,None)=>require(parent.is_none(),"missing drop target")?,_=>return Err("incomplete generated video placement".into())}
                    },
                    Command::AddGeneratedAudio470{name,path,prompt_id,prompt,expected_revision,lane,parent,start}=>{
                        require(expected_revision==self.revision&&valid_name(&name)&&valid_name(&prompt_id)&&prompt.len()<=8192,"invalid generated audio / revision")?;
                        let (actual,duration,mut legacy)=media_source::probe(&path,p.tick_rate)?;require(actual=="audio"&&std::path::Path::new(&path).extension().and_then(|v|v.to_str())==Some("wav")&&duration<=p.tick_rate*180,"generated audio format or duration mismatch")?;
                        legacy["GenerationProvenance"]=json!({"provider":"AVS internal workflow AUDIO","prompt_id":prompt_id,"prompt":prompt});
                        let id=p.id("asset")?;p.assets.push(Asset{id:id.clone(),name:name.clone(),kind:"audio".into(),path,legacy});
                        match(lane,start){(Some(lane),Some(start))=>{p.placement_range(&parent,&lane,start,duration)?;let end=start.checked_add(duration).ok_or("placement overflow")?;require(!p.nodes.iter().any(|n|n.lane==lane&&n.parent==parent&&n.start<end&&n.end().unwrap_or(MAX_TIME)>start),"generated audio would overlap a clip")?;let placement=p.id("placement")?;p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:placement.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(id),locked:false,visible:true,legacy:Value::Null});selected=Some(placement);},(None,None)=>require(parent.is_none(),"missing drop target")?,_=>return Err("incomplete generated audio placement".into())}
                    },
                    Command::AddGeneratedImage{name,path,prompt_id,prompt,expected_revision,lane,parent,start}=>{
                        require(expected_revision==self.revision&&valid_name(&name)&&valid_name(&prompt_id)&&prompt.len()<=8192,"invalid generated image / revision")?;
                        let dims=raster::validate_png(&path)?;let id=p.id("asset")?;p.assets.push(Asset{id:id.clone(),name:name.clone(),kind:"image".into(),path,legacy:json!({"GenerationProvenance":{"provider":"AVS internal workflow","prompt_id":prompt_id,"prompt":prompt},"width":dims[0],"height":dims[1]})});
                        match (lane,start){(Some(lane),Some(start))=>{let duration=p.tick_rate.checked_mul(5).ok_or("duration overflow")?;p.placement_range(&parent,&lane,start,duration)?;let end=start.checked_add(duration).ok_or("placement overflow")?;require(!p.nodes.iter().any(|n|n.lane==lane&&n.parent==parent&&n.start<end&&n.end().unwrap_or(MAX_TIME)>start),"generated image would overlap a clip")?;let placement=p.id("placement")?;p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:placement.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(id),locked:false,visible:true,legacy:Value::Null});selected=Some(placement);},(None,None)=>require(parent.is_none(),"missing drop target")?,_=>return Err("incomplete generated image placement".into())}

                    },
                    Command::SetMediaAnalysis{id,path,analysis,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        let a=p.assets.iter_mut().find(|a|a.id==id).ok_or("missing asset")?;require(matches!(a.kind.as_str(),"audio"|"video")&&a.path==path,"analysis target changed")?;
                        let duration=analysis["duration"].as_f64().ok_or("missing duration")?;let peak=analysis["peak"].as_f64().ok_or("missing peak")?;
                        require(duration.is_finite()&&duration>0.&&duration<=3600.&&peak.is_finite()&&(0. ..=1.).contains(&peak),"invalid analysis duration/peak")?;
                        require(analysis.as_object().is_some_and(|m|m.len()==5)&&analysis["model"].as_str().is_some_and(|v|v.len()<=512),"invalid analysis fields")?;
                        for (key,limit) in [("silence",7200),("segments",6000)]{let list=analysis[key].as_array().ok_or("missing intervals")?;require(list.len()<=limit,"interval limit")?;let mut prev=0.;let mut total=0;for v in list{let start=v["start"].as_f64().ok_or("invalid start")?;let end=v["end"].as_f64().ok_or("invalid end")?;require(start>=prev&&start>=0.&&end>start&&end<=duration&&v.as_object().is_some_and(|m|m.len()==if key=="segments"{3}else{2}),"invalid interval")?;prev=start;if key=="segments"{let text=v["text"].as_str().ok_or("missing text")?;total+=text.len();require(!text.trim().is_empty()&&text.len()<=16000&&total<=1440000&&!text.contains('\0'),"invalid text")?;}}}
                        asset_meta(a).insert("MediaAnalysis".into(),analysis);
                    },
                    Command::AddReferenceImage{name,path,provenance,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        require(valid_name(&name),"invalid reference name")?;
                        let fields=provenance.as_object().ok_or("invalid reference provenance")?;
                        require(fields.len()==6&&["image_url","source_url","license","author","provider","title"].iter().all(|key|fields.get(*key).and_then(Value::as_str).is_some_and(|v|v.len()<=8192)),"invalid reference fields")?;
                        require(["image_url","source_url"].iter().all(|key|fields[*key].as_str().unwrap().starts_with("https://"))&&matches!(fields["provider"].as_str(),Some("Commons"|"Openverse"|"article")),"invalid reference source")?;
                        let source=fields["source_url"].clone();let dims=raster::validate_png(&path)?;let id=p.id("asset")?;
                        p.assets.push(Asset{id,name,kind:"image".into(),path,legacy:json!({"ReferenceProvenance":provenance,"Source":source,"width":dims[0],"height":dims[1]})});
                    },
                    Command::SetVideoVision458{id,path,description,model,frames,source_stamp462,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        require(!description.trim().is_empty()&&description.len()<=8192&&valid_name(&model),"invalid vision description")?;
                        let rows=frames.as_array().ok_or("invalid vision frames")?;
                        let limit=if let Some(stamp)=&source_stamp462{require(stamp.len()==64&&stamp.bytes().all(|b|b.is_ascii_hexdigit()),"invalid vision source stamp")?;32}else{4};
                        require(!rows.is_empty()&&rows.len()<=limit,"vision frame count")?;
                        let mut previous=None;
                        for row in rows{let t=row["time_us"].as_u64().ok_or("vision frame time")?;let text=row["text"].as_str().ok_or("vision frame text")?;
                         require(row.as_object().is_some_and(|m|m.len()==2)&&t<3_600_000_000_000&&previous.map_or(true,|p|p<t)&&!text.trim().is_empty()&&text.chars().count()<=350,"invalid vision frame")?;previous=Some(t);}
                        let a=p.assets.iter_mut().find(|a|a.id==id).ok_or("missing asset")?;
                        require(a.kind=="video"&&a.path==path,"vision target changed")?;
                        let m=asset_meta(a);m.insert("VisionDescription".into(),json!(description));m.insert("VisionModel".into(),json!(model));m.insert("VisionFrames458".into(),frames);if let Some(stamp)=source_stamp462{m.insert("VisionSourceStamp462".into(),json!(stamp));}else{m.remove("VisionSourceStamp462");}
                    },
                    Command::SetVisionDescription{id,path,description,model,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        require(!description.trim().is_empty()&&description.len()<=8192&&valid_name(&model),"invalid vision description")?;
                        let a=p.assets.iter_mut().find(|a|a.id==id).ok_or("missing asset")?;
                        require(a.kind=="image"&&a.path==path,"vision target changed")?;
                        let m=asset_meta(a);m.insert("VisionDescription".into(),json!(description));m.insert("VisionModel".into(),json!(model));
                    },
                    Command::SetAssetActions{id,library,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;require(library.valid(),"invalid asset action library")?;
                        let a=p.assets.iter_mut().find(|a|a.id==id).ok_or("missing asset")?;
                        asset_meta(a).insert("asset_actions".into(),serde_json::to_value(library).map_err(|e|e.to_string())?);
                    },
                    Command::SetAssetLabel{id,label,description,mood,usage,tags,source,generic,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        require(valid_name(&label)&&[&description,&mood,&usage,&tags,&source].iter().all(|v|v.len()<=8192),"invalid asset label")?;
                        let a=p.assets.iter_mut().find(|a|a.id==id).ok_or("missing asset")?;
                        a.name=label.trim().to_owned();let m=asset_meta(a);
                        for (key,value) in [("Label",label.trim().to_owned()),("Description",description),("Mood",mood),("Usage",usage),("Tags",tags),("Source",source),("LabelAuthor","manual".into())]{m.insert(key.into(),json!(value));}
                        m.insert("Labeled".into(),json!(true));m.insert("GeneralPurpose".into(),json!(generic));
                    },
                    Command::RemovePoolAsset{id,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        require(p.assets.iter().any(|a|a.id==id),"missing asset")?;
                        // A placement must retain its referenced asset. Never delete media bytes.
                        if p.nodes.iter().any(|n|n.asset.as_deref()==Some(id.as_str())) {
                            let a=p.assets.iter_mut().find(|a|a.id==id).unwrap();
                            asset_meta(a).insert("PoolRemoved".into(),json!(true));
                        } else {p.assets.retain(|a|a.id!=id);}
                    },
                    Command::SetAssetGeneric{id,generic,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        let a=p.assets.iter_mut().find(|a|a.id==id).ok_or("missing asset")?;
                        require(!generic||a.legacy.get("Labeled").and_then(Value::as_bool)==Some(true),"label required for general pool")?;
                        asset_meta(a).insert("GeneralPurpose".into(),json!(generic));
                    },
                    Command::ClearAssetLabel{id,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        let a=p.assets.iter_mut().find(|a|a.id==id).ok_or("missing asset")?;let m=asset_meta(a);
                        m.insert("Labeled".into(),json!(false));m.insert("LabelAuthor".into(),json!(""));
                    },
                    Command::ReplaceVector{id,path,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        let old=p.assets.iter().find(|a|a.id==id).ok_or("missing vector asset")?;
                        require(old.kind=="vector"&&vector::is_native(&old.path)&&vector::is_native(&path)&&old.path!=path,"requires a new native vector file")?;
                        for n in &p.nodes{if n.asset.as_deref()==Some(id.as_str()){p.editable(&n.id)?;}}
                        let meta=vector::metadata(&path)?;let a=p.assets.iter_mut().find(|a|a.id==id).unwrap();a.path=path;a.legacy=preserve_asset_label(&a.legacy,meta);
                    },
                    Command::ReplaceMesh{id,path,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        let old=p.assets.iter().find(|a|a.id==id).ok_or("missing mesh asset")?;
                        require(old.kind=="model3d"&&mesh::is_native(&old.path)&&mesh::is_native(&path)&&old.path!=path,"requires a new native mesh file")?;
                        for n in &p.nodes{if n.asset.as_deref()==Some(id.as_str()){p.editable(&n.id)?;}}
                        let meta=mesh::metadata(&path)?;let a=p.assets.iter_mut().find(|a|a.id==id).unwrap();a.path=path;a.legacy=preserve_asset_label(&a.legacy,meta);
                    },
                    Command::ReplaceMeshPlacement{id,path,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;replace_mesh_placement(&mut p,id,path)?;},
                    Command::ReplaceMeshPlacements{folder,edits,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;p.editable(&folder)?;require(p.node(&folder)?.folder()&&!edits.is_empty()&&edits.len()<=32,"invalid batch mesh edit")?;let scope=p.descendants(&folder);let mut seen=HashSet::new();for e in edits{require(scope.contains(&e.id)&&seen.insert(e.id.clone()),"invalid batch mesh placement")?;replace_mesh_placement(&mut p,e.id,e.path)?;}},
                    Command::ReplacePuppetPlacement{id,path,expected_revision,append_texture}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;
                        let n=p.node(&id)?;require(n.parent.is_some(),"2D model requires focused folder")?;
                        let old_id=n.asset.clone().ok_or("missing puppet placement")?;
                        let mut a=p.assets.iter().find(|a|a.id==old_id).ok_or("missing puppet asset")?.clone();
                        require(a.kind=="puppet"&&a.path!=path,"requires a different INP model")?;
                        if append_texture{puppet::validate_append(&a.path,&path)?;}else{puppet::validate_edit(&a.path,&path)?;}a.path=path;a.id=p.id("asset")?;
                        p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(a.id.clone());p.assets.push(a);
                    },
                    Command::AddCompositePaint{..}=>return Err("independent play-view paint is retired; paint a placement instead".into()),
                    Command::PaintPlacements{edits,expected_revision,expected_tick,duration}=>{
                        require(expected_revision==self.revision&&expected_tick==self.tick,"paint revision/time changed")?;
                        placement_paint::apply(&mut p,self.tick,duration,edits)?;
                    },
                    // A PhotoCraft document is an ordinary folder and an ordinary image placement.
                    // Both are committed in one edit, with one undo step and no overlapping root overwrite.
                    Command::PhotoSmartEdit{id,action,path,expected_revision}=>{require(expected_revision==self.revision,"smart object revision changed")?;selected=Some(photo_smart::edit(&mut p,&id,&action,path)?);},
                    Command::ImportPhotoPsd{name,source,output,start,duration,expected_revision}=>{require(expected_revision==self.revision,"PSD import revision changed")?;selected=Some(photo_psd::import(&mut p,name,&source,&output,start,duration)?);},
                    Command::CreatePhotoDocument{name,path,start,duration,expected_revision}=>{
                        require(expected_revision==self.revision,"photo document revision changed")?;
                        require(!name.trim().is_empty()&&name.len()<=512,"invalid photo document name")?;
                        let dims=raster::validate_png(&path)?;
                        let lane=p.auto_lane(&None,start,duration)?;
                        p.placement_range(&None,&lane,start,duration)?;
                        let folder=p.id("folder")?;let asset=p.id("asset")?;let id=p.id("image-layer")?;
                        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:Some("image".into()),transform:visual::Transform::default(),id:folder.clone(),name:name.clone(),parent:None,lane:lane.clone(),start,duration,source_in:0,asset:None,locked:false,visible:true,legacy:json!({"photo_document_v1":{"width":dims[0],"height":dims[1]}})});
                        p.assets.push(Asset{id:asset.clone(),name:"レイヤー 1".into(),kind:"image".into(),path,legacy:json!({"paint_layer":true,"width":dims[0],"height":dims[1]})});
                        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name:"レイヤー 1".into(),parent:Some(folder),lane,start,duration,source_in:0,asset:Some(asset),locked:false,visible:true,legacy:json!({"image_layer":true})});
                        selected=Some(id);
                    },
                    Command::CropPhotoDocument{folder,rect,edits,expected_revision}=>{
                        require(expected_revision==self.revision,"photo crop revision changed")?;
                        photo_document_crop::apply(&mut p,&folder,rect,edits)?;
                    },
                    Command::MergePhotoLayers{folder,ids,visible_only,path,expected_revision}=>{
                        require(expected_revision==self.revision,"photo merge revision changed")?;
                        selected=Some(photo_document_crop::merge(&mut p,&folder,ids,visible_only,path)?);
                    },
                    Command::SetPhotoLayerLock{id,locked,expected_revision}=>{
                        require(expected_revision==self.revision,"photo layer revision changed")?;
                        let n=p.node(&id)?;
                        let parent=n.parent.as_deref().ok_or("photo layer requires folder")?;
                        p.editable(parent)?;
                        require(!p.lanes.iter().any(|l|l.id==n.lane&&l.locked),"locked lane")?;
                        require(n.asset.as_ref().is_some_and(|a|p.assets.iter().any(|x|&x.id==a&&matches!(x.kind.as_str(),"image"|photo_adjustment::KIND))),"image layer required")?;
                        p.nodes.iter_mut().find(|n|n.id==id).unwrap().locked=locked;
                    },
                    Command::AddImageLayer{name,path,parent,lane,start,duration,gradient,rendered_path,expected_revision,graphic930}=>{
                        if let Some(rev)=expected_revision{require(rev==self.revision,"edit revision changed")?;}
                        require(gradient.is_some()==rendered_path.is_some(),"incomplete gradient layer")?;
                        if let Some(ref recipe)=gradient{require(expected_revision.is_some()&&recipe.is_gradient_fill(),"invalid gradient fill layer")?;}
                        require(!name.trim().is_empty()&&name.len()<=512,"invalid image layer name")?;
                        let dims=raster::validate_png(&path)?;
                        let parent=Some(parent);
                        p.placement_range(&parent,&lane,start,duration)?;
                        let folder=p.node(parent.as_deref().unwrap())?;
                        require(folder.folder(),"image canvas parent must be a timeline folder")?;
                        if let Some(ref g)=graphic930{require(expected_revision.is_some()&&g.valid()&&gradient.is_none()&&folder.folder_kind.as_deref()==Some("image"),"invalid editable photo graphic")?;}
                        if gradient.is_some()||graphic930.is_some(){let doc=&folder.legacy["photo_document_v1"];require(doc["width"].as_u64()==Some(u64::from(dims[0]))&&doc["height"].as_u64()==Some(u64::from(dims[1])),"gradient fill must match document dimensions")?;}
                        let asset_id=p.id("asset")?;
                        let node_id=p.id("image-layer")?;
                        let mut legacy=json!({"paint_layer":true,"width":dims[0],"height":dims[1]});
                        if let Some(g)=graphic930{legacy[photo_graphic930::KEY]=json!(g);}
                        p.assets.push(Asset{id:asset_id.clone(),name:name.clone(),kind:"image".into(),path:path.clone(),legacy});
                        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:node_id.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(asset_id),locked:false,visible:true,legacy:json!({"image_layer":true})});
                        if let (Some(recipe),Some(rendered))=(gradient,rendered_path){photo_effect::set(&mut p,&node_id,&path,rendered,recipe)?;}
                        selected=Some(node_id);
                    },
                    Command::ReplaceImage{id,path,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        raster::validate_png(&path)?;
                        let old=p.assets.iter().find(|a|a.id==id).ok_or("missing image asset")?;
                        require(old.kind=="image"&&old.path!=path,"requires a different PNG image asset")?;photo_effect::require_flat(old)?;
                        let placements:Vec<_>=p.nodes.iter().filter(|n|n.asset.as_deref()==Some(id.as_str())).map(|n|n.id.clone()).collect();
                        require(!placements.is_empty(),"image asset has no timeline placement")?;
                        for placement in &placements{p.editable(placement)?;}
                        let a=p.assets.iter_mut().find(|a|a.id==id).unwrap();a.path=path;let m=asset_meta(a);m.remove("VisionDescription");m.remove("VisionModel");
                    },
                    Command::ReplaceImageLayer{id,path,expected_revision,graphic930}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        p.editable(&id)?;
                        let n=p.node(&id)?;
                        require(n.parent.is_some(),"image canvas requires a folder layer")?;
                        let asset_id=n.asset.clone().ok_or("missing layer asset")?;
                        let mut asset=p.assets.iter().find(|a|a.id==asset_id).ok_or("missing image asset")?.clone();
                        require(asset.kind=="image"&&asset.path!=path,"requires a different PNG image asset")?;photo_effect::require_unfiltered(&asset)?;
                        let dims=raster::validate_png(&path)?;
                        let was_graphic=asset.legacy.get(photo_graphic930::KEY).is_some();
                        require(was_graphic==graphic930.is_some(),"editable graphic must be edited through its editor")?;
                        if let Some(ref g)=graphic930 {
                            require(g.valid()&&asset.legacy["width"].as_u64()==Some(u64::from(dims[0]))&&asset.legacy["height"].as_u64()==Some(u64::from(dims[1])),"invalid graphic or mismatched canvas dimensions")?;
                        }
                        // A canvas edit belongs to the placement, not every reference to its asset.
                        // Preserve the original in the pool and detach the edited layer when shared.
                        let shared=p.nodes.iter().filter(|n|n.asset.as_deref()==Some(asset_id.as_str())).count()>1;
                        asset.path=path;asset.legacy=preserve_asset_label(&asset.legacy,json!({"paint_layer":true,"width":dims[0],"height":dims[1]}));
                        if let Some(g)=graphic930{asset.legacy[photo_graphic930::KEY]=json!(g);}
                        if shared {
                            asset.id=p.id("asset")?;
                            p.nodes.iter_mut().find(|n|n.id==id).unwrap().asset=Some(asset.id.clone());
                            p.assets.push(asset);
                        } else {
                            *p.assets.iter_mut().find(|a|a.id==asset_id).unwrap()=asset;
                        }
                    },
                    Command::SetPhotoEffect{id,source_path,path,recipe,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        require(p.node(&id)?.asset.as_ref().and_then(|key|p.assets.iter().find(|a|&a.id==key)).is_some_and(|a|a.legacy.get(photo_graphic930::KEY).is_none()),"raster effect not available on editable graphic")?;
                        photo_effect::set(&mut p,&id,&source_path,path,recipe)?;
                    },
                    Command::PhotoEffectState{id,action,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        photo_effect::state(&mut p,&id,&action)?;
                    },
                    Command::SwapImageLayers{id,other,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        require(id!=other,"same layer")?;p.editable(&id)?;p.editable(&other)?;
                        let a=p.nodes.iter().position(|n|n.id==id).ok_or("missing layer")?;
                        let b=p.nodes.iter().position(|n|n.id==other).ok_or("missing layer")?;
                        let (x,y)=(&p.nodes[a],&p.nodes[b]);
                        require(x.parent.is_some()&&x.parent==y.parent&&x.lane==y.lane,"same folder and lane required")?;
                        let is_image=|n:&Node|n.asset.as_ref().is_some_and(|id|p.assets.iter().any(|a|&a.id==id&&matches!(a.kind.as_str(),"image"|photo_adjustment::KIND)));
                        require(is_image(x)&&is_image(y),"image layers required")?;
                        require(!p.nodes[a.min(b)+1..a.max(b)].iter().any(|n|n.lane==x.lane),"adjacent lane placements required")?;
                        p.nodes.swap(a,b);
                    },
                    Command::ReorderImageLayer{id,target,above,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        require(id!=target,"same layer")?;p.editable(&id)?;p.editable(&target)?;
                        let a=p.nodes.iter().position(|n|n.id==id).ok_or("missing layer")?;
                        let b=p.nodes.iter().position(|n|n.id==target).ok_or("missing target")?;
                        let x=&p.nodes[a];let y=&p.nodes[b];
                        require(x.parent.is_some()&&x.parent==y.parent&&x.lane==y.lane,"same folder and lane required")?;
                        let slots:Vec<usize>=(a.min(b)..=a.max(b)).filter(|i|p.nodes[*i].lane==x.lane).collect();
                        for i in &slots{let n=&p.nodes[*i];require(n.parent==x.parent&&n.asset.as_ref().is_some_and(|asset|p.assets.iter().any(|a|&a.id==asset&&matches!(a.kind.as_str(),"image"|photo_adjustment::KIND))),"only contiguous sibling image layers can be reordered")?;p.editable(&n.id)?;}
                        // Stack order is back to front; the UI is front to back. Preserve all unrelated slots.
                        let mut ordered:Vec<Node>=slots.iter().map(|i|p.nodes[*i].clone()).collect();
                        let from=ordered.iter().position(|n|n.id==id).ok_or("missing source")?;
                        let moved=ordered.remove(from);let to=ordered.iter().position(|n|n.id==target).ok_or("missing target")?;
                        ordered.insert(to+if above{1}else{0},moved);
                        for (i,n) in slots.into_iter().zip(ordered){p.nodes[i]=n;}
                    },
                    Command::SetFolderTimeLock{id,locked,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;
                        require(p.node(&id)?.folder(),"time lock requires folder")?;
                        p.nodes.iter_mut().find(|n|n.id==id).unwrap().time_locked=locked;
                    },
                    Command::SetFolderKind{id,folder_kind,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;require(p.node(&id)?.folder(),"folder required")?;p.nodes.iter_mut().find(|n|n.id==id).unwrap().folder_kind=folder_kind;
                    },
                    Command::SetNodeVisibility{id,visible,expected_revision}=>{
                        require(expected_revision.map_or(true,|r|r==self.revision),"edit revision changed")?;
                        p.editable(&id)?;
                        p.nodes.iter_mut().find(|n|n.id==id).ok_or("node not found")?.visible=visible;
                    },
                    Command::SetClipMedia{id,fade_in,fade_out,display,speed_start,speed_end,preserve_pitch,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;let old=p.node(&id)?.clone();
                        let asset=p.assets.iter().find(|a|Some(&a.id)==old.asset.as_ref()).ok_or("media asset missing")?;
                        require(matches!(asset.kind.as_str(),"audio"|"video"),"audio/video placement required")?;
                        let mut data=clip_media430::params(&old);let mut duration=old.duration;
                        if let Some(v)=preserve_pitch{data["preserve_pitch"]=json!(v);}
                        if let Some(v)=display{require(matches!(v.as_str(),"split"|"frames"|"wave"),"invalid clip display")?;data["display"]=json!(v);}
                        if speed_start.is_some()||speed_end.is_some(){
                            require(!p.lanes.iter().any(|l|l.id==old.lane&&l.loop_enabled),"disable lane loop before changing speed")?;
                            let prev=clip_media430::speed(&old);let a=speed_start.unwrap_or(prev.0);let b=speed_end.unwrap_or(prev.1);
                            require(a.is_finite()&&b.is_finite()&&(0.125..=8.).contains(&a)&&(0.125..=8.).contains(&b),"speed range 0.125–8")?;
                            let span=clip_media430::map(old.duration as f64,old.duration as f64,prev);duration=(span/((a+b)*0.5)).round().max(1.) as i64;
                            require(duration<=MAX_TIME,"speed duration limit")?;let end=old.start.checked_add(duration).ok_or("speed duration overflow")?;
                            require(!p.nodes.iter().any(|n|n.id!=id&&n.lane==old.lane&&n.parent==old.parent&&n.start<end&&n.end().unwrap_or(MAX_TIME)>old.end().unwrap_or(0)&&n.start>=old.end().unwrap_or(0)),"speed would overlap next clip")?;
                            p.placement_range(&old.parent,&old.lane,old.start,duration)?;data["speed_start"]=json!(a);data["speed_end"]=json!(b);
                        }
                        for (k,v) in [("fade_in",fade_in),("fade_out",fade_out)]{if let Some(v)=v{require((0..=duration).contains(&v),"fade exceeds duration")?;data[k]=json!(v);}}
                        let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();n.duration=duration;clip_media430::put(n,data);
                    },
                    Command::SeparateVideoAudio{id,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;let old=p.node(&id)?.clone();require(!clip_media430::audio_disabled(&old),"audio already separated")?;
                        let video=p.assets.iter().find(|a|Some(&a.id)==old.asset.as_ref()).ok_or("video missing")?.clone();require(video.kind=="video"&&crate::video::is_indexed(&video.path),"indexed video required")?;
                        let pcm_len=crate::video::AviSource::open(&video.path)?.pcm_len();require(pcm_len>0,"video has no audio")?;
                        require(p.lanes.len()<256,"lane limit")?;let li=p.lanes.iter().position(|l|l.id==old.lane).ok_or("missing lane")?;
                        let lane=p.id("lane")?;let asset=p.id("asset")?;let aid=p.id("placement")?;let name="分離音声".to_owned();
                        let repeat=p.lanes[li].loop_enabled;p.lanes.insert(li+1,Lane{id:lane.clone(),name:name.clone(),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:repeat,locked:false,legacy:Value::Null});
                        p.assets.push(Asset{id:asset.clone(),name:name.clone(),kind:"audio".into(),path:video.path.clone(),legacy:json!({"audio_seconds":pcm_len as f64/(48000.*4.),"separated_video_audio":true})});
                        let mut audio=old.clone();audio.id=aid.clone();audio.name=name;audio.lane=lane;audio.asset=Some(asset);audio.transform_keys.clear();audio.transform=visual::Transform::default();audio.legacy=Value::Null;let data=clip_media430::params(&old);clip_media430::put(&mut audio,data);
                        let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();let mut data=clip_media430::params(n);data["audio_disabled"]=json!(true);clip_media430::put(n,data);p.nodes.push(audio);selected=Some(aid);
                    },
                    Command::Place{asset,parent,lane,start,duration,expected_revision,overwrite}=>{require(expected_revision.map_or(true,|r|r==self.revision),"edit revision changed")?;p.placement_range(&parent,&lane,start,duration)?;let name=p.assets.iter().find(|a|a.id==asset).ok_or("missing asset")?.name.clone();let id=p.id("placement")?;p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(asset),locked:false,visible:true,legacy:Value::Null});if overwrite{p.overwrite_placements(&HashSet::from([id.clone()]))?;}selected=Some(id);},
                    Command::PlaceAuto{asset,parent,start,duration,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        let end=start.checked_add(duration).ok_or("placement overflow")?;require(start>=0&&duration>0&&end<=MAX_TIME,"placement outside timeline")?;
                        let lane=p.lanes.iter().find(|l|!l.locked&&!p.nodes.iter().any(|n|n.parent==parent&&n.lane==l.id&&n.start<end&&n.end().unwrap_or(MAX_TIME)>start)).map(|l|l.id.clone());
                        let lane=match lane{Some(id)=>id,None=>{require(p.lanes.len()<256,"lane limit")?;let id=p.id("lane")?;p.lanes.insert(0,Lane{id:id.clone(),name:format!("レイヤー {}",p.lanes.len()+1),gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});id}};
                        p.placement_range(&parent,&lane,start,duration)?;let name=p.assets.iter().find(|a|a.id==asset).ok_or("missing asset")?.name.clone();let id=p.id("placement")?;
                        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name,parent,lane,start,duration,source_in:0,asset:Some(asset),locked:false,visible:true,legacy:Value::Null});selected=Some(id);
                    },
                    Command::ScaleFolder{id,start,duration,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;p.scale_folder(&id,start,duration)?;},
                    Command::Delete{ids}=>{let mut all=HashSet::new();for id in ids{p.editable(&id)?;all.extend(p.descendants(&id));}for id in &all{p.editable(id)?;}photo_clip::release_deleted(&mut p,&all)?;p.nodes.retain(|n|!all.contains(&n.id));},
                    Command::Rename{id,name}=>{p.editable(&id)?;p.nodes.iter_mut().find(|n|n.id==id).unwrap().name=name;},
                    Command::Move{ids,delta,lane_delta,expected_revision,overwrite,new_lane}=>{
                        require(expected_revision.map_or(true,|r|r==self.revision),"edit revision changed")?;
                        require(!ids.is_empty(),"empty selection")?;
                        let selected_ids:HashSet<_>=ids.iter().cloned().collect();
                        let mut all=HashSet::new();let mut assignments=HashMap::new();
                        if new_lane{
                            require(ids.len()==1&&lane_delta==0&&!overwrite,"new lane requires one placement and no overwrite")?;
                            let n=p.node(&ids[0])?;require(n.parent.is_none(),"new lane requires root placement")?;
                            let lane=p.id("lane")?;let name=format!("レイヤー {}",p.lanes.len()+1);
                            p.lanes.push(Lane{id:lane.clone(),name,gain:1.,muted:false,pan:0.,solo:false,loop_enabled:false,locked:false,legacy:Value::Null});
                            assignments.insert(ids[0].clone(),lane);
                        }
                        for id in &ids{p.editable(id)?;all.extend(p.descendants(id));
                            if lane_delta==0{continue}
                            let n=p.node(id)?;let mut cursor=n;let mut nested=false;
                            while let Some(parent)=&cursor.parent{if selected_ids.contains(parent){nested=true;break}cursor=p.node(parent)?;}
                            if nested{continue}
                            let from=p.lanes.iter().position(|l|l.id==n.lane).ok_or("missing lane")? as i64;
                            let to=from.checked_add(lane_delta).filter(|i|*i>=0&&*i<p.lanes.len() as i64).ok_or("lane move outside timeline")?;
                            let target=&p.lanes[to as usize];require(!target.locked,"locked target lane")?;assignments.insert(id.clone(),target.id.clone());
                        }
                        for id in &all{p.editable(id)?;if delta!=0||lane_delta!=0||new_lane{p.time_movable(id)?;}}
                        for n in &mut p.nodes{if all.contains(&n.id){n.start=n.start.checked_add(delta).ok_or("move overflow")?;}if let Some(lane)=assignments.get(&n.id){n.lane=lane.clone();}}
                        if delta!=0{
                            let mut expanded=HashSet::new();
                            for id in &ids{p.expand_move_parents(id,&mut expanded)?;}
                            if overwrite{all.extend(expanded);}else{p.validate_expanded_roots(&expanded)?;}
                        }
                        if overwrite{p.overwrite_placements(&all)?;}
                    },
                    Command::Trim{id,start,duration,expected_revision}=>{
                        require(expected_revision.map_or(true,|r|r==self.revision),"edit revision changed")?;p.editable(&id)?;p.time_movable(&id)?;
                        let old=p.node(&id)?.clone();let end=start.checked_add(duration).ok_or("trim overflow")?;
                        require((start>=0||old.parent.is_some()&&start>=-MAX_TIME)&&duration>0&&duration<=MAX_TIME&&end<=MAX_TIME,"invalid trim range")?;
                        if old.folder(){
                            // Both edges clip non-destructively; child times and source offsets stay intact.
                            let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();n.start=start;n.duration=duration;
                            if start<old.start||end>old.end()?{let mut expanded=HashSet::from([id.clone()]);
                                p.expand_move_parents(&id,&mut expanded)?;p.validate_expanded_roots(&expanded)?;}
                        }else{
                            if start>=old.start&&end<=old.end()?{let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();clip_media430::segment(n,&old,start,end)?;}else{
                                let asset=p.assets.iter().find(|a|Some(&a.id)==old.asset.as_ref()).ok_or("missing trim asset")?;
                                // MIDI is a score, not a finite decoded audio buffer: the tail may
                                // contain silence until notes are entered. Keep the source offset nonnegative.
                                let limit=if asset.kind=="midi"{MAX_TIME}else{clip_media430::source_extent(asset,p.tick_rate).ok_or("source duration unknown")?};
                                let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();clip_media430::extended_segment(n,&old,start,end,limit)?;
                            }
                        }
                    },
                    Command::Split{ids,tick,expected_revision}=>{
                        require(expected_revision.map_or(true,|r|r==self.revision),"edit revision changed")?;
                        let ids:HashSet<_>=ids.into_iter().collect();require(!ids.is_empty(),"empty split selection")?;
                        require(p.nodes.len().checked_add(ids.len()).is_some_and(|n|n<=MAX_ITEMS),"project size")?;
                        // Validate all clips before allocating IDs or changing the candidate project.
                        for id in &ids{p.editable(id)?;let n=p.node(id)?;require(!n.folder(),"folders cannot be split")?;require(n.start<tick&&tick<n.end()?,"split must be strictly inside every selected clip")?;n.source_in.checked_add(tick-n.start).ok_or("source overflow")?;}
                        // Preserve original stacking relative to other clips, including same-lane overlaps.
                        let original=std::mem::take(&mut p.nodes);let mut next=Vec::with_capacity(original.len()+ids.len());
                        // ID allocation must still see all original IDs, even in imported projects.
                        p.nodes=original.clone();let mut remap=HashMap::new();for n in &original{if ids.contains(&n.id){remap.insert(n.id.clone(),p.id("placement")?);}}
                        for mut left in original{if ids.contains(&left.id){let mut right=left.clone();right.id=remap[&left.id].clone();if scene_pose::parent(&right).is_some_and(|id|remap.contains_key(id)){scene_pose::remap_parent(&mut right,&remap);}deck_connector573::remap(&mut right,&remap);let old=left.clone();clip_media430::segment(&mut right,&old,tick,old.end()?)?;clip_media430::segment(&mut left,&old,old.start,tick)?;next.push(left);next.push(right);}else{next.push(left);}}
                        p.nodes=next;
                    },
                    Command::DuplicateClips{ids,tick,expected_revision}=>{
                        require(expected_revision.map_or(true,|r|r==self.revision),"edit revision changed")?;
                        let ids:HashSet<_>=ids.into_iter().collect();require(!ids.is_empty(),"empty duplicate selection")?;
                        require((0..=MAX_TIME).contains(&tick)&&p.nodes.len().checked_add(ids.len()).is_some_and(|n|n<=MAX_ITEMS),"duplicate range or project size")?;
                        for id in &ids{p.editable(id)?;require(!p.node(id)?.folder(),"folders cannot be duplicated")?;}
                        let mut copies:Vec<_>=p.nodes.iter().filter(|n|ids.contains(&n.id)).cloned().collect();
                        let origin=copies.iter().map(|n|n.start).min().ok_or("missing duplicate selection")?;
                        let delta=tick-origin;
                        for n in &mut copies{n.start=n.start.checked_add(delta).ok_or("duplicate overflow")?;p.range(&n.parent,&n.lane,n.start,n.duration)?;require(n.start>=0&&n.end()?<=MAX_TIME,"duplicate time outside project")?;}
                        let mut new_ids=Vec::with_capacity(copies.len());let mut remap=HashMap::new();for n in &copies{remap.insert(n.id.clone(),p.id("placement")?);}
                        for mut n in copies{n.id=remap[&n.id].clone();scene_pose::remap_parent(&mut n,&remap);deck_connector573::remap(&mut n,&remap);new_ids.push(n.id.clone());p.nodes.push(n);}
                        duplicate_selection=Some(new_ids);
                    },
                    Command::CaptureFolderAsset{id,name,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;folder_asset::capture(&mut p,&id,name)?;},
                    Command::ImportFolderAsset{asset,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;folder_asset::import(&mut p,asset)?;},
                    Command::PlaceFolderAsset{id,parent,tick,expected_revision,lane,overwrite,auto_lane}=>{require(expected_revision==self.revision,"edit revision changed")?;let lane=if auto_lane{let template=p.folder_assets.iter().find(|a|a.id==id).ok_or("missing folder asset")?;let duration=template.nodes.iter().find(|n|n.id==template.root).ok_or("missing template root")?.duration;Some(p.auto_lane(&parent,tick,duration)?)}else{lane};let root=folder_asset::place(&mut p,&id,parent,tick,lane)?;if overwrite{let active=p.descendants(&root);p.overwrite_placements(&active)?;}selected=Some(root);},
                    Command::RenameFolderAsset{id,name,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;folder_asset::rename(&mut p,&id,name)?;},
                    Command::DeleteFolderAsset{id,expected_revision}=>{require(expected_revision==self.revision,"edit revision changed")?;require(p.folder_assets.iter().any(|a|a.id==id),"missing folder asset")?;p.folder_assets.retain(|a|a.id!=id);},
                    Command::DuplicateFolder{id,parent,tick,expected_revision,lane,overwrite,auto_lane}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        let root=p.node(&id)?.clone();require(root.folder(),"not a folder")?;
                        let subtree=p.descendants(&id);
                        require(parent.as_ref().map_or(true,|v|!subtree.contains(v)),"cannot copy into source subtree")?;
                        require(p.nodes.len().checked_add(subtree.len()).is_some_and(|n|n<=MAX_ITEMS),"duplicate project size")?;
                        let lane=if auto_lane{Some(p.auto_lane(&parent,tick,root.duration)?)}else{lane};let target_lane=lane.as_deref().unwrap_or(&root.lane);p.placement_range(&parent,target_lane,tick,root.duration)?;
                        require(tick>=0&&tick.checked_add(root.duration).is_some_and(|end|end<=MAX_TIME),"duplicate time outside project")?;
                        let delta=tick-root.start;
                        let originals:Vec<_>=p.nodes.iter().filter(|n|subtree.contains(&n.id)).cloned().collect();
                        let mut remap=HashMap::new();
                        for n in &originals{p.editable(&n.id)?;remap.insert(n.id.clone(),p.id(if n.folder(){"folder"}else{"placement"})?);}
                        let root_id=remap.get(&id).ok_or("missing source root")?.clone();
                        for mut n in originals{
                            let old=n.id.clone();n.id=remap.get(&old).ok_or("missing copy id")?.clone();scene_pose::remap_parent(&mut n,&remap);deck_connector573::remap(&mut n,&remap);
                            if old==id{n.lane=target_lane.to_owned();}n.parent=if old==id{parent.clone()}else{Some(remap.get(n.parent.as_ref().ok_or("missing source parent")?).ok_or("missing copy parent")?.clone())};
                            n.start=n.start.checked_add(delta).ok_or("duplicate overflow")?;p.nodes.push(n);
                        }
                        if overwrite{let active=p.descendants(&root_id);p.overwrite_placements(&active)?;}selected=Some(root_id);
                    },
                    Command::MoveLane{ids,lane,expected_revision}=>{
                        require(expected_revision.map_or(true,|r|r==self.revision),"edit revision changed")?;
                        require(p.lanes.iter().any(|l|l.id==lane&&!l.locked),"missing/locked target lane")?;
                        require(!ids.is_empty(),"empty selection")?;
                        let selected_ids:HashSet<_>=ids.iter().cloned().collect();let mut roots=selected_ids.clone();for id in &ids{p.editable(id)?;for child in p.descendants(id){p.time_movable(&child)?;}}
                        // Moving a folder row leaves its internal lane assignments intact.
                        for id in &ids{let mut n=p.node(id)?;let mut nested=false;while let Some(parent)=&n.parent{if selected_ids.contains(parent){nested=true;break}n=p.node(parent)?;}if nested{roots.remove(id);}}
                        for n in &mut p.nodes{if roots.contains(&n.id){n.lane=lane.clone();}}
                    },
                    Command::Group{ids,name}=>{
                        let ids:HashSet<_>=ids.into_iter().collect();require(!ids.is_empty(),"empty selection")?;
                        let first=p.nodes.iter().find(|n|ids.contains(&n.id)).ok_or("missing node")?;
                        let parent=first.parent.clone();let lane=first.lane.clone();let mut start=first.start;let mut end=first.end()?;
                        for id in &ids{p.editable(id)?;let n=p.node(id)?;require(n.parent==parent,"group requires same parent")?;start=start.min(n.start);end=end.max(n.end()?);for child in p.descendants(id){p.editable(&child)?;}}
                        p.range(&parent,&lane,start,end-start)?;let id=p.id("folder")?;
                        for n in &mut p.nodes{if ids.contains(&n.id){n.parent=Some(id.clone());}}
                        p.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:id.clone(),name,parent,lane,start,duration:end-start,source_in:0,asset:None,locked:false,visible:true,legacy:Value::Null});selected=Some(id);
                    },
                    Command::Ungroup{id}=>{
                        p.editable(&id)?;let n=p.node(&id)?;require(n.folder(),"not a folder")?;require(folder_pose::Pose::from_transform(n.transform).identity(),"reset folder pose before ungrouping")?;let parent=n.parent.clone();for child in p.descendants(&id){p.editable(&child)?;}
                        for n in &mut p.nodes{if n.parent.as_deref()==Some(id.as_str()){n.parent=parent.clone();}}p.nodes.retain(|n|n.id!=id);
                    },
                    Command::SetPuppetAnimation648{id,animation,expected_revision}=>{
                        require(expected_revision==self.revision&&self.selection==vec![id.clone()],"puppet animation target changed")?;p.editable(&id)?;
                        let n=p.node(&id)?;let a=n.asset.as_ref().and_then(|id|p.assets.iter().find(|a|&a.id==id&&a.kind=="puppet")).ok_or("requires puppet placement")?;
                        if let Some(ref name)=animation{puppet::validate_animation648(&a.path,name)?;}
                        let n=p.nodes.iter_mut().find(|n|n.id==id).unwrap();
                        require(n.legacy.is_null()||n.legacy.is_object(),"unsupported placement metadata")?;
                        if let Some(name)=animation{if n.legacy.is_null(){n.legacy=json!({});}n.legacy[puppet::ANIMATION648]=json!(name);}else if let Some(meta)=n.legacy.as_object_mut(){meta.remove(puppet::ANIMATION648);}
                    },
                    Command::SetTransform{id,mut transform,expected_revision,world_space}=>{
                        require(expected_revision.map_or(true,|r|r==self.revision),"edit revision changed")?;p.editable(&id)?;
                        let n=p.node(&id)?;if world_space{require(!n.folder(),"world editing requires a visual placement")?;transform=folder_pose::ancestors(&p,n).and_then(|pose|pose.inverse(transform)).ok_or("invalid local transform / invisible ancestor")?;}
                        require(transform.valid(),"invalid transform")?;
                        if n.folder(){require(folder_pose::Pose::valid_local(transform),"folder requires uniform scale and normal blend")?;for child in p.descendants(&id){p.editable(&child)?;}}else{require(n.asset.as_ref().is_some_and(|a|p.assets.iter().any(|v|&v.id==a&&(v.kind=="image"||v.kind=="video"&&video::is_indexed(&v.path)||v.kind=="vector"&&vector::is_native(&v.path)||v.kind=="model3d"&&mesh::is_native(&v.path)||v.kind=="puppet"))),"transform requires raster, AVI, native vector, mesh or puppet placement")?;}
                        p.nodes.iter_mut().find(|n|n.id==id).unwrap().transform=transform;
                    },
                    Command::ResetPreviewPositionScale{ids,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;
                        require(!ids.is_empty(),"select image or video placements")?;
                        for id in &ids{p.editable(id)?;let n=p.node(id)?;require(n.asset.as_ref().is_some_and(|a|p.assets.iter().any(|v|&v.id==a&&(v.kind=="image"||v.kind=="video"))),"reset requires image or video")?;}
                        for n in &mut p.nodes{if ids.contains(&n.id){visual::reset_position_scale(&mut n.transform,&mut n.transform_keys);}}
                    },
                    Command::SetTransformKey{id,tick,transform,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;require(transform.valid(),"invalid transform key")?;
                        let n=p.node(&id)?;require(n.asset.as_ref().is_some_and(|a|p.assets.iter().any(|v|&v.id==a&&(v.kind=="image"||v.kind=="video"&&video::is_indexed(&v.path)||v.kind=="vector"&&vector::is_native(&v.path)||v.kind=="model3d"&&mesh::is_native(&v.path)||v.kind=="puppet"))),"transform key requires supported visual placement")?;
                        require(tick>=n.start&&tick<n.end()?&&tick>=lane_loop::effective_start(&p,n)&&tick<lane_loop::effective_end(&p,n),"key outside visible original clip")?;
                        let source=n.source_in.checked_add(tick-n.start).ok_or("key time overflow")?;
                        let keys=&mut p.nodes.iter_mut().find(|n|n.id==id).unwrap().transform_keys;
                        match keys.binary_search_by_key(&source,|k|k.tick){Ok(i)=>{keys[i].transform=transform;keys[i].channels=None;},Err(i)=>{require(keys.len()<visual::MAX_KEYS,"transform key limit")?;keys.insert(i,visual::TransformKey{tick:source,transform,channels:None,ease_out:vec![]});}}
                    },
                    Command::DeleteTransformKey{id,tick,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;
                        let n=p.node(&id)?;require(tick>=n.start&&tick<n.end()?&&tick>=lane_loop::effective_start(&p,n)&&tick<lane_loop::effective_end(&p,n),"key outside visible original clip")?;
                        let source=n.source_in.checked_add(tick-n.start).ok_or("key time overflow")?;
                        let keys=&mut p.nodes.iter_mut().find(|n|n.id==id).unwrap().transform_keys;
                        let i=keys.binary_search_by_key(&source,|k|k.tick).map_err(|_|"no transform key at this tick")?;keys.remove(i);
                    },
                    Command::SetTransformChannel{id,tick,channel,value,expected_revision,expected_tick}=>{
                        require(expected_tick.map_or(true,|t|t==self.tick),"playhead changed")?;
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;
                        let n=p.node(&id)?;require(n.asset.as_ref().is_some_and(|a|p.assets.iter().any(|v|&v.id==a&&(v.kind=="image"||v.kind=="video"&&video::is_indexed(&v.path)||v.kind=="vector"&&vector::is_native(&v.path)||v.kind=="model3d"&&mesh::is_native(&v.path)||v.kind=="puppet"))),"transform channel requires supported visual placement")?;
                        require(tick>=n.start&&tick<n.end()?&&tick>=lane_loop::effective_start(&p,n)&&tick<lane_loop::effective_end(&p,n),"key outside visible original clip")?;
                        let source=n.source_in.checked_add(tick-n.start).ok_or("key time overflow")?;
                        let mut t=visual::sample(n.transform,&n.transform_keys,source);channel.set(&mut t,value);require(t.valid(),"invalid channel value")?;
                        let keys=&mut p.nodes.iter_mut().find(|n|n.id==id).unwrap().transform_keys;
                        match keys.binary_search_by_key(&source,|k|k.tick){
                          Ok(i)=>{let k=&mut keys[i];channel.set(&mut k.transform,value);if let Some(cs)=&mut k.channels{if !cs.contains(&channel){cs.push(channel);}}},
                          Err(i)=>{require(keys.len()<visual::MAX_KEYS,"transform key limit")?;keys.insert(i,visual::TransformKey{tick:source,transform:t,channels:Some(vec![channel]),ease_out:vec![]});}
                        }
                    },
                    Command::DeleteTransformChannel{id,tick,channel,expected_revision,expected_tick}=>{
                        require(expected_tick.map_or(true,|t|t==self.tick),"playhead changed")?;
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;
                        let n=p.node(&id)?;require(tick>=n.start&&tick<n.end()?&&tick>=lane_loop::effective_start(&p,n)&&tick<lane_loop::effective_end(&p,n),"key outside visible original clip")?;
                        let source=n.source_in.checked_add(tick-n.start).ok_or("key time overflow")?;
                        let keys=&mut p.nodes.iter_mut().find(|n|n.id==id).unwrap().transform_keys;
                        let i=keys.binary_search_by_key(&source,|k|k.tick).map_err(|_|"no transform key at this tick")?;
                        require(keys[i].has(channel),"no key for this channel")?;
                        let remaining:Vec<_>=visual::Channel::ALL.into_iter().filter(|c|*c!=channel&&keys[i].has(*c)).collect();
                        if remaining.is_empty(){keys.remove(i);}else{keys[i].remove_channel(channel);}
                    },
                    Command::MoveTransformChannel{id,channel,from,to,copy,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;
                        let n=p.node(&id)?;let left=lane_loop::effective_start(&p,n).max(n.start);let right=lane_loop::effective_end(&p,n).min(n.end()?);
                        require(from>=left&&from<right&&to>=left&&to<right,"key outside visible original clip")?;
                        let a=n.source_in.checked_add(from-n.start).ok_or("key time overflow")?;let b=n.source_in.checked_add(to-n.start).ok_or("key time overflow")?;
                        visual::retime_channel(&mut p.nodes.iter_mut().find(|n|n.id==id).unwrap().transform_keys,channel,a,b,copy)?;
                    },
                    Command::SetTransformEase{id,channel,tick,mode,expected_revision}=>{
                        require(expected_revision==self.revision,"edit revision changed")?;p.editable(&id)?;
                        let n=p.node(&id)?;require(tick>=n.start&&tick<n.end()?&&tick>=lane_loop::effective_start(&p,n)&&tick<lane_loop::effective_end(&p,n),"key outside visible original clip")?;
                        let source=n.source_in.checked_add(tick-n.start).ok_or("key time overflow")?;
                        let keys=&mut p.nodes.iter_mut().find(|n|n.id==id).unwrap().transform_keys;
                        let i=keys.binary_search_by_key(&source,|k|k.tick).map_err(|_|"missing source key")?;require(keys[i].has(channel)&&keys[i+1..].iter().any(|k|k.has(channel)),"channel has no outgoing segment")?;
                        keys[i].set_mode(channel,mode);
                    },
                    Command::Reparent{id,parent,expected_revision,expand,lane,tick,overwrite}=>{
                        require(expected_revision.map_or(true,|r|r==self.revision),"edit revision changed")?;
                        let subtree=p.descendants(&id);p.editable(&id)?;
                        require(parent.as_ref().map_or(true,|v|!subtree.contains(v)),"cannot move into own subtree")?;
                        for child in &subtree{p.editable(child)?;}
                        let n=p.node(&id)?.clone();let target_lane=lane.unwrap_or_else(||n.lane.clone());let start=tick.unwrap_or(n.start);
                        let delta=start.checked_sub(n.start).ok_or("move overflow")?;
                        require(start>=0||parent.is_some()&&start>=-MAX_TIME,"placement outside timeline")?;
                        require(p.lanes.iter().any(|l|l.id==target_lane&&!l.locked),"missing/locked target lane")?;
                        if let Some(ref parent_id)=parent{p.editable(parent_id)?;require(p.node(parent_id)?.folder(),"parent must be a folder")?;}
                        if delta!=0||target_lane!=n.lane{for child in &subtree{p.time_movable(child)?;}}
                        for item in &mut p.nodes{if subtree.contains(&item.id){item.start=item.start.checked_add(delta).ok_or("move overflow")?;}if item.id==id{item.parent=parent.clone();item.lane=target_lane.clone();}}
                        if expand&&parent.is_some(){let mut expanded=HashSet::new();p.expand_move_parents(&id,&mut expanded)?;p.validate_expanded_roots(&expanded)?;}else{p.range(&parent,&target_lane,start,n.duration)?;}
                        if overwrite{p.overwrite_placements(&subtree)?;}selected=Some(id);
                    },
                    _=>unreachable!()
                } self.commit(p)?;if let Some(ids)=duplicate_selection{self.selection=ids;}else if let Some(id)=selected{self.selection=vec![id];}
            }
        } self.docks.retain_assets(&self.project.assets); Ok(self.snapshot())
    }
}
#[cfg(test)] mod tests{use super::*;
fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
#[test] fn hierarchy_timeline_drop_changes_scope_lane_time_atomically(){
 let mut e=Engine::default();
 run(&mut e,json!({"op":"add_lane","name":"Second"})).unwrap();let lane=e.project.lanes[1].id.clone();
 run(&mut e,json!({"op":"add_folder","name":"A","parent":null,"lane":"lane-1","start":1000,"duration":2000})).unwrap();let a=e.selection[0].clone();
 run(&mut e,json!({"op":"add_folder","name":"Child","parent":a,"lane":"lane-1","start":1100,"duration":500})).unwrap();let child=e.selection[0].clone();
 run(&mut e,json!({"op":"add_folder","name":"B","parent":null,"lane":lane,"start":5000,"duration":5000})).unwrap();let b=e.selection[0].clone();
 let before=e.project.clone();let rev=e.revision;
 run(&mut e,json!({"op":"reparent","id":a,"parent":b,"lane":lane,"tick":6000,"expand":true,"expected_revision":rev})).unwrap();
 assert_eq!(e.project.node(&a).unwrap().parent.as_deref(),Some(b.as_str()));assert_eq!(e.project.node(&a).unwrap().lane,lane);assert_eq!(e.project.node(&a).unwrap().start,6000);assert_eq!(e.project.node(&child).unwrap().start,6100);assert_eq!(e.project.node(&child).unwrap().lane,"lane-1");
 let moved=e.project.clone();let rev=e.revision;
 assert!(run(&mut e,json!({"op":"reparent","id":b,"parent":child,"lane":lane,"tick":0,"expand":true,"expected_revision":rev})).is_err());assert_eq!(e.project,moved);
 run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,moved);
 let rev=e.revision;run(&mut e,json!({"op":"reparent","id":a,"parent":null,"lane":"lane-1","tick":8000,"expand":true,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&child).unwrap().start,8100);
 let rev=e.revision;run(&mut e,json!({"op":"reparent","id":a,"parent":null,"lane":lane,"tick":9000,"expand":true,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&a).unwrap().start,9000);
}
#[test] fn outliner_reparent_transaction(){
 let mut e=Engine::default();
 fn folder(e:&mut Engine,name:&str,parent:Option<&str>,start:i64,duration:i64)->String{run(e,json!({"op":"add_folder","name":name,"parent":parent,"lane":"lane-1","start":start,"duration":duration})).unwrap();e.selection[0].clone()}
 let a=folder(&mut e,"A",None,0,5000);let b=folder(&mut e,"B",None,0,5000);let c=folder(&mut e,"C",Some(&a),100,1000);let d=folder(&mut e,"D",Some(&c),200,500);let small=folder(&mut e,"small",None,0,50);
 let before=e.project.clone();let rev=e.revision;
 for (id,parent,r) in [(&c,&d,rev),(&c,&small,rev),(&c,&b,rev-1)]{assert!(run(&mut e,json!({"op":"reparent","id":id,"parent":parent,"expected_revision":r})).is_err());assert_eq!(e.project,before);}
 e.project.nodes.iter_mut().find(|n|n.id==d).unwrap().locked=true;let locked=e.project.clone();assert!(run(&mut e,json!({"op":"reparent","id":c,"parent":b,"expected_revision":rev})).is_err());assert_eq!(e.project,locked);e.project=before.clone();
 run(&mut e,json!({"op":"reparent","id":c,"parent":b,"expected_revision":rev})).unwrap();assert_eq!(e.selection,vec![c.clone()]);let mut expected=before.clone();expected.nodes.iter_mut().find(|n|n.id==c).unwrap().parent=Some(b);assert_eq!(e.project,expected);
 run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,expected);
}
#[test] fn typed_folder_contract(){
 let mut e=Engine::default();
 run(&mut e,json!({"op":"add_folder","name":"image","parent":null,"lane":"lane-1","start":0,"duration":5000,"folder_kind":"image"})).unwrap();
 let id=e.selection[0].clone();let old=e.project.clone();let rev=e.revision;
 assert_eq!(e.project.node(&id).unwrap().folder_kind.as_deref(),Some("image"));
 assert!(run(&mut e,json!({"op":"set_folder_kind","id":id,"folder_kind":"bad","expected_revision":rev})).is_err());assert_eq!(e.project,old);
 run(&mut e,json!({"op":"set_folder_kind","id":id,"folder_kind":"scene","expected_revision":rev})).unwrap();
 assert_eq!(e.project.node(&id).unwrap().folder_kind.as_deref(),Some("scene"));
 run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.node(&id).unwrap().folder_kind.as_deref(),Some("image"));
 let loaded:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();loaded.validate().unwrap();assert_eq!(loaded,e.project);
}
#[test] fn mesh_placement_edit_does_not_change_other_instances(){
 let dir=std::env::temp_dir().join(format!("avs-next-placement-test-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
 let old=dir.join("old.avsm");let new=dir.join("new.avsm");
 for (path,color) in [(&old,[100,120,130]),(&new,[130,120,100])]{std::fs::write(path,serde_json::to_vec(&json!({"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":color})).unwrap()).unwrap();}
 let mut e=Engine::default();run(&mut e,json!({"op":"add_asset","name":"mesh","kind":"model3d","path":old.to_string_lossy()})).unwrap();let asset=e.project.assets[0].id.clone();
 for _ in 0..2{run(&mut e,json!({"op":"place","asset":asset,"parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();}
 let id=e.project.nodes[0].id.clone();let rev=e.revision;
 run(&mut e,json!({"op":"replace_mesh_placement","id":id,"path":new.to_string_lossy(),"expected_revision":rev})).unwrap();
 assert_ne!(e.project.nodes[0].asset,e.project.nodes[1].asset);assert_eq!(e.project.assets[0].path,old.to_string_lossy());assert_eq!(e.project.assets[1].path,new.to_string_lossy());
 run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes[0].asset,e.project.nodes[1].asset);assert_eq!(e.project.assets.len(),1);
 std::fs::remove_dir_all(dir).unwrap();
}
#[test] fn workspace_clipboard_nested_transaction(){
 let mut e=Engine::default();
 run(&mut e,json!({"op":"add_folder","name":"root","parent":null,"lane":"lane-1","start":100,"duration":5000})).unwrap();let root=e.selection[0].clone();
 run(&mut e,json!({"op":"add_folder","name":"child","parent":root,"lane":"lane-1","start":300,"duration":500})).unwrap();let child=e.selection[0].clone();
 run(&mut e,json!({"op":"select","ids":[root,child]})).unwrap();let rev=e.revision;run(&mut e,json!({"op":"copy_selection"})).unwrap();assert_eq!(e.revision,rev);
 run(&mut e,json!({"op":"paste_selection","parent":null,"tick":6000,"expected_revision":rev})).unwrap();assert_eq!(e.project.nodes.len(),4);let pasted=e.selection[0].clone();assert_ne!(pasted,root);
 assert!(e.project.nodes.iter().any(|n|n.parent.as_deref()==Some(pasted.as_str())&&n.start==6200));
 run(&mut e,json!({"op":"cut_selection"})).unwrap();assert_eq!(e.project.nodes.len(),2);
 run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes.len(),4);
 run(&mut e,json!({"op":"new"})).unwrap();let rev=e.revision;assert!(run(&mut e,json!({"op":"paste_selection","parent":null,"tick":0,"expected_revision":rev})).is_err());
}
#[test] fn create_mesh_folder_and_replace_single_asset(){
 let dir=std::env::temp_dir().join(format!("avs-next-mesh-create-test-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
 let old=dir.join("a.avsm");let new=dir.join("b.avsm");for (path,color) in [(&old,[100,120,130]),(&new,[130,120,100])]{std::fs::write(path,serde_json::to_vec(&json!({"schema":1,"primitive":"cube","rotation":[0,0,0],"scale":[1,1,1],"rgb":color})).unwrap()).unwrap();}
 let mut e=Engine::default();run(&mut e,json!({"op":"create_mesh_placement","name":"Cube","path":old.to_string_lossy(),"parent":null,"start":0,"duration":1000,"expected_revision":0,"expected_tick":0})).unwrap();
 assert_eq!(e.project.nodes.len(),2);assert_eq!(e.project.assets.len(),1);let id=e.selection[0].clone();let asset=e.project.assets[0].id.clone();
 let folder=e.project.node(e.project.node(&id).unwrap().parent.as_ref().unwrap()).unwrap();assert!(folder.folder());assert_eq!(folder.folder_kind.as_deref(),Some("scene"));
 let render=scene_pose::render_settings(folder);assert_eq!(render.extra_lights[0].kind,scene_pose::LightKind::Point);assert_eq!(render.extra_lights[0].location,[3.,-1.,2.5]);assert_eq!(render.light_strength,0.);assert!(render.valid());
 let initial=e.project.clone();run(&mut e,json!({"op":"undo"})).unwrap();assert!(e.project.nodes.is_empty());assert!(e.project.assets.is_empty());run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,initial);let rev=e.revision;
 run(&mut e,json!({"op":"replace_mesh_placement","id":id,"path":new.to_string_lossy(),"expected_revision":rev})).unwrap();assert_eq!(e.project.assets.len(),1);assert_eq!(e.project.assets[0].id,asset);assert_eq!(e.project.assets[0].path,new.to_string_lossy());
 run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.assets[0].path,old.to_string_lossy());
 std::fs::remove_dir_all(dir).unwrap();
}
#[test] fn hierarchy_undo_atomic(){let mut e=Engine::default();run(&mut e,json!({"op":"add_folder","name":"root","parent":null,"lane":"lane-1","start":0,"duration":5000})).unwrap();let f=e.selection[0].clone();run(&mut e,json!({"op":"add_folder","name":"child","parent":f,"lane":"lane-1","start":100,"duration":1000})).unwrap();let c=e.selection[0].clone();let old=e.project.clone();assert!(run(&mut e,json!({"op":"reparent","id":f,"parent":c})).is_err());assert_eq!(old,e.project);run(&mut e,json!({"op":"move","ids":[f,c],"delta":100})).unwrap();assert_eq!(e.project.node(&c).unwrap().start,200);run(&mut e,json!({"op":"delete","ids":[f,c]})).unwrap();assert!(e.project.nodes.is_empty());run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes.len(),2);}
#[test]fn lane_lifecycle(){let mut e=Engine::default();run(&mut e,json!({"op":"add_lane","name":"test"})).unwrap();assert_eq!(e.project.lanes.len(),2);let id=e.project.lanes[1].id.clone();run(&mut e,json!({"op":"delete_lane","id":id})).unwrap();assert_eq!(e.project.lanes.len(),1);}

#[test]fn diagonal_move_is_atomic(){let mut e=Engine::default();run(&mut e,json!({"op":"add_lane","name":"two"})).unwrap();let lane=e.project.lanes[1].id.clone();run(&mut e,json!({"op":"add_folder","name":"root","parent":null,"lane":"lane-1","start":0,"duration":5000})).unwrap();let f=e.selection[0].clone();run(&mut e,json!({"op":"add_folder","name":"child","parent":f,"lane":"lane-1","start":100,"duration":1000})).unwrap();let c=e.selection[0].clone();let before=e.project.clone();let rev=e.revision;run(&mut e,json!({"op":"move","ids":[c,f],"delta":100,"lane_delta":1,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&f).unwrap().lane,lane);assert_eq!(e.project.node(&c).unwrap().lane,"lane-1");assert_eq!(e.project.node(&c).unwrap().start,200);let moved=e.project.clone();assert!(run(&mut e,json!({"op":"move","ids":[f],"delta":10,"lane_delta":1})).is_err());assert_eq!(e.project,moved);run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);}
#[test]fn old_lane_defaults_and_balance_validation(){let l:Lane=serde_json::from_value(json!({"id":"lane-1","name":"old","gain":1.0,"muted":false,"locked":false})).unwrap();assert_eq!(l.pan,0.);assert!(!l.solo);let mut e=Engine::default();assert!(run(&mut e,json!({"op":"set_lane_balance","id":"lane-1","pan":2,"solo":false})).is_err());run(&mut e,json!({"op":"set_lane_balance","id":"lane-1","pan":-1,"solo":true})).unwrap();assert!(e.project.lanes[0].solo);run(&mut e,json!({"op":"undo"})).unwrap();assert!(!e.project.lanes[0].solo);}
}

pub mod gpu;
mod gpu_mesh;

#[cfg(test)] mod split_tests {
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test] fn atomic_split_and_order(){
  let mut e=Engine::default();
  run(&mut e,json!({"op":"add_asset","name":"a","kind":"image","path":"a.png"})).unwrap();let a=e.project.assets[0].id.clone();
  run(&mut e,json!({"op":"add_folder","name":"f","parent":null,"lane":"lane-1","start":0,"duration":2000})).unwrap();let f=e.selection[0].clone();
  run(&mut e,json!({"op":"place","asset":a,"parent":f,"lane":"lane-1","start":100,"duration":900})).unwrap();let x=e.selection[0].clone();
  run(&mut e,json!({"op":"trim","id":x,"start":200,"duration":800})).unwrap();
  run(&mut e,json!({"op":"place","asset":a,"parent":f,"lane":"lane-1","start":0,"duration":1200})).unwrap();let y=e.selection[0].clone();
  let before=e.project.clone();let rev=e.revision;
  for (ids,tick,r) in [(vec![x.clone(),f.clone()],500,rev),(vec![x.clone(),y.clone()],100,rev),(vec![x.clone()],500,rev+1)] {assert!(run(&mut e,json!({"op":"split","ids":ids,"tick":tick,"expected_revision":r})).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);}
  run(&mut e,json!({"op":"split","ids":[x,y],"tick":500,"expected_revision":rev})).unwrap();assert_eq!(e.revision,rev+1);assert_eq!(e.project.nodes.len(),5);
  let nodes=&e.project.nodes;assert_eq!((nodes[1].start,nodes[1].duration,nodes[1].source_in),(200,300,100));assert_eq!((nodes[2].start,nodes[2].duration,nodes[2].source_in),(500,500,400));assert_eq!(nodes[1].parent,nodes[2].parent);assert_eq!(nodes[1].transform,nodes[2].transform);assert_eq!(nodes[1].asset,nodes[2].asset);
  let plan=preview::plan(&e.project,500);assert_eq!(plan.iter().map(|v|v.id).collect::<Vec<_>>(),vec![nodes[2].id.as_str(),nodes[4].id.as_str()]);
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,before.nodes);run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project.nodes.len(),5);
 }
}

#[cfg(test)] mod duplicate_tests {
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test] fn duplicate_preserves_references_and_is_atomic(){
  let mut e=Engine::default();
  run(&mut e,json!({"op":"add_asset","name":"a","kind":"image","path":"a.png"})).unwrap();let a=e.project.assets[0].id.clone();
  run(&mut e,json!({"op":"add_folder","name":"f","parent":null,"lane":"lane-1","start":0,"duration":2000})).unwrap();let f=e.selection[0].clone();
  run(&mut e,json!({"op":"place","asset":a,"parent":f,"lane":"lane-1","start":100,"duration":400})).unwrap();let x=e.selection[0].clone();
  run(&mut e,json!({"op":"trim","id":x,"start":150,"duration":350})).unwrap();
  run(&mut e,json!({"op":"place","asset":a,"parent":f,"lane":"lane-1","start":300,"duration":100})).unwrap();let y=e.selection[0].clone();
  let before=e.project.clone();let rev=e.revision;
  for (ids,tick,r) in [(vec![x.clone(),f.clone()],500,rev),(vec![x.clone(),y.clone()],1800,rev),(vec![x.clone()],500,rev+1)] {assert!(run(&mut e,json!({"op":"duplicate_clips","ids":ids,"tick":tick,"expected_revision":r})).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);}
  run(&mut e,json!({"op":"duplicate_clips","ids":[y,x,x],"tick":700,"expected_revision":rev})).unwrap();
  assert_eq!(e.project.nodes.len(),5);assert_eq!(e.project.assets,before.assets);assert_eq!(e.revision,rev+1);
  for (old,new) in before.nodes[1..].iter().zip(e.project.nodes[3..].iter()){let mut expected=old.clone();expected.start+=550;expected.id=new.id.clone();assert_eq!(&expected,new);assert_ne!(old.id,new.id);}
  assert_eq!(e.selection,e.project.nodes[3..].iter().map(|n|n.id.clone()).collect::<Vec<_>>());
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,before.nodes);assert!(e.selection.is_empty());
  run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project.nodes.len(),5);
 }
}

#[cfg(test)] mod image_canvas_tests {
 use super::*;
 use std::{path::PathBuf,sync::atomic::{AtomicU64,Ordering}};
 static NEXT:AtomicU64=AtomicU64::new(1);
 fn png(label:&str)->PathBuf{
  let path=std::env::temp_dir().join(format!("avs-next-image-canvas-{}-{}-{label}.png",std::process::id(),NEXT.fetch_add(1,Ordering::Relaxed)));
  image::RgbaImage::from_pixel(16,9,image::Rgba([80,120,180,160])).save(&path).unwrap();path
 }
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test] fn photo_document_new_open_atomic_and_native_size(){
  let path=png("document");let mut e=Engine::default();let before=e.project.clone();let rev=e.revision;
  let cmd=json!({"op":"create_photo_document","name":"Photo","path":path.to_string_lossy(),"start":0,"duration":5000,"expected_revision":rev});
  run(&mut e,cmd.clone()).unwrap();assert_eq!(e.revision,rev+1);assert_eq!(e.project.nodes.len(),2);
  let layer=e.project.node(&e.selection[0]).unwrap();let folder=e.project.node(layer.parent.as_ref().unwrap()).unwrap();
  assert_eq!(folder.folder_kind.as_deref(),Some("image"));assert_eq!(folder.legacy["photo_document_v1"]["width"],16);assert_eq!(e.project.assets[0].legacy["height"],9);
  let committed=e.project.clone();assert!(run(&mut e,cmd).is_err());assert_eq!(e.project,committed);
  run(&mut e,json!({"op":"undo"})).unwrap();crate::assert_restored_project(&e.project,&before);
  run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,committed);
  let _=std::fs::remove_file(path);
 }
 #[test] fn old_node_json_defaults_visible(){
  let old=json!({"id":"n","name":"n","parent":null,"lane":"lane-1","start":0,"duration":100,"source_in":0,"asset":null,"locked":false});
  let n:Node=serde_json::from_value(old).unwrap();assert!(n.visible);
 }
 #[test] fn folder_image_layer_visibility_replace_and_undo_are_atomic(){
  let first=png("first");let second=png("second");
  let mut e=Engine::default();
  run(&mut e,json!({"op":"add_folder","name":"Canvas","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();
  let folder=e.selection[0].clone();
  let state=run(&mut e,json!({"op":"add_image_layer","name":"Layer 1","path":first.to_string_lossy(),"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();
  let layer=e.selection[0].clone();let asset=e.project.nodes.iter().find(|n|n.id==layer).unwrap().asset.clone().unwrap();
  assert_eq!(state["project"]["assets"][0]["kind"],"image");assert_eq!(e.project.nodes.last().unwrap().parent.as_deref(),Some(folder.as_str()));assert!(e.project.nodes.last().unwrap().visible);
  assert_eq!(preview::plan(&e.project,0).iter().map(|v|v.id).collect::<Vec<_>>(),vec![layer.as_str()]);
  let current=e.revision;
  assert!(run(&mut e,json!({"op":"set_node_visibility","id":layer,"visible":false,"expected_revision":current+1})).is_err());
  assert!(e.project.nodes.last().unwrap().visible);
  run(&mut e,json!({"op":"set_node_visibility","id":layer,"visible":false,"expected_revision":current})).unwrap();
  assert!(preview::plan(&e.project,0).is_empty());
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(preview::plan(&e.project,0).len(),1);
  let before=e.project.clone();let rev=e.revision;
  assert!(run(&mut e,json!({"op":"add_image_layer","name":"bad","path":"missing.png","parent":folder,"lane":"lane-1","start":0,"duration":1000})).is_err());assert_eq!(e.project,before);
  assert!(run(&mut e,json!({"op":"replace_image","id":asset,"path":second.to_string_lossy(),"expected_revision":rev+1})).is_err());assert_eq!(e.project,before);
  run(&mut e,json!({"op":"replace_image","id":asset,"path":second.to_string_lossy(),"expected_revision":rev})).unwrap();
  assert_eq!(e.project.assets[0].path,second.to_string_lossy().to_string());
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.assets[0].path,first.to_string_lossy().to_string());
  run(&mut e,json!({"op":"set_node_visibility","id":folder,"visible":false})).unwrap();assert!(preview::plan(&e.project,0).is_empty());
  let _=std::fs::remove_file(first);let _=std::fs::remove_file(second);
 }
 #[test] fn photo_reorder_sibling_images_atomic(){
  let path=png("photo-reorder");let mut e=Engine::default();
  run(&mut e,json!({"op":"add_folder","name":"Canvas","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let folder=e.selection[0].clone();
  let mut ids=Vec::new();for name in ["A","B","C"]{run(&mut e,json!({"op":"add_image_layer","name":name,"path":path.to_string_lossy(),"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();ids.push(e.selection[0].clone());}
  let before=e.project.clone();let rev=e.revision;
  assert!(run(&mut e,json!({"op":"reorder_image_layer","id":ids[0],"target":ids[2],"above":true,"expected_revision":rev+1})).is_err());assert_eq!(e.project,before);
  run(&mut e,json!({"op":"reorder_image_layer","id":ids[0],"target":ids[2],"above":true,"expected_revision":rev})).unwrap();
  assert_eq!(preview::plan(&e.project,0).iter().map(|v|v.id).collect::<Vec<_>>(),vec![ids[1].as_str(),ids[2].as_str(),ids[0].as_str()]);
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
  let _=std::fs::remove_file(path);
 }
 #[test] fn layer_detach_and_order_use_shared_history(){
  let first=png("shared");let second=png("edit");let mut e=Engine::default();
  run(&mut e,json!({"op":"add_folder","name":"Canvas","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let folder=e.selection[0].clone();
  run(&mut e,json!({"op":"add_image_layer","name":"A","path":first.to_string_lossy(),"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();let a=e.selection[0].clone();let asset=e.project.node(&a).unwrap().asset.clone().unwrap();
  run(&mut e,json!({"op":"place","asset":asset,"parent":folder,"lane":"lane-1","start":0,"duration":1000})).unwrap();let b=e.selection[0].clone();
  let before=e.project.clone();let rev=e.revision;
  assert!(run(&mut e,json!({"op":"replace_image_layer","id":a,"path":second.to_string_lossy(),"expected_revision":rev+1})).is_err());assert_eq!(e.project,before);
  run(&mut e,json!({"op":"replace_image_layer","id":a,"path":second.to_string_lossy(),"expected_revision":rev})).unwrap();
  assert_ne!(e.project.node(&a).unwrap().asset,e.project.node(&b).unwrap().asset);assert_eq!(e.project.node(&b).unwrap().asset.as_deref(),Some(asset.as_str()));
  let plan=preview::plan(&e.project,0);assert_eq!(plan[0].path,second.to_str().unwrap());assert_eq!(plan[1].path,first.to_str().unwrap());
  let rev=e.revision;run(&mut e,json!({"op":"swap_image_layers","id":a,"other":b,"expected_revision":rev})).unwrap();
  let plan=preview::plan(&e.project,0);assert_eq!(plan.iter().map(|v|v.id).collect::<Vec<_>>(),vec![b.as_str(),a.as_str()]);
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(preview::plan(&e.project,0)[0].id,a.as_str());
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.node(&a).unwrap().asset,e.project.node(&b).unwrap().asset);
  run(&mut e,json!({"op":"redo"})).unwrap();assert_ne!(e.project.node(&a).unwrap().asset,e.project.node(&b).unwrap().asset);
  let rev=e.revision;let mut transform=e.project.node(&a).unwrap().transform;transform.blend=visual::Blend::Multiply;
  run(&mut e,json!({"op":"set_transform","id":a,"transform":transform,"expected_revision":rev})).unwrap();
  assert_eq!(preview::plan(&e.project,0).iter().find(|v|v.id==a.as_str()).unwrap().transform.blend,visual::Blend::Multiply);
  assert_eq!(e.project.node(&b).unwrap().transform.blend,visual::Blend::Normal);
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.node(&a).unwrap().transform.blend,visual::Blend::Normal);
  run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project.node(&a).unwrap().transform.blend,visual::Blend::Multiply);
  let _=std::fs::remove_file(first);let _=std::fs::remove_file(second);
 }
}

#[cfg(test)] mod duplicate_folder_tests {
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test] fn subtree_copy_preserves_relative_time_type_and_asset_and_undo(){
  let mut e=Engine::default();
  run(&mut e,json!({"op":"add_asset","name":"a","kind":"image","path":"a.png"})).unwrap();let a=e.project.assets[0].id.clone();
  run(&mut e,json!({"op":"add_folder","name":"f","parent":null,"lane":"lane-1","start":100,"duration":2000,"folder_kind":"image"})).unwrap();let f=e.selection[0].clone();
  run(&mut e,json!({"op":"add_folder","name":"child","parent":f,"lane":"lane-1","start":300,"duration":500})).unwrap();let c=e.selection[0].clone();
  run(&mut e,json!({"op":"place","asset":a,"parent":c,"lane":"lane-1","start":350,"duration":100})).unwrap();
  let before=e.project.clone();let rev=e.revision;
  for (parent,tick,r) in [(Some(c.clone()),100,rev),(None,-1,rev),(None,3000,rev+1)]{assert!(run(&mut e,json!({"op":"duplicate_folder","id":f,"parent":parent,"tick":tick,"expected_revision":r})).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);}
  run(&mut e,json!({"op":"duplicate_folder","id":f,"parent":null,"tick":3000,"expected_revision":rev})).unwrap();
  let root=e.selection[0].clone();assert_ne!(root,f);assert_eq!(e.project.node(&root).unwrap().folder_kind.as_deref(),Some("image"));
  let child=e.project.nodes.iter().find(|n|n.parent.as_deref()==Some(root.as_str())).unwrap();assert_eq!(child.start,3200);assert_ne!(child.id,c);
  let clip=e.project.nodes.iter().find(|n|n.parent.as_deref()==Some(child.id.as_str())).unwrap();assert_eq!(clip.start,3250);assert_eq!(clip.asset.as_deref(),Some(a.as_str()));assert_eq!(e.project.nodes.len(),6);assert_eq!(e.project.assets.len(),1);
  let copied=e.project.clone();run(&mut e,json!({"op":"undo"})).unwrap();
  // History restores content, but the ID high-water mark intentionally never rewinds.
  assert!(copied.next_id>before.next_id);let mut expected=before.clone();expected.next_id=copied.next_id;
  assert_eq!(e.project,expected);assert!(e.selection.is_empty());
  run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,copied);
  run(&mut e,json!({"op":"undo"})).unwrap();let rev=e.revision;
  run(&mut e,json!({"op":"duplicate_folder","id":f,"parent":null,"tick":6000,"expected_revision":rev})).unwrap();
  let retired:HashSet<_>=copied.nodes.iter().filter(|n|!before.nodes.iter().any(|b|b.id==n.id)).map(|n|&n.id).collect();
  assert!(e.project.nodes.iter().all(|n|!retired.contains(&n.id)));assert!(e.project.next_id>copied.next_id);
  assert!(e.redo.is_empty());let branch=e.project.clone();run(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,branch);
  let saved=serde_json::to_value(&e.project).unwrap();run(&mut e,json!({"op":"load","project":saved})).unwrap();assert_eq!(e.project,branch);
 }
}

#[cfg(test)] mod folder_time_lock_tests {
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn folder(e:&mut Engine,parent:Option<&str>,start:i64,duration:i64)->String{
  run(e,json!({"op":"add_folder","name":"folder","parent":parent,"lane":"lane-1","start":start,"duration":duration})).unwrap();e.selection[0].clone()
 }
 fn lock(e:&mut Engine,id:&str,locked:bool){let rev=e.revision;run(e,json!({"op":"set_folder_time_lock","id":id,"locked":locked,"expected_revision":rev})).unwrap();}
 #[test] fn fixed_parent_allows_inside_edits_but_blocks_expansion_and_ancestor_move(){
  let mut e=Engine::default();let root=folder(&mut e,None,0,5000);let parent=folder(&mut e,Some(&root),100,2000);let child=folder(&mut e,Some(&parent),200,1000);
  lock(&mut e,&parent,true);
  run(&mut e,json!({"op":"move","ids":[child],"delta":100})).unwrap();
  let before=e.project.clone();let rev=e.revision;
  for cmd in [json!({"op":"move","ids":[child],"delta":3000}),json!({"op":"move","ids":[root],"delta":100}),json!({"op":"trim","id":parent,"start":100,"duration":1900})]{assert!(run(&mut e,cmd).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);}
  run(&mut e,json!({"op":"rename","id":parent,"name":"still editable"})).unwrap();
  lock(&mut e,&parent,false);run(&mut e,json!({"op":"move","ids":[child],"delta":5000})).unwrap();
  assert_eq!(e.project.node(&parent).unwrap().end().unwrap(),6300);assert_eq!(e.project.node(&root).unwrap().end().unwrap(),6300);
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.node(&root).unwrap().duration,5000);
  run(&mut e,json!({"op":"undo"})).unwrap();assert!(e.project.node(&parent).unwrap().time_locked);
 }
 #[test] fn lock_roundtrip_and_reusable_copy(){let mut e=Engine::default();let root=folder(&mut e,None,0,1000);lock(&mut e,&root,true);
  let restored:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();assert!(restored.node(&root).unwrap().time_locked);
  let rev=e.revision;run(&mut e,json!({"op":"capture_folder_asset","id":root,"name":"copy","expected_revision":rev})).unwrap();let id=e.project.folder_assets[0].id.clone();let rev=e.revision;
  run(&mut e,json!({"op":"place_folder_asset","id":id,"parent":null,"tick":2000,"lane":"lane-1","expected_revision":rev})).unwrap();assert!(e.project.node(&e.selection[0]).unwrap().time_locked);
 }
}

#[cfg(test)] mod folder_placement_expansion_tests {
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn folder(e:&mut Engine,parent:Option<&str>,start:i64,duration:i64)->String{
  run(e,json!({"op":"add_folder","name":"folder","parent":parent,"lane":"lane-1","start":start,"duration":duration})).unwrap();e.selection[0].clone()
 }
 #[test] fn place_expands_ancestors_and_fixed_range_is_atomic(){
  let mut e=Engine::default();let root=folder(&mut e,None,100,1000);let child=folder(&mut e,Some(&root),200,300);
  run(&mut e,json!({"op":"add_asset","name":"image","kind":"image","path":"x.png"})).unwrap();let a=e.project.assets[0].id.clone();let before=e.project.clone();
  run(&mut e,json!({"op":"place","asset":a,"parent":child,"lane":"lane-1","start":900,"duration":500})).unwrap();
  assert_eq!(e.project.node(&child).unwrap().end().unwrap(),1400);assert_eq!(e.project.node(&root).unwrap().end().unwrap(),1400);
  run(&mut e,json!({"op":"undo"})).unwrap();crate::assert_restored_project(&e.project,&before);
  let rev=e.revision;run(&mut e,json!({"op":"set_folder_time_lock","id":root,"locked":true,"expected_revision":rev})).unwrap();
  let fixed=e.project.clone();let rev=e.revision;
  assert!(run(&mut e,json!({"op":"place","asset":a,"parent":child,"lane":"lane-1","start":900,"duration":500})).is_err());assert_eq!(e.project,fixed);assert_eq!(e.revision,rev);
  run(&mut e,json!({"op":"place","asset":a,"parent":child,"lane":"lane-1","start":400,"duration":200})).unwrap();assert_eq!(e.project.node(&child).unwrap().end().unwrap(),600);
 }
 #[test] fn resize_and_folder_reuse_preserve_range_and_reject_root_collision(){
  let mut e=Engine::default();let root=folder(&mut e,None,100,1000);let child=folder(&mut e,Some(&root),200,300);
  let other=folder(&mut e,None,2000,1000);let before=e.project.clone();let rev=e.revision;
  assert!(run(&mut e,json!({"op":"trim","id":child,"start":200,"duration":2000})).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  run(&mut e,json!({"op":"trim","id":child,"start":50,"duration":1400})).unwrap();assert_eq!(e.project.node(&root).unwrap().start,50);assert_eq!(e.project.node(&root).unwrap().end().unwrap(),1450);
  let rev=e.revision;run(&mut e,json!({"op":"capture_folder_asset","id":other,"name":"reuse","expected_revision":rev})).unwrap();let a=e.project.folder_assets[0].id.clone();let before=e.project.clone();let rev=e.revision;
  assert!(run(&mut e,json!({"op":"place_folder_asset","id":a,"parent":root,"lane":"lane-1","tick":1100,"expected_revision":rev})).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  run(&mut e,json!({"op":"place_folder_asset","id":a,"parent":root,"lane":"lane-1","tick":900,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&root).unwrap().end().unwrap(),1900);
 }
}

#[cfg(test)] mod folder_clip_tests {
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test] fn shrink_preserves_children_and_clips_nested_playback_then_restores(){
  let mut e=Engine::default();call(&mut e,json!({"op":"add_folder","name":"root","lane":"lane-1","start":100,"duration":1000})).unwrap();let root=e.selection[0].clone();
  call(&mut e,json!({"op":"add_folder","name":"child","parent":root,"lane":"lane-1","start":200,"duration":800})).unwrap();let child=e.selection[0].clone();
  call(&mut e,json!({"op":"add_asset","name":"image","kind":"image","path":"x.png"})).unwrap();let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":child,"lane":"lane-1","start":300,"duration":600})).unwrap();let leaf=e.selection[0].clone();let original=e.project.clone();
  call(&mut e,json!({"op":"trim","id":root,"start":100,"duration":400})).unwrap();
  assert_eq!(e.project.node(&leaf).unwrap(),original.node(&leaf).unwrap());
  assert_eq!(lane_loop::effective_end(&e.project,e.project.node(&leaf).unwrap()),500);
  assert_eq!(preview::plan(&e.project,499).len(),1);assert!(preview::plan(&e.project,500).is_empty());
  let saved=serde_json::to_value(&e.project).unwrap();let clipped=e.project.clone();
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,original);
  call(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,clipped);
  call(&mut e,json!({"op":"load","project":saved})).unwrap();assert_eq!(e.project,clipped);
  let rev=e.revision;call(&mut e,json!({"op":"capture_folder_asset","id":root,"name":"clipped","expected_revision":rev})).unwrap();
  let template=e.project.folder_assets[0].id.clone();let rev=e.revision;call(&mut e,json!({"op":"place_folder_asset","id":template,"tick":2000,"expected_revision":rev})).unwrap();
  let copy=e.selection[0].clone();assert_eq!(preview::plan(&e.project,2399).len(),1);assert!(preview::plan(&e.project,2400).is_empty());
  call(&mut e,json!({"op":"trim","id":copy,"start":2000,"duration":1000})).unwrap();assert_eq!(preview::plan(&e.project,2500).len(),1);
 }
}

#[cfg(test)] mod folder_left_clip_tests {
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test] fn left_clip_signed_snapshot_reuse_at_zero(){
  let mut e=Engine::default();call(&mut e,json!({"op":"add_folder","name":"root","lane":"lane-1","start":100,"duration":1000})).unwrap();let root=e.selection[0].clone();
  call(&mut e,json!({"op":"add_folder","name":"child","parent":root,"lane":"lane-1","start":200,"duration":800})).unwrap();let child=e.selection[0].clone();
  call(&mut e,json!({"op":"add_asset","name":"image","kind":"image","path":"x.png"})).unwrap();let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":child,"lane":"lane-1","start":300,"duration":600})).unwrap();let leaf=e.selection[0].clone();let original=e.project.clone();
  call(&mut e,json!({"op":"trim","id":root,"start":500,"duration":600})).unwrap();
  assert_eq!(e.project.node(&leaf).unwrap(),original.node(&leaf).unwrap());
  let n=e.project.node(&leaf).unwrap();assert_eq!(lane_loop::effective_start(&e.project,n),500);
  assert_eq!(lane_loop::local_tick(&e.project,n,499),None);assert_eq!(lane_loop::local_tick(&e.project,n,500),Some(200));
  assert!(preview::plan(&e.project,499).is_empty());assert_eq!(preview::plan(&e.project,500).len(),1);
  let clipped=e.project.clone();call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,original);call(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,clipped);
  let rev=e.revision;call(&mut e,json!({"op":"capture_folder_asset","id":root,"name":"clipped","expected_revision":rev})).unwrap();
  let asset=e.project.folder_assets[0].id.clone();assert_eq!(e.project.folder_assets[0].nodes.iter().find(|n|n.id==leaf).unwrap().start,-200);
  let rev=e.revision;call(&mut e,json!({"op":"place_folder_asset","id":asset,"tick":0,"expected_revision":rev})).unwrap();let copied=e.selection[0].clone();
  let copy_leaf=e.project.nodes.iter().find(|n|n.asset.is_some()&&n.id!=leaf).unwrap();assert_eq!(copy_leaf.start,-200);assert_eq!(lane_loop::local_tick(&e.project,copy_leaf,0),Some(200));
  let saved=serde_json::to_value(&e.project).unwrap();let before=e.project.clone();call(&mut e,json!({"op":"load","project":saved})).unwrap();assert_eq!(e.project,before);
  assert_eq!(e.project.node(&copied).unwrap().start,0);
  let mut invalid=e.project.clone();invalid.nodes.iter_mut().find(|n|n.id==copied).unwrap().start=-1;assert!(invalid.validate().is_err());
 }
}

#[cfg(test)]mod transform_key_tests{
 use super::*;
 #[test]fn key_edit_preview_split_and_undo(){
  let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  run(&mut e,json!({"op":"add_asset","name":"A","kind":"image","path":"a.png"})).unwrap();let asset=e.project.assets[0].id.clone();
  run(&mut e,json!({"op":"place","asset":asset,"parent":null,"lane":"lane-1","start":100,"duration":1000})).unwrap();let id=e.selection[0].clone();
  for (tick,x) in [(200,0.),(800,2.)]{let rev=e.revision;let mut t=visual::Transform::default();t.x=x;run(&mut e,json!({"op":"set_transform_key","id":id,"tick":tick,"transform":t,"expected_revision":rev})).unwrap();}
  assert_eq!(preview::plan(&e.project,500)[0].transform.x,1.);
  let rev=e.revision;run(&mut e,json!({"op":"split","ids":[id],"tick":400,"expected_revision":rev})).unwrap();assert_eq!(preview::plan(&e.project,500)[0].transform.x,1.);
  let p:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();p.validate().unwrap();assert_eq!(preview::plan(&p,500)[0].transform.x,1.);
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes.len(),1);let rev=e.revision;
  run(&mut e,json!({"op":"delete_transform_key","id":id,"tick":800,"expected_revision":rev})).unwrap();assert_eq!(preview::plan(&e.project,500)[0].transform.x,0.);
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(preview::plan(&e.project,500)[0].transform.x,1.);
 }
}

#[cfg(test)]mod transform_channel_tests{
 use super::*;
 #[test]fn sparse_channel_transaction_and_undo(){
  let mut e=Engine::default();let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  run(&mut e,json!({"op":"add_asset","name":"A","kind":"image","path":"a.png"})).unwrap();let asset=e.project.assets[0].id.clone();
  run(&mut e,json!({"op":"place","asset":asset,"lane":"lane-1","start":100,"duration":1000})).unwrap();let id=e.selection[0].clone();
  for (tick,channel,value) in [(200,"x",0.),(800,"x",2.),(500,"y",3.)]{let rev=e.revision;run(&mut e,json!({"op":"set_transform_channel","id":id,"tick":tick,"channel":channel,"value":value,"expected_revision":rev})).unwrap();}
  let t=preview::plan(&e.project,500)[0].transform;assert_eq!(t.x,1.);assert_eq!(t.y,3.);
  let before=e.project.clone();let rev=e.revision;assert!(run(&mut e,json!({"op":"set_transform_channel","id":id,"tick":500,"channel":"opacity","value":2.,"expected_revision":rev})).is_err());assert_eq!(e.project,before);
  run(&mut e,json!({"op":"delete_transform_channel","id":id,"tick":500,"channel":"y","expected_revision":rev})).unwrap();let t=preview::plan(&e.project,500)[0].transform;assert_eq!(t.x,1.);assert_eq!(t.y,0.);
  run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);let p:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();p.validate().unwrap();assert_eq!(p,before);
 }
}

#[cfg(test)] mod universal_layer_contract_tests {
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test] fn mixed_material_and_multiple_folders_share_one_lane(){
   let mut e=Engine::default();
   for (index,kind) in ["image","vector","audio","model3d","video","midi","puppet"].iter().enumerate(){
     call(&mut e,json!({"op":"add_asset","name":kind,"kind":kind,"path":format!("asset-{index}.data")})).unwrap();
   }
   for (index,kind) in ["image","scene"].iter().enumerate(){
     call(&mut e,json!({"op":"add_folder","name":kind,"parent":null,"lane":"lane-1","start":index*10000,"duration":9000,"folder_kind":kind})).unwrap();
   }
   let roots:Vec<_>=e.project.nodes.iter().map(|n|n.id.clone()).collect();
   let assets:Vec<_>=e.project.assets.iter().map(|a|a.id.clone()).collect();
   for (i,asset) in assets.iter().enumerate(){
     for (j,root) in roots.iter().enumerate(){call(&mut e,json!({"op":"place","asset":asset,"parent":root,"lane":"lane-1","start":j*10000+i*1000,"duration":1000})).unwrap();}
     call(&mut e,json!({"op":"place","asset":asset,"parent":null,"lane":"lane-1","start":20000+i*1000,"duration":1000})).unwrap();
   }
   assert_eq!(e.project.lanes.len(),1);assert_eq!(e.project.nodes.iter().filter(|n|n.parent.is_none()&&n.folder()).count(),2);
   for root in roots{assert_eq!(e.project.nodes.iter().filter(|n|n.parent.as_deref()==Some(root.as_str())).count(),assets.len());}
   assert!(e.project.nodes.iter().all(|n|n.lane=="lane-1"));e.project.validate().unwrap();
 }
 #[test] fn direct_reparent_can_expand_and_undo(){
   let mut e=Engine::default();call(&mut e,json!({"op":"add_folder","name":"f","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let folder=e.selection[0].clone();
   call(&mut e,json!({"op":"add_asset","name":"audio","kind":"audio","path":"a.wav"})).unwrap();let a=e.project.assets[0].id.clone();
   call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":1500,"duration":1000})).unwrap();let id=e.selection[0].clone();let old=e.project.clone();let rev=e.revision;
   call(&mut e,json!({"op":"reparent","id":id,"parent":folder,"expand":true,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&folder).unwrap().duration,2500);assert_eq!(e.project.node(&id).unwrap().parent.as_deref(),Some(folder.as_str()));
   call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,old);
 }
}

#[cfg(test)] mod pool_label_tests {
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test] fn semantic_label_and_membership_are_atomic(){
  let mut e=Engine::default();call(&mut e,json!({"op":"add_asset","name":"photo.png","kind":"image","path":"photo.png"})).unwrap();
  let id=e.project.assets[0].id.clone();let rev=e.revision;
  assert!(call(&mut e,json!({"op":"set_asset_generic","id":id,"generic":true,"expected_revision":rev})).is_err());
  call(&mut e,json!({"op":"set_asset_label","id":id,"label":"海","description":"夕景","mood":"静か","usage":"背景","tags":"海,夕方","source":"自作","generic":true,"expected_revision":rev})).unwrap();
  assert_eq!(e.project.assets[0].name,"海");assert_eq!(e.project.assets[0].legacy["Labeled"],true);
  assert!(call(&mut e,json!({"op":"set_asset_generic","id":id,"generic":false,"expected_revision":rev})).is_err());
  let rev=e.revision;call(&mut e,json!({"op":"set_asset_generic","id":id,"generic":false,"expected_revision":rev})).unwrap();
  assert_eq!(e.project.assets[0].legacy["GeneralPurpose"],false);call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.assets[0].legacy["GeneralPurpose"],true);
  let loaded:Project=serde_json::from_value(serde_json::to_value(&e.project).unwrap()).unwrap();assert_eq!(loaded,e.project);loaded.validate().unwrap();
 }
}

#[cfg(test)] mod legacy_lane_port_tests {
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test] fn insert_lock_and_remove_undo(){
  let mut e=Engine::default();let before=e.project.clone();
  call(&mut e,json!({"op":"insert_lane","anchor":"lane-1","above":true,"expected_revision":0})).unwrap();
  assert_eq!(e.project.lanes[1].id,"lane-1");let id=e.project.lanes[0].id.clone();
  let rev=e.revision;call(&mut e,json!({"op":"set_lane_lock","id":id,"locked":true,"expected_revision":rev})).unwrap();
  let locked=e.project.clone();let rev=e.revision;
  assert!(call(&mut e,json!({"op":"remove_lane_contents","id":id,"expected_revision":rev})).is_err());assert_eq!(e.project,locked);
  call(&mut e,json!({"op":"undo"})).unwrap();let rev=e.revision;
  call(&mut e,json!({"op":"remove_lane_contents","id":id,"expected_revision":rev})).unwrap();assert_eq!(e.project.lanes,before.lanes);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.lanes[0].id,id);
 }
 #[test] fn removal_preserves_assets_and_rejects_folder(){
  let mut e=Engine::default();call(&mut e,json!({"op":"add_lane","name":"second"})).unwrap();
  call(&mut e,json!({"op":"add_asset","name":"image","kind":"image","path":"a.png"})).unwrap();let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"add_folder","name":"f","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let rev=e.revision;let old=e.project.clone();
  assert!(call(&mut e,json!({"op":"remove_lane_contents","id":"lane-1","expected_revision":rev})).is_err());assert_eq!(e.project,old);
  let id=e.selection[0].clone();call(&mut e,json!({"op":"delete","ids":[id]})).unwrap();
  // Direct setup of a valid ordinary placement; no file decode required.
  e.project.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:"test-clip".into(),name:"image".into(),parent:None,lane:"lane-1".into(),start:0,duration:1000,source_in:0,asset:Some(a.clone()),locked:false,visible:true,legacy:Value::Null});
  let rev=e.revision;call(&mut e,json!({"op":"remove_lane_contents","id":"lane-1","expected_revision":rev})).unwrap();assert!(e.project.nodes.is_empty());assert_eq!(e.project.assets[0].id,a);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes.len(),1);
 }
}

#[cfg(test)]mod preview_reset_transaction_tests {
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn reset_is_atomic_and_undoable(){
  let mut e=Engine::default();call(&mut e,json!({"op":"add_asset","name":"image","kind":"image","path":"a.png"})).unwrap();let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let id=e.selection[0].clone();
  let mut t=visual::Transform::default();t.x=1.;t.scale=2.;t.rotation=20.;
  let rev=e.revision;call(&mut e,json!({"op":"set_transform_key","id":id,"tick":100,"transform":t,"expected_revision":rev})).unwrap();
  let before=e.project.clone();let rev=e.revision;
  assert!(call(&mut e,json!({"op":"reset_preview_position_scale","ids":[id,"invalid"],"expected_revision":rev})).is_err());assert_eq!(e.project,before);
  call(&mut e,json!({"op":"reset_preview_position_scale","ids":[id],"expected_revision":rev})).unwrap();
  let n=e.project.node(&id).unwrap();assert_eq!(visual::sample(n.transform,&n.transform_keys,100).rotation,20.);assert_eq!(visual::sample(n.transform,&n.transform_keys,100).x,0.);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
 }
}

#[cfg(test)]
mod material_creation_port_tests {
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test] fn primitive_and_folder_creation_are_atomic_and_use_generic_free_layers(){
  let path=std::env::temp_dir().join(format!("avs-creation-{}.avsv",std::process::id()));
  std::fs::write(&path,r#"{"schema":1,"shapes":[{"kind":"rectangle","x":0.25,"y":0.25,"w":0.5,"h":0.5,"rgba":[39,125,161,255]}]}"#).unwrap();
  let mut e=Engine::default();let before=e.project.clone();
  let request=json!({"op":"create_vector_placement","name":"四角形","path":path.to_string_lossy(),"parent":null,"start":0,"duration":5000,"expected_revision":0,"expected_tick":0});
  call(&mut e,request.clone()).unwrap();assert_eq!(e.project.assets.len(),1);assert_eq!(e.project.nodes.len(),1);assert_eq!(e.project.nodes[0].lane,"lane-1");
  let first=e.project.nodes[0].id.clone();let first_state=e.project.clone();let rev=e.revision;
  call(&mut e,json!({"op":"create_vector_placement","name":"空のシーン","path":null,"parent":null,"start":0,"duration":5000,"expected_revision":rev,"expected_tick":0})).unwrap();
  assert_eq!(e.project.lanes.len(),2);let folder=e.selection[0].clone();assert!(e.project.node(&folder).unwrap().folder());assert_eq!(e.project.assets.len(),1);assert_ne!(e.project.node(&first).unwrap().lane,e.project.node(&folder).unwrap().lane);
  let rev=e.revision;call(&mut e,json!({"op":"create_vector_placement","name":"子","path":path.to_string_lossy(),"parent":folder,"start":0,"duration":1000,"expected_revision":rev,"expected_tick":0})).unwrap();assert_eq!(e.project.nodes.last().unwrap().parent.as_deref(),Some(folder.as_str()));
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.assets.len(),1);assert_eq!(e.project.nodes.len(),2);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.lanes,first_state.lanes);assert_eq!(e.project.nodes,first_state.nodes);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.assets,before.assets);assert_eq!(e.project.nodes,before.nodes);
  assert!(call(&mut e,request).is_err());std::fs::remove_file(path).unwrap();
 }
 #[test] fn inspector_samples_keys_and_rejects_stale_playhead(){
  let mut e=Engine::default();call(&mut e,json!({"op":"add_asset","name":"image","kind":"image","path":"image.png"})).unwrap();let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let id=e.selection[0].clone();let rev=e.revision;
  call(&mut e,json!({"op":"set_transform_channel","id":id,"tick":0,"channel":"x","value":0.0,"expected_revision":rev,"expected_tick":0})).unwrap();let rev=e.revision;
  call(&mut e,json!({"op":"set_transform_channel","id":id,"tick":800,"channel":"x","value":0.8,"expected_revision":rev})).unwrap();
  let state=call(&mut e,json!({"op":"seek","tick":400})).unwrap();assert!((state["selection_properties"][id.as_str()]["x"].as_f64().unwrap()-0.4).abs()<1e-6);
  let rev=e.revision;let old=e.project.clone();assert!(call(&mut e,json!({"op":"delete_transform_channel","id":id,"tick":0,"channel":"x","expected_revision":rev,"expected_tick":0})).is_err());assert_eq!(e.project,old);
 }
}

#[cfg(test)] mod puppet_port_tests {
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn fixture(path:&std::path::Path,name:&str,tex:u8){let json=serde_json::to_vec(&json!({"nodes":{"name":name},"param":[]})).unwrap();let mut b=b"TRNSRTS\0".to_vec();b.extend((json.len() as u32).to_be_bytes());b.extend(json);b.extend(b"TEX_SECT");b.extend(1u32.to_be_bytes());b.extend(1u32.to_be_bytes());b.extend([0,tex]);std::fs::write(path,b).unwrap();}
 #[test] fn puppet_placement_copy_on_write_and_reject_changed_payload(){
  let dir=std::env::temp_dir().join(format!("avs-puppet-port-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let a=dir.join("a.inp");let b=dir.join("b.inp");let c=dir.join("c.inp");fixture(&a,"old",1);fixture(&b,"edited",1);fixture(&c,"bad",2);
  let mut e=Engine::default();call(&mut e,json!({"op":"add_folder","name":"mixed","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let f=e.selection[0].clone();call(&mut e,json!({"op":"add_asset","name":"model","kind":"puppet","path":a.to_str().unwrap()})).unwrap();let asset=e.project.assets.last().unwrap().id.clone();
  for _ in 0..2{call(&mut e,json!({"op":"place","asset":asset,"parent":f,"lane":"lane-1","start":0,"duration":1000})).unwrap();}let id=e.selection[0].clone();let rev=e.revision;let before=e.project.clone();
  assert!(call(&mut e,json!({"op":"replace_puppet_placement","id":id,"path":c.to_str().unwrap(),"expected_revision":rev})).is_err());assert_eq!(e.project,before);
  call(&mut e,json!({"op":"replace_puppet_placement","id":id,"path":b.to_str().unwrap(),"expected_revision":rev})).unwrap();assert_ne!(e.project.node(&id).unwrap().asset.as_deref(),Some(asset.as_str()));assert_eq!(e.project.assets[0].path,a.to_str().unwrap());call(&mut e,json!({"op":"undo"})).unwrap();crate::assert_restored_project(&e.project,&before);let _=std::fs::remove_dir_all(dir);
 }
}

#[cfg(test)]mod animation_port_tests{
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn channel_retime_is_atomic_and_undoable(){
  let mut e=Engine::default();call(&mut e,json!({"op":"add_asset","name":"image","kind":"image","path":"a.png"})).unwrap();let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":100,"duration":1000})).unwrap();let id=e.selection[0].clone();
  for (tick,value) in [(200,0.),(600,2.)]{let rev=e.revision;call(&mut e,json!({"op":"set_transform_channel","id":id,"tick":tick,"channel":"x","value":value,"expected_revision":rev})).unwrap();}
  let rev=e.revision;call(&mut e,json!({"op":"set_transform_ease","id":id,"tick":200,"channel":"x","mode":"ease-in","expected_revision":rev})).unwrap();
  let old=e.project.clone();let rev=e.revision;for to in [99,600,1100]{assert!(call(&mut e,json!({"op":"move_transform_channel","id":id,"from":200,"to":to,"channel":"x","expected_revision":rev})).is_err());assert_eq!(e.project,old);}
  call(&mut e,json!({"op":"move_transform_channel","id":id,"from":200,"to":300,"channel":"x","expected_revision":rev})).unwrap();let n=e.project.node(&id).unwrap();assert_eq!(n.transform_keys[0].tick,200);assert_eq!(n.transform_keys[0].mode(visual::Channel::X),visual::Ease::EaseIn);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,old);
 }
}
#[cfg(test)]mod asset_action_port_tests{
 use super::*;
 #[test]fn action_library_shared_undo_and_reject_invalid(){let mut e=Engine::default();let mut call=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());call(&mut e,json!({"op":"add_asset","name":"image","kind":"image","path":"a.png"})).unwrap();let id=e.project.assets[0].id.clone();let old=e.project.clone();let rev=e.revision;
 let mut library=json!({"version":1,"actions":[{"id":"0123456789abcdef0123456789abcdef","name":"fade","event":"OnEvent","duration_ms":1000,"tracks":[{"property":"opacity","keys":[{"millisecond":0,"value":1.},{"millisecond":1000,"value":0.}]}]}]});
 call(&mut e,json!({"op":"set_asset_actions","id":id,"library":library,"expected_revision":rev})).unwrap();let saved=e.project.clone();let rev=e.revision;library["actions"][0]["tracks"][0]["keys"][0]["value"]=json!(2.);assert!(call(&mut e,json!({"op":"set_asset_actions","id":id,"library":library,"expected_revision":rev})).is_err());assert_eq!(e.project,saved);call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,old);}
}

#[cfg(test)] mod daw_tempo_tests {
 use super::*;
 #[test]fn tempo_edit_undo_and_invalid(){
  let mut e=Engine::default();e.run(Command::AddFolder{name:"Scene".into(),parent:None,lane:"lane-1".into(),start:100,duration:3000,folder_kind:None}).unwrap();
  let old=e.project.clone();let rev=e.revision;
  e.run(Command::SetTempoPoint{point:daw_tempo::Point{tick:1920,bpm:60.,n:3,d:4},expected_revision:rev}).unwrap();assert_eq!(e.project.tempo_points.len(),2);assert_eq!(e.project.nodes,old.nodes);
  let current=e.project.clone();let rev=e.revision;
  assert!(e.run(Command::RemoveTempoPoint{tick:0,expected_revision:rev}).is_err());assert!(e.run(Command::SetTempoPoint{point:daw_tempo::Point{tick:480,bpm:0.,n:4,d:4},expected_revision:rev}).is_err());assert_eq!(e.project,current);
  e.run(Command::Undo).unwrap();assert_eq!(e.project,old);e.run(Command::Redo).unwrap();assert_eq!(e.project,current);
  let mut value=serde_json::to_value(&old).unwrap();value.as_object_mut().unwrap().remove("tempo_points");assert_eq!(serde_json::from_value::<Project>(value).unwrap(),old);
 }
 #[test]fn import_legacy_optional_tempo(){let mut bundle:Value=serde_json::from_str(include_str!("../../../Tests/foundation-fixture.json")).unwrap();bundle["daw-tempo-map.json"]=json!({"schema":1,"points":[{"tick":1920,"bpm":60,"n":3,"d":4},{"tick":0,"bpm":120,"n":4,"d":4}]});let p=legacy::import(bundle.clone()).unwrap();assert_eq!(p.tempo_points[1].tick,1920);assert!(p.read_only);bundle["daw-tempo-map.json"]["points"][0]["bpm"]=json!(0);assert!(legacy::import(bundle).is_err());}
}

#[cfg(test)] mod speech_publish_tests { use super::*;
 #[test] fn batch_is_atomic_and_undoable(){
  let mut e=Engine::default();let path=std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../Tests/tone4801.opus").canonicalize().unwrap();
  let dir=std::env::temp_dir().join(format!("avs-speech-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));
  std::fs::create_dir(&dir).unwrap();let second=dir.join("second.opus");std::fs::copy(&path,&second).unwrap();
  let clip=json!({"name":"A","path":path.to_str().unwrap(),"provider":"VOICEVOX","style_id":1,"text":"こんにちは"});
  let clip2=json!({"name":"B","path":second.to_str().unwrap(),"provider":"AivisSpeech","style_id":1,"text":"テスト"});
  let third=dir.join("third.opus");std::fs::copy(&path,&third).unwrap();let clip3=json!({"name":"C","path":third.to_str().unwrap(),"provider":"重音テト（話し声風）","style_id":0,"text":"テト"});
  let req=json!({"op":"publish_speech","clips":[clip.clone(),clip2,clip3],"parent":null,"start":0,"gap_ms":200,"expected_revision":0,"expected_tick":0});
  let mut bad=req.clone();bad["clips"]=json!([clip.clone(),{"name":"B","path":dir.join("missing.opus").to_str().unwrap(),"provider":"AivisSpeech","style_id":1,"text":"テスト"}]);
  let initial=e.project.clone();assert!(e.run(serde_json::from_value(bad).unwrap()).is_err());assert_eq!(e.project,initial);
  e.run(serde_json::from_value(req.clone()).unwrap()).unwrap();assert_eq!(e.project.nodes.len(),3);assert_eq!(e.project.assets[2].legacy["speech"]["provider"],"重音テト（話し声風）");assert_eq!(e.project.assets[0].legacy["speech"]["text"],"こんにちは");assert_eq!(e.revision,1);
  assert_eq!(e.project.nodes[1].start,e.project.nodes[0].end().unwrap()+200);assert_eq!(e.project.nodes[0].lane,e.project.nodes[1].lane);
  assert!(e.run(serde_json::from_value(req).unwrap()).is_err());e.run(Command::Undo).unwrap();assert!(e.project.nodes.is_empty()&&e.project.assets.is_empty());e.run(Command::Redo).unwrap();assert_eq!(e.project.nodes.len(),3);std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]
mod reference_media_tests {
 use super::*;
 #[test]fn provenance_and_vision_undo_do_not_overwrite_manual_metadata(){
  let dir=std::env::temp_dir().join(format!("avs-reference-test-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let path=dir.join("reference.png");image::RgbaImage::from_pixel(2,2,image::Rgba([1,2,3,255])).save(&path).unwrap();
  let mut e=Engine::default();let rev=e.revision;let mut provenance=json!({"image_url":"https://example.org/image.png","source_url":"https://example.org/page","license":"CC BY","author":"Author","provider":"Commons","title":"Image"});
  let request=json!({"op":"add_reference_image","name":"Image","path":path.to_str().unwrap(),"provenance":provenance,"expected_revision":rev});e.run(serde_json::from_value(request).unwrap()).unwrap();let id=e.project.assets[0].id.clone();let rev=e.revision;
  e.run(serde_json::from_value(json!({"op":"set_asset_label","id":id,"label":"Manual","description":"human","mood":"","usage":"","tags":"","source":"manual source","generic":false,"expected_revision":rev})).unwrap()).unwrap();let old=e.project.clone();let rev=e.revision;
  e.run(serde_json::from_value(json!({"op":"set_vision_description","id":id,"path":path.to_str().unwrap(),"description":"vision","model":"local","expected_revision":rev})).unwrap()).unwrap();let asset=&e.project.assets[0];assert_eq!(asset.name,"Manual");assert_eq!(asset.legacy["Description"],"human");assert_eq!(asset.legacy["VisionDescription"],"vision");assert_eq!(asset.legacy["ReferenceProvenance"]["author"],"Author");
  e.run(Command::Undo).unwrap();assert_eq!(e.project,old);let rev=e.revision;provenance["source_url"]=json!("http://example.org");assert!(e.run(serde_json::from_value(json!({"op":"add_reference_image","name":"bad","path":path.to_str().unwrap(),"provenance":provenance,"expected_revision":rev})).unwrap()).is_err());assert_eq!(e.project,old);let _=std::fs::remove_dir_all(dir);
 }
}

#[cfg(test)] mod project_name_181_tests {
 use super::*;
 #[test] fn project_name_is_undoable_and_old_json_defaults(){let mut e=Engine::default();let mut old=serde_json::to_value(&e.project).unwrap();old.as_object_mut().unwrap().remove("name");let decoded:Project=serde_json::from_value(old).unwrap();assert_eq!(decoded.name,"新規プロジェクト");e.run(Command::RenameProject{name:"編集プロジェクト".into(),expected_revision:0}).unwrap();assert_eq!(e.project.name,"編集プロジェクト");e.run(Command::Undo).unwrap();assert_eq!(e.project.name,"新規プロジェクト");e.run(Command::Redo).unwrap();assert_eq!(e.project.name,"編集プロジェクト");}
}

#[cfg(test)] mod timeline235_tests {
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn asset(e:&mut Engine)->String{run(e,json!({"op":"add_asset","name":"clip","kind":"image","path":"source.png"})).unwrap();e.project.assets.last().unwrap().id.clone()}
 fn place(e:&mut Engine,a:&str,parent:Option<&str>,start:i64,duration:i64,overwrite:bool)->String{let rev=e.revision;run(e,json!({"op":"place","asset":a,"parent":parent,"lane":"lane-1","start":start,"duration":duration,"overwrite":overwrite,"expected_revision":rev})).unwrap();e.selection[0].clone()}
 fn folder(e:&mut Engine,parent:Option<&str>,start:i64,duration:i64)->String{run(e,json!({"op":"add_folder","name":"folder","parent":parent,"lane":"lane-1","start":start,"duration":duration})).unwrap();e.selection[0].clone()}
 #[test]fn overwrite_middle_keeps_both_source_fragments_and_undo(){let mut e=Engine::default();let a=asset(&mut e);let old=place(&mut e,&a,None,100,900,false);let before=e.project.clone();let incoming=place(&mut e,&a,None,350,300,true);assert_eq!(e.project.node(&old).unwrap().duration,250);let tail=e.project.nodes.iter().find(|n|n.id!=old&&n.id!=incoming).unwrap();assert_eq!((tail.start,tail.duration,tail.source_in),(650,350,550));assert_eq!(e.project.assets.len(),1);run(&mut e,json!({"op":"undo"})).unwrap();crate::assert_restored_project(&e.project,&before);}
 #[test]fn automatic_placement_does_not_trim(){let mut e=Engine::default();let a=asset(&mut e);let old=place(&mut e,&a,None,0,1000,false);let rev=e.revision;run(&mut e,json!({"op":"place_auto","asset":a,"parent":null,"start":0,"duration":1000,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&old).unwrap().duration,1000);let n=e.project.node(&e.selection[0]).unwrap();assert_eq!(n.lane,e.project.lanes[0].id);assert_ne!(n.lane,"lane-1");}
 #[test]fn folder_scale_recursive_left_anchor(){let mut e=Engine::default();let a=asset(&mut e);let root=folder(&mut e,None,1000,1000);let child=folder(&mut e,Some(&root),1200,600);let clip=place(&mut e,&a,Some(&child),1300,200,false);let rev=e.revision;run(&mut e,json!({"op":"scale_folder","id":root,"duration":500,"expected_revision":rev})).unwrap();assert_eq!((e.project.node(&root).unwrap().start,e.project.node(&root).unwrap().duration),(1000,500));assert_eq!((e.project.node(&child).unwrap().start,e.project.node(&child).unwrap().duration),(1100,300));assert_eq!((e.project.node(&clip).unwrap().start,e.project.node(&clip).unwrap().duration),(1150,100));let rev=e.revision;run(&mut e,json!({"op":"scale_folder","id":root,"duration":1000,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&clip).unwrap().start,1300);}
 #[test]fn folder_scale_right_anchor_and_undo(){let mut e=Engine::default();let a=asset(&mut e);let root=folder(&mut e,None,1000,1000);let child=folder(&mut e,Some(&root),1200,600);let clip=place(&mut e,&a,Some(&child),1300,200,false);let before=e.project.clone();let rev=e.revision;run(&mut e,json!({"op":"scale_folder","id":root,"start":1500,"duration":500,"expected_revision":rev})).unwrap();assert_eq!((e.project.node(&root).unwrap().start,e.project.node(&root).unwrap().duration),(1500,500));assert_eq!((e.project.node(&child).unwrap().start,e.project.node(&child).unwrap().duration),(1600,300));assert_eq!((e.project.node(&clip).unwrap().start,e.project.node(&clip).unwrap().duration),(1650,100));run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);let rev=e.revision;assert!(run(&mut e,json!({"op":"scale_folder","id":root,"start":-1,"duration":1000,"expected_revision":rev})).is_err());assert_eq!(e.project,before);}
 #[test]fn locked_overlap_is_atomic(){let mut e=Engine::default();let a=asset(&mut e);let old=place(&mut e,&a,None,100,900,false);e.project.nodes.iter_mut().find(|n|n.id==old).unwrap().locked=true;let before=e.project.clone();let rev=e.revision;assert!(run(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":350,"duration":300,"overwrite":true,"expected_revision":rev})).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);}
}

#[cfg(test)] mod teto294_publication_tests {
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 fn path()->String{std::path::Path::new(concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/teto294_draft.mid")).canonicalize().unwrap().to_string_lossy().into_owned()}
 fn command(path:&str,rev:u64,tick:i64,parent:Option<&str>)->Value{json!({"op":"publish_teto_score","name":"重音テト 歌唱譜面","path":path,"parent":parent,"start":tick,"expected_revision":rev,"expected_tick":tick})}
 #[test] fn legacy_export_publishes_lyrics_duration_and_one_undo(){
  let mut e=Engine::default();let path=path();let rev=e.revision;
  call(&mut e,json!({"op":"seek","tick":1000})).unwrap();let before=e.project.clone();
  assert!(call(&mut e,command(&path,rev+1,1000,None)).is_err());
  assert!(call(&mut e,command(&path,rev,999,None)).is_err());assert_eq!(e.project,before);
  call(&mut e,command(&path,rev,1000,None)).unwrap();let after=e.project.clone();
  let n=&after.nodes[0];let a=&after.assets[0];assert_eq!(n.start,1000);assert_eq!(n.duration,657);assert_eq!(n.asset.as_deref(),Some(a.id.as_str()));assert_eq!(e.selection,vec![n.id.clone()]);
  assert_eq!(a.legacy["midi_score"]["notes"][0]["lyric"],"あ");assert_eq!(a.legacy["midi_score"]["notes"][1]["lyric"],"な");assert_eq!(a.legacy["midi_score"]["notes"][1]["start"],210);assert_eq!(a.legacy["midi_voice_provider"],"OpenUtau");
  assert!(a.legacy.get("daw_midi_recording").is_none());assert!(!after.lanes.iter().find(|l|l.id==n.lane).unwrap().loop_enabled);
  assert_eq!(e.revision,rev+1);call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.assets,before.assets);assert_eq!(e.project.nodes,before.nodes);
  call(&mut e,json!({"op":"redo"})).unwrap();assert_eq!(e.project,after);
  let saved=serde_json::to_value(&after).unwrap();call(&mut e,json!({"op":"load","project":saved})).unwrap();assert_eq!(e.project,after);
 }
 #[test] fn fixed_folder_and_loop_lane_are_respected(){
  let mut e=Engine::default();let path=path();
  call(&mut e,json!({"op":"add_folder","name":"folder","parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let folder=e.selection[0].clone();let rev=e.revision;
  call(&mut e,json!({"op":"set_folder_time_lock","id":folder,"locked":true,"expected_revision":rev})).unwrap();
  let rev=e.revision;call(&mut e,json!({"op":"set_lane_loop","id":"lane-1","enabled":true,"expected_revision":rev})).unwrap();
  call(&mut e,json!({"op":"seek","tick":500})).unwrap();let before=e.project.clone();let rev=e.revision;
  assert!(call(&mut e,command(&path,rev,500,Some(&folder))).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  call(&mut e,json!({"op":"seek","tick":100})).unwrap();call(&mut e,command(&path,rev,100,Some(&folder))).unwrap();
  let n=e.project.node(&e.selection[0]).unwrap();assert_eq!(n.parent.as_deref(),Some(folder.as_str()));assert!(!e.project.lanes.iter().find(|l|l.id==n.lane).unwrap().loop_enabled);assert_ne!(n.lane,"lane-1");
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.lanes,before.lanes);
 }
 #[test] fn ordinary_midi_without_lyrics_and_wrong_tempo_are_rejected(){
  for (tempo,lyric) in [(120.,""),(90.,"あ")]{let mut score=midi::Score::empty(tempo);score.notes.push(midi::Note{id:1,track:0,channel:0,pitch:60,velocity:100,start:0,length:480,lyric:lyric.into()});assert!(score.validate_teto_draft().is_err());}
  let score=midi::Score::read(&path()).unwrap();assert!(score.validate_teto_draft().is_ok());
 }
}

#[cfg(test)]
mod pool_removal324_tests {
    use super::*;
    fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
    #[test] fn removal_preserves_referenced_media_and_undo(){
        let mut e=Engine::default();
        run(&mut e,json!({"op":"add_asset","name":"test","kind":"image","path":"test.png"})).unwrap();
        let id=e.project.assets[0].id.clone();
        let rev=e.revision;
        assert!(run(&mut e,json!({"op":"remove_pool_asset","id":id,"expected_revision":rev+1})).is_err());
        run(&mut e,json!({"op":"place","asset":id,"parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();
        let before=e.project.clone();let rev=e.revision;
        run(&mut e,json!({"op":"remove_pool_asset","id":id,"expected_revision":rev})).unwrap();
        assert_eq!(e.project.nodes,before.nodes);assert_eq!(e.project.assets[0].legacy["PoolRemoved"],json!(true));
        assert_eq!(e.project.assets[0].path,"test.png");
        run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
    }
    #[test] fn unused_registration_removed_and_undoable(){
        let mut e=Engine::default();run(&mut e,json!({"op":"add_asset","name":"test","kind":"image","path":"test.png"})).unwrap();
        let id=e.project.assets[0].id.clone();let rev=e.revision;
        run(&mut e,json!({"op":"remove_pool_asset","id":id,"expected_revision":rev})).unwrap();assert!(e.project.assets.is_empty());
        run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project.assets[0].id,id);
    }
}

#[cfg(test)] mod live_timeline353_tests {
 use super::*;
 #[test] fn composite_at_does_not_move_editor(){
  let mut e=Engine::default();
  e.project.assets.push(Asset{id:"image-a".into(),name:"Image".into(),kind:"image".into(),path:"a.png".into(),legacy:Value::Null});
  e.project.nodes.push(Node{id:"clip-a".into(),name:"Image".into(),parent:None,lane:"lane-1".into(),start:100,duration:100,source_in:0,asset:Some("image-a".into()),locked:false,visible:true,legacy:Value::Null,transform:visual::Transform::default(),transform_keys:vec![],time_locked:false,folder_kind:None});
  e.project.validate().unwrap();e.tick=25;let revision=e.revision;
  let a=e.run(Command::CompositeAt{tick:100}).unwrap();assert_eq!(a["composite_preview"].as_array().unwrap().len(),1);
  let b=e.run(Command::CompositeAt{tick:200}).unwrap();assert!(b["composite_preview"].as_array().unwrap().is_empty());
  assert_eq!(e.tick,25);assert_eq!(e.revision,revision);assert!(e.undo.is_empty());
  assert!(e.run(Command::CompositeAt{tick:-1}).is_err());
 }
}

#[cfg(test)] mod composite_paint383_tests {
 use super::*;
 #[test] fn independent_composite_paint_is_retired_and_atomic(){
  let path=std::env::temp_dir().join(format!("avs-composite-paint-{}.png",std::process::id()));
  image::RgbaImage::from_pixel(960,540,image::Rgba([255,0,0,128])).save(&path).unwrap();
  let mut e=Engine::default();
  for (i,kind) in ["video","image","model3d","puppet","vector","text"].iter().enumerate(){
   let id=format!("fixture-{i}");let asset=format!("asset-fixture-{i}");
   e.project.assets.push(Asset{id:asset.clone(),name:id.clone(),kind:kind.to_string(),path:format!("fixture-{i}.bin"),legacy:Value::Null});
   e.project.nodes.push(Node{id:id.clone(),name:id,parent:None,lane:"lane-1".into(),start:0,duration:5000,source_in:0,asset:Some(asset),locked:false,visible:true,transform:visual::Transform::default(),transform_keys:vec![],time_locked:false,folder_kind:None,legacy:Value::Null});
  }
  let before=e.project.clone();e.project.validate().unwrap();
  let request=||json!({"op":"add_composite_paint","path":path.to_string_lossy(),"expected_revision":0,"expected_tick":0,"duration":1000});
  assert!(e.run(serde_json::from_value(request()).unwrap()).is_err());assert_eq!(e.project,before);
  let _=std::fs::remove_file(path);
 }
}

mod photo_clip;
mod photo_document_crop;

#[cfg(test)]mod preview_seek431_tests{use super::*;
 #[test]fn partial_matches_full_and_rejects_stale_revision(){let mut e=Engine::default();let rev=e.revision;let before=e.project.clone();let partial=e.run(Command::SeekPreview{tick:127,expected_revision:rev}).unwrap();let full=e.snapshot();assert!(partial.get("project").is_none());for (k,v) in partial.as_object().unwrap(){assert_eq!(full.get(k),Some(v));}assert_eq!(e.project,before);assert!(e.run(Command::SeekPreview{tick:128,expected_revision:rev+1}).is_err());assert_eq!(e.tick,127);}
}

#[cfg(test)] mod interaction432_tests {
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test] fn selection_partial_and_atomic(){let mut e=Engine::default();run(&mut e,json!({"op":"add_asset","name":"test","kind":"image","path":"a.png"})).unwrap();let a=e.project.assets[0].id.clone();run(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let id=e.selection[0].clone();let before=e.project.clone();let rev=e.revision;let patch=run(&mut e,json!({"op":"select_preview","ids":[id,id],"expected_revision":rev})).unwrap();assert_eq!(patch["selection"].as_array().unwrap().len(),1);assert!(patch.get("project").is_none());assert!(patch.get("composite_preview").is_none());assert_eq!(e.project,before);assert_eq!(e.revision,rev);assert!(run(&mut e,json!({"op":"select_preview","ids":["missing"],"expected_revision":rev})).is_err());assert_eq!(e.selection,vec![id]);}
 #[test] fn trim_restores_known_source(){let mut e=Engine::default();run(&mut e,json!({"op":"add_asset","name":"audio","kind":"audio","path":"a.wav"})).unwrap();e.project.assets[0].legacy=json!({"audio_seconds":5.});let a=e.project.assets[0].id.clone();run(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":1000,"duration":3000})).unwrap();let id=e.selection[0].clone();for (start,duration) in [(1500,2000),(1000,3000),(1000,5000)] {let rev=e.revision;run(&mut e,json!({"op":"trim","id":id,"start":start,"duration":duration,"expected_revision":rev})).unwrap();assert_eq!(e.project.node(&id).unwrap().duration,duration);}let rev=e.revision;let before=e.project.clone();assert!(run(&mut e,json!({"op":"trim","id":id,"start":1000,"duration":5001,"expected_revision":rev})).is_err());assert_eq!(e.project,before);}
}

#[cfg(test)]mod generated_drop435_tests{
 use super::*;
 #[test]fn generated_drop_is_atomic_and_undoable(){
  let dir=std::env::temp_dir().join(format!("avs-generated435-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let path=dir.join("image.png");image::RgbaImage::from_pixel(2,2,image::Rgba([1,2,3,255])).save(&path).unwrap();
  let mut e=Engine::default();let before=e.project.clone();let rev=e.revision;
  let make=|revision|json!({"op":"add_generated_image","name":"生成画像","path":path.to_str().unwrap(),"prompt_id":"test","prompt":"test","expected_revision":revision,"lane":"lane-1","start":0});
  e.run(serde_json::from_value(make(rev)).unwrap()).unwrap();assert_eq!(e.project.assets.len(),before.assets.len()+1);assert_eq!(e.project.nodes.len(),before.nodes.len()+1);let placed=e.project.clone();let rev=e.revision;
  assert!(e.run(serde_json::from_value(make(rev)).unwrap()).is_err());assert_eq!(e.project,placed);assert_eq!(e.revision,rev);
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);let _=std::fs::remove_dir_all(dir);
 }
}

#[cfg(test)]mod generated_video443_tests{
 use super::*;
 #[test]fn generated_video_uses_source_duration_and_atomic_undo(){
  let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");
  let mut e=Engine::default();let before=e.project.clone();let rev=e.revision;let duration=media_source::probe(path,e.project.tick_rate).unwrap().1;
  let make=|revision|json!({"op":"add_generated_video443","name":"生成動画","path":path,"prompt_id":"test","prompt":"test","expected_revision":revision,"lane":"lane-1","start":0});
  e.run(serde_json::from_value(make(rev)).unwrap()).unwrap();assert_eq!(e.project.nodes.last().unwrap().duration,duration);assert_eq!(e.project.assets.last().unwrap().kind,"video");
  let placed=e.project.clone();let rev=e.revision;assert!(e.run(serde_json::from_value(make(rev)).unwrap()).is_err());assert_eq!(e.project,placed);assert_eq!(e.revision,rev);
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
 }
}

#[cfg(test)] mod video_vision458_tests {
 use super::*;
 #[test]fn video_labels_are_atomic_and_undoable(){
  let mut e=Engine::default();let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");
  e.run(serde_json::from_value(json!({"op":"add_asset","name":"clip","kind":"video","path":path})).unwrap()).unwrap();
  let id=e.project.assets[0].id.clone();let old=e.project.clone();let rev=e.revision;
  let req=json!({"op":"set_video_vision458","id":id,"path":path,"description":"sample","model":"local","frames":[{"time_us":0,"text":"first"},{"time_us":1000,"text":"second"}],"expected_revision":rev});
  let mut bad=req.clone();bad["frames"][1]["time_us"]=json!(0);assert!(e.run(serde_json::from_value(bad).unwrap()).is_err());assert_eq!(e.project,old);
  e.run(serde_json::from_value(req).unwrap()).unwrap();assert_eq!(e.project.assets[0].legacy["VisionFrames458"][1]["text"],"second");e.run(Command::Undo).unwrap();assert_eq!(e.project,old);
 }
}

#[cfg(test)] mod video_vision462_tests {
 use super::*;
 #[test] fn accumulated_labels_bound_and_undo(){
  let mut e=Engine::default();let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");
  e.run(serde_json::from_value(json!({"op":"add_asset","name":"clip","kind":"video","path":path})).unwrap()).unwrap();
  let id=e.project.assets[0].id.clone();let old=e.project.clone();let rev=e.revision;
  let frames:Vec<_>=(0..32).map(|i|json!({"time_us":i*1000,"text":"sample"})).collect();
  let req=json!({"op":"set_video_vision458","id":id,"path":path,"description":"sample","model":"local","frames":frames,"source_stamp462":"a".repeat(64),"expected_revision":rev});
  let mut bad=req.clone();bad["frames"].as_array_mut().unwrap().push(json!({"time_us":32000,"text":"extra"}));assert!(e.run(serde_json::from_value(bad).unwrap()).is_err());assert_eq!(e.project,old);
  e.run(serde_json::from_value(req).unwrap()).unwrap();assert_eq!(e.project.assets[0].legacy["VisionFrames458"].as_array().unwrap().len(),32);
  e.run(Command::Undo).unwrap();assert_eq!(e.project,old);
 }
}

#[cfg(test)] mod generated_music463_tests {
 use super::*;
 #[test] fn generated_music_register_place_undo_and_reject(){
  let dir=std::env::temp_dir().join(format!("avs-generated-music463-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let path=dir.join("score.mid");let other=dir.join("other.mid");let bad=dir.join("bad.mid");let _=std::fs::remove_file(&path);let _=std::fs::remove_file(&other);let _=std::fs::remove_file(&bad);
  let mut e=Engine::default();let before=e.project.clone();
  let make=|revision:u64,dst:&std::path::Path,notes:Value|json!({"op":"add_generated_music463","name":"AI作曲","path":dst.to_str().unwrap(),"prompt_id":"test","prompt":"静かなBGM","bpm":120,"bars":2,"program":24,"notes":notes,"expected_revision":revision,"lane":"lane-1","start":0});
  let notes=json!([[0,4,60,90],[0,4,64,80],[4,8,60,75]]);
  let rev=e.revision;e.run(serde_json::from_value(make(rev,&path,notes.clone())).unwrap()).unwrap();
  let s=midi::Score::read(path.to_str().unwrap()).unwrap();assert_eq!(s.end(),3840);assert_eq!(s.notes.len(),3);assert_eq!(s.metadata()["midi_score"]["programs"][0],json!(24));assert_eq!(e.project.nodes.last().unwrap().duration,s.duration(e.project.tick_rate));
  let placed=e.project.clone();let rev=e.revision;assert!(e.run(serde_json::from_value(make(rev,&other,notes)).unwrap()).is_err());assert!(!other.exists());assert_eq!(e.project,placed);
  assert!(e.run(serde_json::from_value(make(rev,&bad,json!([[0,4,60,90],[2,4,60,90]]))).unwrap()).is_err());assert!(!bad.exists());assert_eq!(e.revision,rev);assert_eq!(e.project,placed);
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);e.run(Command::Redo).unwrap();assert_eq!(e.project,placed);let _=std::fs::remove_dir_all(dir);
 }
}

#[cfg(test)] mod generated_arrangement464_tests {
 use super::*;
 #[test] fn register_multitrack_and_reject_ambiguous_payload(){
  let dir=std::env::temp_dir().join(format!("avs-arrangement464-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();
  let file=dir.join("score.mid");let bad=dir.join("bad.mid");let _=std::fs::remove_file(&file);let _=std::fs::remove_file(&bad);
  let mut e=Engine::default();let before=e.project.clone();
  let make=|rev:u64,path:&std::path::Path,notes:Value|json!({"op":"add_generated_music463","name":"AI編曲","path":path.to_str().unwrap(),"prompt_id":"test464","prompt":"BGM","bpm":120,"bars":2,"program":24,"notes":notes,"parts464":[[[0,4,60,90]],[[0,8,48,80]],[[0,1,36,100]]],"expected_revision":rev,"lane":"lane-1","start":0});
  let rev=e.revision;assert!(e.run(serde_json::from_value(make(rev,&bad,json!([[0,4,60,90]]))).unwrap()).is_err());assert!(!bad.exists());assert_eq!(e.project,before);
  e.run(serde_json::from_value(make(rev,&file,json!([]))).unwrap()).unwrap();let s=midi::Score::read(file.to_str().unwrap()).unwrap();assert_eq!(s.notes.len(),3);assert_eq!(s.metadata()["midi_score"]["tracks"],json!(4));assert_eq!(e.project.assets.last().unwrap().legacy["GenerationProvenance"]["arrangement_parts"],json!(3));
  assert_eq!(e.project.nodes.last().unwrap().duration,s.duration(e.project.tick_rate));let after=e.project.clone();e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);e.run(Command::Redo).unwrap();assert_eq!(e.project,after);let _=std::fs::remove_dir_all(dir);
 }
}

#[cfg(test)] mod split_arrangement465_tests {
 use super::*;
 #[test] fn split_register_place_reject_undo_redo(){
  let dir=std::env::temp_dir().join(format!("avs-split465-{}-{:?}",std::process::id(),std::thread::current().id()));std::fs::create_dir_all(&dir).unwrap();
  let file=dir.join("score.mid");let bass=dir.join("bass.mid");let drums=dir.join("drums.mid");
  let mut e=Engine::default();let before=e.project.clone();let rev=e.revision;
  let cmd=|rev:u64|json!({"op":"add_generated_music463","name":"AI編曲","path":file.to_str().unwrap(),"prompt_id":"test465","prompt":"BGM","bpm":120,"bars":2,"program":24,"notes":[],"parts464":[[[0,4,60,90]],[[0,8,48,80]],[[0,1,36,100]]],"split465":true,"expected_revision":rev,"lane":"lane-1","start":200});
  let run=|e:&mut Engine,v:Value|e.run(serde_json::from_value(v).unwrap());
  std::fs::write(&bass,b"existing").unwrap();assert!(run(&mut e,cmd(rev)).is_err());assert!(!file.exists());assert!(!drums.exists());assert_eq!(std::fs::read(&bass).unwrap(),b"existing");assert_eq!(e.project,before);std::fs::remove_file(&bass).unwrap();
  let mut nested=cmd(rev);nested["parent"]=json!("folder-x");assert!(run(&mut e,nested).is_err());assert!(run(&mut e,cmd(rev+1)).is_err());assert!(!file.exists());
  run(&mut e,cmd(rev)).unwrap();assert_eq!(e.project.assets.len(),3);assert_eq!(e.project.lanes.len(),3);assert_eq!(e.project.nodes.len(),3);assert_eq!(e.selection.len(),3);
  for (i,a) in e.project.assets.iter().enumerate(){let s=midi::Score::read(&a.path).unwrap();assert_eq!(s.end(),3840);assert_eq!(s.notes.len(),1);assert_eq!(s.notes[0].track,0);assert_eq!(s.notes[0].channel,[0,1,9][i]);assert_eq!(a.legacy["GenerationProvenance"]["arrangement_part465"],json!(i));let n=&e.project.nodes[i];assert_eq!(n.start,200);assert_eq!(n.duration,4000);assert_eq!(n.lane,e.project.lanes[i].id);}
  let after=e.project.clone();e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);assert!(file.exists()&&bass.exists()&&drums.exists());e.run(Command::Redo).unwrap();assert_eq!(e.project,after);
  let _=std::fs::remove_dir_all(dir);
 }
 #[test] fn split_pool_only_preserves_lane_count(){
  let dir=std::env::temp_dir().join(format!("avs-split-pool465-{}-{:?}",std::process::id(),std::thread::current().id()));std::fs::create_dir_all(&dir).unwrap();let file=dir.join("score.mid");let mut e=Engine::default();let rev=e.revision;
  e.run(serde_json::from_value(json!({"op":"add_generated_music463","name":"AI編曲","path":file.to_str().unwrap(),"prompt_id":"pool465","prompt":"BGM","bpm":100,"bars":1,"program":0,"notes":[],"parts464":[[[0,1,60,90]],[[0,1,48,80]]],"split465":true,"expected_revision":rev})).unwrap()).unwrap();
  assert_eq!(e.project.lanes.len(),1);assert!(e.project.nodes.is_empty());assert_eq!(e.project.assets.len(),2);assert!(!dir.join("drums.mid").exists());let _=std::fs::remove_dir_all(dir);
 }
}

#[cfg(test)] mod generated_audio470_tests {
 use super::*;
 #[test] fn generated_audio471_accepts_three_minutes_and_rejects_longer(){
  let dir=std::env::temp_dir().join(format!("avs-generated-audio471-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();
  for seconds in [180u32,181] {let file=dir.join(format!("{seconds}.wav"));let n=16000*seconds;let mut wav=b"RIFF".to_vec();wav.extend((n+36).to_le_bytes());wav.extend(b"WAVEfmt ");wav.extend(16u32.to_le_bytes());wav.extend(1u16.to_le_bytes());wav.extend(1u16.to_le_bytes());wav.extend(8000u32.to_le_bytes());wav.extend(16000u32.to_le_bytes());wav.extend(2u16.to_le_bytes());wav.extend(16u16.to_le_bytes());wav.extend(b"data");wav.extend(n.to_le_bytes());wav.resize((n+44) as usize,0);std::fs::write(&file,wav).unwrap();let mut e=Engine::default();let rev=e.revision;let before=e.project.clone();let cmd=json!({"op":"add_generated_audio470","name":"長尺生成音声","path":file,"prompt_id":"test","prompt":"audio","expected_revision":rev});let result=e.run(serde_json::from_value(cmd).unwrap());if seconds==180{assert!(result.is_ok());assert_eq!(e.project.assets.last().unwrap().legacy["audio_seconds"].as_f64(),Some(180.));}else{assert!(result.is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);}}
  std::fs::remove_dir_all(dir).unwrap();
 }
 #[test] fn generated_audio_is_atomic_and_uses_wave_duration(){
  let dir=std::env::temp_dir().join(format!("avs-generated-audio470-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();let file=dir.join("audio.wav");
  let mut wav=b"RIFF".to_vec();wav.extend(16036u32.to_le_bytes());wav.extend(b"WAVEfmt ");wav.extend(16u32.to_le_bytes());wav.extend(1u16.to_le_bytes());wav.extend(1u16.to_le_bytes());wav.extend(8000u32.to_le_bytes());wav.extend(16000u32.to_le_bytes());wav.extend(2u16.to_le_bytes());wav.extend(16u16.to_le_bytes());wav.extend(b"data");wav.extend(16000u32.to_le_bytes());wav.resize(16044,0);std::fs::write(&file,wav).unwrap();
  let mut e=Engine::default();let before=e.project.clone();let make=|rev|json!({"op":"add_generated_audio470","name":"生成音声","path":file,"prompt_id":"test","prompt":"audio","expected_revision":rev,"lane":"lane-1","start":0});let rev=e.revision;
  e.run(serde_json::from_value(make(rev)).unwrap()).unwrap();assert_eq!(e.project.nodes.last().unwrap().duration,e.project.tick_rate);assert_eq!(e.project.assets.last().unwrap().kind,"audio");let placed=e.project.clone();let rev=e.revision;
  assert!(e.run(serde_json::from_value(make(rev)).unwrap()).is_err());assert_eq!(e.project,placed);assert_eq!(e.revision,rev);e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)] mod midi_trim584_tests {
 use super::*;
 #[test] fn midi_extension_and_trim_keep_score_and_allow_edits(){
  let dir=std::env::temp_dir().join(format!("avs-midi584-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();
  let path=|n:&str|dir.join(n).to_string_lossy().into_owned();let mut e=Engine::default();
  e.run(Command::CreateMidiPlacement{new_lane_bottom:false,name:"MIDI".into(),path:path("a.mid"),parent:None,start:1000,bpm:120.,program:Some((0,0)),lane:None,voice:None,chords:None,expected_revision:0,expected_tick:0}).unwrap();
  let id=e.selection[0].clone();let duration=e.project.node(&id).unwrap().duration;let rev=e.revision;
  e.run(Command::Trim{id:id.clone(),start:1000,duration:duration+2000,expected_revision:Some(rev)}).unwrap();
  assert_eq!(e.project.node(&id).unwrap().duration,duration+2000);let rev=e.revision;
  e.run(Command::EditMidiPlacement{id:id.clone(),path:path("b.mid"),notes:vec![midi::Note{id:1,track:0,channel:0,pitch:60,velocity:100,start:0,length:4800,lyric:String::new()}],program:None,expected_revision:rev}).unwrap();
  assert_eq!(e.project.node(&id).unwrap().duration,duration+2000);let rev=e.revision;
  e.run(Command::Trim{id:id.clone(),start:1100,duration:duration+1900,expected_revision:Some(rev)}).unwrap();assert_eq!(e.project.node(&id).unwrap().source_in,100);
  let rev=e.revision;e.run(Command::Trim{id:id.clone(),start:1000,duration:duration+2000,expected_revision:Some(rev)}).unwrap();assert_eq!(e.project.node(&id).unwrap().source_in,0);
  e.run(Command::Undo).unwrap();assert_eq!(e.project.node(&id).unwrap().source_in,100);std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)] mod instrument_bottom589_tests {
 use super::*;
 #[test] fn append_bottom_lane_is_one_undoable_midi_transaction(){
  let dir=std::env::temp_dir().join(format!("avs-instrument589-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();
  let mut e=Engine::default();let before=e.project.clone();let original=e.project.lanes.iter().map(|l|l.id.clone()).collect::<Vec<_>>();let rev=e.revision;
  e.run(serde_json::from_value(json!({"op":"create_midi_placement","name":"Drums","path":dir.join("score.mid"),"parent":null,"start":0,"bpm":120.,"program":[9,0],"new_lane_bottom":true,"expected_revision":rev,"expected_tick":0})).unwrap()).unwrap();
  assert_eq!(e.project.lanes.len(),original.len()+1);assert_eq!(e.project.lanes[..original.len()].iter().map(|l|l.id.clone()).collect::<Vec<_>>(),original);
  assert_eq!(e.project.nodes.last().unwrap().lane,e.project.lanes.last().unwrap().id);assert_eq!(e.project.assets.last().unwrap().legacy["midi_default_channel"],9);
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)] mod vocal_model592_tests {
 use super::*;
 #[test] fn clip_model_is_copy_on_write_and_undoable(){
  let mut e=Engine::default();let mut a=Asset{id:"midi-original".into(),name:"Score".into(),kind:"midi".into(),path:"score.mid".into(),legacy:json!({"midi_voice_provider":"VOICEVOX"})};
  a.legacy["GeneralPurpose"]=json!(true);e.project.assets.push(a.clone());
  for (i,start) in [0,1000].into_iter().enumerate(){e.project.nodes.push(Node{transform_keys:vec![],time_locked:false,folder_kind:None,transform:visual::Transform::default(),id:format!("voice-{i}"),name:"Score".into(),parent:None,lane:"lane-1".into(),start,duration:1000,source_in:0,asset:Some(a.id.clone()),locked:false,visible:true,legacy:Value::Null});}
  let before=e.project.clone();let rev=e.revision;
  let bad=json!({"provider":"AivisSpeech","id":3,"name":"Wrong","native592":false});
  assert!(e.run(Command::SetMidiVoiceModel592{id:"voice-0".into(),model:Some(bad),expected_revision:rev}).is_err());assert_eq!(e.project,before);
  let model=json!({"provider":"VOICEVOX","id":3000,"name":"Singer","native592":true});
  e.run(Command::SetMidiVoiceModel592{id:"voice-0".into(),model:Some(model.clone()),expected_revision:rev}).unwrap();
  assert_ne!(e.project.nodes[0].asset,e.project.nodes[1].asset);assert_eq!(e.project.assets[0],a);
  let fork=e.project.assets.iter().find(|a|Some(&a.id)==e.project.nodes[0].asset.as_ref()).unwrap();assert_eq!(fork.legacy["midi_voice_model592"],model);
  assert_eq!(preserve_asset_label(&fork.legacy,json!({}))["midi_voice_model592"],model);
  e.run(Command::Undo).unwrap();crate::assert_restored_project(&e.project,&before);
 }
}

#[cfg(test)] mod vocal_overlap594_tests {
 use super::*;
 #[test] fn three_vocal_instruments_same_time_have_independent_lanes_and_assets(){
  let dir=std::env::temp_dir().join(format!("avs-vocal594-{}-{}",std::process::id(),std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()));std::fs::create_dir(&dir).unwrap();
  let mut e=Engine::default();
  for (i,voice) in ["OpenUtau","VOICEVOX","AivisSpeech"].into_iter().enumerate(){
   let rev=e.revision;
   e.run(serde_json::from_value(json!({"op":"create_midi_placement","name":voice,"path":dir.join(format!("{i}.mid")),"parent":null,"start":0,"bpm":120.,"new_lane_bottom":true,"voice":voice,"expected_revision":rev,"expected_tick":0})).unwrap()).unwrap();
   let id=e.selection[0].clone();let rev=e.revision;
   e.run(Command::EditMidiPlacement{id,path:dir.join(format!("edit-{i}.mid")).to_string_lossy().into_owned(),notes:vec![midi::Note{id:1,track:0,channel:0,pitch:60+i as u8,velocity:90,start:0,length:480,lyric:"あ".into()}],program:None,expected_revision:rev}).unwrap();
  }
  assert_eq!(e.project.nodes.len(),3);assert!(e.project.nodes.iter().all(|n|n.start==0));
  for i in 0..3{let n=&e.project.nodes[i];let a=e.project.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).unwrap();assert_eq!(a.legacy["midi_voice_provider"],["OpenUtau","VOICEVOX","AivisSpeech"][i]);for j in 0..i{assert_ne!(e.project.nodes[j].lane,n.lane);assert_ne!(e.project.nodes[j].asset,n.asset);}}
  // Bind different rendered tones to the three placements and exercise the
  // shared export mixer, not the vocal engines themselves.
  for i in 0..3{
   let n=e.project.nodes[i].clone();let a=e.project.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).unwrap();
   let hash=daw_freeze::hash_bytes(&std::fs::read(&a.path).unwrap());let path=dir.join(format!("{i}.opus"));
   let frames=(midi::Score::read(&a.path).unwrap().duration(48000)+2400) as usize;
   opus_audio::encode_file(&path,2,frames,|at,out|{for (j,v) in out.iter_mut().enumerate(){*v=0.1*((at+j/2) as f32*(0.02+i as f32*0.01)).sin();}Ok(())}).unwrap();
   let rev=e.revision;e.run(Command::SetMidiPluginRender{id:n.id,path:Some(path.to_string_lossy().into_owned()),source_sha256:Some(hash),label:Some(format!("voice {i}")),expected_revision:rev}).unwrap();
  }
  // A separate playback/export engine loads JSON, not the editing engine's memory.
  let saved=serde_json::to_value(&e.project).unwrap();let mut playback=Engine::default();
  playback.run(Command::Load{project:serde_json::from_value(saved).unwrap()}).unwrap();
  assert_eq!(playback.project,e.project);
  let mut mix=wave::PcmStream::open_export(&playback.project,0,100).unwrap();let mut samples=[0.;1024];assert_eq!(mix.pull(&mut samples).unwrap(),512);assert!(samples.iter().any(|v|v.abs()>0.02));drop(mix);
  // An edit invalidates only the edited singer; untouched voices survive reloading.
  let id=playback.project.nodes[0].id.clone();let rev=playback.revision;
  playback.run(Command::EditMidiPlacement{id:id.clone(),path:dir.join("changed.mid").to_string_lossy().into_owned(),notes:vec![midi::Note{id:1,track:0,channel:0,pitch:67,velocity:90,start:0,length:480,lyric:"い".into()}],program:None,expected_revision:rev}).unwrap();
  for (i,n) in playback.project.nodes.iter().enumerate(){let a=playback.project.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).unwrap();assert_eq!(daw_freeze::binding(a).unwrap().is_some(),i!=0);}
  // A missing rendered file is eligible for automatic recovery on document load.
  std::fs::remove_file(dir.join("1.opus")).unwrap();let mut recovery=Engine::default();recovery.run(Command::Load{project:e.project.clone()}).unwrap();
  for (i,n) in recovery.project.nodes.iter().enumerate(){let a=recovery.project.assets.iter().find(|a|Some(&a.id)==n.asset.as_ref()).unwrap();assert_eq!(daw_freeze::binding(a).unwrap().is_some(),i!=1);}
  std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)] mod vocal_expression600_tests {
 use super::*;
 fn curve()->Value{json!({"startCents":-50,"endCents":20,"depthCents":35,"periodMs":180,"lengthPercent":70,"curve":[{"at":0,"cents":-50},{"at":500,"cents":120},{"at":1000,"cents":20}]})}
 #[test] fn expression_bounds_and_note_identity(){
  let value=curve();assert!(valid_expression600(&value));let mut bad=value.clone();bad["curve"][1]["at"]=json!(1000);assert!(!valid_expression600(&bad));
  let mut note=midi::Note{id:4,track:0,channel:0,pitch:60,velocity:90,start:0,length:480,lyric:"あ".into()};
  let mut a=Asset{id:"a".into(),name:"Vocal".into(),kind:"midi".into(),path:"score.mid".into(),legacy:json!({"midi_expression600":{}})};
  a.legacy["midi_expression600"][expression_key600(&note).as_str()]=value.clone();let old=note.clone();note.start=480;note.length=240;note.pitch=64;
  migrate_expression600(&mut a,&[old],&[note.clone()]);assert_eq!(a.legacy["midi_expression600"][expression_key600(&note).as_str()],value);
  let mut reloaded=note.clone();reloaded.id=1;let meta=preserve_asset_label(&a.legacy,json!({"midi_score":{"notes":[reloaded]}}));assert_eq!(meta["midi_expression600"][expression_key600(&note).as_str()],value);
  migrate_expression600(&mut a,&[note],&[]);assert!(a.legacy.get("midi_expression600").is_none());
 }
}

#[cfg(test)] mod puppet_animation648_tests {
 use super::*;
 fn run(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).unwrap())}
 #[test]fn per_placement_animation_history_and_validation(){
  let dir=std::env::temp_dir().join(format!("avs-choice648-{}",std::process::id()));std::fs::create_dir_all(&dir).unwrap();let path=dir.join("model.inx");
  let root=serde_json::to_vec(&json!({"nodes":{},"animations":{"A":{},"B":{},"Add":{"additive":true}}})).unwrap();let mut data=b"TRNSRTS\0".to_vec();data.extend((root.len() as u32).to_be_bytes());data.extend(root);data.extend(b"TEX_SECT\0\0\0\0");std::fs::write(&path,&data).unwrap();
  let mut e=Engine::default();run(&mut e,json!({"op":"add_asset","name":"Model","kind":"puppet","path":path.to_str().unwrap()})).unwrap();let a=e.project.assets[0].id.clone();
  run(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let first=e.selection[0].clone();
  let rev=e.revision;run(&mut e,json!({"op":"set_puppet_animation648","id":first,"animation":"A","expected_revision":rev})).unwrap();assert_eq!(puppet::animation648(e.project.node(&first).unwrap()),Some("A"));
  run(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":1000,"duration":1000})).unwrap();let second=e.selection[0].clone();let rev=e.revision;
  run(&mut e,json!({"op":"set_puppet_animation648","id":second,"animation":"B","expected_revision":rev})).unwrap();assert_eq!(preview::composite_plan(&e.project,0)[0].puppet_animation648,Some("A"));assert_eq!(preview::composite_plan(&e.project,1000)[0].puppet_animation648,Some("B"));
  let before=e.project.clone();let rev=e.revision;for (id,name,r) in [(&first,"B",rev),(&second,"missing",rev),(&second,"Add",rev),(&second,"A",rev-1)]{assert!(run(&mut e,json!({"op":"set_puppet_animation648","id":id,"animation":name,"expected_revision":r})).is_err());assert_eq!(e.project,before);}
  run(&mut e,json!({"op":"set_puppet_animation648","id":second,"animation":"","expected_revision":rev})).unwrap();assert_eq!(puppet::animation648(e.project.node(&second).unwrap()),Some(""));run(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
  let rev=e.revision;run(&mut e,json!({"op":"set_puppet_animation648","id":second,"animation":null,"expected_revision":rev})).unwrap();assert_eq!(puppet::animation648(e.project.node(&second).unwrap()),None);
  assert_eq!(std::fs::read(&path).unwrap(),data);std::fs::remove_dir_all(dir).unwrap();
 }
}
