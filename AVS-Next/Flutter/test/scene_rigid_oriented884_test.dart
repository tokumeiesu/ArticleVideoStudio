
import 'dart:math' as math;
import 'package:avs_next/scene_rigid_world881.dart';
import 'package:flutter_test/flutter_test.dart';

const identity=[[1.0,0.0,0.0],[0.0,1.0,0.0],[0.0,0.0,1.0]];
final c=math.sqrt(.5);
final incline=[[c,-c,0.0],[c,c,0.0],[0.0,0.0,1.0]];
final diagonal=[[c,0.0,-c],[0.0,1.0,0.0],[c,0.0,c]];
RigidBody881 body(String id,RigidShape881 kind,List<double> p,List<double> h,
  {List<double> v=const [0,0,0],List<List<double>>? orientation,bool active=true,
    double restitution=0,double friction=0})=>
   RigidBody881(id:id,shape:kind,position:p,halfExtents:h,velocity:v,orientation:orientation,
     dynamic:active,restitution:restitution,friction:friction);

void main(){
 test('sphere strikes a rotated box slope and moves downhill, preserving passive pose',(){
   final ball=body('ball',RigidShape881.sphere,[0,1,0],[.15,.15,.15]);
   final slope=body('slope',RigidShape881.box,[0,0,0],[.9,.12,.5],orientation:incline,active:false);
   final frames=RigidWorld881(bodies:[ball,slope]).bake(durationSeconds:.733);
   expect(frames[15].velocities['ball']![0],greaterThan(1));
   expect(frames.last.positions['ball']![0],greaterThan(.8));
   expect(frames.last.positions['slope'],[0,0,0]);
 });
 test('OBB box contact uses a slanted normal, not the box bounds',(){
   final small=body('small',RigidShape881.box,[0,1,0],[.13,.13,.13]);
   final slope=body('slope',RigidShape881.box,[0,0,0],[.95,.12,.6],orientation:incline,active:false);
   final result=RigidWorld881(bodies:[small,slope]).bake(durationSeconds:.6);
   final hit=result[15].velocities['small']!;
   expect(hit[0],greaterThan(1));
   expect(hit[1],lessThan(-1));
   final other=body('other',RigidShape881.box,[.55,.55,0],[.15,.15,.15]);
   final miss=RigidWorld881(bodies:[other,slope],gravity:[0,0,0]).bake(durationSeconds:.1).last;
   expect(miss.positions['other'],[.55,.55,0]);
 });
 test('two rotated boxes collide along an OBB axis and transfer linear momentum',(){
   final target=body('target',RigidShape881.box,[0,0,0],[.7,.14,.4],orientation:incline,restitution:1);
   final incoming=body('mover',RigidShape881.box,[c,c,0],[.2,.12,.25],orientation:incline,v:[-2*c,-2*c,0],restitution:1);
   final end=RigidWorld881(bodies:[target,incoming],gravity:[0,0,0]).bake(durationSeconds:.65).last;
   expect(end.velocities['mover']![0],closeTo(0,1e-8));
   expect(end.velocities['mover']![1],closeTo(0,1e-8));
   expect(end.velocities['target']![0],closeTo(-2*c,1e-8));
   expect(end.velocities['target']![1],closeTo(-2*c,1e-8));
 });
 test('finite plane corner cannot catch a rotated box that only overlaps by its AABB',(){
   final floor=body('floor',RigidShape881.plane,[0,0,0],[.1,0,.1],active:false);
   final beam=body('beam',RigidShape881.box,[.7,.18,.7],[1,.2,.08],orientation:diagonal);
   final result=RigidWorld881(bodies:[floor,beam]).bake(durationSeconds:.45).last;
   expect(result.positions['beam']![1],lessThan(-.6));
   final flat=body('flat',RigidShape881.box,[0,1,0],[.32,.15,.4],orientation:incline);
   final settled=RigidWorld881(bodies:[floor,flat]).bake(durationSeconds:1.25).last;
   expect(settled.positions['flat']![1],closeTo((.32+.15)*c,.01));
 });
 test('explicit identity is identical to old AABB and invalid bases fail loudly',(){
   final floor=body('floor',RigidShape881.plane,[0,0,0],[2,0,2],active:false,restitution:.3);
   List<RigidFrame881> run(List<List<double>>? orientation)=>RigidWorld881(bodies:[
    floor,body('box',RigidShape881.box,[0,1,0],[.2,.2,.2],orientation:orientation,restitution:.3)
   ]).bake(durationSeconds:1.017);
   final old=run(null),same=run(identity);
   expect(same.map((f)=>f.positions),old.map((f)=>f.positions));
   expect(same.map((f)=>f.velocities),old.map((f)=>f.velocities));
   for(final invalid in [
     [[1.0,0.0,0.0],[1.0,0.0,0.0],[0.0,0.0,1.0]],
     [[1.0,0.0,0.0],[0.0,1.0,0.0],[0.0,0.0,-1.0]],
     [[0.0],[0.0],[0.0]],
     [[1.0,0.0,0.0],[0.0,double.nan,0.0],[0.0,0.0,1.0]],
   ]){expect(()=>run(invalid),throwsFormatException);}
 });
}
