import 'dart:convert';
import 'dart:io';
import 'package:avs_next/scene_curve_editor851.dart';
import 'package:avs_next/scene_rigid_bake872.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
 test('gravity and exact contact share normal source-clock keys and rebound',(){
   final keys=rigidDropKeys872(first:200,last:3200,rate:1000,z:2,plane:0,gravity:4,restitution:.5);
   final out=Platform.environment['AVS_PHYSICS_TEST_872'];
   if(out!=null)File(out).writeAsStringSync(jsonEncode(keys.map((k)=>k.toJson()).toList()));
   expect(rigidUpTrack872,'location_y');
   expect(keys.first.tick,200);
   expect(keys.last.tick,3200);
   expect(sampleSceneCurve851(keys,700,0),closeTo(1.5,.002));
   expect(sampleSceneCurve851(keys,1200,0),0);
   expect(sampleSceneCurve851(keys,1700,0),closeTo(.5,.002));
   expect(sampleSceneCurve851(keys,2200,0),0);
   expect(keys.every((k)=>k.value>=0),isTrue);
   expect(keys.map((k)=>k.tick).toSet().length,keys.length);
   expect(SceneCurveKey851.read(keys.last.toJson()).tick,3200);
 });
 test('resting body, bounds and existing animation collision guard',(){
   final flat=rigidDropKeys872(first:12,last:180,rate:120,z:1,plane:1,gravity:9.81,restitution:1);
   expect(flat.every((k)=>k.value==1),isTrue);
   expect(()=>rigidDropKeys872(first:12,last:180,rate:120,z:0,plane:1,gravity:9.81,restitution:1),throwsFormatException);
   expect(canBakeRigid872({'legacy':{'scene_pose_keys_v1':[{}]}}),isFalse);
   expect(canBakeRigid872({'legacy':{'scene_curves851':{'location_y':[{'tick':0,'value':3}]}}}),isFalse);
   expect(canBakeRigid872({'legacy':{'scene_curves851':{'rotation_z':[{'tick':0,'value':3}]}}}),isTrue);
 });
}
