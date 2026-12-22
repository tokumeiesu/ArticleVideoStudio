import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_gltf.dart';
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('legacy defaults and scalar PBR validation',(){
    final old=const MeshRenderSettings();expect(MeshRenderSettings.parse(old.toJson()).pbr,isFalse);
    final r=old.edit(pbr:true,metallic:.4,occlusion:.5,roughness:.3);
    expect(MeshRenderSettings.parse(r.toJson()).toJson(),r.toJson());
    expect(()=>MeshRenderSettings.parse({...r.toJson(),'metallic':1.1}),throwsFormatException);
    expect(()=>MeshRenderSettings.parse({...r.toJson(),'occlusion':-.1}),throwsFormatException);
    expect(()=>MeshRenderSettings.parse({...r.toJson(),'pbr':1}),throwsFormatException);
    final doc=MeshDocument.initial().withRender(r).addMaterial().assignMaterial({0},1);
    expect(MeshDocument.parse(doc.toJson()).slots.first.toJson(),doc.slots.first.toJson());
    expect(doc.slots.first.metallic,.4);expect(doc.translate({0},0,.1).slots.first.occlusion,.5);
    final m=doc.slots.first;expect(m.withTexture(null).toJson(),m.toJson());
    expect(()=>MeshMaterial.parse({...m.toJson(),'metallic':double.nan}),throwsFormatException);
  });
  test('AO only dims ambient, unlit is unchanged',(){
    const rgb=[200,100,50];const n=[0.0,0.0,1.0];
    const r=MeshRenderSettings(pbr:true,ambient:1);
    expect(r.shade(n,1,rgb),rgb);expect(r.edit(occlusion:0).shade(n,1,rgb),[0,0,0]);
    expect(r.edit(unlit:true,occlusion:0).shade(n,1,rgb),rgb);
    final direct=r.edit(ambient:0,lightYaw:0,lightPitch:0);
    expect(direct.edit(occlusion:0).shade(n,1,rgb),direct.shade(n,1,rgb));
    expect(direct.edit(metallic:1).shade(n,1,rgb),isNot(direct.shade(n,1,rgb)));
  });
  test('GLB and self-contained glTF preserve metallic and roughness',() async {
    final doc=MeshDocument.initial().edit(rotation:[0,0,0]).withRender(const MeshRenderSettings(pbr:true,metallic:.72,roughness:.31));
    for(final binary in [true,false]){final out=await MeshGltf.decode(MeshGltf.encode(doc,binary:binary),binary:binary);expect(out.renderSettings.pbr,isTrue);expect(out.renderSettings.metallic,.72);expect(out.renderSettings.roughness,.31);}
    expect(()=>MeshGltf.encode(doc.withRender(doc.renderSettings.edit(occlusion:.4))),throwsFormatException);
  });
}
