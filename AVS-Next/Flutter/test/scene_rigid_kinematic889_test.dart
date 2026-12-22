
import 'dart:math' as math;
import 'package:avs_next/scene_rigid_world881.dart';
import 'package:flutter_test/flutter_test.dart';

RigidKinematicPose889 k(double time,List<double> pos,{List<List<double>>? orientation})=>
 RigidKinematicPose889(timeSeconds:time,position:pos,orientation:orientation);
RigidBody881 passive(List<RigidKinematicPose889> keys,{RigidShape881 shape=RigidShape881.box,
 List<double> ext=const [.95,.15,.95],double friction=.8})=>RigidBody881(id:'track',shape:shape,
 position:[0,0,0],halfExtents:ext,dynamic:false,kinematicPoses:keys,friction:friction,restitution:0);
RigidBody881 active(RigidShape881 shape,List<double> pos)=>RigidBody881(id:'active',shape:shape,
 position:pos,halfExtents:[.15,.15,.15],friction:.8,restitution:0);
List<List<double>> yaw(double degrees){
 final r=degrees*math.pi/180, c=math.cos(r),s=math.sin(r);
 return [[c,0,-s],[0,1,0],[s,0,c]];
}
void main(){
 test('animated box lifts and carries an active sphere through contact; removing it restores free fall',(){
   final track=passive([k(0,[0,0,0]),k(.47,[.282,.235,0]),k(1,[.6,.5,0])]);
   final ball=active(RigidShape881.sphere,[0,.3,0]);
   final frames=RigidWorld881(bodies:[ball,track]).bake(durationSeconds:1,outputHz:60);
   expect(frames.last.positions['track'],[.6,.5,0]);
   expect(frames.last.positions['active']![1],closeTo(.8,.005));
   expect(frames.last.positions['active']![0],greaterThan(.53));
   expect(frames.last.velocities['track']![0],closeTo(.6,1e-10));
   final alone=RigidWorld881(bodies:[ball]).bake(durationSeconds:1).last;
   expect(alone.positions['active']![1],lessThan(-4.5));
   final removed=RigidWorld881(bodies:[ball,RigidBody881(id:'track',shape:RigidShape881.box,
     position:[0,0,0],halfExtents:[.95,.15,.95],dynamic:false)]).bake(durationSeconds:1).last;
   expect(removed.positions['active']![0],0);
   expect(removed.positions['active']![1],closeTo(.3,.005));
 });
 test('animated collider pushes an active box, remains on prescribed track, and stop key is sampled',(){
   final track=passive([k(0,[-1,0,0]),k(.63,[-.37,0,0]),k(1,[-.37,0,0])],ext:[.3,.4,.4]);
   final block=active(RigidShape881.box,[0,0,0]);
   final world=RigidWorld881(bodies:[track,block],gravity:[0,0,0]);
   final frames=world.bake(durationSeconds:1,outputHz:60);
   expect(frames.last.positions['track'],[-.37,0,0]);expect(frames.last.velocities['track'],[0,0,0]);
   expect(frames.last.positions['active']![0],greaterThan(.35));
   final time=.5;final at=frames.firstWhere((f)=>f.timeSeconds==time);
   expect(at.positions['track']![0],closeTo(-.5,1e-12));
 });
 test('rotating kinematic sphere imparts its tangential surface velocity through friction',(){
   final track=passive([k(0,[0,0,0],orientation:yaw(0)),k(.4,[0,0,0],orientation:yaw(40))],
     shape:RigidShape881.sphere,ext:[.3,.3,.3]);
   final ball=active(RigidShape881.sphere,[.45,0,0]);
   final end=RigidWorld881(bodies:[track,ball],gravity:[-9.81,0,0]).bake(durationSeconds:.2).last;
   expect(end.positions['track'],[0,0,0]);
   expect(end.angularVelocities['track']![1],closeTo(100*math.pi/180,1e-10));
   expect(end.velocities['active']![2],lessThan(-.2));
   final noSpin=passive([k(0,[0,0,0]),k(.4,[0,0,0])],shape:RigidShape881.sphere,ext:[.3,.3,.3]);
   final control=RigidWorld881(bodies:[noSpin,ball],gravity:[-9.81,0,0]).bake(durationSeconds:.2).last;
   expect(control.positions['active']![2],0);
 });
 test('shortest orientation arc is sampled across the signed 180 degree boundary',(){
   final track=passive([k(0,[0,0,0],orientation:yaw(170)),k(1,[0,0,0],orientation:yaw(-170))]);
   final state=RigidWorld881(bodies:[track]).bake(durationSeconds:1);
   final middle=state[15],m=middle.orientations['track']!;
   expect(m[0][0],closeTo(-1,1e-10));expect(m[0][2],closeTo(0,1e-10));expect(m[1],[0,1,0]);
   expect(middle.angularVelocities['track']![1],closeTo(math.pi/9,1e-10));
   expect(state.last.orientations['track']![0][0],closeTo(math.cos(-170*math.pi/180),1e-10));
 });
 test('bad track data is rejected before a partial bake',(){
   for(final keys in [
    [k(0,[0,0,0])],
    [k(.1,[0,0,0]),k(1,[0,0,0])],
    [k(0,[0,0,0]),k(.5,[0,0,0]),k(.5,[0,0,0]),k(1,[0,0,0])],
    [k(0,[0,0,0]),k(.4,[0,0,0])],
    [k(0,[0,0,0]),k(1,[101,0,0])],
    [k(0,[0,0,0]),k(1,[0,0,0],orientation:[[0,0,1],[0,1,0],[0,0,1]])],
   ]){
     expect(()=>RigidWorld881(bodies:[passive(keys)]).bake(durationSeconds:1),throwsFormatException);
   }
   final wrongType=passive([k(0,[0,0,0]),k(1,[0,1,0])],shape:RigidShape881.plane);
   expect(()=>RigidWorld881(bodies:[wrongType]).bake(durationSeconds:1),throwsFormatException);
 });
}
