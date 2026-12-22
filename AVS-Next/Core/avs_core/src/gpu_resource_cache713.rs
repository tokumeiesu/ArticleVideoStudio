//! Bounded resource identity cache. Uniform buffers are immutable (712).
//! Weak identities prevent a bind group cache from pinning CPU cache keys.
use std::{collections::HashMap,sync::{Arc,Weak}};

#[derive(Clone,Copy,Debug,PartialEq,Eq)]
pub(super) struct ScratchKey713{pub width:u32,pub height:u32,pub mask:bool,pub backdrop:bool}
impl ScratchKey713{
 pub(super) fn bytes(self)->u64{u64::from(self.width).saturating_mul(u64::from(self.height)).saturating_mul(4*(1+2*(self.mask as u64)+(self.backdrop as u64)))}
}
struct Entry<T,V,U>{uniform:Weak<T>,extra:Weak<V>,value:Arc<U>,last:u64}
pub(super) struct SourceBinds713<T,V,U>{entries:HashMap<(u64,u8,usize,usize),Entry<T,V,U>>,limit:usize,clock:u64}
impl<T,V,U> SourceBinds713<T,V,U>{
 pub(super) fn new(limit:usize)->Self{Self{entries:HashMap::new(),limit,clock:0}}
 pub(super) fn prune(&mut self,texture_present:impl Fn(u64)->bool){self.entries.retain(|(id,_,_,_),e|texture_present(*id)&&e.uniform.strong_count()!=0&&e.extra.strong_count()!=0);}
 pub(super) fn get_or_create(&mut self,texture:u64,role:u8,uniform:&Arc<T>,extra:&Arc<V>,create:impl FnOnce()->U)->Arc<U>{
  self.clock=self.clock.saturating_add(1);
  let key=(texture,role,Arc::as_ptr(uniform) as usize,Arc::as_ptr(extra) as usize);
  if let Some(e)=self.entries.get_mut(&key){
   if e.uniform.upgrade().is_some_and(|u|Arc::ptr_eq(&u,uniform))&&e.extra.upgrade().is_some_and(|v|Arc::ptr_eq(&v,extra)){e.last=self.clock;return Arc::clone(&e.value)}
  }
  if self.limit==0{return Arc::new(create())}
  self.entries.remove(&key);
  while self.entries.len()>=self.limit{
   let Some(k)=self.entries.iter().min_by_key(|(_,e)|e.last).map(|(k,_)|*k) else{break};self.entries.remove(&k);
  }
  let value=Arc::new(create());self.entries.insert(key,Entry{uniform:Arc::downgrade(uniform),extra:Arc::downgrade(extra),value:Arc::clone(&value),last:self.clock});value
 }
}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn role_texture_and_both_buffer_identities(){let mut c=SourceBinds713::new(8);let a=Arc::new(1);let b=Arc::new(1);let x=Arc::new(10);let y=Arc::new(11);let bind=c.get_or_create(10,0,&a,&x,||1);assert!(Arc::ptr_eq(&bind,&c.get_or_create(10,0,&a,&x,||panic!())));assert!(!Arc::ptr_eq(&bind,&c.get_or_create(10,0,&a,&y,||1)));assert!(!Arc::ptr_eq(&bind,&c.get_or_create(10,1,&a,&x,||1)));assert!(!Arc::ptr_eq(&bind,&c.get_or_create(11,0,&a,&x,||1)));assert!(!Arc::ptr_eq(&bind,&c.get_or_create(10,0,&b,&x,||1)));drop(y);c.prune(|id|id==10);assert!(c.entries.len()>=1);}
 #[test]fn eviction_and_transient_handles(){let mut c=SourceBinds713::new(1);let a=Arc::new(1);let b=Arc::new(2);let x=Arc::new(3);let y=Arc::new(4);let bind=c.get_or_create(1,0,&a,&x,||7);c.get_or_create(1,0,&b,&y,||8);assert_eq!(c.entries.len(),1);assert_eq!(*bind,7);drop(b);drop(y);c.prune(|_|true);assert!(c.entries.is_empty());}
 #[test]fn scratch_budget(){let k=ScratchKey713{width:2048,height:2048,mask:true,backdrop:true};assert_eq!(k.bytes(),64*1024*1024);assert_eq!(ScratchKey713{mask:false,backdrop:false,..k}.bytes(),16*1024*1024);assert_ne!(k,ScratchKey713{width:1024,..k});assert_eq!(ScratchKey713{width:u32::MAX,height:u32::MAX,..k}.bytes(),u64::MAX);}
}
