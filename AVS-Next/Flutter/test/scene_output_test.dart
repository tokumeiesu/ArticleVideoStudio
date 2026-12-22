import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/modeling_scene.dart';
void main(){
 test('legacy output, percentage and preview resolution',(){
  expect(SceneOutputSettings.fromNode(null).dimensions(),(960,540));
  const settings=SceneOutputSettings(1920,1080,100);
  expect(settings.dimensions(),(1920,1080));expect(settings.dimensions(preview:true),(960,540));
  expect(const SceneOutputSettings(1080,1080,50).dimensions(),(540,540));
  expect(const SceneOutputSettings(1080,1920,100).dimensions(preview:true),(540,960));
  expect(SceneOutputSettings.fromNode({'legacy':{'scene_output_v1':{'width':1921,'height':1080,'percentage':100}}}).dimensions(),(960,540));
 });
 test('F12 and camera preview select actual GPU output pixels; orbit unchanged',(){
  final root={'id':'folder','asset':null,'legacy':{'scene_output_v1':const SceneOutputSettings(1080,1920,100).toJson()}};
  final snapshot={'revision':2,'project':{'nodes':[root,{'id':'a','parent':'folder','asset':'mesh'}],'assets':[{'id':'mesh','kind':'model3d','path':'a.avsm','legacy':{'mesh_profile':true}}]},'preview':[{'id':'a'}],'scene_render_preview':[{'id':'a'}]};
  final preview=cameraSceneSpec(snapshot,'folder')!,render=cameraSceneSpec(snapshot,'folder',render:true)!;
  expect((preview.width,preview.height),(540,960));expect((render.width,render.height),(1080,1920));
  final req=jsonDecode(render.request);expect(req['width'],1080);expect(req['height'],1920);expect(req['scene']['objects'].length,1);
  expect(sceneGpuSpec([{'id':'a','path':'a.avsm'}],[],2,0,0,1)!.width,960);
 });
}
