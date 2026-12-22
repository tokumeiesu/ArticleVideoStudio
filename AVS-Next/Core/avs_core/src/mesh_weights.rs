// Sparse logical-edge and vertex attributes, matching the shared editor.
#[derive(Clone,Default,Deserialize)]
#[serde(deny_unknown_fields)]
struct MeshWeights {
 edge_crease:Vec<(usize,usize,f64)>, vertex_crease:Vec<(usize,f64)>,
 edge_bevel:Vec<(usize,usize,f64)>, vertex_bevel:Vec<(usize,f64)>,
}
fn read_mesh_weights<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<MeshWeights>,D::Error>{MeshWeights::deserialize(d).map(Some)}
impl MeshWeights {
 fn is_empty(&self)->bool{self.edge_crease.is_empty()&&self.vertex_crease.is_empty()&&self.edge_bevel.is_empty()&&self.vertex_bevel.is_empty()}
 fn validate(&self,groups:Option<&[Vec<usize>]>,faces:&[[usize;3]],n:usize)->Result<(),String>{
  use std::collections::{BTreeMap,BTreeSet};
  let bad=||"AVSM mesh weights invalid or logical faces missing".to_string();
  let groups=groups.ok_or_else(bad)?;if self.is_empty(){return Err(bad())}
  let mut edges=BTreeSet::new();for g in groups{let mut counts=BTreeMap::new();for &i in g{let t=faces[i];for j in 0..3{let(a,b)=(t[j],t[(j+1)%3]);*counts.entry((a.min(b),a.max(b))).or_insert(0)+=1;}}edges.extend(counts.into_iter().filter_map(|(k,c)|if c==1{Some(k)}else{None}));}
  let good=|w:f64|w>0.&&w<=1.;
  for rows in [&self.edge_crease,&self.edge_bevel]{let mut seen=BTreeSet::new();if rows.len()>edges.len()||rows.iter().any(|&(a,b,w)|!good(w)||!edges.contains(&(a,b))||!seen.insert((a,b))){return Err(bad())}}
  for rows in [&self.vertex_crease,&self.vertex_bevel]{let mut seen=BTreeSet::new();if rows.len()>n||rows.iter().any(|&(i,w)|i>=n||!good(w)||!seen.insert(i)){return Err(bad())}}
  Ok(())
 }
 fn split(&self,ids:&std::collections::BTreeMap<(usize,usize),usize>)->Result<Self,String>{
  let split_edges=|rows:&[(usize,usize,f64)]|->Result<Vec<(usize,usize,f64)>,String>{let mut out=vec![];for &(a,b,w) in rows{let i=*ids.get(&(a,b)).ok_or("AVSM missing crease edge")?;out.push((a.min(i),a.max(i),w));out.push((b.min(i),b.max(i),w));}Ok(out)};
  Ok(Self{edge_crease:split_edges(&self.edge_crease)?,edge_bevel:split_edges(&self.edge_bevel)?,vertex_crease:self.vertex_crease.clone(),vertex_bevel:self.vertex_bevel.clone()})
 }
}
