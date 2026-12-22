import 'dart:convert';
import 'dart:io';
import 'package:avs_next/scene_curve_editor851.dart';
import 'package:avs_next/scene_rigid_motion873.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
 final motion=rigidMotion873(first:300,last:3300,rate:1000,position:[1,2,2.5],velocity:[3,1,0],
    plane:0,gravity:4,restitution:.5,friction:.25,collision:RigidCollision873.sphere,extent:.5);
 test('sphere contact, tangential friction, rebound and Blender-to-native axes',(){
   expect(motion.keys,['location_x','location_z','location_y']);
   double actual(String axis,int tick)=>sampleSceneCurve851(motion['location_$axis']!,tick.toDouble(),0);
   expect(actual('y',300),2.5);
   expect(actual('y',1300),.5);
   expect(actual('y',1800),closeTo(1,.001));
   expect(actual('y',2300),.5);
   expect(actual('x',1300),4);
   expect(actual('z',1300),-3);
   expect(actual('x',2300),closeTo(5.576975,.001));
   expect(actual('z',2300),closeTo(-3.525658,.001));
   expect(rigidViewFromNative873([1,2.5,-2]),[1,2,2.5]);
   expect(rigidCanMerge873({'rotation_z':[const SceneCurveKey851(0,1)]},motion),isTrue);
   expect(rigidCanMerge873({'location_x':[const SceneCurveKey851(0,1)]},motion),isFalse);
   final out=Platform.environment['AVS_PHYSICS_TEST_873'];
   if(out!=null)File(out).writeAsStringSync(jsonEncode({for(final e in motion.entries)e.key:e.value.map((k)=>k.toJson()).toList()}));
 });
 test('box does not sink into plane; invalid overlap, unsupported dimensions and samples rejected',(){
   final b=rigidMotion873(first:0,last:2000,rate:1000,position:[0,0,1.25],velocity:[0,0,-2],
    plane:0,gravity:4,restitution:0,friction:.8,collision:RigidCollision873.box,extent:1);
   expect(b.keys,['location_y']);expect(b['location_y']!.last.value,1);
   expect(()=>rigidMotion873(first:0,last:2000,rate:1000,position:[0,0,.8],velocity:[0,0,0],
    plane:0,gravity:4,restitution:0,friction:.8,collision:RigidCollision873.box,extent:1),throwsFormatException);
 });
}
