// Included by mesh.rs; the source partition is retained across subdivision levels.
impl EvaluatedGeometry {
 fn catmull_clark(&self,groups:&[Vec<usize>],retain:f64,weights:&MeshWeights)->Result<(Self,Vec<Vec<usize>>,MeshWeights),String>{
  use std::collections::{BTreeMap,BTreeSet};
  let bad=||"AVSM Catmull-Clark logical face, material, UV or vertex fan invalid".to_string();
  validate_logical_faces(groups,&self.f)?;
  let p=&self.v;let key=|a:usize,b:usize|(a.min(b),a.max(b));
  let mut loops=Vec::<Vec<usize>>::new();let mut charts=Vec::<BTreeMap<usize,[f64;2]>>::new();let mut centers=Vec::<V>::new();
  let mut incidence=BTreeMap::<(usize,usize),Vec<(usize,usize)>>::new();let mut rails=vec![Vec::<(usize,usize)>::new();p.len()];let mut at=vec![Vec::<usize>::new();p.len()];
  for (i,g) in groups.iter().enumerate(){
   let mut edges=BTreeMap::<(usize,usize),Vec<(usize,usize)>>::new();let mut chart=BTreeMap::<usize,[f64;2]>::new();
   for &f in g{if self.slots[f]!=self.slots[g[0]]{return Err(bad())}let t=self.f[f];for j in 0..3{let(a,b)=(t[j],t[(j+1)%3]);edges.entry(key(a,b)).or_default().push((a,b));if let Some(uv)=&self.uv{let u=uv[3*f+j];if let Some(old)=chart.insert(a,u){if ((old[0]-u[0]).powi(2)+(old[1]-u[1]).powi(2)).sqrt()>1e-8{return Err(bad())}}}}}
   let next:BTreeMap<usize,usize>=edges.values().filter(|h|h.len()==1).map(|h|h[0]).collect();let start=*next.keys().next().ok_or_else(bad)?;let mut l=vec![];let mut a=start;loop{l.push(a);a=next[&a];if a==start{break}}
   centers.push(std::array::from_fn(|a|l.iter().map(|&j|p[j][a]).sum::<f64>()/l.len() as f64));
   for j in 0..l.len(){let(a,b)=(l[j],l[(j+1)%l.len()]);let k=key(a,b);if !incidence.contains_key(&k){rails[a].push(k);rails[b].push(k);}incidence.entry(k).or_default().push((i,a));at[a].push(i);}
   loops.push(l);charts.push(chart);
  }
  if incidence.values().any(|h|h.len()>2||h.len()==2&&h[0].1==h[1].1){return Err(bad())}
  let corners=loops.iter().map(Vec::len).sum::<usize>();if p.len()+incidence.len()+loops.len()>MAX_VERTICES||2*corners>MAX_FACES{return Err("AVSM Catmull-Clark evaluated mesh limit".into())}
  let other=|k:(usize,usize),i:usize|if k.0==i{k.1}else{k.0};
  let marks:BTreeMap<_,_>=weights.edge_crease.iter().map(|&(a,b,w)|((a,b),w)).collect();
  let vertex_marks:BTreeMap<_,_>=weights.vertex_crease.iter().copied().collect();
  let weight=|k:(usize,usize)|if incidence[&k].len()==1{1.}else{marks.get(&k).copied().unwrap_or(0.)};
  if weights.edge_crease.iter().chain(weights.edge_bevel.iter()).any(|&(a,b,_)|!incidence.contains_key(&(a,b))){return Err(bad())}
  let mut out=Self{v:vec![],f:vec![],uv:self.uv.as_ref().map(|_|vec![]),slots:vec![]};
  for i in 0..p.len(){let r=&rails[i];let f=&at[i];let rim:Vec<_>=r.iter().copied().filter(|k|incidence[k].len()==1).collect();let n=r.len();
   if f.is_empty()||n<2||(if rim.is_empty(){n<3||n!=f.len()}else{rim.len()!=2||n!=f.len()+1}){return Err(bad())}
   let mut seen=BTreeSet::from([f[0]]);let mut queue=vec![f[0]];let mut j=0;while j<queue.len(){for k in r{let h=&incidence[k];if h.len()==2&&h.iter().any(|x|x.0==queue[j]){for x in h{if seen.insert(x.0){queue.push(x.0);}}}}j+=1;}if seen.len()!=f.len(){return Err(bad())}
   let mut ranked=r.clone();ranked.sort_by(|&a,&b|weight(b).total_cmp(&weight(a)).then_with(||other(a,i).cmp(&other(b,i))));
   let w2=weight(ranked[1]);let w3=ranked.get(2).map_or(0.,|&k|weight(k));let wv=vertex_marks.get(&i).copied().unwrap_or(0.);
   let pos=std::array::from_fn(|a|{let s=if rim.is_empty(){let fm=f.iter().map(|&j|centers[j][a]).sum::<f64>()/f.len() as f64;let rm=r.iter().map(|&k|(p[i][a]+p[other(k,i)][a])*0.5).sum::<f64>()/n as f64;(fm+2.*rm+(n as f64-3.)*p[i][a])/n as f64}else{(6.*p[i][a]+p[other(rim[0],i)][a]+p[other(rim[1],i)][a])/8.};let crease=(6.*p[i][a]+p[other(ranked[0],i)][a]+p[other(ranked[1],i)][a])/8.;let x=s*(1.-w2)+crease*w2;let x=x*(1.-w3)+p[i][a]*w3;let x=x*(1.-wv)+p[i][a]*wv;x*(1.-retain)+p[i][a]*retain});out.add_vertex(pos)?;
  }
  let mut ids=BTreeMap::new();for (&k,h) in &incidence{let pos=std::array::from_fn(|a|{let mid=(p[k.0][a]+p[k.1][a])*0.5;let s=if h.len()==1{mid}else{(p[k.0][a]+p[k.1][a]+centers[h[0].0][a]+centers[h[1].0][a])*0.25};let w=weight(k);(s*(1.-w)+mid*w)*(1.-retain)+mid*retain});ids.insert(k,out.add_vertex(pos)?);}
  let start=out.v.len();for center in centers{out.add_vertex(center)?;}
  let mut partition=vec![];
  for (i,l) in loops.iter().enumerate(){let chart=&charts[i];let uv_center:Option<[f64;2]>=self.uv.as_ref().map(|_|std::array::from_fn(|a|l.iter().map(|j|chart[j][a]).sum::<f64>()/l.len() as f64));for j in 0..l.len(){let(a,b,c)=(l[j],l[(j+1)%l.len()],l[(j+l.len()-1)%l.len()]);let ab=ids[&key(a,b)];let ca=ids[&key(c,a)];let fp=start+i;let first=out.f.len();let slot=self.slots[groups[i][0]];let local=uv_center.map(|center|{let u=chart[&a];let x=std::array::from_fn(|k|(u[k]+chart[&b][k])*0.5);let y=std::array::from_fn(|k|(u[k]+chart[&c][k])*0.5);([u,x,center],[u,center,y])});out.add_face([a,ab,fp],slot,local.map(|x|x.0))?;out.add_face([a,fp,ca],slot,local.map(|x|x.1))?;partition.push(vec![first,first+1]);}}
  Ok((out,partition,weights.split(&ids)?))
 }
}
