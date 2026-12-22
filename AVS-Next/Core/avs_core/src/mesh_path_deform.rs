// Open sampled path deformation. Same normalized arclength fit and frame as Dart.
struct PathFrames{lengths:Vec<f64>,segments:Vec<V>,tangents:Vec<V>,normals:Vec<V>}
fn path_add(a:V,b:V)->V{std::array::from_fn(|i|a[i]+b[i])}
fn path_mul(a:V,b:f64)->V{a.map(|x|x*b)}
fn path_mix(a:V,b:V,t:f64)->V{path_add(path_mul(a,1.-t),path_mul(b,t))}
fn path_unit(a:V)->Result<V,String>{let l=dot(a,a).sqrt();if !l.is_finite()||l<1e-8{return Err("AVSM path zero length or reversal".into())}Ok(path_mul(a,1./l))}
fn path_frames(points:&[V],axis:usize)->Result<PathFrames,String>{
 if !(2..=513).contains(&points.len())||axis>2||points.iter().flatten().any(|x|!(-4.0..=4.0).contains(x)){return Err("AVSM path points invalid".into())}
 let end=sub(points[0],*points.last().unwrap());if dot(end,end)<1e-16{return Err("AVSM path endpoints coincide".into())}
 let mut lengths=vec![0.];let mut segments=vec![];
 for w in points.windows(2){let d=sub(w[1],w[0]);segments.push(path_unit(d)?);lengths.push(lengths.last().copied().unwrap()+dot(d,d).sqrt());}
 let tangents:Vec<V>=(0..points.len()).map(|i|if i==0{Ok(segments[0])}else if i==points.len()-1{Ok(*segments.last().unwrap())}else{path_unit(path_add(segments[i-1],segments[i]))}).collect::<Result<_,_>>()?;
 let mut seed=[0.;3];seed[(axis+1)%3]=1.;if dot(seed,tangents[0]).abs()>=0.9{seed[(axis+1)%3]=0.;seed[(axis+2)%3]=1.;}
 let mut normals=vec![path_unit(sub(seed,path_mul(tangents[0],dot(seed,tangents[0]))))?];
 for i in 1..points.len(){let n=*normals.last().unwrap();let(a,b)=(tangents[i-1],tangents[i]);let c=dot(a,b).clamp(-1.,1.);if c< -0.99999{return Err("AVSM path frame reversal".into())}let v=cross(a,b);let r=path_add(path_add(n,cross(v,n)),path_mul(cross(v,cross(v,n)),1./(1.+c)));normals.push(path_unit(sub(r,path_mul(b,dot(r,b))))?);}
 Ok(PathFrames{lengths,segments,tangents,normals})
}
fn path_modifier_valid(m:&Modifier)->Result<(),String>{
 if matches!(m.kind,ModifierKind::CurvePath){if m.count!=1||!(0.05..=2.).contains(&m.offset)||m.axis>2{return Err("AVSM curve path settings".into())}path_frames(m.path.as_deref().ok_or("AVSM missing curve path")?,0)?;}
 else if m.path.is_some(){return Err("AVSM unexpected modifier path".into())}Ok(())
}
impl EvaluatedGeometry{
 fn curve_path(mut self,m:&Modifier)->Result<Self,String>{
  let path=m.path.as_deref().ok_or("AVSM missing curve path")?;let axis=m.axis;let scale=m.offset;let r=(axis+1)%3;let b=(axis+2)%3;
  let frame=path_frames(path,axis)?;let ts=&frame.tangents;let ns=&frame.normals;let lengths=&frame.lengths;let total=*lengths.last().unwrap();let bs:Vec<_>=ts.iter().zip(ns).map(|(&t,&n)|cross(t,n)).collect();
  let lo:V=std::array::from_fn(|a|self.v.iter().map(|p|p[a]).fold(f64::INFINITY,f64::min));let hi:V=std::array::from_fn(|a|self.v.iter().map(|p|p[a]).fold(f64::NEG_INFINITY,f64::max));let span=hi[axis]-lo[axis];if span<1e-8{return Err("AVSM path source has zero axial extent".into())}
  let place=|i:usize,y:f64,z:f64|path_add(path[i],path_add(path_mul(ns[i],y*scale),path_mul(bs[i],z*scale)));
  for i in 0..path.len()-1{for y in [lo[r],hi[r]]{for z in [lo[b],hi[b]]{if dot(sub(place(i+1,y,z),place(i,y,z)),frame.segments[i])<=1e-8{return Err("AVSM path transverse bounds fold".into())}}}}
  let mut out=Vec::with_capacity(self.v.len());let mut rotations=Vec::with_capacity(self.v.len());
  for p in &self.v{let s=((p[axis]-lo[axis])/span).clamp(0.,1.)*total;let mut j=1;while j<lengths.len()-1&&lengths[j]<s{j+=1}let a=((s-lengths[j-1])/(lengths[j]-lengths[j-1])).clamp(0.,1.);let t=path_unit(path_mix(ts[j-1],ts[j],a))?;let n0=path_mix(ns[j-1],ns[j],a);let n=path_unit(sub(n0,path_mul(t,dot(t,n0))))?;let bin=cross(t,n);let q=path_add(path_mix(path[j-1],path[j],a),path_add(path_mul(n,p[r]*scale),path_mul(bin,p[b]*scale)));if q.iter().any(|x|!(-4.0..=4.0).contains(x)){return Err("AVSM curve path vertex range".into())}out.push(q);rotations.push([t,n,bin]);}
  let along=total/span;for &[a,c,e] in &self.f{let old=cross(sub(self.v[c],self.v[a]),sub(self.v[e],self.v[a]));let next=cross(sub(out[c],out[a]),sub(out[e],out[a]));let mut expected=[0.;3];for i in [a,c,e]{let axes=rotations[i];expected=path_add(expected,path_add(path_mul(axes[0],old[axis]/along),path_add(path_mul(axes[1],old[r]/scale),path_mul(axes[2],old[b]/scale))));}if dot(next,next)<=1e-12||dot(expected,next)<=0.{return Err("AVSM curve path flips or collapses face".into())}}
  self.v=out;Ok(self)
 }
}
