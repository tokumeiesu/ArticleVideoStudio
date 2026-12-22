use super::*;
pub const KINDS:&[&str]=&["image","text","url","audio","video","vector","annotation","folder","midi","model3d","puppet"];
#[derive(Clone,Debug,Serialize,Deserialize,PartialEq)]
#[serde(rename_all="camelCase",deny_unknown_fields)]
pub struct Manifest {id:String,title:String,api_version:u32,inputs:Vec<String>,outputs:Vec<String>,permissions:Vec<String>,description:String,action_label:String,action:String}
pub struct Registry{entries:Vec<Manifest>,inbox:HashMap<String,Vec<String>>}
impl Default for Registry{fn default()->Self{Self{entries:vec![Manifest{id:"avs.pool".into(),title:"素材プール".into(),api_version:1,inputs:KINDS.iter().map(|x|x.to_string()).collect(),outputs:KINDS.iter().map(|x|x.to_string()).collect(),permissions:vec!["asset.read".into(),"asset.publish".into()],description:"共通素材参照".into(),action_label:"転送".into(),action:"relay".into()}],inbox:HashMap::new()}}}
impl Registry{
 pub fn register(&mut self,v:Value)->R<()> {let m:Manifest=serde_json::from_value(v).map_err(|e|e.to_string())?;require(m.api_version==1&&m.id.starts_with("external.")&&m.id.len()<=96&&!m.id.ends_with('.')&&!m.id.contains("..")&&m.id.bytes().all(|x|x.is_ascii_lowercase()||x.is_ascii_digit()||b".-_".contains(&x))&&valid_name(&m.title)&&m.action=="relay"&&m.description.len()<=1000&&valid_name(&m.action_label),"invalid external dock")?;require(!self.entries.iter().any(|e|e.id==m.id)&&self.entries.len()<64,"duplicate or too many docks")?;let unique=|a:&Vec<String>|a.len()<=32&&a.iter().collect::<HashSet<_>>().len()==a.len();require(unique(&m.inputs)&&unique(&m.outputs)&&unique(&m.permissions)&&!m.inputs.is_empty()&&m.inputs.iter().all(|x|KINDS.contains(&x.as_str()))&&m.outputs.iter().all(|x|m.inputs.contains(x))&&m.permissions.iter().all(|x|x=="asset.read"||x=="asset.publish")&&m.permissions.iter().any(|x|x=="asset.read")&&(m.outputs.is_empty()||m.permissions.iter().any(|x|x=="asset.publish")),"invalid capabilities/permissions")?;self.entries.push(m);Ok(())}
 /// Atomically replace user-installed manifests, retaining inboxes only for unchanged contracts.
 pub fn replace_external(&mut self, values:Vec<Value>)->R<()> {
   require(values.len()<=63,"too many external docks")?;
   let mut candidate=Self::default();
   for value in values {candidate.register(value)?;}
   for manifest in &candidate.entries {
     if self.entries.iter().any(|old|old==manifest) {
       if let Some(inbox)=self.inbox.get(&manifest.id){candidate.inbox.insert(manifest.id.clone(),inbox.clone());}
     }
   }
   *self=candidate;Ok(())
 }
 pub fn transfer(&mut self,from:&str,to:&str,kind:&str,id:&str)->R<()> {let a=self.entries.iter().find(|m|m.id==from).ok_or("unknown source")?;let b=self.entries.iter().find(|m|m.id==to).ok_or("unknown destination")?;require(from!=to&&a.outputs.iter().any(|x|x==kind)&&a.permissions.iter().any(|x|x=="asset.publish")&&b.inputs.iter().any(|x|x==kind)&&b.permissions.iter().any(|x|x=="asset.read"),"transfer denied")?;if from!="avs.pool"{require(self.inbox.get(from).is_some_and(|v|v.iter().any(|x|x==id)),"source has no asset reference")?;}let inbox=self.inbox.entry(to.into()).or_default();if !inbox.iter().any(|x|x==id){inbox.push(id.into());}Ok(())}
 pub fn clear_inbox(&mut self){self.inbox.clear()}
 pub fn retain_assets(&mut self,assets:&[Asset]){for v in self.inbox.values_mut(){v.retain(|id|assets.iter().any(|a|&a.id==id));}}
 pub fn list(&self)->Value{json!({"manifests":self.entries,"inbox":self.inbox})}
}
#[cfg(test)]mod tests{use super::*;#[test]fn relay(){let mut r=Registry::default();r.register(serde_json::from_str(include_str!("../../../Tests/AVS-ExternalDock-ImageRelay-Example.json")).unwrap()).unwrap();assert!(r.transfer("avs.pool","external.example.image-relay","audio","x").is_err());r.transfer("avs.pool","external.example.image-relay","image","x").unwrap();r.transfer("external.example.image-relay","avs.pool","image","x").unwrap();}}

#[cfg(test)] mod batch_tests {use super::*;
 fn manifest()->Value{serde_json::from_str(include_str!("../../../Tests/AVS-ExternalDock-ImageRelay-Example.json")).unwrap()}
 #[test] fn registry_replacement_is_atomic_and_keeps_only_unchanged_inboxes(){
  let mut r=Registry::default();let m=manifest();r.replace_external(vec![m.clone()]).unwrap();
  let id=m["id"].as_str().unwrap();r.transfer("avs.pool",id,"image","a").unwrap();let before=r.list();
  let mut bad=m.clone();bad["id"]=json!("external.invalid");bad["action"]=json!("exec");
  assert!(r.replace_external(vec![m.clone(),bad]).is_err());assert_eq!(r.list(),before);
  assert!(r.replace_external(vec![m.clone(),m.clone()]).is_err());assert_eq!(r.list(),before);
  r.replace_external(vec![m.clone()]).unwrap();assert_eq!(r.list(),before);
  let mut changed=m.clone();changed["title"]=json!("New title");r.replace_external(vec![changed]).unwrap();assert!(r.list()["inbox"].get(id).is_none());
  r.replace_external(vec![]).unwrap();assert_eq!(r.list()["manifests"].as_array().unwrap().len(),1);
 }
 #[test] fn engine_registry_replacement_does_not_change_project_history_or_tick(){
  let mut e=Engine::default();e.run(Command::Seek{tick:42}).unwrap();let before=e.snapshot();
  let after=e.run(Command::ReplaceExternalDocks{manifests:vec![manifest()]}).unwrap();
  for key in ["project","revision","selection","tick","can_undo","can_redo"]{assert_eq!(before[key],after[key]);}
 }
}
