
import 'dart:math' as math;
import 'package:avs_next/scene_rigid_world881.dart';
import 'package:flutter_test/flutter_test.dart';

const ident=[[1.0,0.0,0.0],[0.0,1.0,0.0],[0.0,0.0,1.0]];
double dot(List<double> a,List<double> b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
List<double> cross(List<double> a,List<double> b)=>[
  a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0],
];
void proper(List<List<double>> m){
  for(var i=0;i<3;i++){
    for(var j=0;j<3;j++){expect(dot(m[i],m[j]),closeTo(i==j?1:0,1e-10));}
  }
  expect(dot(cross(m[0],m[1]),m[2]),closeTo(1,1e-10));
}
RigidBody881 b(String id,RigidShape881 shape,List<double> p,List<double> h,{List<double> v=const [0,0,0],
    bool angular=false,List<double> w=const [0,0,0],double friction=0,double restitution=0,bool active=true})=>
  RigidBody881(id:id,shape:shape,position:p,halfExtents:h,velocity:v,angularDynamics:angular,angularVelocity:w,
    friction:friction,restitution:restitution,dynamic:active);

void main(){
 test('off-center sphere impact spins box in opposite directions, center hit and opt-out stay fixed',(){
   List<RigidFrame881> run(double z,{bool angular=true})=>RigidWorld881(gravity:[0,0,0],bodies:[
     b('shooter',RigidShape881.sphere,[-2,0,z],[.25,.25,.25],v:[2,0,0]),
     b('target',RigidShape881.box,[0,0,0],[.5,.5,.5],angular:angular),
   ]).bake(durationSeconds:1.175,outputHz:60);
   final center=run(0).last,off=run(-.35).last,mirror=run(.35).last,fixed=run(-.35,angular:false).last;
   expect(center.angularVelocities['target'],[0,0,0]);expect(center.orientations['target'],ident);
   expect(fixed.angularVelocities['target'],[0,0,0]);expect(fixed.orientations['target'],ident);
   expect(off.angularVelocities['target']![1],lessThan(-.1));
   expect(mirror.angularVelocities['target']![1],closeTo(-off.angularVelocities['target']![1],1e-10));
   expect(off.orientations['target']![0][2].abs(),greaterThan(.05));
   for(final f in run(-.35)){
     proper(f.orientations['target']!);
     expect(f.velocities['target']![0]+f.velocities['shooter']![0],closeTo(2,1e-10));
     expect(f.velocities['target']![1]+f.velocities['shooter']![1],closeTo(0,1e-10));
     expect(f.velocities['target']![2]+f.velocities['shooter']![2],closeTo(0,1e-10));
   }
 });
 test('free tumble stays orthonormal and approximately tracks a known spin',(){
   final x=b('box',RigidShape881.box,[0,0,0],[.6,.3,.2],angular:true,w:[0,1,0]);
   final finalFrame=RigidWorld881(gravity:[0,0,0],bodies:[x]).bake(durationSeconds:math.pi/2).last;
   final matrix=finalFrame.orientations['box']!;proper(matrix);
   expect(matrix[0][2],closeTo(-1,1e-10));expect(matrix[1],[0,1,0]);
   expect(finalFrame.angularVelocities['box']![1],closeTo(1,1e-10));
   expect(finalFrame.positions['box'],[0,0,0]);
 });
 test('floor friction converts sphere sliding into rolling but does not spin a centered box',(){
   final floor=b('floor',RigidShape881.plane,[0,0,0],[5,0,5],friction:.8,active:false);
   final ball=b('ball',RigidShape881.sphere,[-1,.2,0],[.2,.2,.2],v:[1,0,0],angular:true,friction:.8);
   final block=b('block',RigidShape881.box,[1,1,0],[.2,.2,.2],angular:true);
   final end=RigidWorld881(bodies:[floor,ball,block]).bake(durationSeconds:.65).last;
   expect(end.angularVelocities['ball']![2],lessThan(-1));
   expect(end.velocities['ball']![0],closeTo(-.2*end.angularVelocities['ball']![2],1e-6));
   for(final w in end.angularVelocities['block']!){expect(w.abs(),lessThan(1e-5));}
   expect(end.positions['block']![1],closeTo(.2,.002));
 });
 test('nonfinite/malformed spin and unsafe spin rate fail without generating output',(){
   RigidBody881 fixture(List<double> w,{bool angular=true})=>b('box',RigidShape881.box,[0,0,0],[.8,.005,.5],angular:angular,w:w);
   expect(()=>RigidWorld881(bodies:[fixture([1,0,0],angular:false)]).bake(durationSeconds:1),throwsFormatException);
   expect(()=>RigidWorld881(bodies:[fixture([1,double.nan,0])]).bake(durationSeconds:1),throwsFormatException);
   expect(()=>RigidWorld881(bodies:[fixture([1,2])]).bake(durationSeconds:1),throwsFormatException);
   expect(()=>RigidWorld881(bodies:[fixture([0,0,100])]).bake(durationSeconds:1),throwsFormatException);
 });
}
