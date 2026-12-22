import 'package:avs_next/scene_key_track846.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const pose={'location':[0,0,0],'rotation':[0,0,0],'scale':[1,1,1]};
Map<String,dynamic> project({bool repeat=false})=>{
 'assets':[{'id':'a','kind':'model3d','legacy':{'mesh_profile':true}}],
 'lanes':[{'id':'l','loop_enabled':repeat}],
 'nodes':[
  {'id':'f','start':110,'duration':440},
  {'id':'m','asset':'a','lane':'l','parent':'f','start':100,'source_in':20,'duration':100,
    'legacy':{'scene_pose_keys_v1':[{'tick':20},{'tick':60},{'tick':90},{'tick':220}]}},
 ]};
void main(){
 test('source-in, parent clipping, repeat phase and bounded visible diamonds',(){
  final a=sceneKeyTrack846(project(),'m')!;
  expect(a.sourceAt(109),isNull);expect(a.sourceAt(140),60);expect(a.hasKey(140),isTrue);
  expect(a.visible(100,250,150),[140,170]);expect(a.neighbor(141,false,250),140);
  expect(a.neighbor(171,true,250),isNull);
  final r=sceneKeyTrack846(project(repeat:true),'m')!;
  expect(r.visible(100,550,1200),[140,170,200,240,270,300,340,370,400,440,470,500,540]);
  expect(r.sourceAt(340),60);expect(r.neighbor(340,true,550),370);expect(r.neighbor(340,false,550),300);
  expect(r.neighbor(549,true,550),isNull);expect(r.sourceAt(550),isNull);
  expect(r.visible(0,3600000000,400).length,lessThanOrEqualTo(26));
  expect(sceneKeyTrack846(project(),'f'),isNull);
 });
 test('insertion/deletion reuse actual command with revision/tick, active clip and exact key guards',(){
  final t=sceneKeyTrack846(project(),'m')!;
  final state=<String,dynamic>{'revision':4,'tick':140,'selection':['m'],'preview':[{'id':'m'}]};
  expect(sceneKeyCommand846(state,t,pose,remove:false),
    {'op':'set_scene_pose_key','id':'m','pose':pose,'expected_revision':4,'expected_tick':140});
  expect(sceneKeyCommand846(state,t,pose,remove:true)!['pose'],isNull);
  expect(sceneKeyCommand846({...state,'tick':141},t,pose,remove:true),isNull);
  expect(sceneKeyCommand846({...state,'tick':200},t,pose,remove:false),isNull);
  expect(sceneKeyCommand846({...state,'selection':['m','n']},t,pose,remove:false),isNull);
 });
 testWidgets('shared row buttons, keyboard and diamonds all use the same editable scene/key',(w)async{
  final t=sceneKeyTrack846(project(),'m')!,times=<int>[],ops=<String>[];
  await w.pumpWidget(MaterialApp(home:Scaffold(body:Column(children:[TimelineSceneKeyFocus846(
    active:true,onAction:ops.add,child:TimelineSceneKeys846(track:t,tick:140,rate:1000,origin:100,span:150,
    total:250,canAdd:true,canRemove:true,onSeek:times.add,onAction:ops.add)),
    const TextField(key:ValueKey('do-not-add'))]))));
  await w.pump();
  await w.tap(find.byKey(const ValueKey('scene-key-next-846')));expect(times,[170]);
  await w.tap(find.byKey(const ValueKey(('scene846',140))));expect(times,[170,140]);
  await w.sendKeyEvent(LogicalKeyboardKey.keyI);
  await w.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
  await w.sendKeyEvent(LogicalKeyboardKey.keyI);
  await w.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  expect(ops,['add','remove']);
  await w.tap(find.byKey(const ValueKey('scene-key-add-846')));expect(ops,['add','remove','add']);
  await w.tap(find.byKey(const ValueKey('do-not-add')));
  await w.sendKeyEvent(LogicalKeyboardKey.keyI);
  expect(ops,['add','remove','add']);
  expect(w.takeException(),isNull);
 });
}

