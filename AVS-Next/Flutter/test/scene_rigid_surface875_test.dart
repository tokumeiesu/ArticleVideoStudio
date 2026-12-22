import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/modeling_scene.dart';
import 'package:avs_next/scene_curve_editor851.dart';
import 'package:avs_next/scene_rigid_motion873.dart';
import 'package:avs_next/scene_rigid_surface875.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
 const faces=[[0,1,2],[0,2,3]];
 const vertices=[[-1.0,0.0,-1.0],[1.0,0.0,-1.0],[1.0,0.0,1.0],[-1.0,0.0,1.0]];
 const placement={'legacy':{'scene_pose_v1':{'location':[0,0,0.25],'rotation':[30,0,0],'scale':[5,5,5]}}};
 final doc=MeshDocument('cube',[0,0,0],[1,1,1],[128,128,128],vertices:vertices,faces:faces);
 final display=[for(final v in vertices)sceneVertexWorld(placement,doc,v)];
 final surface=RigidPassiveSurface875(display,faces);
 Map<String,List<SceneCurveKey851>> bake(RigidPassiveSurface875 floor,
    {List<double> pos=const[0,0,2],int last=2000})=>floor.bake(first:300,last:last,rate:1000,position:pos,
     velocity:[0,0,0],gravity:4,restitution:0,friction:0,collision:RigidCollision873.sphere,extent:.5);
 test('real document and placement TRS determine passive quad slope, height and downhill',(){
  expect(surface.height,closeTo(.25,1e-12));
  expect(surface.slope,closeTo(30,1e-12));
  expect(surface.azimuth,closeTo(90,1e-12));
  final out=bake(surface);
  expect(out.keys,['location_y','location_z']);
  expect(out['location_y']!.last.value,lessThan(-1));
  final p=[0.0,out['location_y']!.last.value,out['location_z']!.last.value];
  expect(surface.signedDistance(p),closeTo(.5,1e-8));
  expect(surface.supportsPoint(p),isTrue);
  final path=Platform.environment['AVS_PHYSICS_TEST_875'];
  if(path!=null)File(path).writeAsStringSync(jsonEncode({for(final e in out.entries)e.key:e.value.map((k)=>k.toJson()).toList()}));
 });
 test('finite surface outside cannot stand in for an invisible extension',(){
  final small=RigidPassiveSurface875([for(final p in display)p.map((x)=>x*.1).toList()],faces);
  expect(()=>bake(small,last:3300),throwsFormatException);
  expect(()=>bake(surface,pos:[8,0,2]),throwsFormatException);
  expect(()=>bake(surface,last:401),throwsFormatException);
  expect(()=>RigidPassiveSurface875([for(var i=0;i<4;i++)if(i==3)
    [display[i][0],display[i][1],display[i][2]+.25] else display[i]],faces),throwsFormatException);
  expect(()=>RigidPassiveSurface875(display,[[0,1,2],[0,1,2]]),throwsFormatException);
  final reversed=RigidPassiveSurface875(display,faces.map((f)=>f.reversed.toList()).toList());
  expect(reversed.height,closeTo(surface.height,1e-9));
 });
 test('static eligibility, trim range and center-projection predicate',(){
  expect(staticPassiveModel875({}),isTrue);
  expect(staticPassiveModel875({'legacy':{'scene_curves851':{'location_y':[{}]}}}),isFalse);
  expect(staticPassiveModel875({'legacy':{'scene_parent_v1':'parent'}}),isFalse);
  expect(staticPassiveModel875({'legacy':{'scene_pose_keys_v1':[{}]}}),isFalse);
  expect(surface.supportsPoint([10,0,0]),isFalse);
  expect(surface.supportsPoint([0,0,.25+math.sqrt(.3)]),isTrue);
 });
}
