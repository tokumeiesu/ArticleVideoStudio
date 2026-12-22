import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
void main(){
 test('directional shadow persistence and direct-light-only attenuation',(){
  const legacy=MeshRenderSettings();expect(MeshRenderSettings.parse(legacy.toJson()).shadowStrength,0);
  final r=legacy.edit(lightYaw:45,lightPitch:0,shadowStrength:1,shadowBias:.08);
  expect(MeshRenderSettings.parse(r.toJson()).toJson(),r.toJson());
  expect(()=>MeshRenderSettings.parse({...r.toJson(),'shadowStrength':1.1}),throwsFormatException);
  expect(()=>MeshRenderSettings.parse({...r.toJson(),'shadowBias':0}),throwsFormatException);
  const n=[0.0,0.0,1.0],rgb=[200,100,50];
  expect(r.shade(n,1,rgb,visibility:0),[50,25,13]);
  expect(r.edit(unlit:true).shade(n,1,rgb,visibility:0),rgb);
  expect(r.edit(emission:.2).shade(n,1,rgb,visibility:0),[90,45,23]);
  final pbr=r.edit(pbr:true,ambient:1);expect(pbr.shade(n,1,rgb,visibility:0),pbr.shade(n,1,rgb));
 });
 test('preview map covers a receiver behind an offset caster',(){
  final r=const MeshRenderSettings().edit(lightYaw:45,lightPitch:0,shadowStrength:1);
  final d=MeshDocument.initial().withRender(r).geometry([[-2,-2,0],[2,-2,0],[0,2,0],[.4,-.6,1],[1.6,-.6,1],[1,.6,1]],[[0,1,2],[3,4,5]]);
  final map=MeshShadowPreview.build(d,d.vertices,r);
  expect(map.visibility([0,0,0],r),0);expect(map.visibility([-1,0,0],r),1);expect(map.visibility([1,0,1],r),1);
 });
}
