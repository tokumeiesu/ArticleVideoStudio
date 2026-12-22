import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_obj.dart';
import 'package:avs_next/mesh_gltf.dart';
import 'package:avs_next/mesh_environment.dart';
void main(){
 test('old defaults, per-material optical values, geometry persistence and rejection',(){
   const old=MeshRenderSettings();expect(old.opacity,1);expect(old.ior,1.5);expect(old.transmission,0);
   final r=old.edit(pbr:true,opacity:.4,ior:1.7,transmission:.6);
   final d=MeshDocument.initial().withRender(r).addMaterial().assignMaterial({0},1);
   final copy=MeshDocument.parse(d.toJson());expect(copy.renderSettings.toJson(),r.toJson());
   final m=copy.slots.first;expect(m.opacity,.4);expect(m.ior,1.7);expect(m.transmission,.6);
   expect(m.withTexture(null).toJson(),m.toJson());expect(copy.translate({0},0,.1).slots.first.toJson(),m.toJson());
   expect(()=>MeshMaterial.parse({...m.toJson(),'ior':2.6}),throwsFormatException);
   expect(()=>MeshRenderSettings.parse({...r.toJson(),'opacity':-1}),throwsFormatException);
   expect(()=>MeshRenderSettings.parse({...r.toJson(),'transmission':double.nan}),throwsFormatException);
   expect(()=>MeshObj.encode(copy),throwsFormatException);expect(()=>MeshGltf.encode(copy),throwsFormatException);
 });
 test('HDR transmission does not change no-environment rendering',(){
   const r=MeshRenderSettings(pbr:true,ambient:1,roughness:.5);
   const n=[0.0,0.0,1.0];const rgb=[100,100,100];
   expect(r.edit(transmission:1).shade(n,1,rgb),r.shade(n,1,rgb));
   final e=MeshEnvironment.parse({'rgbe_hex':List.filled(128*64,'80402084').join()});
   expect(r.edit(transmission:1).shade(n,1,rgb,environment:e),isNot(r.shade(n,1,rgb,environment:e)));
 });
}
