#[derive(Clone,Deserialize)]
#[serde(deny_unknown_fields)]
struct GeometryGraph849{nodes:Vec<GeometryNode849>,output:usize}
#[derive(Clone,Deserialize)]
#[serde(deny_unknown_fields)]
struct GeometryNode849{id:usize,kind:GeometryKind849,inputs:Vec<usize>,a:V,b:V,c:V,x:f64,y:f64}
#[derive(Clone,Copy,PartialEq,Eq,Deserialize)]
#[serde(rename_all="snake_case")]
enum GeometryKind849{GroupInput,Cube,Grid,Transform,JoinGeometry,GroupOutput,MeshToPoints,DistributePointsOnFaces,InstanceOnPoints,RealizeInstances,UvSphere,Cylinder,Cone,MergeByDistance,IcoSphere,SubdivideMesh,SetPosition,FlipFaces,TranslateInstances,ScaleInstances}
impl GeometryGraph849{
 fn validate(&self)->Result<(),String>{
  use GeometryKind849::*;
  if !(2..=16).contains(&self.nodes.len()){return Err("Geometry Nodes: node limit".into())}
  let mut seen=std::collections::BTreeSet::new();
  for n in &self.nodes{
   if n.id>65535||!seen.insert(n.id)||!(-4096.0..=4096.0).contains(&n.x)||!(-4096.0..=4096.0).contains(&n.y){return Err("Geometry Nodes: invalid id/layout".into())}
   let expected=match n.kind{GroupInput|Cube|Grid|UvSphere|Cylinder|Cone|IcoSphere=>0,Transform|GroupOutput|MeshToPoints|DistributePointsOnFaces|RealizeInstances|MergeByDistance|SubdivideMesh|SetPosition|FlipFaces|TranslateInstances|ScaleInstances=>1,JoinGeometry=>n.inputs.len().clamp(1,8),InstanceOnPoints=>2};
   if n.inputs.len()!=expected||n.inputs.iter().any(|&id|!self.nodes.iter().any(|p|p.id==id&&p.kind!=GroupOutput)){return Err("Geometry Nodes: invalid geometry connection".into())}
   let in_range=|a:V,min,max|a.iter().all(|x|(min..=max).contains(x));
   if !match n.kind{Transform=>in_range(n.a,-8.,8.)&&in_range(n.b,-360.,360.)&&in_range(n.c,0.01,8.),
      InstanceOnPoints=>in_range(n.b,-360.,360.)&&in_range(n.c,0.01,4.),
      DistributePointsOnFaces=>(0.0..=128.0).contains(&n.a[0])&&(0.0..=65535.0).contains(&n.b[0])&&n.b[0].fract()==0.,
      TranslateInstances=>in_range(n.a,-8.,8.)&&(n.c[0]==0.||n.c[0]==1.),
      ScaleInstances=>in_range(n.a,0.01,8.)&&in_range(n.b,-8.,8.)&&(n.c[0]==0.||n.c[0]==1.),
      SetPosition=>in_range(n.a,-8.,8.),
      SubdivideMesh=>(0. ..=6.).contains(&n.a[0])&&n.a[0].fract()==0.,
      IcoSphere=>(0.01..=4.).contains(&n.a[0])&&(1. ..=5.).contains(&n.a[1])&&n.a[1].fract()==0.,
      MergeByDistance=>(0. ..=8.).contains(&n.a[0])&&(n.a[1]==0.||n.a[1]==1.),
      Cone=>valid_cone_874(n.a,n.b,n.c[0]),
      Cylinder=>valid_cylinder_873(n.a,n.b),
      UvSphere=>n.b[0]>=3.&&n.b[1]>=2.&&n.b[0]<=1024.&&n.b[1]<=1024.&&
       n.b[..2].iter().all(|n|n.fract()==0.)&&n.b[2]>0.&&n.b[2]<=4.&&
       n.b[0]*(n.b[1]-1.)+2.<=MAX_VERTICES as f64&&2.*n.b[0]*(n.b[1]-1.)<=MAX_FACES as f64,
      Cube=>in_range(n.a,0.01,8.),Grid=>in_range(n.a,0.01,8.)&&n.b[..2].iter().all(|v|(2.0..=16.0).contains(v)&&v.fract()==0.),_=>true}{
      return Err("Geometry Nodes: parameter out of bounds".into())}
  }
  if self.nodes.iter().filter(|n|n.kind==GroupInput).count()!=1||self.nodes.iter().filter(|n|n.kind==GroupOutput).count()!=1||
     !self.nodes.iter().any(|n|n.id==self.output&&n.kind==GroupOutput){return Err("Geometry Nodes: group endpoints".into())}
  fn visit(g:&GeometryGraph849,id:usize,seen:&mut std::collections::BTreeMap<usize,bool>)->Result<(),String>{
   if let Some(done)=seen.get(&id){return if *done{Ok(())}else{Err("Geometry Nodes: cycle".into())}}
   seen.insert(id,false);for &i in &g.nodes.iter().find(|n|n.id==id).unwrap().inputs{visit(g,i,seen)?}seen.insert(id,true);Ok(())
  }
  let mut state=std::collections::BTreeMap::new();for n in &self.nodes{visit(self,n.id,&mut state)?;}Ok(())
 }
 fn eval(&self,base:EvaluatedGeometry)->Result<EvaluatedGeometry,String>{
  use GeometryKind849::*;self.validate()?;
  fn run(g:&GeometryGraph849,id:usize,src:&EvaluatedGeometry,cache:&mut std::collections::BTreeMap<usize,Component850>)->Result<Component850,String>{
   if let Some(a)=cache.get(&id){return Ok(a.clone())}
   let node=g.nodes.iter().find(|n|n.id==id).unwrap();
   let mut read=|i:usize|run(g,node.inputs[i],src,cache);
   let mut result=match node.kind{
    GroupInput=>Component850::Mesh(src.clone()),GroupOutput|RealizeInstances=>Component850::Mesh(read(0)?.realize()?),
    MeshToPoints=>Component850::Points(read(0)?.mesh().and_then(|m|Component850::Mesh(m).points())?),
    DistributePointsOnFaces=>distribute850(read(0)?.mesh()?,node.a[0],node.b[0] as u32)?,
    InstanceOnPoints=>{
     let points=read(0)?.points()?;let prototype=std::sync::Arc::new(read(1)?.mesh()?);
     Component850::Instances{points,prototype,basis:instance_basis_880(node.b,node.c)}
    },
    Transform=>{
     match read(0)?{
      Component850::Points(points)=>Component850::Points(std::sync::Arc::new(
       points.iter().map(|&p|xyz850(p,node.b,node.c,node.a)).collect())),
      value=>{
       let mut mesh=value.mesh()?;
       for p in &mut mesh.v{*p=xyz850(*p,node.b,node.c,node.a);}
       Component850::Mesh(mesh)
      }
     }
    },
    JoinGeometry=>{
     join_geometry_877((0..node.inputs.len()).map(&mut read).collect::<Result<Vec<_>,_>>()?)?
    },
    Cube=>{
     let (mut v,f)=geometry(Primitive::Cube);
     for p in &mut v{for a in 0..3{p[a]*=node.a[a]*0.5;}}
     Component850::Mesh(EvaluatedGeometry{v,slots:vec![0;f.len()],f,uv:None})
    },
    TranslateInstances=>transform_instances_880(read(0)?,blender_point_880(node.a),[0.;3],node.c[0]==1.,false)?,
    ScaleInstances=>transform_instances_880(read(0)?,[node.a[0],node.a[2],node.a[1]],blender_point_880(node.b),node.c[0]==1.,true)?,
    SetPosition=>offset_component_879(read(0)?,[node.a[0],node.a[2],-node.a[1]])?,
    FlipFaces=>match read(0)?{
     Component850::Mesh(mut mesh)=>{
      for t in &mut mesh.f{t.swap(1,2);}
      if let Some(uv)=&mut mesh.uv{for t in uv.chunks_exact_mut(3){t.swap(1,2);}}
      Component850::Mesh(mesh)
     }
     value=>value,
    },
    SubdivideMesh=>Component850::Mesh(subdivide_mesh_878(read(0)?.mesh()?,node.a[0] as usize)?),
    IcoSphere=>Component850::Mesh(ico_sphere_876(node.a[0],node.a[1] as usize)),
    MergeByDistance=>merge_distance_875(read(0)?,node.a[0],node.a[1]==1.)?,
    Cone=>Component850::Mesh(frustum_874(node.a[0] as usize,node.a[1] as usize,node.a[2] as usize,node.b[0],node.b[1],node.b[2],node.c[0] as usize,true)),
    Cylinder=>Component850::Mesh(cylinder_873(node.a[0] as usize,node.a[1] as usize,node.a[2] as usize,node.b[0],node.b[1],node.b[2] as usize)),
    UvSphere=>Component850::Mesh(uv_sphere_872(node.b[0] as usize,node.b[1] as usize,node.b[2])),
    Grid=>{
     let nx=node.b[0] as usize;let ny=node.b[1] as usize;let mut v=vec![];let mut f=vec![];let mut uv=vec![];
     for y in 0..ny{for x in 0..nx{v.push([(x as f64/(nx-1) as f64-0.5)*node.a[0],(y as f64/(ny-1) as f64-0.5)*node.a[1],0.]);}}
     for y in 0..ny-1{for x in 0..nx-1{let a=y*nx+x;for t in [[a,a+1,a+nx+1],[a,a+nx+1,a+nx]]{f.push(t);for i in t{uv.push([(i%nx) as f64/(nx-1) as f64,(i/nx) as f64/(ny-1) as f64]);}}}}
     Component850::Mesh(EvaluatedGeometry{v,slots:vec![0;f.len()],f,uv:Some(uv)})
    }
   };
   if let Component850::Mesh(result)=&mut result{
   if result.v.iter().flatten().any(|v|!(-4.0..=4.0).contains(v))||result.f.iter().any(|&[a,b,c]|{
    let n=cross(sub(result.v[b],result.v[a]),sub(result.v[c],result.v[a]));dot(n,n)<=1e-12}){
    return Err("Geometry Nodes: resulting mesh bounds or degenerate faces".into())
   }
   if result.uv.is_none()&&src.uv.is_some(){result.uv=Some(vec![[0.,0.];3*result.f.len()]);}
   }
   cache.insert(id,result.clone());Ok(result)
  }
  run(self,self.output,&base,&mut std::collections::BTreeMap::new())?.mesh()
 }
}
#[cfg(test)]mod geometry_nodes849_test{
 use super::*;
 #[test]fn branching_and_cycles(){
  let n=|id,kind,inputs,a,b,c|GeometryNode849{id,kind,inputs,a,b,c,x:0.,y:0.};
  use GeometryKind849::*;let (v,f)=geometry(Primitive::Cube);
  let source=EvaluatedGeometry{v,f,uv:Some(vec![[0.25,0.5];36]),slots:vec![1;12]};
  let mut g=GeometryGraph849{output:4,nodes:vec![
   n(0,GroupInput,vec![],[0.;3],[0.;3],[0.;3]),n(1,Grid,vec![],[2.,3.,1.],[2.,3.,0.],[0.;3]),
   n(2,Transform,vec![1],[0.,0.,2.],[0.;3],[1.;3]),n(3,JoinGeometry,vec![0,2],[0.;3],[0.;3],[0.;3]),
   n(4,GroupOutput,vec![3],[0.;3],[0.;3],[0.;3])]};
  let r=g.eval(source.clone()).unwrap();assert_eq!((r.v.len(),r.f.len()),(14,16));assert_eq!(r.v[8],[-1.,-1.5,2.]);assert_eq!(r.slots[..12],[1;12]);assert_eq!(r.uv.unwrap()[0],[0.25,0.5]);
  assert_eq!(source.v.len(),8);g.nodes[2].inputs[0]=3;assert!(g.eval(source).err().unwrap().contains("cycle"));
 }
}

fn uv_sphere_872(s:usize,r:usize,radius:f64)->EvaluatedGeometry{
 let mut v=vec![[0.,radius,0.]];
 let idx=|row:usize,col:usize|1+(row-1)*s+col%s;
 let coord=|col:f64,row:usize|[col/s as f64,1.-row as f64/r as f64];
 for row in 1..r{
  let theta=row as f64*std::f64::consts::PI/r as f64;
  let (sn,cs)=theta.sin_cos();
  for col in 0..s{
   let phi=col as f64*std::f64::consts::TAU/s as f64;
   let (y,x)=phi.sin_cos();
   v.push([radius*sn*x,radius*cs,-radius*sn*y]);
  }
 }
 let south=v.len();
 v.push([0.,-radius,0.]);
 let mut f=Vec::with_capacity(2*s*(r-1));
 let mut uv=Vec::with_capacity(6*s*(r-1));
 let mut tri=|verts:[usize;3],tex:[[f64;2];3]|{f.push(verts);uv.extend(tex);};
 for col in 0..s{
  let c=col as f64;
  tri([0,idx(1,col),idx(1,col+1)],[coord(c+0.5,0),coord(c,1),coord(c+1.,1)]);
 }
 for row in 1..r-1{
  for col in 0..s{
   let c=col as f64;
   let [a,b,cidx,d]=[idx(row,col),idx(row+1,col),idx(row+1,col+1),idx(row,col+1)];
   let [ta,tb,tc,td]=[coord(c,row),coord(c,row+1),coord(c+1.,row+1),coord(c+1.,row)];
   tri([a,b,cidx],[ta,tb,tc]);tri([a,cidx,d],[ta,tc,td]);
  }
 }
 for col in 0..s{
  let c=col as f64;
  tri([south,idx(r-1,col+1),idx(r-1,col)],[coord(c+0.5,r),coord(c+1.,r-1),coord(c,r-1)]);
 }
 EvaluatedGeometry{v,slots:vec![0;f.len()],f,uv:Some(uv)}
}

#[cfg(test)]
#[test]
fn uv_sphere_872_graph_manifold_and_uv_seam(){
 let n=|id,kind,inputs,b|GeometryNode849{id,kind,inputs,a:[0.;3],b,c:[1.;3],x:0.,y:0.};
 use GeometryKind849::*;
 let (v,f)=geometry(Primitive::Cube);
 let source=EvaluatedGeometry{v,f,uv:None,slots:vec![0;12]};
 let mut g=GeometryGraph849{output:2,nodes:vec![
  n(0,GroupInput,vec![],[0.;3]),n(1,UvSphere,vec![],[8.,4.,1.5]),
  n(2,GroupOutput,vec![1],[0.;3])]};
 let m=g.eval(source.clone()).unwrap();
 assert_eq!((m.v.len(),m.f.len()),(26,48));
 assert_eq!((m.v[0],m.v[25]),([0.,1.5,0.],[0.,-1.5,0.]));
 let uv=m.uv.unwrap();
 assert_eq!((uv.len(),uv[0],uv[23]),(144,[0.0625,1.],[1.,0.75]));
 let mut edges=std::collections::BTreeMap::new();
 for [a,b,c] in m.f{
  let normal=cross(sub(m.v[b],m.v[a]),sub(m.v[c],m.v[a]));
  assert!(dot(normal,m.v[a])>0.);
  for (i,j) in [(a,b),(b,c),(c,a)]{*edges.entry((i.min(j),i.max(j))).or_insert(0)+=1;}
 }
 assert!(edges.values().all(|&count|count==2));
 g.nodes[1].b=[128.,128.,1.];
 assert!(g.eval(source).is_err());
}

fn valid_cylinder_873(a:V,b:V)->bool{
 let whole=|v:f64,min:f64,max:f64|(min..=max).contains(&v)&&v.fract()==0.;
 if !whole(a[0],3.,512.)||!whole(a[1],1.,512.)||!whole(a[2],1.,512.)||
  !whole(b[2],0.,2.)||!(b[0]>0.&&b[0]<=4.&&b[1]>0.&&b[1]<=8.){return false}
 let [n,sides,rings]=a; let mode=b[2];
 let vc=if mode==2.{0.}else{n*(rings-1.)+if mode==1.{1.}else{0.}};
 let fc=if mode==2.{0.}else{2.*n*(rings-1.)+if mode==1.{n}else{n-2.}};
 n*(sides+1.)+2.*vc<=MAX_VERTICES as f64&&2.*n*sides+2.*fc<=MAX_FACES as f64
}

fn cylinder_873(n:usize,sides:usize,rings:usize,radius:f64,depth:f64,mode:usize)->EvaluatedGeometry{
 frustum_874(n,sides,rings,radius,radius,depth,mode,false)
}
fn frustum_874(n:usize,sides:usize,rings:usize,rt:f64,rb:f64,depth:f64,mode:usize,base_origin:bool)->EvaluatedGeometry{
 let mut v=vec![];let mut f=vec![];let mut uv=vec![];
 let circle:Vec<_>=(0..n).map(|k|{
  let phi=k as f64*std::f64::consts::TAU/n as f64;
  (phi.cos(),phi.sin())
 }).collect();
 let ring=|v:&mut Vec<V>,r:f64,z:f64| {for &(x,y) in &circle{v.push([r*x,z,-r*y]);}};
 let mut faces=|a:[usize;4],t:[[f64;2];4],quad:bool,flip:bool|{
  let mut tri=|ix:[usize;3]|{
   let ix=if flip{ix.map(|i|if quad{3-i}else{2-i})}else{ix};
   f.push(ix.map(|i|a[i]));uv.extend(ix.map(|i|t[i]));
  };
  tri([0,1,2]);if quad{tri([0,2,3]);}
 };
 let mut wall_start=vec![];
 let top=if base_origin{depth}else{depth/2.};let bottom=top-depth;
 let pointed=|i:usize|(i==0&&rt==0.)||(i==sides&&rb==0.);
 for i in 0..=sides{
  let t=i as f64/sides as f64;
  let z=top-depth*i as f64/sides as f64;
  wall_start.push(v.len());
  if pointed(i){v.push([0.,z,0.]);}
  else {ring(&mut v,if rt==rb{rt}else{rt*(1.-t)+rb*t},z);}
 }
 let wall=|i:usize,k:usize|wall_start[i]+if pointed(i){0}else{k%n};
 let side_uv=|i:usize,k:usize|[k as f64/n as f64,(1.-i as f64/sides as f64)*if mode==2{1.}else{0.5}];
 let tex=|i:usize,k:usize|{
  if rt>0.&&rb>0.{return side_uv(i,k)}
  let (x,y)=circle[k%n];
  let r=0.225*(if rt==0.{i}else{sides-i}) as f64/sides as f64;
  [(if rt==0.{0.25}else{0.75})+x*r,0.75-y*r]
 };
 for i in 0..sides{for k in 0..n{
  if pointed(i){
   faces([wall(i,k),wall(i+1,k),wall(i+1,k+1),0],
    [tex(i,k),tex(i+1,k),tex(i+1,k+1),[0.;2]],false,false);
  }else if pointed(i+1){
   faces([wall(i,k),wall(i+1,k),wall(i,k+1),0],
    [tex(i,k),tex(i+1,k),tex(i,k+1),[0.;2]],false,false);
  }else{
   faces([wall(i,k),wall(i+1,k),wall(i+1,k+1),wall(i,k+1)],
    [tex(i,k),tex(i+1,k),tex(i+1,k+1),tex(i,k+1)],true,false);
  }
 }}
 if mode!=2{for is_top in [true,false]{
  let radius=if is_top{rt}else{rb};
  if radius==0.{continue}
  let axis=if is_top{top}else{bottom};let x=if is_top{0.25}else{0.75};
  let mut starts=vec![];
  for j in 1..rings{starts.push(v.len());ring(&mut v,radius*j as f64/rings as f64,axis);}
  starts.push(wall_start[if is_top{0}else{sides}]);
  let cap=|j:usize,k:usize|starts[j-1]+k%n;
  let tex=|j:usize,k:usize|{let (a,b)=circle[k%n];let d=0.225*j as f64/rings as f64;[x+d*a,0.75-d*b]};
  for j in 1..rings{for k in 0..n{
   faces([cap(j,k),cap(j+1,k),cap(j+1,k+1),cap(j,k+1)],
    [tex(j,k),tex(j+1,k),tex(j+1,k+1),tex(j,k+1)],true,!is_top);
  }}
  if mode==1{
   let center=v.len();v.push([0.,axis,0.]);
   for k in 0..n{
    faces([cap(1,k),cap(1,k+1),center,0],[tex(1,k),tex(1,k+1),[x,0.75],[0.;2]],false,!is_top);
   }
  }else{
   for k in 1..n-1{
    faces([cap(1,0),cap(1,k),cap(1,k+1),0],[tex(1,0),tex(1,k),tex(1,k+1),[0.;2]],false,!is_top);
   }
  }
 }}
 EvaluatedGeometry{v,slots:vec![0;f.len()],f,uv:Some(uv)}
}

#[cfg(test)]
#[test]
fn cylinder_873_graph_caps_and_side_uv(){
 use GeometryKind849::*;
 let n=|id,kind,inputs,a,b|GeometryNode849{id,kind,inputs,a,b,c:[1.;3],x:0.,y:0.};
 let (v,f)=geometry(Primitive::Cube);
 let source=EvaluatedGeometry{v,f,uv:None,slots:vec![0;12]};
 let mut g=GeometryGraph849{output:2,nodes:vec![
  n(0,GroupInput,vec![],[0.;3],[0.;3]),
  n(1,Cylinder,vec![],[8.,2.,3.],[1.5,4.,0.]),
  n(2,GroupOutput,vec![1],[0.;3],[0.;3])]};
 for (mode,vc,fc,boundary) in [(0.,56,108,0),(1.,58,112,0),(2.,24,32,16)]{
  g.nodes[1].b[2]=mode;
  let m=g.eval(source.clone()).unwrap();
  assert_eq!((m.v.len(),m.f.len()),(vc,fc));
  assert_eq!(m.v[0],[1.5,2.,0.]);
  assert_eq!(m.v[16],[1.5,-2.,0.]);
  let tex=m.uv.unwrap();assert_eq!(tex.len(),3*fc);
  assert_eq!(tex[0],[0.,if mode==2.{1.}else{0.5}]);
  assert_eq!(tex[47],[1.,if mode==2.{1.}else{0.5}]);
  let mut edges=std::collections::BTreeMap::new();
  for [a,b,c] in m.f {
   let normal=cross(sub(m.v[b],m.v[a]),sub(m.v[c],m.v[a]));
   assert!(dot(normal,m.v[a])>0.);
   for (i,j) in [(a,b),(b,c),(c,a)]{*edges.entry((i.min(j),i.max(j))).or_insert(0)+=1;}
  }
  assert!(edges.values().all(|c|*c==1||*c==2));
  assert_eq!(edges.values().filter(|&&x|x==1).count(),boundary);
 }
 g.nodes[1].a=[512.,512.,1.];assert!(g.eval(source).is_err());
}

fn valid_cone_874(a:V,b:V,mode:f64)->bool{
 let whole=|v:f64,min:f64,max:f64|(min..=max).contains(&v)&&v.fract()==0.;
 if !whole(a[0],3.,512.)||!whole(a[1],1.,512.)||!whole(a[2],1.,512.)||!whole(mode,0.,2.)||
  !((0. ..=4.).contains(&b[0])&&(0. ..=4.).contains(&b[1])&&(b[0]>0.||b[1]>0.)&&b[2]>0.&&b[2]<=4.){return false}
 let [n,sides,rings]=a; let tips=if b[0]==0.||b[1]==0.{1.}else{0.};
 let caps=if mode==2.{0.}else{2.-tips};
 n*(sides+1.)-tips*(n-1.)+caps*(n*(rings-1.)+if mode==1.{1.}else{0.})<=MAX_VERTICES as f64&&
 n*(2.*sides-tips)+caps*(2.*n*(rings-1.)+if mode==1.{n}else{n-2.})<=MAX_FACES as f64
}

#[cfg(test)]
#[test]
fn cone_874_graph_tip_caps_and_base_origin(){
 use GeometryKind849::*;
 let node=|id,kind,inputs,a,b,c|GeometryNode849{id,kind,inputs,a,b,c,x:0.,y:0.};
 let (v,f)=geometry(Primitive::Cube);
 let source=EvaluatedGeometry{v,f,uv:None,slots:vec![0;12]};
 let mut g=GeometryGraph849{output:2,nodes:vec![
  node(0,GroupInput,vec![],[0.;3],[0.;3],[1.;3]),
  node(1,Cone,vec![],[8.,2.,3.],[0.,1.5,4.],[0.,1.,1.]),
  node(2,GroupOutput,vec![1],[0.;3],[0.;3],[1.;3])]};
 for (rt,rb,mode,vc,fc,boundary) in [(0.,1.5,0.,33,62,0),(1.5,0.,1.,34,64,0),(0.,1.5,2.,17,24,8),(0.6,1.5,0.,56,108,0)]{
  g.nodes[1].b=[rt,rb,4.];g.nodes[1].c[0]=mode;
  let m=g.eval(source.clone()).unwrap();
  assert_eq!((m.v.len(),m.f.len()),(vc,fc));
  if rt==0.{assert_eq!(m.v.iter().filter(|p|p[1]==4.).count(),1);}
  if rb==0.{assert_eq!(m.v.iter().filter(|p|p[1]==0.).count(),1);}
  assert!(m.v.iter().all(|p|(0. ..=4.).contains(&p[1])));
  assert!(m.uv.unwrap().iter().flatten().all(|u|(0. ..=1.).contains(u)));
  let mut edges=std::collections::BTreeMap::new();
  for [a,b,c] in m.f{
   let normal=cross(sub(m.v[b],m.v[a]),sub(m.v[c],m.v[a]));
   assert!(dot(normal,sub(m.v[a],[0.,2.,0.]))>0.);
   for (i,j) in [(a,b),(b,c),(c,a)]{*edges.entry((i.min(j),i.max(j))).or_insert(0)+=1;}
  }
  assert_eq!(edges.values().filter(|&&k|k==1).count(),boundary);
  assert!(edges.values().all(|&k|k==1||k==2));
 }
 g.nodes[1].b=[0.,0.,4.];assert!(g.eval(source).is_err());
}

fn merge_map_875(points:&[V],distance:f64,edges:Option<&std::collections::BTreeSet<(usize,usize)>>)->(Vec<V>,Vec<usize>){
 fn root(links:&mut [usize],mut i:usize)->usize{
  while i!=links[i]{links[i]=links[links[i]];i=links[i];}
  i
 }
 fn merge(links:&mut [usize],count:&mut [usize],centers:&mut [V],a:usize,b:usize){
  let (a,b)=(a.min(b),a.max(b));links[b]=a;
  let total=count[a]+count[b];let w=count[b] as f64/total as f64;
  for k in 0..3{centers[a][k]+=(centers[b][k]-centers[a][k])*w;}
  count[a]=total;
 }
 let depth=distance*distance;
 let close=|a:V,b:V|{let d=sub(a,b);dot(d,d)<=depth};
 let mut links:Vec<_>=(0..points.len()).collect();
 let mut count=vec![1;points.len()];
 let mut centers=points.to_vec();
 if let Some(edges)=edges{
  for &(i,j) in edges{
   let a=root(&mut links,i);let b=root(&mut links,j);
   if a!=b&&close(centers[a],centers[b]){merge(&mut links,&mut count,&mut centers,a,b);}
  }
 }else{
  for i in 0..points.len(){
   if links[i]!=i{continue}
   for j in i+1..points.len(){
    if links[j]==j&&close(points[i],points[j]){merge(&mut links,&mut count,&mut centers,i,j);}
   }
  }
 }
 let mut out=vec![];let mut index=vec![0;points.len()];
 for i in 0..points.len(){
  if i==links[i]{index[i]=out.len();out.push(centers[i]);}
  else{index[i]=index[root(&mut links,i)];}
 }
 (out,index)
}
fn merge_distance_875(src:Component850,distance:f64,connected:bool)->Result<Component850,String>{
 use std::collections::BTreeSet;
 let mesh=match src{
  Component850::Mesh(m)=>m,
  Component850::Points(v)=>return Ok(Component850::Points(if connected{v}else{
   std::sync::Arc::new(merge_map_875(&v,distance,None).0)
  })),
  _=>return Err("Geometry Nodes: realize instances before Merge by Distance".into())
 };
 let edges=connected.then(||mesh.f.iter().flat_map(|&[a,b,c]|[(a,b),(b,c),(c,a)])
  .map(|(a,b)|(a.min(b),a.max(b))).collect::<BTreeSet<_>>());
 let (v,map)=merge_map_875(&mesh.v,distance,edges.as_ref());
 if v.len()==mesh.v.len(){return Ok(Component850::Mesh(mesh))}
 let mut f=vec![];let mut slots=vec![];let mut uv=mesh.uv.as_ref().map(|_|vec![]);
 let mut seen=BTreeSet::new();
 for (i,&face) in mesh.f.iter().enumerate(){
  let mapped=face.map(|k|map[k]);let mut sorted=mapped;sorted.sort_unstable();
  if sorted[0]==sorted[1]||sorted[1]==sorted[2]{continue}
  let [a,b,c]=mapped;
  let n=cross(sub(v[b],v[a]),sub(v[c],v[a]));
  if dot(n,n)<=1e-12||!seen.insert(sorted){continue}
  f.push(mapped);slots.push(mesh.slots[i]);
  if let (Some(uv),Some(src))=(&mut uv,&mesh.uv){uv.extend_from_slice(&src[3*i..3*i+3]);}
 }
 if f.is_empty(){return Err("Geometry Nodes: Merge by Distance removed every face; reduce the distance".into())}
 Ok(Component850::Mesh(EvaluatedGeometry{v,f,slots,uv}))
}

#[cfg(test)]
#[test]
fn merge_distance_875_preserves_uv_and_modes(){
 let mesh=EvaluatedGeometry{v:vec![[0.,0.,0.],[1.,0.,0.],[0.,1.,0.],[0.02,0.,0.],[1.,0.,0.],[0.,1.,0.]],
   f:vec![[0,1,2],[3,4,5]],slots:vec![0,1],uv:Some(vec![[0.25,0.5];6])};
 let weld=|m:EvaluatedGeometry,d,connected|merge_distance_875(Component850::Mesh(m),d,connected).and_then(Component850::mesh);
 let a=weld(mesh.clone(),0.03,false).unwrap();
 assert_eq!((a.v.len(),a.f.len()),(3,1));assert_eq!(a.v[0],[0.01,0.,0.]);
 assert_eq!(a.slots,[0]);assert_eq!(a.uv.unwrap(),[[0.25,0.5];3]);
 let b=weld(mesh.clone(),0.03,true).unwrap();assert_eq!((b.v.len(),b.f.len()),(6,2));
 let mut edge=mesh;edge.v.push([2.,0.,0.]);edge.f.push([0,3,6]);edge.slots.push(0);edge.uv.as_mut().unwrap().extend([[0.,0.];3]);
 let c=weld(edge,0.03,true).unwrap();assert_eq!((c.v.len(),c.f.len()),(6,2));assert_eq!(c.v[0],[0.01,0.,0.]);
 let points=std::sync::Arc::new(vec![[0.,0.,0.],[0.02,0.,0.],[0.04,0.,0.]]);
 assert_eq!(*merge_distance_875(Component850::Points(points.clone()),0.03,false).unwrap().points().unwrap(),[[0.01,0.,0.],[0.04,0.,0.]]);
 assert_eq!(*merge_distance_875(Component850::Points(points.clone()),0.03,true).unwrap().points().unwrap(),*points);
}

// Base face/corner lattice follows Blender BMesh's icosphere atlas ordering.
// Blender Authors, bmo_primitive.cc, GPL-2.0-or-later.
const ICO_FACES_876:[[usize;3];20]=[
  [0, 1, 2],
  [1, 0, 5],
  [0, 2, 3],
  [0, 3, 4],
  [0, 4, 5],
  [1, 5, 10],
  [2, 1, 6],
  [3, 2, 7],
  [4, 3, 8],
  [5, 4, 9],
  [1, 10, 6],
  [2, 6, 7],
  [3, 7, 8],
  [4, 8, 9],
  [5, 9, 10],
  [6, 10, 11],
  [7, 6, 11],
  [8, 7, 11],
  [9, 8, 11],
  [10, 9, 11],
];
const ICO_ATLAS_876:[[u8;2];60]=[
  [2, 0],
  [3, 1],
  [1, 1],
  [3, 1],
  [4, 0],
  [5, 1],
  [10, 0],
  [11, 1],
  [9, 1],
  [8, 0],
  [9, 1],
  [7, 1],
  [6, 0],
  [7, 1],
  [5, 1],
  [3, 1],
  [5, 1],
  [4, 2],
  [1, 1],
  [3, 1],
  [2, 2],
  [9, 1],
  [11, 1],
  [10, 2],
  [7, 1],
  [9, 1],
  [8, 2],
  [5, 1],
  [7, 1],
  [6, 2],
  [3, 1],
  [4, 2],
  [2, 2],
  [1, 1],
  [2, 2],
  [0, 2],
  [9, 1],
  [10, 2],
  [8, 2],
  [7, 1],
  [8, 2],
  [6, 2],
  [5, 1],
  [6, 2],
  [4, 2],
  [2, 2],
  [4, 2],
  [3, 3],
  [0, 2],
  [2, 2],
  [1, 3],
  [8, 2],
  [10, 2],
  [9, 3],
  [6, 2],
  [8, 2],
  [7, 3],
  [4, 2],
  [6, 2],
  [5, 3],
];
fn ico_sphere_876(radius:f64,level:usize)->EvaluatedGeometry{
 let q=1./5_f64.sqrt();let ring=2.*q;
 let mut v=vec![[0.,-radius,0.]];
 for layer in 0..2{for i in 0..5{
  let theta=(if layer==0{-36.-72.*i as f64}else{-72.*(i+1) as f64}).to_radians();
  let (y,x)=theta.sin_cos();
  v.push([radius*ring*x,(if layer==0{-q}else{q})*radius,-radius*ring*y]);
 }}
 v.push([0.,radius,0.]);
 let mut f=ICO_FACES_876.to_vec();
 let mut uv=ICO_ATLAS_876.iter().map(|&[u,v]|[u as f64/11.,1.-v as f64*3_f64.sqrt()/11.]).collect::<Vec<_>>();
 for _ in 1..level{
  let mut edges=std::collections::BTreeMap::new();
  let mut next=Vec::with_capacity(f.len()*4);let mut next_uv=Vec::with_capacity(uv.len()*4);
  let mut mid=|a:usize,b:usize|*edges.entry((a.min(b),a.max(b))).or_insert_with(||{
   let p=std::array::from_fn(|k|v[a][k]+v[b][k]);let norm=radius/dot(p,p).sqrt();
   let ix=v.len();v.push(p.map(|x|norm*x));ix
  });
  let avg=|[x,y]:[f64;2],[a,b]:[f64;2]|[(x+a)*0.5,(y+b)*0.5];
  for (i,&[a,b,c]) in f.iter().enumerate(){
   let (ab,bc,ca)=(mid(a,b),mid(b,c),mid(c,a));
   let (x,y,z)=(uv[3*i],uv[3*i+1],uv[3*i+2]);let (xy,yz,zx)=(avg(x,y),avg(y,z),avg(z,x));
   next.extend([[a,ab,ca],[ab,b,bc],[ca,bc,c],[ab,bc,ca]]);
   next_uv.extend([x,xy,zx,xy,y,yz,zx,yz,z,xy,yz,zx]);
  }
  f=next;uv=next_uv;
 }
 EvaluatedGeometry{v,slots:vec![0;f.len()],f,uv:Some(uv)}
}

#[cfg(test)]
#[test]
fn ico_sphere_876_manifold_and_corner_uvs(){
 use GeometryKind849::*;
 let node=|id,kind,inputs,a|GeometryNode849{id,kind,inputs,a,b:[0.;3],c:[1.;3],x:0.,y:0.};
 let (v,f)=geometry(Primitive::Cube);
 let source=EvaluatedGeometry{v,f,uv:None,slots:vec![0;12]};
 let mut g=GeometryGraph849{output:2,nodes:vec![
  node(0,GroupInput,vec![],[0.;3]),node(1,IcoSphere,vec![],[1.2,1.,0.]),node(2,GroupOutput,vec![1],[0.;3])]};
 for level in 1..=5{
  g.nodes[1].a[1]=level as f64;
  let m=g.eval(source.clone()).unwrap();let fc=20*4_usize.pow(level-1);
  assert_eq!((m.v.len(),m.f.len()),(fc/2+2,fc));
  assert!(m.v.iter().all(|v|(dot(*v,*v)-1.44).abs()<1e-10));
  let uv=m.uv.unwrap();assert_eq!(uv.len(),fc*3);
  assert_eq!(uv[0],[2./11.,1.]);
  assert!(uv.iter().flatten().all(|u|(0. ..=1.).contains(u)));
  let mut edges=std::collections::BTreeMap::new();
  for [a,b,c] in m.f{
   assert!(dot(cross(sub(m.v[b],m.v[a]),sub(m.v[c],m.v[a])),m.v[a])>0.);
   for (i,j) in [(a,b),(b,c),(c,a)]{*edges.entry((i.min(j),i.max(j))).or_insert(0)+=1;}
  }
  assert!(edges.values().all(|&k|k==2));
 }
 g.nodes[1].a[1]=6.;assert!(g.eval(source).is_err());
}

fn join_geometry_877(parts:Vec<Component850>)->Result<Component850,String>{
 if parts.iter().all(|c|matches!(c,Component850::Points(_))){
  let mut points=vec![];
  for part in parts{
   let v=part.points()?;
   if points.len()+v.len()>MAX_POINTS850{return Err("Geometry Nodes: join exceeds 512 point budget".into())}
   points.extend(v.iter().copied());
  }
  return Ok(Component850::Points(std::sync::Arc::new(points)));
 }
 if parts.iter().any(|c|!matches!(c,Component850::Mesh(_))){
  return Err("Geometry Nodes: join meshes or join point clouds separately; realize instances first".into());
 }
 let mut a=EvaluatedGeometry{v:vec![],f:vec![],uv:None,slots:vec![]};
 for part in parts{
  let b=part.mesh()?;let offset=a.v.len();
  if offset+b.v.len()>MAX_VERTICES||a.f.len()+b.f.len()>MAX_FACES{return Err("Geometry Nodes: join exceeds mesh budget".into())}
  if a.uv.is_none()&&b.uv.is_some(){a.uv=Some(vec![[0.,0.];a.f.len()*3]);}
  if let Some(uv)=&mut a.uv{if let Some(buv)=b.uv{uv.extend(buv);}else{uv.resize(uv.len()+3*b.f.len(),[0.,0.]);}}
  a.v.extend(b.v);a.f.extend(b.f.into_iter().map(|f|f.map(|i|i+offset)));a.slots.extend(b.slots);
 }
 Ok(Component850::Mesh(a))
}

#[cfg(test)]
#[test]
fn join_geometry_877_three_meshes_and_transformed_point_clouds(){
 use GeometryKind849::*;
 let node=|id,kind,inputs,a,b,c|GeometryNode849{id,kind,inputs,a,b,c,x:0.,y:0.};
 let n=|id,kind,inputs|node(id,kind,inputs,[0.;3],[0.;3],[1.;3]);
 let (v,f)=geometry(Primitive::Cube);
 let source=EvaluatedGeometry{v,f,uv:None,slots:vec![1;12]};
 let g=GeometryGraph849{output:4,nodes:vec![
  n(0,GroupInput,vec![]),node(1,Grid,vec![],[2.,2.,1.],[3.,3.,0.],[1.;3]),
  node(2,IcoSphere,vec![],[1.,1.,0.],[0.;3],[1.;3]),n(3,JoinGeometry,vec![0,1,2]),
  n(4,GroupOutput,vec![3])]};
 let m=g.eval(source.clone()).unwrap();assert_eq!((m.v.len(),m.f.len()),(29,40));
 assert_eq!(m.slots[..12],[1;12]);assert_eq!(m.uv.unwrap().len(),120);
 let mut g=GeometryGraph849{output:6,nodes:vec![
  n(0,GroupInput,vec![]),n(1,MeshToPoints,vec![0]),
  node(2,Transform,vec![1],[0.,0.,1.],[0.;3],[1.;3]),
  n(3,JoinGeometry,vec![1,2,1]),node(4,Cube,vec![],[0.1;3],[0.;3],[1.;3]),
  n(5,InstanceOnPoints,vec![3,4]),n(6,GroupOutput,vec![5])]};
 let m=g.eval(source.clone()).unwrap();assert_eq!((m.v.len(),m.f.len()),(192,288));
 assert!((m.v[64][2]-m.v[0][2]-1.).abs()<1e-12);assert_eq!(m.v[128],m.v[0]);
 g.nodes[3].inputs[1]=4;assert!(g.eval(source.clone()).is_err());
 g.nodes[3].inputs=vec![1;9];assert!(g.eval(source).is_err());
}

// Simple linear refinement, with shared edge midpoints and face-local UV interpolation.
fn subdivide_mesh_878(mut mesh:EvaluatedGeometry,level:usize)->Result<EvaluatedGeometry,String>{
 if level==0{return Ok(mesh)}
 if mesh.f.len()*6*(1usize<<(2*(level-1)))>MAX_FACES{return Err("Subdivide Mesh: face limit".into())}
 let mut faces:Vec<Vec<usize>>=mesh.f.iter().map(|f|f.to_vec()).collect();
 let mut slots=std::mem::take(&mut mesh.slots);
 let mut tex=mesh.uv.take().map(|v|v.chunks_exact(3).map(|q|q.to_vec()).collect::<Vec<_>>());
 fn add(v:&mut Vec<V>,p:V)->Result<usize,String>{
  if v.len()>=MAX_VERTICES{return Err("Subdivide Mesh: vertex limit".into())}
  let i=v.len();v.push(p);Ok(i)
 }
 for _ in 0..level{
  let mut edges=std::collections::BTreeMap::new();
  let mut next=vec![];let mut next_slots=vec![];
  let mut next_tex=tex.as_ref().map(|_|vec![]);
  for (i,f) in faces.iter().enumerate(){
   let m=f.len();let uv=tex.as_ref().map(|t|&t[i]);
   let center=std::array::from_fn(|d|f.iter().map(|&j|mesh.v[j][d]).sum::<f64>()/m as f64);
   let center=add(&mut mesh.v,center)?;
   let mut mid=vec![];
   for j in 0..m{
    let (a,b)=(f[j],f[(j+1)%m]);let key=(a.min(b),a.max(b));
    let id=match edges.get(&key){Some(&id)=>id,None=>{
     let p=std::array::from_fn(|d|(mesh.v[a][d]+mesh.v[b][d])*0.5);
     let id=add(&mut mesh.v,p)?;edges.insert(key,id);id
    }};
    mid.push(id);
   }
   for j in 0..m{
    let prev=(j+m-1)%m;let following=(j+1)%m;
    next.push(vec![f[j],mid[j],center,mid[prev]]);
    next_slots.push(slots[i]);
    if let (Some(uv),Some(dst))=(uv,&mut next_tex){
     let avg=|x:usize,y:usize|std::array::from_fn(|d|(uv[x][d]+uv[y][d])*0.5);
     let center=std::array::from_fn(|d|uv.iter().map(|p|p[d]).sum::<f64>()/m as f64);
     dst.push(vec![uv[j],avg(j,following),center,avg(prev,j)]);
    }
   }
  }
  faces=next;slots=next_slots;tex=next_tex;
 }
 mesh.f.clear();mesh.uv=tex.as_ref().map(|_|vec![]);
 for (i,q) in faces.iter().enumerate(){
  mesh.f.extend([[q[0],q[1],q[2]],[q[0],q[2],q[3]]]);mesh.slots.extend([slots[i];2]);
  if let (Some(src),Some(dst))=(&tex,&mut mesh.uv){
   let t=&src[i];dst.extend([t[0],t[1],t[2],t[0],t[2],t[3]]);
  }
 }
 Ok(mesh)
}
#[cfg(test)]
#[test]
fn subdivide_878_triangles_keep_shared_edges_uv_and_material(){
 let input=EvaluatedGeometry{v:vec![[0.,0.,0.],[2.,0.,0.],[2.,2.,0.],[0.,2.,0.]],f:vec![[0,1,2],[0,2,3]],
  slots:vec![4,7],uv:Some(vec![[0.,0.],[1.,0.],[1.,1.],[3.,3.],[4.,4.],[3.,4.]])};
 let first=subdivide_mesh_878(input.clone(),1).unwrap();
 assert_eq!((first.v.len(),first.f.len()),(11,12));
 assert_eq!(first.v.iter().filter(|&&v|v==[1.,1.,0.]).count(),1);
 assert_eq!(first.slots,[4,4,4,4,4,4,7,7,7,7,7,7]);
 assert!(first.uv.unwrap().contains(&[3.5,3.5]));
 let second=subdivide_mesh_878(input.clone(),2).unwrap();assert_eq!((second.v.len(),second.f.len()),(33,48));
 assert!(subdivide_mesh_878(input,6).is_err());
}

fn offset_component_879(component:Component850,offset:V)->Result<Component850,String>{
 if offset==[0.;3]{return Ok(component)}
 let translate=|p:V|std::array::from_fn(|i|p[i]+offset[i]);
 let move_points=|points:std::sync::Arc<Vec<V>>|->Result<_,String>{
  let result=points.iter().map(|&p|translate(p)).collect::<Vec<_>>();
  if result.iter().flatten().any(|n|!(-12. ..=12.).contains(n)){return Err("Set Position: point bounds".into())}
  Ok(std::sync::Arc::new(result))
 };
 Ok(match component{
  Component850::Mesh(mut mesh)=>{for p in &mut mesh.v{*p=translate(*p);}Component850::Mesh(mesh)}
  Component850::Points(points)=>Component850::Points(move_points(points)?),
  Component850::Instances{points,prototype,basis}=>Component850::Instances{points:move_points(points)?,prototype,basis},
 })
}
#[cfg(test)]
#[test]
fn geometry_879_position_instances_and_flip_winding(){
 use GeometryKind849::*;
 let node=|id,kind,inputs,a|GeometryNode849{id,kind,inputs,a,b:[0.;3],c:[1.;3],x:0.,y:0.};
 let src=EvaluatedGeometry{v:vec![[0.,0.,0.],[1.,0.,0.],[0.,1.,0.]],f:vec![[0,1,2]],slots:vec![4],uv:Some(vec![[0.,0.],[1.,0.],[0.,1.]])};
 let g=GeometryGraph849{output:6,nodes:vec![
  node(0,GroupInput,vec![],[0.;3]),node(1,FlipFaces,vec![0],[0.;3]),
  node(2,MeshToPoints,vec![0],[0.;3]),node(3,SetPosition,vec![2],[0.,0.,1.]),
  node(4,InstanceOnPoints,vec![3,1],[0.;3]),node(5,SetPosition,vec![4],[1.,2.,0.]),
  node(6,GroupOutput,vec![5],[0.;3])]};
 let out=g.eval(src.clone()).unwrap();
 assert_eq!(&out.v[..3],&[[1.,1.,-2.],[2.,1.,-2.],[1.,2.,-2.]]);
 assert_eq!(out.f[0],[0,2,1]);assert_eq!(out.uv.unwrap()[..3],[[0.,0.],[0.,1.],[1.,0.]]);
 assert_eq!(out.slots,[4,4,4]);assert_eq!(src.f[0],[0,1,2]);
}

#[cfg(test)]
#[test]
fn geometry_880_sequential_instance_transform_keeps_pivot_and_basis(){
 use GeometryKind849::*;
 let n=|id,kind,inputs,a,b,c|GeometryNode849{id,kind,inputs,a,b,c,x:0.,y:0.};
 let src=EvaluatedGeometry{v:vec![[0.,0.,0.],[1.,0.,0.],[0.,1.,0.]],f:vec![[0,1,2]],slots:vec![2],uv:None};
 let mut g=GeometryGraph849{output:4,nodes:vec![
  n(0,GroupInput,vec![],[0.;3],[0.;3],[1.;3]),n(1,InstanceOnPoints,vec![0,0],[0.;3],[0.,90.,0.],[1.;3]),
  n(2,ScaleInstances,vec![1],[2.,1.,1.],[1.,0.,0.],[0.;3]),
  n(3,TranslateInstances,vec![2],[1.,0.,0.],[0.;3],[1.;3]),n(4,GroupOutput,vec![3],[0.;3],[0.;3],[0.;3])]};
 let out=g.eval(src.clone()).unwrap();assert_eq!((out.v.len(),out.f.len()),(9,3));
 for (p,q) in out.v[..3].iter().zip([[-1.,0.,-1.],[-1.,0.,-2.],[-1.,1.,-1.]]){
  for (a,b) in p.iter().zip(q){assert!((a-b).abs()<1e-9);}
 }
 assert_eq!(out.slots,[2;3]);
 g.nodes[2].c[0]=1.;
 let local=g.eval(src).unwrap();
 for (a,b) in local.v[0].iter().zip([0.,0.,-1.]){assert!((a-b).abs()<1e-9);}
}
