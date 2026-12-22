import 'dart:convert';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/modeling_scene.dart';
import 'package:avs_next/modeling_chrome.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/scene_object_transform.dart';
void main(){
 test('camera and light edits preserve shared data and original values',(){
  final base=defaultSceneRender(),before=jsonEncode(base);
  final c=sceneAuxiliaryEdit(base,'camera','Camera.001','f',5,'move',0,2)!;
  expect(c['name'],'Camera.001');expect(c['settings']['location'][0],2);expect(c['settings']['extra_lights'],base['extra_lights']);
  expect(sceneAuxiliaryEdit(base,'light',null,'f',5,'move',0,2),isNull);
  final l=sceneAuxiliaryEdit(base,'light',null,'f',5,'rotate',2,90)!;expect(l['settings']['location'],base['location']);expect(jsonEncode(base),before);
  final lights=defaultExtraLights();lights[0]={...lights[0],'kind':'area','strength':1.0};final area={...base,'extra_lights':lights};final scale=sceneAuxiliaryEdit(area,'light:0',null,'f',5,'scale',null,2)!;expect(scale['settings']['extra_lights'][0]['size'],8);expect(lights[0]['size'],4);
 });
 test('world axis rotation composes without mutating Euler base',(){
  final r=[31.0,25.0,19.0],v=[.2,.3,.4],next=sceneWorldRotation(r,1,80),expected=modelingRotate(modelingRotate(v,r),[0,80,0]),actual=modelingRotate(v,next);
  for(var i=0;i<3;i++)expect(actual[i],closeTo(expected[i],1e-9));expect(r,[31,25,19]);
 });
 test('fixed projection and group command target existing placements',(){
  const p=SceneViewProjection([0,0,0],2,MeshView());expect(p.world([1,0,0],const Size(960,540)),const Offset(664,270));
  final c=sceneGroupTransformCommand('f',4,['a','b'],'scale',null,2,[0,0,0])!;expect(c['operation'],'scale_uniform');expect(c['ids'],['a','b']);expect(sceneGroupTransformCommand('f',4,['a'],'scale',0,0,[0,0,0]),isNull);
 });
}
