import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:avs_next/scene_rigid_incline874.dart';
import 'package:avs_next/scene_rigid_motion873.dart';
import 'package:avs_next/scene_curve_editor851.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
 final c=math.sqrt(.75);
 Map<String,List<SceneCurveKey851>> build({double friction=0, double dir=0,
    double slope=30,double bounce=0,List<double> at=const[0,0,2]})=>
      rigidIncline874(first:300,last:3300,rate:1000,position:at,velocity:[0,0,0],
         plane:0,slope:slope,azimuth:dir,gravity:4,restitution:bounce,
         friction:friction,collision:RigidCollision873.sphere,extent:.5);
 double at(Map<String,List<SceneCurveKey851>> keys,String axis,int tick,[double fallback=0.0])=>
    sampleSceneCurve851(keys['location_$axis']??[],tick.toDouble(),fallback);
 test('passive inclined plane: contacts and slides downhill without penetrating',(){
   final keys=build();
   expect(keys.keys,['location_x','location_y']);
   expect(at(keys,'x',300),0);
   expect(at(keys,'y',300),2);
   expect(at(keys,'x',900),closeTo(0,1e-6));
   expect(at(keys,'y',900),closeTo(1.28,.004));
   expect(at(keys,'x',2300),lessThan(-1));
   for(var tick=300;tick<=3300;tick++){
     expect(-.5*at(keys,'x',tick)+c*at(keys,'y',tick),greaterThanOrEqualTo(.5-1e-7));
   }
   expect(-.5*at(keys,'x',3300)+c*at(keys,'y',3300),closeTo(.5,1e-8));
   final out=Platform.environment['AVS_PHYSICS_TEST_874'];
   if(out!=null)File(out).writeAsStringSync(jsonEncode({for(final e in keys.entries)e.key:e.value.map((k)=>k.toJson()).toList()}));
 });
 test('slope direction, static friction, bounce and conflict protection',(){
   final rotated=build(dir:90);
   expect(rotated.keys,['location_z','location_y']);
   expect(at(rotated,'z',3300),greaterThan(2));
   final sticky=build(friction:.8);
   expect(at(sticky,'x',3300),closeTo(at(sticky,'x',2700),1e-6));
   final bounce=build(bounce:.5);
   expect(-.5*at(bounce,'x',1500)+c*at(bounce,'y',1500),greaterThan(.54));
   expect(rigidCanMerge873({'location_z':[const SceneCurveKey851(300,2)]},rotated),isFalse);
   expect(rigidCanMerge873({'rotation_x':[const SceneCurveKey851(300,2)]},rotated),isTrue);
 });
 test('flat retains exact previous behavior and overlap is rejected',(){
   final flat=rigidMotion873(first:300,last:3300,rate:1000,position:[0,0,2],velocity:[0,0,0],
    plane:0,gravity:4,restitution:0,friction:0,collision:RigidCollision873.sphere,extent:.5);
   expect(build(slope:0).values.first.map((k)=>k.toJson()),flat.values.first.map((k)=>k.toJson()));
   expect(()=>build(at:[0,0,.4]),throwsFormatException);
   expect(()=>build(slope:90),throwsFormatException);
 });
}
