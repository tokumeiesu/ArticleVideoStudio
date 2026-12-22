//! Bounded same-device frame leases. Tokens own permission, not native handles.
use std::sync::{Arc, Weak};
const MAX_SLOTS: usize = 3;
const MAX_BYTES: u64 = 128 * 1024 * 1024;
struct Slot<T> { size: (u32,u32), owner: Weak<()>, value: T }
pub(super) struct LeasePool<T> { slots: Vec<Slot<T>> }
impl<T> Default for LeasePool<T> { fn default()->Self { Self { slots: Vec::new() } } }
fn bytes(size:(u32,u32))->u64 { u64::from(size.0).saturating_mul(u64::from(size.1)).saturating_mul(4) }
impl<T> LeasePool<T> {
 pub(super) fn reserve(&mut self,size:(u32,u32),make:impl FnOnce()->T)->Option<(usize,Arc<()>)> {
  let cost=bytes(size);
  if cost==0 || cost>MAX_BYTES {return None}
  if let Some(i)=self.slots.iter().position(|s|s.size==size && s.owner.strong_count()==0) {
   let owner=Arc::new(());self.slots[i].owner=Arc::downgrade(&owner);return Some((i,owner))
  }
  let pinned=self.slots.iter().filter(|s|s.owner.strong_count()!=0);
  if pinned.clone().count()>=MAX_SLOTS || pinned.map(|s|bytes(s.size)).sum::<u64>()>MAX_BYTES-cost {return None}
  self.trim_idle();
  let owner=Arc::new(());let i=self.slots.len();
  self.slots.push(Slot{size,owner:Arc::downgrade(&owner),value:make()});Some((i,owner))
 }
 pub(super) fn value_mut(&mut self,index:usize)->&mut T {&mut self.slots[index].value}
 pub(super) fn find(&self,owner:&Arc<()>)->Option<&T>{
  let weak=Arc::downgrade(owner);self.slots.iter().find(|s|s.owner.ptr_eq(&weak)).map(|s|&s.value)
 }
 pub(super) fn trim_idle(&mut self){self.slots.retain(|s|s.owner.strong_count()!=0);}
 pub(super) fn stats(&self)->(usize,usize,u64){(self.slots.len(),self.slots.iter().filter(|s|s.owner.strong_count()!=0).count(),self.slots.iter().map(|s|bytes(s.size)).sum())}
}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn capacity_and_last_owner(){
  let mut p=LeasePool::default();let (_,a)=p.reserve((64,64),||1).unwrap();let clone=a.clone();let (_,b)=p.reserve((64,64),||2).unwrap();let (_,c)=p.reserve((64,64),||3).unwrap();
  assert!(p.reserve((64,64),||panic!("full pool allocated")).is_none());drop(a);assert!(p.reserve((64,64),||4).is_none());drop(clone);
  let (_,d)=p.reserve((64,64),||panic!("should reuse")).unwrap();assert_eq!(p.find(&d),Some(&1));assert_eq!(p.find(&b),Some(&2));assert_eq!(p.find(&c),Some(&3));assert_eq!(p.stats(),(3,3,64*64*4*3));
 }
 #[test]fn resize_budget_and_trim(){
  let mut p=LeasePool::default();let (_,a)=p.reserve((4096,4096),||1).unwrap();let (_,b)=p.reserve((4096,4096),||2).unwrap();assert!(p.reserve((1,1),||3).is_none());drop(a);
  let (_,c)=p.reserve((128,128),||3).unwrap();assert_eq!(p.find(&b),Some(&2));assert_eq!(p.find(&c),Some(&3));assert_eq!(p.stats(),(2,2,64*1024*1024+128*128*4));drop(c);p.trim_idle();assert_eq!(p.stats(),(1,1,64*1024*1024));
 }
 #[test]fn reset_tokens_never_match(){let mut a=LeasePool::default();let(_,old)=a.reserve((64,64),||1).unwrap();drop(a);let mut b=LeasePool::default();let(_,new)=b.reserve((64,64),||2).unwrap();assert!(b.find(&old).is_none());assert_eq!(b.find(&new),Some(&2));}
}
