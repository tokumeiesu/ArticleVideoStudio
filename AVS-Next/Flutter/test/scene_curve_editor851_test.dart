import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/scene_curve_editor851.dart';
import 'package:avs_next/scene_glb.dart';
import 'package:avs_next/modeling_scene.dart';
import 'package:avs_next/scene_key_track846.dart';

final scene851=<String,dynamic>{
 'id':'x','asset':'m','name':'Cube','start':100,'duration':3000,'source_in':0,'lane':'l','parent':null,
 'legacy':{'scene_pose_v1':{'location':[0,0,0],'rotation':[0,0,0],'scale':[1,1,1]},'scene_pose_keys_v1':[
  {'tick':0,'pose':{'location':[0,0,0],'rotation':[0,0,0],'scale':[1,1,1]},'ease':'linear'},
  {'tick':2000,'pose':{'location':[6,4,2],'rotation':[0,0,90],'scale':[1,1,1]},'ease':'linear'},
 ]}};
void main(){
 test('native channels preview linear, step and bezier with legacy unchanged',(){
   final y=defaultSceneCurve851(scene851,1);
   expect(sampleSceneCurve851(y,1000,0),2);
   final x=defaultSceneCurve851(scene851,0);
   expect(sampleSceneCurve851([x[0].changeMode('step'),x[1]],1000,0),0);
   final b=SceneCurveKey851(0,0,bezier:[.3,0,.7,0]);
   expect(sampleSceneCurve851([b,x[1]],1000,0),closeTo(.75,1e-5));
   expect((scene851['legacy']['scene_pose_keys_v1'][0]['ease']), 'linear');
 });
 test('new independent key is a shared timeline marker and survives native AVS GLB',(){
   final n=Map<String,dynamic>.from(jsonDecode(jsonEncode(scene851)) as Map);
   n['legacy']['scene_curves851']={'scale_y':[const SceneCurveKey851(900,1.8).toJson()]};
   final project={'nodes':[n],'assets':[{'id':'m','kind':'model3d','legacy':{'mesh_profile':true}}],'lanes':[]};
   expect(sceneKeyTrack846(project,'x')!.sourceKeys,[0,900,2000]);
   final file=SceneGlb.encode([(n,MeshDocument.initial().edit(primitive:'cube'))],defaultSceneRender(),preserveAvs:true);
   final model=(SceneGlb.decodeAvsSnapshot(file)['models'] as List).single as Map;
   expect(model['pose_curves851']['scale_y'][0]['value'],1.8);
 });
 testWidgets('channel select, I insert, and committed curve use common playhead',(t)async{
   final seeks=<int>[];Map<String,List<SceneCurveKey851>>? save;
   await t.binding.setSurfaceSize(const Size(1120,740));addTearDown(()=>t.binding.setSurfaceSize(null));
   await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
     save=await showDialog<Map<String,List<SceneCurveKey851>>>(context:context,builder:(_)=>SceneCurveGraphEditor851(
       node:scene851,base:scene851['legacy']['scene_pose_v1'],rate:1000,sourceStart:0,duration:3000,initial:1000,onSeek:seeks.add));
   },child:const Text('OPEN')))));
   await t.tap(find.text('OPEN'));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('scene-curve-location_y')));await t.pumpAndSettle();
   await t.sendKeyEvent(LogicalKeyboardKey.keyI);await t.pumpAndSettle();
   await t.tap(find.text('カーブを確定'));await t.pumpAndSettle();
   expect(save!.keys,['location_y']);expect(save!['location_y']!.map((k)=>k.tick),[0,1000,2000]);
   expect(save!['location_y']![1].value,2);
 });
}
