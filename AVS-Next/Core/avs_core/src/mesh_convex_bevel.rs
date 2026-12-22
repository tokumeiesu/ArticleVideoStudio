// Native counterpart of MeshConvexBevel. Convex supporting-plane clipping,
// face-local affine charts, deterministic edge order and cap construction.
#[derive(Clone)]
struct BevelPolygon { ids:Vec<usize>, uv:Vec<[f64;2]>, slot:usize }
impl EvaluatedGeometry {
 fn convex_bevel(&self, groups:&[Vec<usize>], weights:&MeshWeights, mode:usize, width:f64, segments:usize)->Result<(Self,Vec<Vec<usize>>,MeshWeights),String>{
  use std::collections::{BTreeMap,BTreeSet};
  type Edge=(usize,usize);
  let bad=||"AVSM convex bevel requires closed convex planar logical faces and supported attributes".to_string();
  let key=|a:usize,b:usize| (a.min(b),a.max(b));
  let normalize=|n:V|->Result<V,String>{let len=dot(n,n).sqrt();if len<=1e-12{return Err(bad())}Ok(n.map(|x|x/len))};
  // Reversed directed boundary, starting at the smallest vertex (same as Dart cap loop).
  let cap_loop=|rim:&BTreeMap<Edge,(usize,usize)>|->Result<Vec<usize>,String>{
   let mut next=BTreeMap::new();let mut incoming=BTreeSet::new();
   for &(a,b) in rim.values(){if next.insert(b,a).is_some()||!incoming.insert(a){return Err(bad())}}
   if next.len()<3||!next.keys().all(|i|incoming.contains(i)){return Err(bad())}
   let start=*next.keys().next().ok_or_else(bad)?;let mut l=vec![start];let mut at=next[&start];while at!=start{if l.len()>=next.len(){return Err(bad())}l.push(at);at=*next.get(&at).ok_or_else(bad)?;}if l.len()!=next.len(){return Err(bad())}Ok(l)
  };
  let boundary=|faces:&[[usize;3]],closed:bool|->Result<BTreeMap<Edge,(usize,usize)>,String>{
   let mut rim=BTreeMap::new();let mut paired=BTreeSet::new();let mut seen=BTreeSet::new();let mut links:BTreeMap<usize,BTreeMap<usize,Vec<usize>>>=BTreeMap::new();
   for &t in faces{let mut s=t;s.sort();if !seen.insert(s){return Err(bad())}for j in 0..3{let(a,b,c)=(t[j],t[(j+1)%3],t[(j+2)%3]);let link=links.entry(a).or_default();link.entry(b).or_default().push(c);link.entry(c).or_default().push(b);let k=key(a,b);if paired.contains(&k){return Err(bad())}if let Some(old)=rim.remove(&k){if old!=(b,a){return Err(bad())}paired.insert(k);}else{rim.insert(k,(a,b));}}}
   if closed&&!rim.is_empty(){return Err(bad())}
   for link in links.values(){if link.values().any(|n|n.len()>2){return Err(bad())}let mut visited=BTreeSet::new();let mut todo=vec![*link.keys().next().ok_or_else(bad)?];while let Some(i)=todo.pop(){if visited.insert(i){todo.extend(link[&i].iter().copied());}}if visited.len()!=link.len(){return Err(bad())}}
   Ok(rim)
  };
  validate_logical_faces(groups,&self.f)?;boundary(&self.f,true)?;
  let p=&self.v; if p.len()*groups.len()>2_000_000{return Err(bad())}
  let mut v=p.clone();let mut polys=Vec::new();let mut normals=Vec::new();let mut at=vec![0usize;p.len()];let mut incidence:BTreeMap<Edge,Vec<usize>>=BTreeMap::new();
  for g in groups{
   let mut ordered=g.clone();ordered.sort_unstable();let fs:Vec<_>=ordered.iter().map(|&i|self.f[i]).collect();let mut l=cap_loop(&boundary(&fs,false)?)?;l.reverse();
   if fs.len()+2!=l.len()||fs.iter().flatten().copied().collect::<BTreeSet<_>>().len()!=l.len(){return Err(bad())}
   let [i,j,k]=fs[0];let o=p[i];let a=sub(p[j],o);let b=sub(p[k],o);let n=normalize(cross(a,b))?;let slot=self.slots[ordered[0]];
   let aa=dot(a,a);let ab=dot(a,b);let bb=dot(b,b);let den=aa*bb-ab*ab;if den<=1e-12{return Err(bad())}
   let chart=|q:V|-> [f64;2]{if let Some(uv)=&self.uv{let d=sub(q,o);let da=dot(d,a);let db=dot(d,b);let s=(da*bb-db*ab)/den;let t=(db*aa-da*ab)/den;let i=3*ordered[0];std::array::from_fn(|k|uv[i][k]+(uv[i+1][k]-uv[i][k])*s+(uv[i+2][k]-uv[i][k])*t)}else{[0.;2]}};
   for &i in &ordered{let [a,b,c]=self.f[i];if self.slots[i]!=slot||dot(normalize(cross(sub(p[b],p[a]),sub(p[c],p[a])))?,n)<1.-1e-8{return Err(bad())}for (j,k) in [a,b,c].into_iter().enumerate(){if dot(sub(p[k],o),n).abs()>1e-6{return Err(bad())}if let Some(uv)=&self.uv{let q=chart(p[k]);let r=uv[3*i+j];if (q[0]-r[0]).hypot(q[1]-r[1])>1e-7{return Err(bad())}}}}
   if p.iter().any(|&q|dot(sub(q,p[l[0]]),n)>1e-7){return Err(bad())}
   for j in 0..l.len(){let a=p[l[j]];let b=p[l[(j+1)%l.len()]];let c=p[l[(j+2)%l.len()]];let e=sub(b,a);if dot(cross(e,sub(c,b)),n)<=1e-8||l.iter().any(|&k|dot(cross(e,sub(p[k],a)),n)< -1e-8){return Err(bad())}}
   let idx=polys.len();for j in 0..l.len(){let(a,b)=(l[j],l[(j+1)%l.len()]);at[a]+=1;incidence.entry(key(a,b)).or_default().push(idx);}
   let uv=l.iter().map(|&i|chart(p[i])).collect();polys.push(BevelPolygon{ids:l,uv,slot});normals.push(n);
  }
  if at.iter().any(|&n|n<3)||incidence.values().any(|h|h.len()!=2){return Err(bad())}
  let marks:BTreeMap<_,_>=weights.edge_bevel.iter().map(|&(a,b,w)|((a,b),w)).collect();
  // Traverse in first triangle-edge occurrence order, exactly as MeshDocument.edges.
  let mut seen=BTreeSet::new();let mut selected=BTreeSet::new();let mut removed=BTreeSet::new();let mut planes:Vec<(V,f64,Edge)>=vec![];
  for f in &self.f{for j in 0..3{let k=key(f[j],f[(j+1)%3]);if !seen.insert(k){continue}let Some(h)=incidence.get(&k)else{continue};let a=normals[h[0]];let b=normals[h[1]];let cosine=dot(a,b);let weight=if mode==2{marks.get(&k).copied().unwrap_or(0.)}else if cosine < (if mode==1{(std::f64::consts::PI/6.).cos()}else{1.})-1e-8{1.}else{0.};if weight==0.{continue}
   if cosine>1.-1e-8||selected.len()>=64{return Err(bad())}selected.insert(k);removed.extend([k.0,k.1]);let n=normalize(std::array::from_fn(|i|a[i]+b[i]))?;
   let mut add=|normal:V,depth:f64|->Result<(),String>{let support=dot(p[k.0],normal);let level=support-depth;if (dot(p[k.1],normal)-support).abs()>1e-7||p.iter().enumerate().any(|(i,&q)|i!=k.0&&i!=k.1&&dot(q,normal)>=level-1e-8){return Err(bad())}planes.push((normal,level,k));Ok(())};
   if segments==1{add(n,width*weight)?;}else{let theta=cosine.clamp(-1.,1.).acos();let half=(theta/2.).cos();let sin_theta=theta.sin();if half<=1e-6||sin_theta.abs()<=1e-6||1.-half<=1e-8{return Err(bad())}for j in 1..=segments{let t=j as f64/(segments+1) as f64;let direction=normalize(std::array::from_fn(|i|(a[i]*((1.-t)*theta).sin()+b[i]*(t*theta).sin())/sin_theta))?;let depth=width*weight*(dot(direction,n)-half)/(1.-half);if depth<=1e-8{return Err(bad())}add(direction,depth)?;}}
  }}
  if planes.is_empty(){return Ok((Self{v:p.clone(),f:self.f.clone(),uv:self.uv.clone(),slots:self.slots.clone()},groups.to_vec(),weights.clone()))}
  let touched=|a:usize,b:usize|removed.contains(&a)||removed.contains(&b);
  if weights.edge_crease.iter().any(|&(a,b,_)|touched(a,b))||weights.vertex_crease.iter().any(|&(i,_)|removed.contains(&i))||weights.edge_bevel.iter().any(|&(a,b,_)|touched(a,b)&&!selected.contains(&(a,b)))||weights.vertex_bevel.iter().any(|&(i,_)|removed.contains(&i)){return Err(bad())}
  if planes.len()>256||planes.len()*groups.len()>200_000{return Err(bad())}
  let mut applied=0;const EPS:f64=1e-8;
  for (n,level,k) in planes{
   if !polys.iter().any(|q|q.ids.iter().any(|&i|dot(v[i],n)-level>EPS)){continue}
   let mut cache=BTreeMap::new();let mut rim=BTreeMap::new();let mut paired=BTreeSet::new();let mut next=Vec::new();
   for poly in &polys{let ids=&poly.ids;if !ids.iter().any(|&i|dot(v[i],n)-level< -EPS){continue}let mut out=Vec::new();let mut uv=Vec::new();for j in 0..ids.len(){let(a,b)=(ids[j],ids[(j+1)%ids.len()]);let da=dot(v[a],n)-level;let db=dot(v[b],n)-level;
    if da>EPS&&a<p.len()&&a!=k.0&&a!=k.1{return Err(bad())}if da<=EPS{out.push(a);uv.push(poly.uv[j]);}if (da< -EPS&&db>EPS)||(da>EPS&&db< -EPS){let t=da/(da-db);let edge=key(a,b);let id=if let Some(&i)=cache.get(&edge){i}else{if v.len()>=MAX_VERTICES*2{return Err(bad())}let i=v.len();let point=std::array::from_fn(|j|v[a][j]+(v[b][j]-v[a][j])*t);v.push(point);cache.insert(edge,i);i};out.push(id);uv.push(std::array::from_fn(|i|poly.uv[j][i]+(poly.uv[(j+1)%ids.len()][i]-poly.uv[j][i])*t));}}
    if out.len()<3{return Err(bad())}for j in 0..out.len(){let(a,b)=(out[j],out[(j+1)%out.len()]);if (dot(v[a],n)-level).abs()>EPS||(dot(v[b],n)-level).abs()>EPS{continue}let e=key(a,b);if let Some(old)=rim.remove(&e){if old!=(b,a){return Err(bad())}paired.insert(e);}else{if paired.contains(&e){return Err(bad())}rim.insert(e,(a,b));}}
    next.push(BevelPolygon{ids:out,uv,slot:poly.slot});
   }
   let l=cap_loop(&rim)?;let u=normalize(sub(v[l[1]],v[l[0]]))?;let w=cross(n,u);let projected:Vec<_>=l.iter().map(|&i|{let q=sub(v[i],v[l[0]]);[dot(q,u),dot(q,w)]}).collect();let lo:[f64;2]=std::array::from_fn(|i|projected.iter().map(|q|q[i]).fold(f64::INFINITY,f64::min));let hi:[f64;2]=std::array::from_fn(|i|projected.iter().map(|q|q[i]).fold(f64::NEG_INFINITY,f64::max));let extent=(hi[0]-lo[0]).max(hi[1]-lo[1]);if extent<=EPS{return Err(bad())}
   let area=(0..l.len()).map(|i|{let a=projected[i];let b=projected[(i+1)%l.len()];a[0]*b[1]-a[1]*b[0]}).sum::<f64>();if area<=EPS{return Err(bad())}
   next.push(BevelPolygon{ids:l,uv:projected.iter().map(|q|[(q[0]-lo[0])/extent,(q[1]-lo[1])/extent]).collect(),slot:0});polys=next;applied+=1;
  }
  if applied==0{return Err(bad())}
  let used:BTreeSet<_>=polys.iter().flat_map(|q|q.ids.iter().copied()).collect();let mut out=Self{v:vec![],f:vec![],uv:self.uv.as_ref().map(|_|vec![]),slots:vec![]};let mut ids=BTreeMap::new();for i in used{ids.insert(i,out.add_vertex(v[i])?);}
  let mut partition=Vec::new();for poly in polys{let size=poly.ids.len();if size<3||size-2>64{return Err(bad())}let anchor=(0..size).find(|&start|(1..size-1).all(|j|{let a=v[poly.ids[start]];let b=v[poly.ids[(start+j)%size]];let c=v[poly.ids[(start+j+1)%size]];let n=cross(sub(b,a),sub(c,a));dot(n,n)>1e-12})).ok_or_else(bad)?;let mut group=vec![];
   for j in 1..size-1{let corners=[anchor,(anchor+j)%size,(anchor+j+1)%size];group.push(out.f.len());let f=corners.map(|i|ids[&poly.ids[i]]);let uv=self.uv.as_ref().map(|_|corners.map(|i|poly.uv[i]));out.add_face(f,poly.slot,uv)?;}partition.push(group);
  }
  boundary(&out.f,true)?;validate_logical_faces(&partition,&out.f)?;
  let edges=|rows:&[(usize,usize,f64)],consume:bool|->Result<Vec<(usize,usize,f64)>,String>{let mut out=vec![];for &(a,b,w) in rows{if consume&&selected.contains(&(a,b)){continue}let (a,b)=key(*ids.get(&a).ok_or_else(bad)?,*ids.get(&b).ok_or_else(bad)?);out.push((a,b,w));}Ok(out)};
  let verts=|rows:&[(usize,f64)]|->Result<Vec<(usize,f64)>,String>{rows.iter().map(|&(i,w)|Ok((*ids.get(&i).ok_or_else(bad)?,w))).collect()};
  let marks=MeshWeights{edge_crease:edges(&weights.edge_crease,false)?,edge_bevel:edges(&weights.edge_bevel,true)?,vertex_crease:verts(&weights.vertex_crease)?,vertex_bevel:verts(&weights.vertex_bevel)?};if !marks.is_empty(){marks.validate(Some(&partition),&out.f,out.v.len())?;}
  if out.uv.as_ref().is_some_and(|u|u.iter().flatten().any(|x|!(-100.0..=100.0).contains(x))){return Err(bad())}
  Ok((out,partition,marks))
 }
}
