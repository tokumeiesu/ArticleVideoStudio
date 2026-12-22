import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/mesh_obj.dart';
import 'package:avs_next/mesh_gltf.dart';

void main(){
  const raw={'width':2,'height':2,'rgb_hex':'ff000000ff000000ffffffff'};
  test('texture validation and sampling',(){
    final t=MeshTexture.parse(raw);
    expect(t.sample(const Offset(.25,.75)),[255,0,0]);
    expect(t.sample(const Offset(.75,.75)),[0,255,0]);
    expect(t.sample(const Offset(.25,.25)),[0,0,255]);
    expect(t.sample(const Offset(100,-100)),[255,255,255]);
    expect(t.toJson(),raw);
    for(final bad in [{...raw,'width':1025},{...raw,'height':0},{...raw,'rgb_hex':'00'},{...raw,'rgb_hex':'FF000000ff000000ffffffff'},{...raw,'path':'other.png'}]){
      expect(()=>MeshTexture.parse(bad),throwsFormatException);
    }
  });
  test('texture + UV transaction, geometry and roundtrip',(){
    final old=MeshDocument.initial();final t=MeshTexture.parse(raw);final d=old.withTexture(t);
    expect(old.texture,isNull);expect(d.uv!.length,36);
    expect(MeshDocument.parse(d.toJson()).toJson(),d.toJson());
    expect(d.edit(rotation:[0,0,0]).texture!.same(t),isTrue);
    expect(d.withRender(const MeshRenderSettings(unlit:true)).texture!.same(t),isTrue);
    expect(d.addMaterial().assignMaterial({0},1).texture!.same(t),isTrue);
    expect(d.subdivideFaces({0}).texture!.same(t),isTrue);
    expect(d.subdivideFaces({0}).uv!.length,42);
    expect(()=>d.withUv(null),throwsFormatException);
    expect(()=>MeshObj.encode(d),throwsFormatException);
    expect(MeshGltf.encode(d),isNotEmpty);
    expect(d.withTexture(null).uv,d.uv);
    expect(d.withTexture(null).withUv(null).uv,isNull);
    expect(d.edit(primitive:'sphere').texture,isNull);
    expect(()=>MeshDocument.parse({...old.toJson(),'texture':raw}),throwsFormatException);
  });
  test('material override, inherited map, remap and export guard',(){
    final red=MeshTexture.parse({'width':1,'height':1,'rgb_hex':'ff0000'}),green=MeshTexture.parse({'width':1,'height':1,'rgb_hex':'00ff00'});
    final d=MeshDocument.initial().addMaterial().addMaterial().withTexture(red).withTexture(green,slot:2).assignMaterial({0},2).assignMaterial({1},1);
    expect(d.textureSlotAt(0),2);expect(d.textureSlotAt(1),0);expect(d.texturePixels,2);
    expect(MeshDocument.parse(d.toJson()).toJson(),d.toJson());
    final remap=d.removeMaterial(1);expect(remap.textureSlotAt(0),1);expect(remap.ownTexture(1)!.same(green),isTrue);
    expect(d.subdivideFaces({0}).textureSlotAt(12),2);
    final only=d.withTexture(null);expect(only.hasTextures,isTrue);expect(()=>only.withUv(null),throwsFormatException);expect(()=>MeshObj.encode(only),throwsFormatException);expect(MeshGltf.encode(only),isNotEmpty);
    final bare=MeshDocument.initial().addMaterial().withTexture(green,slot:1);expect(bare.uv!.length,36);expect(bare.withTexture(null,slot:1).hasTextures,isFalse);
    final big=MeshTexture.parse({'width':1024,'height':1024,'rgb_hex':List.filled(1024*1024,'ffffff').join()});
    final full=d.withTexture(big).withTexture(big,slot:2);expect(full.texturePixels,2*1024*1024);expect(()=>full.withTexture(red,slot:1),throwsFormatException);
  });
  test('bounded opaque brush interpolates and leaves source unchanged',(){
    final base=MeshTexture.blank();final next=base.paintStroke([const Offset(.1,.5),const Offset(.9,.5)],5,Colors.red);
    expect(base.sample(const Offset(.5,.5)),[255,255,255]);expect(next.sample(const Offset(.5,.5)),[244,67,54]);expect(next.sample(const Offset(.5,.9)),[255,255,255]);
    final erase=next.paintStroke([const Offset(.5,.5)],9,Colors.white);expect(erase.sample(const Offset(.5,.5)),[255,255,255]);
    expect(()=>base.paintStroke([Offset.zero],129,Colors.red),throwsFormatException);
  });
}
