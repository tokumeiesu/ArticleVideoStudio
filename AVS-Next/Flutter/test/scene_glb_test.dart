import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/modeling_scene.dart';
import 'package:avs_next/scene_glb.dart';
void main(){
  test('multi-model GLB offsets, coordinate conversion and camera/light nodes',(){
    final doc=MeshDocument.initial();
    final bytes=SceneGlb.encode([
      ({'id':'a','name':'A'},doc),
      ({'id':'b','name':'B','legacy':{'scene_pose_v1':{'location':[1,2,3],'rotation':[0,0,90],'scale':[1,2,3]},'scene_parent_v1':'a'}},doc),
    ],defaultSceneRender());
    final h=ByteData.sublistView(bytes),n=h.getUint32(12,Endian.little);final root=jsonDecode(utf8.decode(bytes.sublist(20,20+n)));
    expect(h.getUint32(0,Endian.little),0x46546c67);expect(h.getUint32(8,Endian.little),bytes.length);expect(root['meshes'].length,2);expect(root['scenes'][0]['nodes'].length,4);
    final nodes=root['nodes'] as List;final b=nodes.firstWhere((v)=>v['name']=='B');expect(b['translation'],[1,3,-2]);expect(b['scale'],[1,3,2]);expect(b['rotation'][1],closeTo(.70710678,1e-7));expect(b['extras']['avsParentId'],'a');
    final p=root['meshes'][1]['primitives'][0];expect(p['attributes']['POSITION'],greaterThan(0));expect(p['material'],1);
    for(final v in root['bufferViews']){expect(v['byteOffset']%4,0);expect(v['byteOffset']+v['byteLength'],lessThanOrEqualTo(root['buffers'][0]['byteLength']));}
    expect(root['cameras'][0]['type'],'perspective');expect(root['extensions']['KHR_lights_punctual']['lights'][0]['type'],'directional');
  });
  test('additional directional lights survive standard GLB round trip',()async{
    final camera=defaultSceneRender();final extra=defaultExtraLights();extra[0]={'rotation':[15.0,25.0,0.0],'strength':1.5,'color':[0.5,0.25,1.0]};camera['extra_lights']=extra;
    final bytes=SceneGlb.encode([({'id':'a','name':'A'},MeshDocument.initial())],camera);
    final imported=await SceneGlb.decodeScene(bytes);final restored=(imported['settings']['extra_lights'] as List).first as Map;
    expect(restored['strength'],1.5);expect(restored['color'],[0.5,0.25,1.0]);
  });
  test('static morph target accessors are remapped in a merged scene',(){
    final d=MeshDocument.initial().edit(rotation:[0,0,0]);
    final target=MeshShapeKey852('Lift',.25,false,[for(var i=0;i<d.vertices.length;i++)[i==0 ? .25 : 0.0,0.0,0.0]]);
    final bytes=SceneGlb.encode([({'id':'a'},d),({'id':'b'},d.withShapes852([target]))],defaultSceneRender());
    final hdr=ByteData.sublistView(bytes),n=hdr.getUint32(12,Endian.little);
    final root=jsonDecode(utf8.decode(bytes.sublist(20,20+n)));
    final m=root['meshes'][1],attrs=m['primitives'][0];
    final id=attrs['targets'][0]['POSITION'] as int;
    final buffer=root['bufferViews'][root['accessors'][id]['bufferView']];
    expect(id,greaterThan(attrs['attributes']['POSITION']));
    expect(m['weights'],[.25]);
    expect(m['extras']['targetNames'],['Lift']);
    expect(hdr.getFloat32(28+n+(buffer['byteOffset'] as int),Endian.little),.25);
  });
  test('empty scene is rejected',()=>expect(()=>SceneGlb.encode([],defaultSceneRender()),throwsFormatException));
  test('native scene snapshot restores separate documents and parent IDs',(){
    final doc=MeshDocument.initial();final bytes=SceneGlb.encode([({'id':'a','name':'A'},doc),({'id':'b','name':'B','legacy':{'scene_parent_v1':'a','scene_collections_v1':['A','B']}},doc)],defaultSceneRender(),preserveAvs:true);
    final result=SceneGlb.decodeAvsSnapshot(bytes);expect(result['models'].length,2);expect(result['models'][1]['parent'],'a');expect(result['models'][1]['collections'],['A','B']);expect(result['models'][0]['document'],doc.toJson());
    expect(()=>SceneGlb.decodeAvsSnapshot(SceneGlb.encode([({'id':'a'},doc)],defaultSceneRender())),throwsFormatException);
  });
  test('standard scene import reconstructs independent meshes and size',() async {
    final doc=MeshDocument.initial().edit(rotation:[0,0,0]);
    final bytes=SceneGlb.encode([
      ({'id':'a','name':'A'},doc),
      ({'id':'b','name':'B','legacy':{'scene_pose_v1':{'location':[4,2,3],'rotation':[0,0,0],'scale':[2,2,2]},'scene_parent_v1':'a'}},doc),
    ],defaultSceneRender());
    final result=await SceneGlb.decodeScene(bytes);final models=result['models'] as List;
    expect(models.length,2);expect(models[0]['name'],'A');expect(models[1]['name'],'B');
    expect(models[1]['parent'],'a');expect(models[1]['pose']['location'],[4,2,3]);
    expect(models[1]['pose']['scale'][0],closeTo(2*(models[0]['pose']['scale'][0] as num),1e-5));
    expect(result['settings']['location'],[0,-6,3]);expect(result['settings']['fov'],closeTo(60,1e-6));
  });
 test('AVS snapshot retains base pose, clock and animation keys independently of displayed pose',(){
   final doc=MeshDocument.initial(),pose={'location':[1,0,0],'rotation':[0,0,0],'scale':[1,1,1]},key={'tick':40,'pose':pose,'ease':'linear','bezier':[.25,.1,.75,.9]};
   final bytes=SceneGlb.encode([({'id':'a','name':'A','source_in':20,'avs_tick_rate':1000,'avs_snapshot_pose':pose,'legacy':{'scene_pose_keys_v1':[key]}},doc)],defaultSceneRender(),preserveAvs:true);
   final m=SceneGlb.decodeAvsSnapshot(bytes)['models'][0];expect(m['pose'],pose);expect(m['pose_keys'],[key]);expect(m['source_in'],20);expect(m['tick_rate'],1000);
 });
 test('legacy area and point lights plus additional camera round trip',()async{
 final camera=defaultSceneRender(),extra=defaultExtraLights();extra[0]={...extra[0],'kind':'area','location':[2.0,3.0,4.0],'size':2.0,'power':700.0,'strength':1.0,'color':[1.0,0.0,0.0]};extra[1]={...extra[1],'kind':'point','location':[1.0,0.0,2.0],'power':150.0,'strength':1.0};camera['extra_lights']=extra;
 final bytes=SceneGlb.encode([({'id':'a','name':'A'},MeshDocument.initial())],camera,cameraPresets:[{'name':'Camera B','settings':{...camera,'location':[3.0,-4.0,2.0]}}]);
 final imported=await SceneGlb.decodeScene(bytes);final lights=imported['settings']['extra_lights'] as List;expect(lights[0]['kind'],'area');expect(lights[0]['power'],700.0);expect(lights[0]['size'],2.0);expect(lights[1]['kind'],'point');expect(lights[1]['power'],150.0);expect(imported['camera_presets'].length,1);expect(imported['camera_presets'][0]['settings']['location'],[3.0,-4.0,2.0]);
 });
}
