import 'dart:convert';
import 'dart:io';
import 'package:avs_next/scene_curve_editor851.dart';
import 'package:avs_next/scene_rigid_edge876.dart';
import 'package:avs_next/scene_rigid_motion873.dart';
import 'package:avs_next/scene_rigid_surface875.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
 final floor=RigidPassiveSurface875(const [[-2,-1,0],[2,-1,0],[2,1,0],[-2,1,0]],const [[0,1,2],[0,2,3]]);
 Map<String,List<SceneCurveKey851>> run({List<double> p=const[0,0,2.5],
    List<double> v=const[1,0,0],double mu=0,double bounce=0})=>rigidBakeOffEdge876(floor,
     first:300,last:3300,rate:1000,position:p,velocity:v,gravity:4,restitution:bounce,
     friction:mu,collision:RigidCollision873.sphere,extent:.5);
 double at(Map<String,List<SceneCurveKey851>> keys,String name,int t)=>sampleSceneCurve851(keys[name]??[],t.toDouble(),0);
 test('bounded floor holds at sphere radius, then falls at edge with coherent velocity',(){
   final k=run();
   expect(k.keys,['location_x','location_z']);
   expect(at(k,'location_z',300),2.5);
   expect(at(k,'location_z',1300),.5);
   expect(at(k,'location_z',1900),.5);
   expect(at(k,'location_x',2300),closeTo(2,.001));
   expect(at(k,'location_z',2300),closeTo(.5,1e-7));
   expect(at(k,'location_z',2800),closeTo(0,.001));
   expect(at(k,'location_z',3300),closeTo(-1.5,.001));
   expect(at(k,'location_x',3300),closeTo(3,.001));
   final dest=Platform.environment['AVS_PHYSICS_TEST_876'];
   if(dest!=null)File(dest).writeAsStringSync(jsonEncode({for(final e in k.entries)e.key:e.value.map((k)=>k.toJson()).toList()}));
 });
 test('friction can stop departure and invalid collision is blocked',(){
   final stuck=run(mu:.8);
   expect(at(stuck,'location_z',3300),closeTo(.5,1e-9));
   expect(at(stuck,'location_x',3300),closeTo(1,1e-8));
   expect(()=>run(p:[0,0,.4]),throwsFormatException);
 });
 test('missed floor stays in free flight; rebound supported before departure',(){
   final miss=run(p:[2.5,0,2.5]);
   expect(at(miss,'location_z',1300),closeTo(.5,.002));
   expect(at(miss,'location_z',2300),closeTo(-5.5,.002));
   final rebound=run(bounce:.5);
   expect(at(rebound,'location_z',1800),closeTo(1,.002));
   expect(at(rebound,'location_z',2300),closeTo(.5,.002));
   expect(at(rebound,'location_z',2700),lessThan(.7));
 });
 test('tilted sheet contact normal and off-edge ballistic acceleration',(){
   final a=RigidPassiveSurface875(const [[-1,-1,-.5],[1,-1,.5],[1,1,.5],[-1,1,-.5]],const [[0,1,2],[0,2,3]]);
   final k=rigidBakeOffEdge876(a,first:300,last:3300,rate:1000,position:[0,0,1],
    velocity:[0,0,0],gravity:4,restitution:0,friction:0,collision:RigidCollision873.origin,extent:0);
   final after=[at(k,'location_x',3300),0.0,at(k,'location_z',3300)];
   expect(a.supportsPoint(after),isFalse);
   expect(after[0],lessThan(-1));
   expect(a.signedDistance(after),lessThan(-.5));
 });
}
