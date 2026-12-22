// Mesh, point cloud and instance references are different geometry components.
#[derive(Clone)]
enum Component850 {
 Mesh(EvaluatedGeometry),
 Points(std::sync::Arc<Vec<V>>),
 Instances{points:std::sync::Arc<Vec<V>>,prototype:std::sync::Arc<EvaluatedGeometry>,basis:[V;3]},
}
const MAX_POINTS850:usize=512;
fn xyz850(p:V,rotation:V,scale:V,translation:V)->V{
 let [(sx,cx),(sy,cy),(sz,cz)]=rotation.map(|d|d.to_radians().sin_cos());
 let [x,y,z]=std::array::from_fn(|i|p[i]*scale[i]);
 let(y,z)=(cx*y-sx*z,sx*y+cx*z);let(x,z)=(cy*x+sy*z,-sy*x+cy*z);
 [cz*x-sz*y+translation[0],sz*x+cz*y+translation[1],z+translation[2]]
}
impl Component850 {
 fn mesh(self)->Result<EvaluatedGeometry,String>{
  match self{Self::Mesh(g)=>Ok(g),_=>Err("Geometry Nodes: connect a Mesh; use Realize Instances for instance input".into())}
 }
 fn points(self)->Result<std::sync::Arc<Vec<V>>,String>{
  let out=match self{Self::Points(v)=>v,Self::Mesh(g)=>std::sync::Arc::new(g.v),_=>return Err("Geometry Nodes: expected Points or mesh vertices".into())};
  if out.len()>MAX_POINTS850{return Err("Geometry Nodes: 512 point budget".into())}
  Ok(out)
 }
 fn realize(self)->Result<EvaluatedGeometry,String>{
  let (points,prototype,basis)=match self{
   Self::Mesh(g)=>return Ok(g),Self::Points(_)=>return Err("Geometry Nodes: connect Points to Instance on Points before mesh output".into()),
   Self::Instances{points,prototype,basis}=>(points,prototype,basis)
  };
  if points.is_empty(){return Err("Geometry Nodes: no instances; increase density or change seed".into())}
  let ni=points.len();let nv=prototype.v.len();let nf=prototype.f.len();
  if ni>MAX_POINTS850||ni*nv>MAX_VERTICES||ni*nf>MAX_FACES{return Err("Geometry Nodes: realized instances exceed mesh budget".into())}
  let mut out=EvaluatedGeometry{v:Vec::with_capacity(ni*nv),f:Vec::with_capacity(ni*nf),
    uv:prototype.uv.as_ref().map(|_|Vec::with_capacity(3*ni*nf)),slots:Vec::with_capacity(ni*nf)};
  // Transform the single shared prototype once, then translate each output copy.
  let template=prototype.v.iter().map(|&p|basis_point_880(basis,p)).collect::<Vec<_>>();
  for &p in points.iter(){
   let start=out.v.len();for q in &template{out.add_vertex(std::array::from_fn(|a|p[a]+q[a]))?;}
   for (i,&f) in prototype.f.iter().enumerate(){out.add_face(f.map(|i|i+start),prototype.slots[i],prototype.corners(i))?;}
  }
  Ok(out)
 }
}
fn distribute850(g:EvaluatedGeometry,density:f64,seed:u32)->Result<Component850,String>{
 let mut random=seed;
 let mut unit=||{random=random.wrapping_mul(1664525).wrapping_add(1013904223);(random as f64)/4294967296.};
 let mut pts=Vec::new();
 for [i,j,k] in g.f{
  let [a,b,c]=[g.v[i],g.v[j],g.v[k]];
  let n=cross(sub(b,a),sub(c,a));let expected=dot(n,n).sqrt()*0.5*density;
  let count=expected.floor() as usize+usize::from(unit()<expected.fract());
  if pts.len()+count>MAX_POINTS850{return Err("Geometry Nodes: 512 point budget".into())}
  for _ in 0..count{let u=unit().sqrt();let v=unit();pts.push(std::array::from_fn(|i|(1.-u)*a[i]+u*(1.-v)*b[i]+u*v*c[i]));}
 }
 Ok(Component850::Points(std::sync::Arc::new(pts)))
}
#[cfg(test)]mod instance_flow850_test{
 use super::*;
 #[test]fn reference_then_realize_with_uvs(){
  let (v,f)=geometry(Primitive::Cube);
  let prototype=EvaluatedGeometry{v,f,uv:Some(vec![[0.25,0.5];36]),slots:vec![2;12]};
  let pts=std::sync::Arc::new(vec![[0.,0.,0.],[2.,0.,0.]]);
  let p=std::sync::Arc::new(prototype);
  let instances=Component850::Instances{points:pts,prototype:p.clone(),basis:instance_basis_880([0.,0.,90.],[0.25;3])};
  assert_eq!(p.v.len(),8);assert_eq!(std::sync::Arc::strong_count(&p),2);
  let g=instances.realize().unwrap();
  assert_eq!((g.v.len(),g.f.len()),(16,24));assert!(g.v[8][0]>2.);assert_eq!(g.uv.unwrap().len(),72);assert_eq!(g.slots,[2;24]);
 }
 #[test]fn seeded_surface_points_repeat(){
  let mesh=EvaluatedGeometry{v:vec![[0.,0.,0.],[2.,0.,0.],[0.,2.,0.]],f:vec![[0,1,2]],uv:None,slots:vec![0]};
  let get=|seed|distribute850(mesh.clone(),4.,seed).unwrap().points().unwrap();
  let a=get(55);assert_eq!(a.len(),8);assert_eq!(a,get(55));assert_ne!(a,get(56));
  assert!(a.iter().all(|p|p[0]>=0.&&p[1]>=0.&&p[0]+p[1]<=2.&&p[2]==0.));
 }
}

fn instance_basis_880(rotation:V,scale:V)->[V;3]{
 [[1.,0.,0.],[0.,1.,0.],[0.,0.,1.]].map(|axis|xyz850(axis,rotation,scale,[0.;3]))
}
fn basis_point_880(a:[V;3],p:V)->V{std::array::from_fn(|d|a[0][d]*p[0]+a[1][d]*p[1]+a[2][d]*p[2])}
fn blender_point_880(p:V)->V{[p[0],p[2],-p[1]]}
fn transform_instances_880(input:Component850,s:V,c:V,local:bool,scale:bool)->Result<Component850,String>{
 let Component850::Instances{points,prototype,basis}=input else{return Ok(input)};
 let (next,shift,world_scale)=if scale{
   let next=std::array::from_fn(|j|std::array::from_fn(|d|basis[j][d]*if local{s[j]}else{s[d]}));
   let shift=std::array::from_fn(|d|c[d]*(1.-s[d]));
   (next,if local{basis_point_880(basis,shift)}else{shift},if local{[1.;3]}else{s})
 }else{(basis,if local{basis_point_880(basis,s)}else{s},[1.;3])};
 let points=points.iter().map(|p|std::array::from_fn(|d|p[d]*world_scale[d]+shift[d])).collect::<Vec<_>>();
 if points.iter().flatten().any(|p|!(-12. ..=12.).contains(p)){return Err("Instance transform: point bounds".into())}
 Ok(Component850::Instances{points:std::sync::Arc::new(points),prototype,basis:next})
}
