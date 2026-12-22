
import 'dart:math' as math;
import 'package:avs_next/scene_rigid_world881.dart';
import 'package:flutter_test/flutter_test.dart';

const wedge=<List<double>>[[-1,-.5,-.6],[-1,-.5,.6],[-1,.6,-.6],[-1,.6,.6],[1,-.5,-.6],[1,-.5,.6]];
final platform=<List<double>>[for(final x in [-1.0,1.0])for(final y in [-.15,.15])for(final z in [-1.0,1.0])[x,y,z]];
RigidKinematicPose889 k(double t,List<double> p,{List<List<double>>? orientation})=>
 RigidKinematicPose889(timeSeconds:t,position:p,orientation:orientation);
RigidBody881 hull(List<List<double>> vertices,{List<RigidKinematicPose889>? track,double friction=0})=>
 RigidBody881(id:'hull',shape:RigidShape881.hull,position:[8,9,10],halfExtents:[0,0,0],
   hullVertices:vertices,kinematicPoses:track,dynamic:false,friction:friction,restitution:0);
RigidBody881 mover(RigidShape881 type,List<double> p,{double friction=0})=>
 RigidBody881(id:'mover',shape:type,position:p,halfExtents:[.13,.13,.13],friction:friction,restitution:0);
List<List<double>> yaw(double angle){
 final c=math.cos(angle),s=math.sin(angle);return [[c,0,-s],[0,1,0],[s,0,c]];
}
void main(){
 test('rising local wedge pushes an active box downhill and ignores empty bounds',(){
   final moving=hull(wedge,track:[k(0,[0,0,0]),k(.8,[0,.4,0])]);
   final block=mover(RigidShape881.box,[0,1,0]);
   final e=RigidWorld881(bodies:[moving,block]).bake(durationSeconds:.8).last;
   expect(e.positions['hull'],[0,.4,0]);
   expect(e.positions['mover']![0],greaterThan(.6));
   final still=hull(wedge,track:[k(0,[0,0,0]),k(.3,[0,.02,0])]);
   final miss=RigidWorld881(bodies:[still,mover(RigidShape881.box,[.8,.55,0])],gravity:[0,0,0])
      .bake(durationSeconds:.3).last;
   expect(miss.positions['mover'],[.8,.55,0]);
 });
 test('rotated, translated stationary track matches old world-vertex hull for sphere and OBB',(){
   final basis=yaw(math.pi/2),pos=[1.0,.2,-.3];
   final world=[for(final p in wedge)[for(var d=0;d<3;d++)pos[d]+basis[0][d]*p[0]+basis[1][d]*p[1]+basis[2][d]*p[2]]];
   for(final type in [RigidShape881.sphere,RigidShape881.box]){
     final body=mover(type,[1,1.4,-.3]);
     final old=RigidWorld881(bodies:[hull(world),body]).bake(durationSeconds:.8);
     final tracked=hull(wedge,track:[k(0,pos,orientation:basis),k(.8,pos,orientation:basis)]);
     final now=RigidWorld881(bodies:[tracked,body]).bake(durationSeconds:.8);
     for(var i=0;i<old.length;i++){
       for(var d=0;d<3;d++){
         expect(now[i].positions['mover']![d],closeTo(old[i].positions['mover']![d],1e-8));
       }
     }
   }
 });
 test('rotating hull top gives sphere frictional tangential surface velocity',(){
   final turns=hull(platform,friction:1,track:[k(0,[0,0,0]),k(.4,[0,0,0],orientation:yaw(.4))]);
   final still=hull(platform,friction:1,track:[k(0,[0,0,0]),k(.4,[0,0,0])]);
   final ball=mover(RigidShape881.sphere,[.5,.28,0],friction:1);
   final hit=RigidWorld881(bodies:[turns,ball]).bake(durationSeconds:.3).last;
   final frozen=RigidWorld881(bodies:[still,ball]).bake(durationSeconds:.3).last;
   expect(hit.angularVelocities['hull']![1],closeTo(1,1e-10));
   expect(hit.positions['mover']![2],lessThan(-.06));
   expect(hit.velocities['mover']![2],lessThan(-.38));
   expect(frozen.positions['mover']![2],0);
 });
 test('large local hull radius contributes to fast angular motion budget',(){
   final shifted=[for(final p in wedge)[p[0]+100,p[1],p[2]]];
   final rotating=hull(shifted,track:[k(0,[0,0,0]),k(.2,[0,0,0],orientation:yaw(1.1))]);
   expect(()=>RigidWorld881(bodies:[rotating,mover(RigidShape881.sphere,[0,1,0])])
     .bake(durationSeconds:.2),throwsFormatException);
 });
}
