
import 'dart:math' as math;
import 'package:avs_next/scene_rigid_world881.dart';
import 'package:flutter_test/flutter_test.dart';

const channel=<List<double>>[
 [-1.5,0,-1],[-.45,0,-1],[-.45,0,1],[-1.5,0,1],
 [.45,0,-1],[1.5,0,-1],[1.5,0,1],[.45,0,1],
 [-.45,-1,-1],[-.45,-1,1],[.45,-1,-1],[.45,-1,1],
];
const faces=<List<int>>[
 [0,1,2],[0,2,3],[4,5,6],[4,6,7],[1,2,9],[1,9,8],[4,7,11],[4,11,10],
];
const plane=<List<double>>[[-1,0,-1],[1,0,-1],[1,0,1],[-1,0,1]];
const planeFaces=<List<int>>[[0,1,2],[0,2,3]];
RigidKinematicPose889 k(double t,List<double> p,{List<List<double>>? orientation})=>
 RigidKinematicPose889(timeSeconds:t,position:p,orientation:orientation);
RigidBody881 mesh(List<List<double>> vertices,List<List<int>> triangles,
 {List<RigidKinematicPose889>? track,double friction=0})=>
 RigidBody881(id:'mesh',shape:RigidShape881.mesh,position:[8,9,10],halfExtents:[0,0,0],
  meshVertices:vertices,meshTriangles:triangles,kinematicPoses:track,dynamic:false,friction:friction,restitution:0);
RigidBody881 body(String id,RigidShape881 type,List<double> p,{double friction=0})=>
 RigidBody881(id:id,shape:type,position:p,halfExtents:[.13,.13,.13],friction:friction,restitution:0);
List<List<double>> yaw(double angle){
 final c=math.cos(angle),s=math.sin(angle);return [[c,0,-s],[0,1,0],[s,0,c]];
}

void main(){
  for(final type in [RigidShape881.sphere,RigidShape881.box]){
    test('rising concave channel still lets $type through its exact opening',(){
      final channelMesh=mesh(channel,faces,track:[k(0,[0,0,0]),k(.8,[.19,.4,0])]);
      final open=body('open',type,[0,.6,0]),right=body('right',type,[1,.6,0]);
      final end=RigidWorld881(bodies:[channelMesh,open,right]).bake(durationSeconds:.8).last;
      expect(end.positions['mesh'],[.19,.4,0]);
      expect(end.positions['open']![1],lessThan(-2.3));
      expect(end.positions['right']![1],closeTo(.53,.002));
    });
  }
  test('stationary transformed kinematic mesh agrees with world-coordinate static mesh',(){
    final basis=yaw(math.pi/2),pos=[1.0,.2,-.3];
    final world=[for(final p in channel)[for(var d=0;d<3;d++)pos[d]+basis[0][d]*p[0]+basis[1][d]*p[1]+basis[2][d]*p[2]]];
    final b=[body('a',RigidShape881.sphere,[1,1.2,.6]),body('b',RigidShape881.box,[1,1.2,-1.2])];
    final old=RigidWorld881(bodies:[mesh(world,faces),...b]).bake(durationSeconds:.8);
    final tracked=mesh(channel,faces,track:[k(0,pos,orientation:basis),k(.8,pos,orientation:basis)]);
    final now=RigidWorld881(bodies:[tracked,...b]).bake(durationSeconds:.8);
    for(var i=0;i<old.length;i++){
      for(final id in ['a','b']){
        for(var d=0;d<3;d++)expect(now[i].positions[id]![d],closeTo(old[i].positions[id]![d],1e-8));
      }
    }
  });
  test('rotating triangle floor transfers tangential surface motion without phantom solid fill',(){
    final s=mesh(plane,planeFaces,friction:1,track:[k(0,[0,0,0]),k(.4,[0,0,0],orientation:yaw(.4))]);
    final ball=body('ball',RigidShape881.sphere,[.5,.13,0],friction:1);
    final hit=RigidWorld881(bodies:[s,ball]).bake(durationSeconds:.3).last;
    expect(hit.angularVelocities['mesh']![1],closeTo(1,1e-10));
    expect(hit.positions['ball']![2],lessThan(-.06));
    expect(hit.velocities['ball']![2],lessThan(-.38));
    expect(hit.positions['ball']![1],closeTo(.13,.002));
  });
  test('spin budget includes actual local triangle radius, but not unused vertices',(){
    final far=[for(final p in plane)[p[0]+100,p[1],p[2]]];
    final poses=[k(0,[0,0,0]),k(.2,[0,0,0],orientation:yaw(1.1))];
    final ball=body('ball',RigidShape881.sphere,[0,2,0]);
    expect(()=>RigidWorld881(bodies:[mesh(far,planeFaces,track:poses),ball])
      .bake(durationSeconds:.2),throwsFormatException);
    final unused=[...plane,[100.0,0.0,0.0]];
    expect(RigidWorld881(bodies:[mesh(unused,planeFaces,track:poses),ball])
      .bake(durationSeconds:.2).last.timeSeconds,.2);
  });
}
