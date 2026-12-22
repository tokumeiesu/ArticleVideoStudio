import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/modeling_scene.dart';
import 'package:avs_next/mesh_editor.dart';
void main(){
 test('batch pose uses independent placement IDs and preserves other axes',(){
  final a={'id':'a','asset':'shared','path':'a.avsm','legacy':{'scene_pose_v1':{'location':[2,3,4],'rotation':[0,0,0],'scale':[1,1,1]}}};
  final b={'id':'b','asset':'shared','path':'a.avsm'};
  final cmd=scenePoseCommand('folder',8,[a,b],'location',0,5,relative:true);
  expect(cmd['expected_revision'],8);expect(cmd['edits'][0]['pose']['location'],[7,3,4]);expect(cmd['edits'][1]['pose']['location'],[5,0,0]);expect(scenePose(a)['location'],[2,3,4]);
  expect(()=>scenePoseCommand('folder',8,[a,b],'scale',0,0),throwsArgumentError);
 });
 test('one scene request with all objects and shared depth route',(){
  final spec=sceneGpuSpec([{'id':'a','path':'a.avsm'},{'id':'b','path':'b.avsm'}],['b'],9,35,-25,1)!;
  final req=jsonDecode(spec.request);expect(req['layers'],isEmpty);expect(req['scene']['objects'].length,2);expect(req['scene']['objects'][1]['selected'],true);expect(spec.width,960);expect(spec.height,540);
  expect(sceneGpuSpec([],[],9,0,0,1),isNull);
 });
 test('parent target is last selection, only siblings; clear retains IDs',(){
  final a={'id':'a','parent':'folder'},b={'id':'b','parent':'folder'},c={'id':'c','parent':'other'};
  expect(sceneParentCommand('folder',9,[a,b,c],['b','a'],clear:false),{'op':'set_scene_parent','folder':'folder','ids':['b'],'parent':'a','expected_revision':9});
  expect(sceneParentCommand('folder',9,[a,b,c],['a','c'],clear:false),isNull);
  expect(sceneParentCommand('folder',9,[a,b],['a','b'],clear:true)?['parent'],isNull);
  expect(sceneParentId({'legacy':{'scene_parent_v1':'a'}}),'a');
 });
 test('material mode is an explicit shared GPU scene request',(){
  final spec=sceneGpuSpec([{'id':'a','path':'a.avsm'}],[],9,0,0,1,material:true)!;
  expect(jsonDecode(spec.request)['scene']['material'],true);
 });
 test('saved camera request uses visible placements without selection tint',(){
  final settings=defaultSceneRender();settings['fov']=42.0;
  final root={'id':'folder','asset':null,'legacy':{'scene_render_v1':settings}};
  final snapshot={'revision':2,'project':{'nodes':[root,{'id':'a','parent':'folder','asset':'mesh'},{'id':'b','parent':'folder','asset':'mesh'}],'assets':[{'id':'mesh','kind':'model3d','path':'model.avsm','legacy':{'mesh_profile':true}}]},'selection':['a'],'preview':[{'id':'a'}]};
  final spec=cameraSceneSpec(snapshot,'folder')!;final req=jsonDecode(spec.request)['scene'];
  expect(req['objects'].length,1);expect(req['objects'][0]['selected'],false);expect(req['camera']['fov'],42.0);expect(req['material'],true);
  folderSceneRender(root)['location'][0]=9;expect(settings['location'][0],0.0);
  expect(cameraSceneSpec(snapshot,'missing'),isNull);
 });
 test('batch element selection is independent, deduplicated and bounded',(){
   expect(batchMeshElements('0,2-4 3',5),{0,2,3,4});
   expect(batchMeshElements('',3),{0,1,2});
   for(final invalid in ['-1','4-2','1-6','a','1-2-3']){expect(()=>batchMeshElements(invalid,5),throwsFormatException);}
 });
 test('view layers inherit old masks, bezier endpoint and midpoint match Core',(){
   final state=sceneViewLayers({'legacy':{'scene_hidden_collections_v1':['A']}});expect(state['layers'][0]['hidden'],['A']);expect(state['layers'][0]['render_hidden'],['A']);
   final h=[.25,.1,.75,.9];expect(sceneBezierProgress(h,0),0);expect(sceneBezierProgress(h,1),1);expect(sceneBezierProgress(h,.5),closeTo(.5,1e-8));
 });
 test('world-space group edit preserves common pivot and inverse asset transforms',(){
 final a={'id':'a','legacy':{'scene_pose_v1':{'location':[2,3,4],'rotation':[30,50,60],'scale':[1,2,3]}}};
 final b={'id':'b','legacy':{'scene_pose_v1':{'location':[-2,0,1],'rotation':[15,20,30],'scale':[2,1,1]}}};
 final doc=MeshDocument.initial().edit(rotation:[12,34,56],scale:[1,1.4,1]);
 final world=sceneVertexWorld(a,doc,doc.vertices[0]);final back=sceneVertexLocal(a,doc,world);
 for(var i=0;i<3;i++){expect(back[i],closeTo(doc.vertices[0][i],1e-8));}
 final result=sceneWorldBatchTransform([(a,doc,{0}),(b,doc,{0})],'move',1,.25);
 for(var i=0;i<2;i++){final model=i==0?a:b;final p=sceneVertexWorld(model,doc,doc.vertices[0]),q=sceneVertexWorld(model,result[i],result[i].vertices[0]);for(var j=0;j<3;j++){expect(q[j],closeTo(p[j]+(j == 1 ? 0.25 : 0),1e-8));}expect(result[i].vertices[1],doc.vertices[1]);}
 });
}
