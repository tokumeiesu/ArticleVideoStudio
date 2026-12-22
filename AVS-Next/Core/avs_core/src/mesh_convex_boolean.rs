// Bounded convex CSG. Port of shared editor plane partition / edge stitching.
const CSG_EPS:f64=1e-8;
const CSG_ERR:&str="AVSM convex boolean invalid, degenerate or over budget";
#[derive(Clone,Deserialize)]
#[serde(deny_unknown_fields)]
struct BooleanOperand{vertices:Vec<V>,faces:Vec<[usize;3]>,uv:Vec<[f64;2]>,material:usize}
fn read_boolean_operand<'de,D:serde::Deserializer<'de>>(d:D)->Result<Option<BooleanOperand>,D::Error>{BooleanOperand::deserialize(d).map(Some)}
#[derive(Clone,Copy)]
struct CsgPlane{n:V,h:f64}
#[derive(Clone,Copy)]
struct CsgCorner{p:V,uv:[f64;2]}
fn csg_dist(a:V,b:V)->f64{let d=sub(a,b);dot(d,d)}
fn csg_lerp(a:V,b:V,t:f64)->V{std::array::from_fn(|i|a[i]+(b[i]-a[i])*t)}
fn csg_uv(a:[f64;2],b:[f64;2],t:f64)->[f64;2]{std::array::from_fn(|i|a[i]+(b[i]-a[i])*t)}
fn csg_closed(v:&[V],f:&[[usize;3]])->Result<usize,String>{
 use std::collections::{BTreeMap,BTreeSet};
 let mut edges=BTreeMap::<(usize,usize),(usize,i32)>::new();let mut seen=BTreeSet::new();let mut links=vec![BTreeMap::<usize,Vec<usize>>::new();v.len()];
 for &t in f{let mut key=t;key.sort();if key[2]>=v.len()||key[0]==key[1]||key[1]==key[2]||!seen.insert(key){return Err(CSG_ERR.into())}
  let n=cross(sub(v[t[1]],v[t[0]]),sub(v[t[2]],v[t[0]]));if dot(n,n)<=1e-12{return Err(CSG_ERR.into())}
  for j in 0..3{let (a,b,c)=(t[j],t[(j+1)%3],t[(j+2)%3]);let e=edges.entry((a.min(b),a.max(b))).or_default();e.0+=1;e.1+=if a<b{1}else{-1};links[a].entry(b).or_default().push(c);links[a].entry(c).or_default().push(b);}
 }
 if edges.values().any(|e|*e!=(2,0)){return Err(CSG_ERR.into())}
 for link in links{if link.is_empty()||link.values().any(|n|n.len()!=2){return Err(CSG_ERR.into())}let mut todo=vec![*link.keys().next().unwrap()];let mut visited=BTreeSet::new();while let Some(i)=todo.pop(){if visited.insert(i){todo.extend(link[&i].iter().copied());}}if visited.len()!=link.len(){return Err(CSG_ERR.into())}}
 Ok(edges.len())
}
fn csg_planes(v:&[V],f:&[[usize;3]])->Result<Vec<CsgPlane>,String>{
 if !(4..=128).contains(&v.len())||!(4..=128).contains(&f.len())||v.iter().flatten().any(|x|!(-4.0..=4.).contains(x)){return Err(CSG_ERR.into())}
 let edges=csg_closed(v,f)?;if v.len()+f.len()!=edges+2{return Err(CSG_ERR.into())}
 let mut out=Vec::<CsgPlane>::new();for &[a,b,c] in f{let n=unit(cross(sub(v[b],v[a]),sub(v[c],v[a])),[0.;3]);let h=dot(n,v[a]);if v.iter().any(|&p|dot(n,p)>h+CSG_EPS){return Err(CSG_ERR.into())}if !out.iter().any(|q|dot(q.n,n)>1.-1e-10&&(q.h-h).abs()<CSG_EPS){out.push(CsgPlane{n,h});}}
 if out.len()<4{return Err(CSG_ERR.into())}Ok(out)
}
fn boolean_operand_valid(m:&Modifier,slots:usize)->Result<(),String>{
 if matches!(m.kind,ModifierKind::MeshBoolean){let b=m.operand.as_ref().ok_or(CSG_ERR)?;if m.axis>2||m.offset!=0.||m.count!=1||b.material>slots||b.uv.len()!=b.faces.len()*3||b.uv.iter().flatten().any(|x|!(-100.0..=100.).contains(x)){return Err(CSG_ERR.into())}csg_planes(&b.vertices,&b.faces)?;}
 else if m.operand.is_some(){return Err(CSG_ERR.into())}Ok(())
}
fn csg_split(poly:Vec<CsgCorner>,plane:CsgPlane)->(Vec<CsgCorner>,Vec<CsgCorner>){
 let ds:Vec<_>=poly.iter().map(|c|dot(plane.n,c.p)-plane.h).collect();let mut inside=vec![];let mut outside=vec![];
 if !ds.iter().any(|&d|d>CSG_EPS){return(poly,outside)}if !ds.iter().any(|&d|d< -CSG_EPS){return(inside,poly)}
 for i in 0..poly.len(){let j=(i+1)%poly.len();let(a,b,x,y)=(poly[i],poly[j],ds[i],ds[j]);if x<=CSG_EPS{inside.push(a)}if x>=-CSG_EPS{outside.push(a)}if (x< -CSG_EPS&&y>CSG_EPS)||(x>CSG_EPS&&y< -CSG_EPS){let t=x/(x-y);let c=CsgCorner{p:csg_lerp(a.p,b.p,t),uv:csg_uv(a.uv,b.uv,t)};inside.push(c);outside.push(c)}}(inside,outside)
}
fn csg_emit(out:&mut Vec<(Vec<CsgCorner>,usize)>,mut p:Vec<CsgCorner>,slot:usize,reverse:bool)->Result<(),String>{if p.len()<3{return Ok(())}if out.len()>=1024{return Err(CSG_ERR.into())}if reverse{p.reverse()}out.push((p,slot));Ok(())}
fn csg_collect(out:&mut Vec<(Vec<CsgCorner>,usize)>,v:&[V],f:&[[usize;3]],uv:Option<&[[f64;2]]>,slots:&[usize],cutters:&[CsgPlane],mode:usize,operand:bool)->Result<(),String>{
 let keep_inside=mode==2||(operand&&mode==1);for(i,t)in f.iter().enumerate(){let mut poly=(0..3).map(|j|CsgCorner{p:v[t[j]],uv:uv.map_or([0.;2],|u|u[3*i+j])}).collect::<Vec<_>>();for &plane in cutters{if poly.len()<3{break}let(inner,outer)=csg_split(poly,plane);if !keep_inside{csg_emit(out,outer,slots[i],false)?}poly=inner;}if keep_inside{csg_emit(out,poly,slots[i],operand&&mode==1)?}}
 Ok(())
}
fn csg_turn(a:[f64;2],b:[f64;2],c:[f64;2])->f64{(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])}
fn csg_triangles(mut r:Vec<usize>,at:impl Fn(usize)->[f64;2])->Result<Vec<[usize;3]>,String>{
 let mut out=vec![];let e=1e-9;while r.len()>3{let mut found=false;for i in 0..r.len(){let(a,b,c)=(r[(i+r.len()-1)%r.len()],r[i],r[(i+1)%r.len()]);let(x,y,z)=(at(a),at(b),at(c));if csg_turn(x,y,z)<=e||r.iter().any(|&j|j!=a&&j!=b&&j!=c&&csg_turn(x,y,at(j))>=-e&&csg_turn(y,z,at(j))>=-e&&csg_turn(z,x,at(j))>=-e){continue}out.push([a,b,c]);r.remove(i);found=true;break}if !found{return Err(CSG_ERR.into())}}
 if r.len()!=3||csg_turn(at(r[0]),at(r[1]),at(r[2]))<=e{return Err(CSG_ERR.into())}out.push([r[0],r[1],r[2]]);Ok(out)
}
impl EvaluatedGeometry{
 fn mesh_boolean(&self,m:&Modifier)->Result<(Self,Vec<Vec<usize>>),String>{
  let b=m.operand.as_ref().ok_or(CSG_ERR)?;let ap=csg_planes(&self.v,&self.f)?;let bp=csg_planes(&b.vertices,&b.faces)?;
  for x in &ap{for y in &bp{let d=dot(x.n,y.n);if d.abs()>1.-1e-10&&(x.h-(if d>0.{y.h}else{-y.h})).abs()<CSG_EPS{return Err("AVSM coplanar boolean supports".into())}}}
  let mut polys=vec![];csg_collect(&mut polys,&self.v,&self.f,self.uv.as_deref(),&self.slots,&bp,m.axis,false)?;csg_collect(&mut polys,&b.vertices,&b.faces,self.uv.as_ref().map(|_|b.uv.as_slice()),&vec![b.material;b.faces.len()],&ap,m.axis,true)?;
  if polys.is_empty(){return Err("AVSM empty boolean result".into())}let mut out=Self{v:vec![],f:vec![],uv:self.uv.as_ref().map(|_|vec![]),slots:vec![]};let mut loops=vec![];
  for (poly,_) in &polys{let mut ids=vec![];for c in poly{let i=match out.v.iter().position(|&p|csg_dist(p,c.p)<=CSG_EPS*CSG_EPS){Some(i)=>i,None=>{if out.v.len()>=2048{return Err(CSG_ERR.into())}out.add_vertex(c.p)?}};if ids.contains(&i){return Err(CSG_ERR.into())}ids.push(i)}loops.push(ids)}
  if loops.iter().map(Vec::len).sum::<usize>()*out.v.len()>8000000{return Err(CSG_ERR.into())}let mut groups=vec![];
  for ((poly,slot),ids) in polys.iter().zip(&loops){let mut ring=vec![];let mut coords=std::collections::BTreeMap::new();for j in 0..ids.len(){let k=(j+1)%ids.len();let(x,y)=(ids[j],ids[k]);let(p,q)=(out.v[x],out.v[y]);let delta=sub(q,p);let len=dot(delta,delta);if len<=CSG_EPS*CSG_EPS{return Err(CSG_ERR.into())}ring.push(x);coords.insert(x,poly[j].uv);let mut cuts=vec![];
   for(z,&r)in out.v.iter().enumerate(){if z==x||z==y{continue}let t=dot(sub(r,p),delta)/len;if t<=CSG_EPS||t>=1.-CSG_EPS{continue}if csg_dist(r,csg_lerp(p,q,t))<=CSG_EPS*CSG_EPS{cuts.push((t,z))}}
   cuts.sort_by(|a,b|a.0.total_cmp(&b.0));for(t,z)in cuts{ring.push(z);coords.insert(z,csg_uv(poly[j].uv,poly[k].uv,t));}}
   if ring.len()>66||ring.iter().collect::<std::collections::BTreeSet<_>>().len()!=ring.len(){return Err(CSG_ERR.into())}
   let origin=out.v[ring[0]];let u=unit(sub(out.v[ring[1]],origin),[0.;3]);let mut n=[0.;3];for j in 0..poly.len(){let c=cross(sub(poly[j].p,origin),sub(poly[(j+1)%poly.len()].p,origin));for k in 0..3{n[k]+=c[k]}}let w=cross(unit(n,[0.;3]),u);
   let tris=csg_triangles(ring,|i|{let q=sub(out.v[i],origin);[dot(q,u),dot(q,w)]})?;let mut group=vec![];for t in tris{group.push(out.f.len());out.add_face(t,*slot,Some(t.map(|i|coords[&i])))?}groups.push(group);
  }
  csg_closed(&out.v,&out.f)?;let volume=out.f.iter().map(|&[a,b,c]|dot(out.v[a],cross(out.v[b],out.v[c]))/6.).sum::<f64>();if volume<=CSG_EPS{return Err(CSG_ERR.into())}validate_logical_faces(&groups,&out.f)?;Ok((out,groups))
 }
}
#[cfg(test)]
mod convex_boolean_stack_tests{
 use super::*;
 #[test]fn convex_boolean_snapshot_stack(){
  let(v,f)=geometry(Primitive::Cube);let b:Vec<V>=v.iter().map(|p|[p[0]*0.8+0.7,p[1]*0.8+0.3,p[2]*0.8+0.15]).collect();
  let input=EvaluatedGeometry{v:v.clone(),f:f.clone(),uv:Some(vec![[0.25,0.75];f.len()*3]),slots:vec![0;f.len()]};
  let overlap=1.1*1.5*1.6;
  for mode in 0..3{let m:Modifier=serde_json::from_value(json!({"kind":"mesh_boolean","axis":mode,"offset":0.,"count":1,"enabled":true,"operand":{"vertices":b,"faces":f,"uv":vec![[0.5,0.25];f.len()*3],"material":1}})).unwrap();
   assert!(boolean_operand_valid(&m,1).is_ok());assert!(boolean_operand_valid(&m,0).is_err());let(g,groups)=input.mesh_boolean(&m).unwrap();let volume=g.f.iter().map(|&[a,b,c]|dot(g.v[a],cross(g.v[b],g.v[c]))/6.).sum::<f64>();assert!((volume-[8.+8.*0.8_f64.powi(3)-overlap,8.-overlap,overlap][mode]).abs()<1e-7);assert_eq!(g.uv.as_ref().unwrap().len(),g.f.len()*3);assert!(g.slots.contains(&1));assert!(validate_logical_faces(&groups,&g.f).is_ok());assert_eq!(input.v,v);assert_eq!(input.f,f);
  }
 }
}
