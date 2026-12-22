//! Bounded video edits, staged through the existing Core commands. No model code; audio admission probes only existing registered sources.
use super::*;
#[derive(Debug,Deserialize)]
#[serde(tag="action",rename_all="snake_case",deny_unknown_fields)]
pub enum AgentStep436 {
    Trim{id:String,head:i64,tail:i64},
    Split{id:String,at:i64},
    Move{id:String,start:i64},
    Relocate{id:String,start:i64,lane:String},
    PasteExcerpt{id:String,from:i64,to:i64,start:i64,lane:String},
    Audio{id:String,asset:String,offset:i64,duration:i64,gain:f32,fade_in:i64,fade_out:i64},
    Transform{id:String,#[serde(default)]x:Option<f32>,#[serde(default)]y:Option<f32>,#[serde(default)]scale_x:Option<f32>,#[serde(default)]scale_y:Option<f32>,#[serde(default)]rotation:Option<f32>,#[serde(default)]opacity:Option<f32>},
    Animate{id:String,channel:visual::Channel,from:i64,to:i64,from_value:f32,to_value:f32,#[serde(default)]ease:visual::Ease},
    Media{id:String,#[serde(default)]speed_start:Option<f64>,#[serde(default)]speed_end:Option<f64>,#[serde(default)]fade_in:Option<i64>,#[serde(default)]fade_out:Option<i64>},
}
impl AgentStep436 {fn id(&self)->&str {match self{Self::Trim{id,..}|Self::Split{id,..}|Self::Move{id,..}|Self::Relocate{id,..}|Self::PasteExcerpt{id,..}|Self::Audio{id,..}|Self::Transform{id,..}|Self::Animate{id,..}|Self::Media{id,..}=>id}}}

fn destination924(e:&Engine,n:&Node,lane:&str,start:i64,duration:i64,include_source:bool)->R<(i64,i64)>{
    let end=start.checked_add(duration).ok_or("destination time overflow")?;
    require(start>=0&&duration>0&&end<=MAX_TIME,"agent destination time range")?;
    let source=e.project.lanes.iter().position(|v|v.id==n.lane&&!v.loop_enabled).ok_or("agent source lane unavailable")?;
    let dest=e.project.lanes.iter().position(|v|v.id==lane&&!v.locked&&!v.loop_enabled).ok_or("agent destination lane unavailable")?;
    require(!e.project.nodes.iter().any(|v|(include_source||v.id!=n.id)&&v.parent.is_none()&&v.lane==lane&&v.start<end&&start<v.end().unwrap_or(MAX_TIME)),"agent destination would overlap another clip")?;
    Ok((start-n.start,dest as i64-source as i64))
}
fn stage_plan(e:&Engine,steps:Vec<AgentStep436>,revision:u64,tick:i64)->R<Engine> {
    require(!e.project.read_only&&e.revision==revision&&e.tick==tick,"agent context changed")?;
    require(!steps.is_empty()&&steps.len()<=8&&e.selection.len()<=8,"agent operation limit")?;
    // The live project/history/selection are untouched until every step succeeds.
    let mut stage=Engine{project:e.project.clone(),selection:e.selection.clone(),tick,revision,..Engine::default()};
    let mut audio_anchors=HashSet::new();let mut animated=HashSet::new();let mut production_lanes:HashMap<bool,String>=HashMap::new();
    for step in steps {
        let id=step.id().to_owned();
        require(e.selection.contains(&id),"agent target outside selection")?;
        if matches!(&step,AgentStep436::Trim{..}|AgentStep436::Split{..}|AgentStep436::Move{..}|AgentStep436::Media{..}|AgentStep436::Relocate{..}|AgentStep436::PasteExcerpt{..}){require(!audio_anchors.contains(&id),"place audio after video time edits")?;require(!animated.contains(&id),"animate after video time edits")?;}
        stage.project.editable(&id)?;
        let n=stage.project.node(&id)?;
        let audio_ok=matches!(&step,AgentStep436::Trim{..}|AgentStep436::Split{..}|AgentStep436::Move{..}|AgentStep436::Relocate{..}|AgentStep436::PasteExcerpt{..});
        require(n.asset.as_ref().is_some_and(|a|stage.project.assets.iter().any(|v|&v.id==a&&(v.kind=="video"||audio_ok&&v.kind=="audio"))),"agent requires editable video or audio placement")?;
        let rev=stage.revision;
        let command=match step {
            AgentStep436::Audio{id:_,asset,offset,duration,gain,fade_in,fade_out}=>{
                require(n.parent.is_none()&&!stage.project.lanes.iter().any(|l|l.id==n.lane&&l.loop_enabled),"agent audio requires root non-loop video")?;
                require(offset>=0&&duration>0&&offset.checked_add(duration).is_some_and(|end|end<=n.duration),"agent audio outside video range")?;
                require(gain.is_finite()&&(0.0..=1.0).contains(&gain)&&fade_in>=0&&fade_out>=0&&fade_in<=duration&&fade_out<=duration,"agent audio gain or fade invalid")?;
                let start=n.start.checked_add(offset).ok_or("agent audio time overflow")?;
                let source=stage.project.assets.iter().find(|a|a.id==asset).ok_or("agent audio asset missing")?;
                require(source.kind=="audio"&&source.legacy.get("PoolRemoved").and_then(Value::as_bool)!=Some(true)&&source.legacy.get("separated_video_audio").and_then(Value::as_bool)!=Some(true),"agent audio pool asset required")?;
                require(duration<=wave::media_duration(std::path::Path::new(&source.path),stage.project.tick_rate)?,"agent audio exceeds source length")?;
                require(stage.project.lanes.len()<256,"agent audio lane limit")?;audio_anchors.insert(id.clone());
                stage.run(Command::AddLane{name:"AI 音楽・効果音".into()})?;
                let lane=stage.project.lanes.last().ok_or("agent audio lane missing")?.id.clone();
                stage.run(Command::SetMix{id:lane.clone(),gain,muted:false})?;
                let rev=stage.revision;
                stage.run(Command::Place{asset,parent:None,lane,start,duration,expected_revision:Some(rev),overwrite:false})?;
                let clip=stage.selection.first().ok_or("agent audio placement missing")?.clone();
                Command::SetClipMedia{id:clip,speed_start:None,speed_end:None,fade_in:Some(fade_in),fade_out:Some(fade_out),display:None,preserve_pitch:None,expected_revision:stage.revision}
            },
            AgentStep436::Trim{id,head,tail}=>{
                require(head>=0&&tail>=0&&head.checked_add(tail).is_some_and(|x|x>0&&x<n.duration),"agent trim outside current clip")?;
                Command::Trim{id,start:n.start.checked_add(head).ok_or("agent trim overflow")?,duration:n.duration-head-tail,expected_revision:Some(rev)}
            },
            AgentStep436::Split{id,at}=>{
                require(at>0&&at<n.duration,"agent split outside current clip")?;
                Command::Split{ids:vec![id],tick:n.start.checked_add(at).ok_or("agent split overflow")?,expected_revision:Some(rev)}
            },
            AgentStep436::Move{id,start}=>{
                let end=start.checked_add(n.duration).ok_or("agent move overflow")?;
                require(start>=0&&end<=MAX_TIME&&start!=n.start,"agent move range")?;
                stage.project.range(&n.parent,&n.lane,start,n.duration)?;
                require(!stage.project.nodes.iter().any(|v|v.id!=id&&v.parent==n.parent&&v.lane==n.lane&&v.start<end&&start<v.end().unwrap_or(MAX_TIME)),"agent move would overlap another clip")?;
                Command::Move{ids:vec![id],delta:start-n.start,lane_delta:0,expected_revision:Some(rev),overwrite:false,new_lane:false}
            },
            AgentStep436::Relocate{id,start,lane}=>{
                require(n.parent.is_none(),"agent destination requires root clip")?;
                let (delta,lane_delta)=destination924(&stage,n,&lane,start,n.duration,false)?;
                Command::Move{ids:vec![id],delta,lane_delta,expected_revision:Some(rev),overwrite:false,new_lane:false}
            },
            AgentStep436::PasteExcerpt{id,from,to,start,lane}=>{
                require(n.parent.is_none()&&clip_media430::speed(n)==(1.,1.)&&n.transform_keys.is_empty(),"agent paste requires a root regular-speed unkeyed clip")?;
                require(n.legacy.as_object().map_or(true,|m|m.keys().all(|k|!k.contains("link")&&!k.contains("digest")&&!k.contains("separated"))),"agent paste cannot duplicate a linked clip")?;
                require(from>=0&&to>from&&to<=n.duration,"agent paste excerpt outside current clip")?;
                let origin=n.start;
                let audio=n.asset.as_ref().is_some_and(|id|stage.project.assets.iter().any(|a|&a.id==id&&a.kind=="audio"));
                let silent=lane=="@production_silent";
                require(!silent||!audio,"soundtrack cannot use silent video lane")?;
                let lane=if lane=="@production"||silent{
                    if let Some(saved)=production_lanes.get(&audio){saved.clone()}else{
                        require(stage.project.lanes.len()<256,"production lane limit")?;
                        stage.run(Command::AddLane{name:if audio{"AI音声".into()}else{"AI映像".into()}})?;
                        let fresh=stage.project.lanes.last().ok_or("production lane missing")?.id.clone();
                        if silent{stage.run(Command::SetMix{id:fresh.clone(),gain:0.0,muted:false})?;}
                        production_lanes.insert(audio,fresh.clone());fresh
                    }
                }else{lane};
                destination924(&stage,stage.project.node(&id)?,&lane,start,to-from,true)?;
                stage.run(Command::DuplicateClips{ids:vec![id],tick:origin,expected_revision:Some(stage.revision)})?;
                let copied=stage.selection.first().ok_or("agent copy missing")?.clone();
                if from!=0||stage.project.node(&copied)?.duration!=to{
                    stage.run(Command::Trim{id:copied.clone(),start:origin.checked_add(from).ok_or("agent trim overflow")?,duration:to-from,expected_revision:Some(stage.revision)})?;
                }
                let copy=stage.project.node(&copied)?;
                let (delta,lane_delta)=destination924(&stage,copy,&lane,start,copy.duration,false)?;
                Command::Move{ids:vec![copied],delta,lane_delta,expected_revision:Some(stage.revision),overwrite:false,new_lane:false}
            },
            AgentStep436::Transform{id,x,y,scale_x,scale_y,rotation,opacity}=>{
                require(n.transform_keys.is_empty(),"agent static transform cannot modify keyed clip")?;
                require([x,y,scale_x,scale_y,rotation,opacity].iter().any(Option::is_some),"empty agent transform")?;
                let mut t=n.transform;
                for (channel,value) in [(visual::Channel::X,x),(visual::Channel::Y,y),(visual::Channel::ScaleX,scale_x),(visual::Channel::ScaleY,scale_y),(visual::Channel::Rotation,rotation),(visual::Channel::Opacity,opacity)]{if let Some(v)=value{channel.set(&mut t,v);}}
                require(t.valid(),"agent transform outside bounds")?;
                Command::SetTransform{id,transform:t,expected_revision:Some(rev),world_space:false}
            },
            AgentStep436::Animate{id,channel,from,to,from_value,to_value,ease}=>{
                require(n.parent.is_none()&&!stage.project.lanes.iter().any(|l|l.id==n.lane&&l.loop_enabled),"agent animation requires root non-loop clip")?;
                require(clip_media430::speed(n)==(1.,1.),"agent animation requires normal speed")?;
                require(from>=0&&to>from&&to<n.duration,"agent animation outside clip")?;
                require(!n.transform_keys.iter().any(|k|k.has(channel)),"agent animation would overwrite existing channel keys")?;
                let mut a=n.transform;let mut b=n.transform;channel.set(&mut a,from_value);channel.set(&mut b,to_value);
                require(a.valid()&&b.valid()&&from_value!=to_value,"invalid agent animation values")?;
                let start=n.start.checked_add(from).ok_or("agent animation time overflow")?;let end=n.start.checked_add(to).ok_or("agent animation time overflow")?;
                animated.insert(id.clone());
                stage.run(Command::SetTransformChannel{id:id.clone(),tick:start,channel,value:from_value,expected_revision:rev,expected_tick:None})?;
                let rev=stage.revision;stage.run(Command::SetTransformChannel{id:id.clone(),tick:end,channel,value:to_value,expected_revision:rev,expected_tick:None})?;
                Command::SetTransformEase{id,channel,tick:start,mode:ease,expected_revision:stage.revision}
            },
            AgentStep436::Media{id,speed_start,speed_end,fade_in,fade_out}=>{
                require(speed_start.is_some()||speed_end.is_some()||fade_in.is_some()||fade_out.is_some(),"empty agent media edit")?;
                Command::SetClipMedia{id,speed_start,speed_end,fade_in,fade_out,display:None,preserve_pitch:None,expected_revision:rev}
            }
        };
        stage.run(command)?;
        // The staged history is never exposed, and need not retain copies of the project.
        stage.undo.clear();stage.redo.clear();
    }
    Ok(stage)
}
pub(super) fn apply(e:&mut Engine,steps:Vec<AgentStep436>,revision:u64,tick:i64)->R<()> {
    let stage=stage_plan(e,steps,revision,tick)?;
    e.commit(stage.project)?;
    Ok(())
}
/// Preview uses exactly the same validation and staged edits as commit.
pub(super) fn preview(e:&Engine,steps:Vec<AgentStep436>,revision:u64,tick:i64)->R<Value>{
    let stage=stage_plan(e,steps,revision,tick)?;
    let before=&e.project.nodes;let after=&stage.project.nodes;
    let before_index:HashMap<_,_>=before.iter().map(|n|(n.id.as_str(),n)).collect();
    let after_index:HashSet<_>=after.iter().map(|n|n.id.as_str()).collect();
    let describe=|n:&Node,p:&Project|json!({"id":n.id,"name":n.name,"asset":n.asset,"lane":n.lane,"lane_name":p.lanes.iter().find(|l|l.id==n.lane).map(|l|&l.name),"lane_gain":p.lanes.iter().find(|l|l.id==n.lane).map(|l|l.gain),"start":n.start,"duration":n.duration,"source_in":n.source_in,"media":n.legacy.get("media430"),"transform":n.transform,"transform_keys":n.transform_keys,"visible":n.visible,"subtitle_link":n.legacy.get("subtitle_link439").and_then(|v|v.get("status"))});
    let mut changed=Vec::new();
    for n in after {match before_index.get(n.id.as_str()).copied(){
        Some(b) if b!=n=>changed.push(json!({"before":describe(b,&e.project),"after":describe(n,&stage.project)})),
        None=>changed.push(json!({"before":Value::Null,"after":describe(n,&stage.project)})),_=>{}}}
    for b in before {if !after_index.contains(b.id.as_str()){changed.push(json!({"before":describe(b,&e.project),"after":Value::Null}));}}
    require(!changed.is_empty(),"agent plan has no effect")?;
    Ok(json!({"revision":revision,"tick":tick,"changes":changed}))
}
/// Bounded read-only render plans from the same staged transaction as apply.
/// Absolute times are shared by the two versions; include old and new extents.
fn review_times(p:&Project,ids:&HashSet<&str>)->R<Vec<i64>> {
    let mut low=MAX_TIME;let mut high=0;
    for n in &p.nodes {if ids.contains(n.id.as_str()) {low=low.min(n.start);high=high.max(n.end()?);}}
    require(low>=0&&high>low&&high<=MAX_TIME,"agent review time range")?;
    Ok(vec![low,low+(high-low-1)/2,high-1])
}
pub(super) fn review(e:&Engine,steps:Vec<AgentStep436>,revision:u64,tick:i64)->R<Value>{
    let stage=stage_plan(e,steps,revision,tick)?;
    let ids:HashSet<&str>=e.selection.iter().map(String::as_str).collect();
    let old_ids:HashSet<&str>=e.project.nodes.iter().map(|n|n.id.as_str()).collect();
    // Split creates a new video ID; include that right-hand clip in the extent.
    let mut after_ids=ids.clone();
    for n in &stage.project.nodes{if !old_ids.contains(n.id.as_str())&&n.asset.as_ref().is_some_and(|a|stage.project.assets.iter().any(|v|&v.id==a&&v.kind=="video")){after_ids.insert(n.id.as_str());}}
    let mut times=review_times(&e.project,&ids)?;times.extend(review_times(&stage.project,&after_ids)?);times.sort_unstable();times.dedup();
    let mut frames=Vec::new();
    for t in times {
        let before=preview::render_composite_plan(&e.project,t);let after=preview::render_composite_plan(&stage.project,t);
        for layers in [&before,&after] {
            require(layers.len()<=32,"agent review exceeds 32 visual layers")?;
            // Live input changes independently of project revision; never claim a frozen comparison.
            require(layers.iter().all(|v|!live_capture::is_live(v.path)),"agent review cannot sample live sources")?;
        }
        frames.push(json!({"tick":t,"before":before,"after":after}));
    }
    let result=json!({"revision":revision,"tick":tick,"rate":e.project.tick_rate,"samples":frames});
    require(serde_json::to_vec(&result).map_err(|x|x.to_string())?.len()<=4*1024*1024,"agent review plan too large")?;
    Ok(result)
}
#[cfg(test)]mod tests {
 use super::*;
 fn call(e:&mut Engine,v:Value)->R<Value>{e.run(serde_json::from_value(v).map_err(|x|x.to_string())?)}
 #[test]fn review_render_plans_are_read_only_and_include_both_extents(){
  let mut e=Engine::default();let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");
  call(&mut e,json!({"op":"add_asset","name":"v","kind":"video","path":path})).unwrap();let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":100,"duration":100})).unwrap();let id=e.project.nodes[0].id.clone();call(&mut e,json!({"op":"select","ids":[id]})).unwrap();
  let before=e.project.clone();let rev=e.revision;let undo=e.undo.len();let selected=e.selection.clone();
  let command=json!({"op":"review_video_agent446","expected_revision":rev,"expected_tick":0,"steps":[{"action":"move","id":id,"start":300}]});
  let result=call(&mut e,command.clone()).unwrap();let rows=result["samples"].as_array().unwrap();assert_eq!(rows.iter().map(|r|r["tick"].as_i64().unwrap()).collect::<Vec<_>>(),vec![100,149,199,300,349,399]);
  assert_eq!(rows[0]["before"].as_array().unwrap().len(),1);assert!(rows[0]["after"].as_array().unwrap().is_empty());assert!(rows[3]["before"].as_array().unwrap().is_empty());assert_eq!(rows[3]["after"].as_array().unwrap().len(),1);
  assert_eq!(e.project,before);assert_eq!(e.selection,selected);assert_eq!(e.revision,rev);assert_eq!(e.undo.len(),undo);assert_eq!(e.tick,0);
  let mut stale=command;stale["expected_revision"]=json!(rev+1);assert!(call(&mut e,stale).is_err());assert_eq!(e.project,before);
 }
 #[test]fn batch_is_atomic_and_undoable(){
  let mut e=Engine::default();call(&mut e,json!({"op":"add_asset","name":"v","kind":"video","path":"test.mp4"})).unwrap();let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":0,"duration":10000})).unwrap();let id=e.project.nodes[0].id.clone();
  call(&mut e,json!({"op":"select","ids":[id]})).unwrap();let before=e.project.clone();let rev=e.revision;
  let plan=|tail|json!({"op":"apply_video_agent436","expected_revision":rev,"expected_tick":0,"steps":[{"action":"trim","id":id,"head":1000,"tail":0},{"action":"media","id":id,"fade_out":tail}]});
  assert!(call(&mut e,plan(9900)).is_err());assert_eq!(e.project,before);assert_eq!(e.revision,rev);
  let mut preview=plan(1000);preview["op"]=json!("preview_video_agent437");
  let undo_len=e.undo.len();let outcome=call(&mut e,preview).unwrap();assert_eq!(outcome["changes"][0]["after"]["duration"],9000);assert_eq!(e.project,before);assert_eq!(e.revision,rev);assert_eq!(e.undo.len(),undo_len);
  let mut invalid=plan(9900);invalid["op"]=json!("preview_video_agent437");assert!(call(&mut e,invalid).is_err());assert_eq!(e.project,before);
  call(&mut e,plan(1000)).unwrap();assert_eq!(e.project.nodes[0].duration,9000);assert_eq!(e.revision,rev+1);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
 }
 #[test]fn paste_and_relocate924_preserve_original_and_undo(){
  let mut e=Engine::default();
  call(&mut e,json!({"op":"add_asset","name":"Clip","kind":"video","path":"test.mp4"})).unwrap();
  e.project.assets[0].path="test.avv".into();
  let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"add_lane","name":"Assembly"})).unwrap();
  let lane=e.project.lanes.last().unwrap().id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();
  let id=e.project.nodes[0].id.clone();
  let original=e.project.nodes[0].clone();
  let rev=e.revision;let before=e.project.clone();
  let plan=|op,second|json!({"op":op,"expected_revision":rev,"expected_tick":0,"steps":[
   {"action":"paste_excerpt","id":id,"from":100,"to":400,"start":2500,"lane":lane},
   {"action":"paste_excerpt","id":id,"from":500,"to":800,"start":second,"lane":lane},
   {"action":"relocate","id":id,"start":4000,"lane":lane}
  ]});
  assert!(call(&mut e,plan("apply_video_agent436",2600)).is_err());
  assert_eq!(e.project,before);
  let preview=call(&mut e,plan("preview_video_agent437",2800)).unwrap();
  assert_eq!(preview["changes"].as_array().unwrap().len(),3);
  assert_eq!(e.project,before);
  call(&mut e,plan("apply_video_agent436",2800)).unwrap();
  let moved=e.project.node(&id).unwrap();
  assert_eq!(moved.source_in,original.source_in);
  assert_eq!(moved.lane,lane);
  let pieces:Vec<_>=e.project.nodes.iter().filter(|v|v.id!=id).map(|v|(v.start,v.duration,v.source_in)).collect();
  assert_eq!(pieces,vec![(2500,300,100),(2800,300,500)]);
  assert!(call(&mut e,plan("apply_video_agent436",2800)).is_err());
  call(&mut e,json!({"op":"undo"})).unwrap();
  let mut restored=e.project.clone();restored.next_id=before.next_id;
  assert_eq!(restored,before);
 }
 #[test]fn production925_creates_separate_lanes_and_preserves_originals(){
  let mut e=Engine::default();
  call(&mut e,json!({"op":"add_asset","name":"Clip","kind":"video","path":"test.mp4"})).unwrap();
  e.project.assets[0].path="test.avv".into();
  let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":0,"duration":8000})).unwrap();
  let first=e.project.nodes[0].id.clone();
  let audio=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/tone4801.opus");
  call(&mut e,json!({"op":"add_asset","name":"Voice","kind":"audio","path":audio})).unwrap();
  let a=e.project.assets[1].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":9000,"duration":3000})).unwrap();
  let voice=e.project.nodes[1].id.clone();
  call(&mut e,json!({"op":"select","ids":[first,voice]})).unwrap();
  let before=e.project.clone();
  let rev=e.revision;
  let command=|op|json!({"op":op,"expected_revision":rev,"expected_tick":0,"steps":[
    {"action":"paste_excerpt","id":first,"from":100,"to":600,"start":0,"lane":"@production_silent"},
    {"action":"paste_excerpt","id":first,"from":1000,"to":2000,"start":500,"lane":"@production_silent"},
    {"action":"paste_excerpt","id":voice,"from":0,"to":1500,"start":0,"lane":"@production"}
  ]});
  let preview=call(&mut e,command("preview_video_agent437")).unwrap();
  assert_eq!(preview["changes"].as_array().unwrap().len(),3);
  assert_eq!(e.project,before);
  call(&mut e,command("apply_video_agent436")).unwrap();
  assert_eq!(e.project.nodes[..2],before.nodes[..]);
  assert_eq!(e.project.lanes.len(),before.lanes.len()+2);
  assert_eq!(e.project.nodes[2].lane,e.project.nodes[3].lane);
  assert_ne!(e.project.nodes[2].lane,e.project.nodes[4].lane);
  assert_eq!(e.project.lanes.iter().find(|l|l.id==e.project.nodes[2].lane).unwrap().gain,0.);
  assert_eq!(e.project.lanes.iter().find(|l|l.id==e.project.nodes[4].lane).unwrap().gain,1.);
  call(&mut e,json!({"op":"undo"})).unwrap();
  let mut restored=e.project.clone();restored.next_id=before.next_id;
  assert_eq!(restored,before);
 }
 #[test]fn move_and_transform_are_atomic(){
  let mut e=Engine::default();call(&mut e,json!({"op":"add_asset","name":"video","kind":"video","path":"test.mp4"})).unwrap();e.project.assets[0].path="test.avv".into();let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":0,"duration":1000})).unwrap();let id=e.project.nodes[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":4000,"duration":1000})).unwrap();call(&mut e,json!({"op":"select","ids":[id]})).unwrap();let before=e.project.clone();let rev=e.revision;
  let plan=|start,scale|json!({"op":"apply_video_agent436","expected_revision":rev,"expected_tick":0,"steps":[{"action":"move","id":id,"start":start},{"action":"transform","id":id,"scale_x":scale,"opacity":0.8}]});
  assert!(call(&mut e,plan(4500,1.5)).is_err());assert!(call(&mut e,plan(2000,0.)).is_err());assert_eq!(e.project,before);
  call(&mut e,plan(2000,1.5)).unwrap();let n=e.project.node(&id).unwrap();assert_eq!(n.start,2000);assert_eq!(n.transform.scale_x,Some(1.5));assert_eq!(n.transform.opacity,0.8);call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
 }

 #[test]fn audio_stage_uses_real_pool_asset_and_one_undo(){
  let mut e=Engine::default();call(&mut e,json!({"op":"add_asset","name":"video","kind":"video","path":"test.mp4"})).unwrap();let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":100,"duration":1000})).unwrap();let id=e.project.nodes[0].id.clone();
  let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/tone4801.opus");
  call(&mut e,json!({"op":"add_asset","name":"音楽","kind":"audio","path":path})).unwrap();let sound=e.project.assets[1].id.clone();call(&mut e,json!({"op":"select","ids":[id]})).unwrap();
  let rev=e.revision;let before=e.project.clone();let plan=|duration,asset:&str|json!({"op":"apply_video_agent436","expected_revision":rev,"expected_tick":0,"steps":[{"action":"audio","id":id,"asset":asset,"offset":20,"duration":duration,"gain":0.3,"fade_in":5,"fade_out":10}]});
  assert!(call(&mut e,plan(500,&sound)).is_err());assert!(call(&mut e,plan(50,&a)).is_err());assert_eq!(e.project,before);
  let mut reordered=plan(50,&sound);reordered["steps"].as_array_mut().unwrap().push(json!({"action":"move","id":id,"start":300}));assert!(call(&mut e,reordered).is_err());assert_eq!(e.project,before);
  let mut preview=plan(50,&sound);preview["op"]=json!("preview_video_agent437");let result=call(&mut e,preview).unwrap();assert_eq!(result["changes"][0]["after"]["start"],120);assert_eq!(e.project,before);
  call(&mut e,plan(50,&sound)).unwrap();assert_eq!(e.project.nodes.len(),2);let n=&e.project.nodes[1];assert_eq!((n.start,n.duration),(120,50));assert_eq!(n.asset.as_deref(),Some(sound.as_str()));assert_eq!(e.project.lanes[1].gain,0.3);assert_eq!(clip_media430::fades(n),(5,10));assert_eq!(e.revision,rev+1);
  call(&mut e,json!({"op":"undo"})).unwrap();crate::assert_restored_project(&e.project,&before);
 }

 #[test]fn animate_two_channels_atomic_and_preview(){
  let mut e=Engine::default();let path=concat!(env!("CARGO_MANIFEST_DIR"),"/../../Tests/avi-profile.avi");
  call(&mut e,json!({"op":"add_asset","name":"v","kind":"video","path":path})).unwrap();let a=e.project.assets[0].id.clone();
  call(&mut e,json!({"op":"place","asset":a,"parent":null,"lane":"lane-1","start":100,"duration":100})).unwrap();let id=e.project.nodes[0].id.clone();call(&mut e,json!({"op":"select","ids":[id]})).unwrap();
  let before=e.project.clone();let rev=e.revision;let plan=json!({"op":"apply_video_agent436","expected_revision":rev,"expected_tick":0,"steps":[{"action":"animate","id":id,"channel":"scale_x","from":0,"to":80,"from_value":1.,"to_value":2.,"ease":"ease-in"},{"action":"animate","id":id,"channel":"scale_y","from":0,"to":80,"from_value":1.,"to_value":2.,"ease":"ease-in"}]});
  let mut bad=plan.clone();bad["steps"][1]["channel"]=json!("scale_x");assert!(call(&mut e,bad).is_err());assert_eq!(e.project,before);
  let mut moved=plan.clone();moved["steps"].as_array_mut().unwrap().push(json!({"action":"move","id":id,"start":200}));assert!(call(&mut e,moved).is_err());assert_eq!(e.project,before);
  let mut preview=plan.clone();preview["op"]=json!("preview_video_agent437");let result=call(&mut e,preview).unwrap();assert_eq!(result["changes"][0]["after"]["transform_keys"].as_array().unwrap().len(),2);assert_eq!(e.project,before);
  call(&mut e,plan).unwrap();let n=&e.project.nodes[0];let mid=visual::sample(n.transform,&n.transform_keys,40);assert_eq!(mid.scale_x,Some(1.25));assert_eq!(mid.scale_y,Some(1.25));assert_eq!(mid.opacity,1.);assert_eq!(e.revision,rev+1);
  call(&mut e,json!({"op":"undo"})).unwrap();assert_eq!(e.project,before);
 }

}
