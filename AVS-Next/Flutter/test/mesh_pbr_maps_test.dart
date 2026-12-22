import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/mesh_gltf.dart';
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  MeshTexture pixel(String hex)=>MeshTexture.parse({'width':1,'height':1,'rgb_hex':hex});
  test('ORM channel replacement preserves other channels',(){
    var map=MeshTexture.packOrmChannel(null,pixel('404040'),0);
    expect(map.rgbHex,'40ffff');
    map=MeshTexture.packOrmChannel(map,pixel('808080'),1);
    expect(map.rgbHex,'4080ff');
    expect(MeshTexture.packOrmChannel(map,pixel('000000'),2).rgbHex,'408000');
    expect(()=>MeshTexture.packOrmChannel(map,pixel('ffffff'),3),throwsFormatException);
  });
  test('independent data maps, inheritance, UV, roundtrip and slot removal',() async {
    final g=pixel('8080ff'),o=pixel('ff8080'),orm=pixel('0080ff');
    final doc=MeshDocument.initial().addMaterial().addMaterial().assignMaterial({0},1).assignMaterial({1},2)
      .withNormalMap(g,strength:.8).withNormalMap(o,slot:1,strength:1.5).withOrmMap(orm,slot:1).withOrmMap(orm);
    expect(doc.normalAt(0)!.rgbHex,o.rgbHex);expect(doc.normalStrengthAt(0),1.5);
    expect(doc.normalAt(1)!.rgbHex,g.rgbHex);expect(doc.normalStrengthAt(1),.8);
    expect(doc.ormAt(1),isNull);expect(doc.ormAt(2)!.rgbHex,orm.rgbHex);
    expect(doc.slots.first.pbr,isTrue);expect(doc.renderSettings.pbr,isTrue);
    expect(doc.texturePixels,4);expect(doc.uv,isNotNull);
    expect(MeshDocument.parse(doc.toJson()).toJson(),doc.toJson());
    expect(doc.edit(rotation:[0,0,0]).ormMap!.rgbHex,orm.rgbHex);
    expect(doc.translate({0},0,.1).slots.first.ormMap!.rgbHex,orm.rgbHex);
    expect(doc.subdivideFaces({0}).slots.first.ormMap!.rgbHex,orm.rgbHex);
    expect(doc.removeMaterial(1).slots.first.ormMap,isNull);
    expect(doc.withNormalMap(null,slot:1).normalAt(0)!.rgbHex,g.rgbHex);
    expect(()=>doc.withUv(null),throwsFormatException);
    // Export groups by first-used material: face 0 (slot 1), face 1 (slot 2), then default.
    // Compare effective maps, not internal slot numbers which can be reassigned on import.
    for(final binary in [true,false]){
      final r=await MeshGltf.decode(MeshGltf.encode(doc,binary:binary),binary:binary);
      expect(r.faces.length,doc.faces.length);
      for(var i=0;i<r.faces.length;i++){
        expect(r.normalAt(i)!.rgbHex,doc.normalAt(i)!.rgbHex);
        expect(r.normalStrengthAt(i),doc.normalStrengthAt(i));
        expect(r.ormAt(i)?.rgbHex,doc.ormAt(i)?.rgbHex);
      }
    }
    expect(()=>MeshMaterial.parse({...doc.slots.first.toJson(),'normal_strength':3}),throwsFormatException);
  });
}
