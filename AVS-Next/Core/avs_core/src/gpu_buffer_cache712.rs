//! Bounded, exact-content immutable GPU buffer cache. No hash-only identity.
use std::{collections::HashMap,sync::Arc};

struct Entry<T>{value:Arc<T>,last:u64,bytes:usize}
pub(super) struct ExactBufferCache712<T>{entries:HashMap<Box<[u32]>,Entry<T>>,bytes:usize,budget:usize,limit:usize,clock:u64}
impl<T> ExactBufferCache712<T>{
 pub(super) fn new(budget:usize,limit:usize)->Self{Self{entries:HashMap::new(),bytes:0,budget,limit,clock:0}}
 pub(super) fn get_or_create(&mut self,key:&[u32],create:impl FnOnce(&[u32])->T)->Arc<T>{
  self.clock=self.clock.saturating_add(1);
  if let Some(entry)=self.entries.get_mut(key){entry.last=self.clock;return Arc::clone(&entry.value)}
  // Count exact retained boxed CPU key and GPU payload. Oversized draws remain
  // valid and transient. Eviction never mutates or destroys in-flight buffers:
  // draw/bind-group and command submission ownership retain their resources.
  let bytes=key.len().saturating_mul(8);
  if bytes>self.budget||self.limit==0{return Arc::new(create(key))}
  while self.bytes>self.budget-bytes||self.entries.len()>=self.limit{
   let Some(victim)=self.entries.iter().min_by_key(|(_,e)|e.last).map(|(k,_)|k.clone()) else{break};
   if let Some(e)=self.entries.remove(victim.as_ref()){self.bytes-=e.bytes;}
  }
  let value=Arc::new(create(key));
  self.entries.insert(Box::<[u32]>::from(key),Entry{value:Arc::clone(&value),last:self.clock,bytes});self.bytes+=bytes;value
 }
}

#[cfg(test)]mod tests{
 use super::*;
 #[test]fn hit_and_exact_bits(){let mut c=ExactBufferCache712::new(1024,8);let a=c.get_or_create(&[0,1],|k|k.to_vec());let b=c.get_or_create(&[0,1],|_|panic!("hit allocated"));assert!(Arc::ptr_eq(&a,&b));let z=c.get_or_create(&[0x80000000,1],|k|k.to_vec());assert!(!Arc::ptr_eq(&a,&z));}
 #[test]fn eviction_preserves_live_handle(){let mut c=ExactBufferCache712::new(16,2);let a=c.get_or_create(&[1],|k|k[0]);let b=c.get_or_create(&[2],|k|k[0]);c.get_or_create(&[1],|_|panic!());c.get_or_create(&[3],|k|k[0]);assert!(c.entries.contains_key(&[1u32][..]));assert!(!c.entries.contains_key(&[2u32][..]));assert_eq!(*b,2);assert_eq!(*a,1);assert_eq!(c.bytes,16);}
 #[test]fn borrowed_scratch_does_not_mutate_key_or_payload(){let mut c=ExactBufferCache712::new(1024,8);let mut scratch=vec![1,2,3];let a=c.get_or_create(&scratch,|k|k.to_vec());scratch[1]=9;let b=c.get_or_create(&scratch,|k|k.to_vec());assert_eq!(*a,vec![1,2,3]);assert_eq!(*b,vec![1,9,3]);scratch[1]=2;assert!(Arc::ptr_eq(&a,&c.get_or_create(&scratch,|_|panic!("borrowed hit"))));assert_eq!(c.bytes,48);}
 #[test]fn oversize_and_disabled_are_transient(){let mut c=ExactBufferCache712::new(8,1);let a=c.get_or_create(&[1,2],|k|k.to_vec());assert_eq!(*a,vec![1,2]);assert!(c.entries.is_empty());let mut disabled=ExactBufferCache712::new(1024,0);disabled.get_or_create(&[1],|k|k[0]);assert!(disabled.entries.is_empty());}
}
