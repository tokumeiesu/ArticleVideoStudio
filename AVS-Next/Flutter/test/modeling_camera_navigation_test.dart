import 'dart:convert';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/modeling_scene.dart';

void main(){
 test('orbit, pan, dolly and ortho zoom share a nonmutating camera draft',(){
  final base=defaultSceneRender()..['location']=[0.0,0.0,8.0]..['rotation']=[0.0,0.0,0.0];
  final before=jsonEncode(base),cursor=[0.0,0.0,0.0];
  final orbit=navigateSceneCamera(base,cursor,const Offset(0,100),800);
  expect(orbit['rotation'][0],35.0);expect(orbit['location'][1],lessThan(0));
  final pan=navigateSceneCamera(base,cursor,const Offset(80,40),800,pan:true);
  expect(pan['location'][0],lessThan(0));expect(pan['location'][1],greaterThan(0));
  final zoom=navigateSceneCamera(base,cursor,Offset.zero,800,wheel:-100);
  expect(zoom['location'][2],lessThan(8));
  final ortho={...base,'perspective':false};final scaled=navigateSceneCamera(ortho,cursor,Offset.zero,800,wheel:-100);
  expect(scaled['location'],base['location']);expect(scaled['ortho_scale'],lessThan(6));
  expect(orbit['extra_lights'],base['extra_lights']);expect(jsonEncode(base),before);
  expect(navigateSceneCamera(base,cursor,Offset.zero,800),base);
  expect(cameraNavigationCommand('scene','Camera.001',42,orbit),{'op':'edit_scene_camera','folder':'scene','name':'Camera.001','action':'update','settings':orbit,'expected_revision':42});
 });
 test('camera preview override does not replace saved camera',(){
  final base=defaultSceneRender(),snapshot={'revision':2,'project':{'nodes':[{'id':'folder','asset':null,'legacy':{'scene_render_v1':base}},{'id':'a','parent':'folder','asset':'mesh'}],'assets':[{'id':'mesh','kind':'model3d','path':'model.avsm','legacy':{'mesh_profile':true}}]},'preview':[{'id':'a'}]};
  final spec=cameraSceneSpec(snapshot,'folder',cameraOverride:{...base,'fov':30.0})!;
  expect(jsonDecode(spec.request)['scene']['camera']['fov'],30.0);expect(base['fov'],60.0);
 });
}
