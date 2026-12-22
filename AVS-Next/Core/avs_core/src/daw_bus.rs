//! Port of StudioDawBus379: numbered group buses, wet-only two-tap returns.
//! Resolve the acyclic graph before playback; no allocation in PCM pull.
use super::*;
use std::collections::BTreeMap;
pub const MAX_BUSES:usize=32;
pub const MAX_DELAY:usize=500*48;
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
pub struct Group {pub gain:f32,pub output:usize,#[serde(default,skip_serializing_if="Option::is_none")]pub fx:Option<daw_lane_fx::Settings>}
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
pub struct Return {pub gain:f32,pub a:usize,pub b:usize,pub output:usize,#[serde(default,skip_serializing_if="Option::is_none")]pub fx:Option<daw_lane_fx::Settings>}
#[derive(Clone,Debug,Default,Serialize,Deserialize,PartialEq)]
pub struct LaneRoute {pub output:usize,pub sends:Vec<f32>}
#[derive(Clone,Debug,Default,Serialize,Deserialize,PartialEq)]
pub struct Settings {pub groups:Vec<Group>,pub returns:Vec<Return>,pub routes:BTreeMap<String,LaneRoute>}
#[derive(Clone,Debug)]
pub struct Route {pub dry:f32,pub taps:Vec<(usize,f32)>}
fn gain_ok(x:f32)->bool{x.is_finite()&&(0.0..=2.0).contains(&x)}
impl Settings {
 pub fn validate(&self,p:&Project)->R<()> {
  require(self.groups.len()<=MAX_BUSES&&self.returns.len()<=MAX_BUSES,"bus count limit")?;
  let n=self.groups.len();
  for (i,g) in self.groups.iter().enumerate(){require(gain_ok(g.gain)&&g.output<=n&&g.fx.as_ref().map_or(true,|fx|fx.valid()),"invalid group gain/output")?;let mut at=i+1;for _ in 0..n {if at==0{break}let next=self.groups[at-1].output;require(next<=n,"invalid group output")?;at=next;}require(at==0,"cyclic bus routing")?;}
  for r in &self.returns{require(gain_ok(r.gain)&&r.output<=n&&(1..=500).contains(&r.a)&&(1..=500).contains(&r.b)&&r.fx.as_ref().map_or(true,|fx|fx.valid()),"invalid FX return")?;}
  for (id,r) in &self.routes{require(p.lanes.iter().any(|l|&l.id==id)&&r.output<=n&&r.sends.len()<=self.returns.len()&&r.sends.iter().all(|v|v.is_finite()&&(0.0..=1.0).contains(v)),"invalid lane bus route")?;}
  Ok(())
 }
 fn path_gain(&self,mut at:usize)->f32{let mut gain=1.;while at!=0{let g=&self.groups[at-1];gain*=g.gain;at=g.output;}gain}
 pub fn resolve(&self,id:&str)->Route {
  let Some(r)=self.routes.get(id) else{return Route{dry:1.,taps:vec![]}};
  let mut taps=BTreeMap::new();for (send,ret) in r.sends.iter().zip(&self.returns){let g=*send*ret.gain*self.path_gain(ret.output);if g==0.{continue}*taps.entry(ret.a*48).or_insert(0.)+=g*0.45;*taps.entry(ret.b*48).or_insert(0.)+=g*0.30;}
  Route{dry:self.path_gain(r.output),taps:taps.into_iter().collect()}
 }
}
/// Shared wet accumulation. A full pull is scheduled before draining it; extra
/// block capacity prevents a future tap from aliasing a sample in this pull.
pub struct Delay {ring:Vec<[f32;2]>,cursor:usize}
impl Delay {
 pub fn new(max_block:usize)->Self{Self{ring:vec![[0.;2];MAX_DELAY+max_block+1],cursor:0}}
 pub fn add(&mut self,offset:usize,delay:usize,gain:f32,frame:[f32;2]){let at=(self.cursor+offset+delay)%self.ring.len();for ch in 0..2{self.ring[at][ch]+=frame[ch]*gain;}}
 pub fn drain(&mut self,out:&mut[f32]){for f in out.chunks_exact_mut(2){let v=&mut self.ring[self.cursor];for ch in 0..2{f[ch]+=v[ch];}*v=[0.;2];self.cursor=(self.cursor+1)%self.ring.len();}}
}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn legacy_nested_gain_and_cycle(){let mut p=Project::default();let s=Settings{groups:vec![Group{gain:0.5,output:2,fx:None},Group{gain:0.25,output:0,fx:None},Group{gain:0.8,output:1,fx:None}],returns:vec![Return{gain:0.5,a:10,b:20,output:3,fx:None}],routes:BTreeMap::from([("lane-1".into(),LaneRoute{output:3,sends:vec![1.]})])};s.validate(&p).unwrap();let r=s.resolve("lane-1");assert!((r.dry-0.1).abs()<1e-6);assert_eq!(r.taps[0].0,480);assert!((r.taps[0].1-0.0225).abs()<1e-6);p.daw_bus=s;p.daw_bus.groups[1].output=3;assert!(p.validate().is_err());}
 #[test]fn delayed_stereo_crosses_block(){let mut d=Delay::new(4096);d.add(1,480,0.5,[0.8,-0.4]);let mut a=vec![0.;400];d.drain(&mut a);assert!(a.iter().all(|x|*x==0.));let mut b=vec![0.;800];d.drain(&mut b);assert_eq!(&b[562..564],&[0.4,-0.2]);}
 #[test]fn untouched_route_is_identity(){let r=Settings::default().resolve("lane-1");assert_eq!(r.dry,1.);assert!(r.taps.is_empty());}
}

#[cfg(test)]mod journal_tests{use super::*;
 #[test]fn route_change_undo_and_lane_delete(){let mut e=Engine::default();let mut s=Settings::default();s.groups.push(Group{gain:0.5,output:0,fx:None});e.run(Command::SetDawBus{settings:s,expected_revision:0}).unwrap();let rev=e.revision;e.run(Command::SetDawLaneRoute{id:"lane-1".into(),route:LaneRoute{output:1,sends:vec![]},expected_revision:rev}).unwrap();assert_eq!(e.project.daw_bus.resolve("lane-1").dry,0.5);e.run(Command::Undo).unwrap();assert_eq!(e.project.daw_bus.resolve("lane-1").dry,1.);e.run(Command::Redo).unwrap();assert_eq!(e.project.daw_bus.resolve("lane-1").dry,0.5);e.run(Command::AddLane{name:"new".into()}).unwrap();e.run(Command::DeleteLane{id:"lane-1".into()}).unwrap();assert!(!e.project.daw_bus.routes.contains_key("lane-1"));}
}

/// Stateful bus graph: accumulate all inputs before running a single insert per
/// return/group. The old flattened route is retained when no bus FX is active.
struct GroupStage {gain:f32,output:usize,pcm:Vec<f32>,fx:Option<daw_lane_fx::Insert>}
struct ReturnStage {gain:f32,output:usize,a:usize,b:usize,delay:Delay,fx:Option<daw_lane_fx::Insert>}
pub struct Graph {groups:Vec<GroupStage>,returns:Vec<ReturnStage>,routes:Vec<LaneRoute>,order:Vec<usize>,scratch:Vec<f32>}
impl Graph {
 pub fn new(p:&Project,max_block:usize)->Option<Self>{
  let s=&p.daw_bus;
  if !s.groups.iter().any(|g|g.fx.as_ref().map_or(false,|f|f.active()))&&!s.returns.iter().any(|r|r.fx.as_ref().map_or(false,|f|f.active())){return None}
  Some(Self::forced(s,p.lanes.iter().map(|l|l.id.as_str()),max_block))
 }
 /// Explicit external-bus sessions must use the real graph even without built-in FX.
 pub(crate) fn forced<'a>(s:&Settings,lanes:impl Iterator<Item=&'a str>,max_block:usize)->Self{
  // Validated acyclic graph. Deepest upstream groups must precede their outputs.
  let mut order:Vec<usize>=(0..s.groups.len()).collect();
  order.sort_by_key(|&i|{let mut depth=0;let mut at=i+1;while at!=0{depth+=1;at=s.groups[at-1].output;}std::cmp::Reverse(depth)});
  Self{groups:s.groups.iter().map(|g|GroupStage{gain:g.gain,output:g.output,pcm:vec![0.;max_block*2],fx:g.fx.clone().and_then(daw_lane_fx::Insert::new)}).collect(),returns:s.returns.iter().map(|r|ReturnStage{gain:r.gain,output:r.output,a:r.a*48,b:r.b*48,delay:Delay::new(max_block),fx:r.fx.clone().and_then(daw_lane_fx::Insert::new)}).collect(),routes:lanes.map(|id|s.routes.get(id).cloned().unwrap_or_default()).collect(),order,scratch:vec![0.;max_block*2]}
 }
 pub fn begin(&mut self,n:usize){for g in &mut self.groups{g.pcm[..n].fill(0.);}}
 pub fn add_lane(&mut self,li:usize,offset:usize,frame:[f32;2],out:&mut[f32]){
  let route=&self.routes[li];let i=offset*2;
  let n=out.len();let dst=if route.output==0{out}else{&mut self.groups[route.output-1].pcm[..n]};
  dst[i]+=frame[0];dst[i+1]+=frame[1];
  for (send,r) in route.sends.iter().zip(&mut self.returns){if *send!=0.{r.delay.add(offset,r.a,*send*0.45,frame);r.delay.add(offset,r.b,*send*0.30,frame);}}
 }
 /// Stage IDs: RETURN 1..32, BUS 33..64. Returns first, then upstream groups.
 pub(crate) fn stage_id(&self,step:usize)->Option<usize>{
  if step<self.returns.len(){Some(step+1)}else{self.order.get(step-self.returns.len()).map(|i|MAX_BUSES+1+*i)}
 }
 /// Prepare exactly once: advances the return delay and built-in FX state.
 pub(crate) fn prepare_stage(&mut self,id:usize,pcm:&mut[f32]){
  if id<=MAX_BUSES{let r=&mut self.returns[id-1];pcm.fill(0.);r.delay.drain(pcm);if let Some(fx)=&mut r.fx{fx.process(pcm);}}
  else{let g=&mut self.groups[id-MAX_BUSES-1];let n=pcm.len();pcm.copy_from_slice(&g.pcm[..n]);if let Some(fx)=&mut g.fx{fx.process(pcm);}}
 }
 /// Apply stage fader only after external processing, then send to its parent.
 pub(crate) fn commit_stage(&mut self,id:usize,pcm:&[f32],out:&mut[f32]){
  let (output,gain)=if id<=MAX_BUSES{let r=&self.returns[id-1];(r.output,r.gain)}else{let g=&self.groups[id-MAX_BUSES-1];(g.output,g.gain)};
  let n=out.len();let dst=if output==0{out}else{&mut self.groups[output-1].pcm[..n]};
  for (d,v) in dst.iter_mut().zip(pcm.iter()){*d+=*v*gain;}
 }
 pub fn finish(&mut self,out:&mut[f32]){
  // Move the already allocated scratch temporarily; no allocation in the ordinary mixer.
  let mut scratch=std::mem::take(&mut self.scratch);let pcm=&mut scratch[..out.len()];
  let mut step=0;while let Some(id)=self.stage_id(step){self.prepare_stage(id,pcm);self.commit_stage(id,pcm,out);step+=1;}
  self.scratch=scratch;
 }

}
#[cfg(test)]mod graph_tests{use super::*;
 #[test]fn graph_return_nested_and_block_state(){
  let mut p=Project::default();p.daw_bus.groups=vec![Group{gain:0.5,output:2,fx:Some(daw_lane_fx::Settings{reverb:1.,..Default::default()})},Group{gain:0.5,output:0,fx:None}];p.daw_bus.returns=vec![Return{gain:0.8,a:10,b:20,output:1,fx:None}];p.daw_bus.routes.insert("lane-1".into(),LaneRoute{output:1,sends:vec![0.5]});p.validate().unwrap();
  let render=|block:usize|{let mut graph=Graph::new(&p,block).unwrap();let mut out=vec![0.;6000];for (i,s) in out.chunks_mut(block*2).enumerate(){graph.begin(s.len());if i==0{graph.add_lane(0,0,[0.4,-0.2],s);}graph.finish(s);}out};let a=render(3000);assert_eq!(a,render(127));assert!((a[0]-0.4*0.78*0.25).abs()<1e-6);assert!((a[480*2]-0.4*0.5*0.45*0.8*0.78*0.25).abs()<1e-6);assert!((a[1427*2]-0.4*0.35*0.25).abs()<1e-6);
 }
 #[test]fn group_compression_after_sum(){let mut p=Project::default();let mut lane=p.lanes[0].clone();lane.id="lane-2".into();p.lanes.push(lane);p.daw_bus.groups.push(Group{gain:1.,output:0,fx:Some(daw_lane_fx::Settings{compressor:1.,..Default::default()})});for l in &p.lanes{p.daw_bus.routes.insert(l.id.clone(),LaneRoute{output:1,sends:vec![]});}p.validate().unwrap();let mut g=Graph::new(&p,4096).unwrap();let mut out=vec![0.;8192];g.begin(out.len());for i in 0..4096{g.add_lane(0,i,[0.3;2],&mut out);g.add_lane(1,i,[0.3;2],&mut out);}g.finish(&mut out);let mut reference=vec![0.6;8192];daw_lane_fx::Insert::new(daw_lane_fx::Settings{compressor:1.,..Default::default()}).unwrap().process(&mut reference);assert_eq!(out,reference);}
 #[test]fn return_insert_after_taps_and_journal(){let mut e=Engine::default();let mut s=Settings::default();s.returns.push(Return{gain:0.8,a:10,b:20,output:0,fx:Some(daw_lane_fx::Settings{reverb:1.,..Default::default()})});s.routes.insert("lane-1".into(),LaneRoute{output:0,sends:vec![0.5]});e.run(Command::SetDawBus{settings:s.clone(),expected_revision:0}).unwrap();let mut g=Graph::new(&e.project,2048).unwrap();let mut out=vec![0.;4096];g.begin(out.len());g.add_lane(0,0,[0.4,-0.2],&mut out);g.finish(&mut out);assert_eq!(out[0],0.4);assert!((out[480*2]-0.4*0.5*0.45*0.78*0.8).abs()<1e-6);assert!((out[(480+1427)*2]-0.4*0.5*0.45*0.35*0.8).abs()<1e-6);e.run(Command::Undo).unwrap();assert!(Graph::new(&e.project,256).is_none());e.run(Command::Redo).unwrap();assert_eq!(e.project.daw_bus,s);}
 #[test]fn legacy_and_invalid_fx(){let old:Group=serde_json::from_value(json!({"gain":1.,"output":0})).unwrap();assert!(old.fx.is_none());let mut p=Project::default();p.daw_bus.groups.push(old);assert!(Graph::new(&p,256).is_none());p.daw_bus.groups[0].fx=Some(daw_lane_fx::Settings{compressor:2.,..Default::default()});assert!(p.validate().is_err());}
}
