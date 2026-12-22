import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/mesh_obj.dart';
import 'package:avs_next/mesh_gltf.dart';
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  final map=MeshTexture.parse({'width':1,'height':1,'rgb_hex':'ff8080'});
  test('normal map lifecycle, OBJ guard and GLB/glTF roundtrip',() async {
    final old=MeshDocument.initial();final d=old.withNormalMap(map,strength:1.5);
    expect(d.uv!.length,36);expect(d.texturePixels,1);expect(d.normalStrength,1.5);
    expect(MeshDocument.parse(d.toJson()).toJson(),d.toJson());
    expect(d.edit(rotation:[0,0,0]).normalMap!.same(map),isTrue);
    expect(d.withRender(const MeshRenderSettings()).normalStrength,1.5);
    expect(d.subdivideFaces({0}).normalMap!.same(map),isTrue);
    expect(d.flipNormals({0}).normalStrength,1.5);
    expect(d.edit(primitive:'sphere').normalMap,isNull);
    expect(()=>d.withUv(null),throwsFormatException);
    expect(()=>d.withNormalMap(map,strength:2.01),throwsFormatException);
    expect(()=>MeshDocument.parse({...old.toJson(),'normal_map':map.toJson()}),throwsFormatException);
    expect(()=>MeshObj.encode(d),throwsFormatException);
    for(final binary in [true,false]){
      final exported=await MeshGltf.decode(MeshGltf.encode(d,binary:binary),binary:binary);
      expect(exported.faces.length,d.faces.length);
      for(var i=0;i<exported.faces.length;i++){expect(exported.normalAt(i)!.rgbHex,map.rgbHex);expect(exported.normalStrengthAt(i),1.5);}
    }
    expect(d.withNormalMap(null).withUv(null).normalStrength,1);
  });
  test('height conversion and mirrored tangent direction',(){
    final flat=MeshTexture.parse({'width':1,'height':1,'rgb_hex':'aaaaaa'}).toNormalMap();
    expect(flat.rgbHex,'8080ff');
    final ramp=MeshTexture.parse({'width':2,'height':1,'rgb_hex':'000000ffffff'}).toNormalMap();
    expect(ramp.sample(const Offset(.25,.5))[0],lessThan(128));
    expect(ramp.sample(const Offset(.25,.5))[1],128);
    const n=[0.0,0.0,1.0],e1=[1.0,0.0,0.0],e2=[0.0,1.0,0.0];
    const uv=[Offset.zero,Offset(1,0),Offset(0,1)],mirror=[Offset.zero,Offset(-1,0),Offset(0,1)];
    expect(MeshPainter.mappedNormal(n,n,e1,e2,uv,[255,128,128],1),[1,0,0]);
    expect(MeshPainter.mappedNormal(n,n,e1,e2,mirror,[255,128,128],1),[-1,0,0]);
  });
}
