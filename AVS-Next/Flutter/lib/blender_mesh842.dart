
import 'dart:math' as math;

// AVS stores Y-up triangles. Reimplement the supported Blender Add > Mesh
// primitives as indexed triangles; no loose-edge or n-gon claim.
const blenderShapes842=<String,(String,String)>{
 'plane':('Plane','平面'),'cube':('Cube','立方体'),'sphere':('UV Sphere','UV球'),
 'icosphere':('Icosphere','アイコスフィア'),
 'cylinder':('Cylinder','円柱'),'cone':('Cone','円錐'),'torus':('Torus','トーラス'),
};
(List<List<double>>,List<List<int>>)? blenderCustomMesh842(String shape){
 if(shape=='plane')return ([[-1,0,-1],[1,0,-1],[1,0,1],[-1,0,1]],[[0,2,1],[0,3,2]]);
 final v=<List<double>>[], f=<List<int>>[];
 if(shape=='sphere'){
  const segments=32, rings=16;
  v.add([0,1,0]);
  for(var j=1;j<rings;j++){
    final phi=math.pi*j/rings;
    for(var i=0;i<segments;i++){
      final theta=2*math.pi*i/segments;
      v.add([math.sin(phi)*math.cos(theta),math.cos(phi),-math.sin(phi)*math.sin(theta)]);
    }
  }
  final bottom=v.length;
  v.add([0,-1,0]);
  int at(int j,int i)=>1+(j-1)*segments+i%segments;
  for(var i=0;i<segments;i++)f.add([0,at(1,i),at(1,i+1)]);
  for(var j=1;j<rings-1;j++){
    for(var i=0;i<segments;i++){
      final a=at(j,i),b=at(j,i+1),c=at(j+1,i+1),d=at(j+1,i);
      f.addAll([[a,d,c],[a,c,b]]);
    }
  }
  for(var i=0;i<segments;i++)f.add([bottom,at(rings-1,i+1),at(rings-1,i)]);
 }else if(shape=='cylinder'){
  const n=32;
  for(final y in [-1.0,1.0]){
    for(var i=0;i<n;i++){
      final a=2*math.pi*i/n;
      v.add([math.cos(a),y,-math.sin(a)]);
    }
  }
  for(var i=0;i<n;i++){
    final j=(i+1)%n;
    f.addAll([[i,j,j+n],[i,j+n,i+n]]);
  }
  for(var i=1;i<n-1;i++)f.add([0,i+1,i]);
  for(var i=1;i<n-1;i++)f.add([n,n+i,n+i+1]);
 }else if(shape=='icosphere'){
  // Blender BMesh Icosahedron ordering and one radial edge subdivision.
  final q=1/math.sqrt(5),r=2*q;
  v.add([0,-1,0]);
  for(var layer=0;layer<2;layer++){
    for(var i=0;i<5;i++){
      final theta=(layer==0?-36-72*i:-72*(i+1))*math.pi/180;
      v.add([r*math.cos(theta),layer==0?-q:q,-r*math.sin(theta)]);
    }
  }
  v.add([0,1,0]);
  final edges=<(int,int),int>{};
  int mid(int a,int b)=>edges.putIfAbsent(a<b?(a,b):(b,a),(){
    final p=[for(var j=0;j<3;j++)v[a][j]+v[b][j]];
    final n=math.sqrt(p.fold<double>(0,(s,x)=>s+x*x));
    v.add([for(final x in p)x/n]);
    return v.length-1;
  });
  for(final [a,b,c] in const [
    [0,1,2],[1,0,5],[0,2,3],[0,3,4],[0,4,5],[1,5,10],[2,1,6],
    [3,2,7],[4,3,8],[5,4,9],[1,10,6],[2,6,7],[3,7,8],[4,8,9],[5,9,10],
    [6,10,11],[7,6,11],[8,7,11],[9,8,11],[10,9,11],
  ]){
    final ab=mid(a,b),bc=mid(b,c),ca=mid(c,a);
    f.addAll([[a,ab,ca],[ab,b,bc],[ca,bc,c],[ab,bc,ca]]);
  }
 }else if(shape=='cone'){
  const n=32;v.add([0,1,0]);
  for(var i=0;i<n;i++){final a=2*math.pi*i/n;v.add([math.cos(a),-1,math.sin(a)]);}
  for(var i=0;i<n;i++){final a=i+1,b=(i+1)%n+1;f.add([0,b,a]);}
  for(var i=2;i<n;i++){f.add([1,i,i+1]);}
 }else if(shape=='torus'){
  const m=48,n=12;
  for(var i=0;i<m;i++){final a=2*math.pi*i/m;
   for(var j=0;j<n;j++){final b=2*math.pi*j/n,r=1+.25*math.cos(b);v.add([r*math.cos(a),.25*math.sin(b),r*math.sin(a)]);}}
  int at(int i,int j)=>(i%m)*n+(j%n);
  for(var i=0;i<m;i++){for(var j=0;j<n;j++){final a=at(i,j),b=at(i+1,j),c=at(i+1,j+1),d=at(i,j+1);f.addAll([[a,d,c],[a,c,b]]);}}
 }else{return null;}
 return (v,f);
}

List<List<int>>? blenderLogicalFaces895(String shape)=>switch(shape){
  'plane'=>[[0,1]],
  'sphere'=>[
    for(var i=0;i<32;i++)[i],
    for(var i=32;i<928;i+=2)[i,i+1],
    for(var i=928;i<960;i++)[i],
  ],
  'cylinder'=>[
    for(var i=0;i<64;i+=2)[i,i+1],
    [for(var i=64;i<94;i++)i],
    [for(var i=94;i<124;i++)i],
  ],
  'cone'=>[
    for(var i=0;i<32;i++)[i],
    [for(var i=32;i<62;i++)i],
  ],
  'torus'=>[for(var i=0;i<1152;i+=2)[i,i+1]],
  _=>null,
};
