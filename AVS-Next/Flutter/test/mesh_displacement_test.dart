import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_texture.dart';

void main(){
  final map=MeshTexture.parse({'width':2,'height':1,'rgb_hex':'000000ffffff'});
  test('height displacement is non-destructive; UV, palette and base survive roundtrip',(){
    final base=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[0,1,0]],[[0,1,2]]).addMaterial().assignMaterial({0},1).withUv([Offset.zero,const Offset(1,0),const Offset(0,1)]);
    final doc=base.withDisplacement(MeshDisplacement(map,strength:.4));
    expect(doc.vertices,base.vertices);expect(doc.evaluated.vertices[0][2],closeTo(-.2,1e-12));expect(doc.evaluated.vertices[1][2],closeTo(.2,1e-12));
    expect(doc.evaluated.uv,base.uv);expect(doc.evaluated.faceSlots,base.faceSlots);expect(doc.evaluated.displacement,isNull);
    expect(doc.withDisplacement(doc.displacement!.edit(enabled:false)).evaluated.vertices,base.vertices);
    expect(MeshDocument.parse(jsonDecode(jsonEncode(doc.toJson()))).evaluated.vertices,doc.evaluated.vertices);
    expect(doc.edit(rotation:[0,0,0]).displacement,isNotNull);expect(doc.withRender(const MeshRenderSettings()).displacement,isNotNull);
    expect(()=>doc.withUv(null),throwsFormatException);
  });
  test('modifier rejects invalid range and out of bounds evaluated geometry',(){
    final base=MeshDocument.initial().geometry([[0,0,4],[1,0,4],[0,1,4]],[[0,1,2]]);
    final white=MeshTexture.parse({'width':1,'height':1,'rgb_hex':'ffffff'});
    expect(()=>base.withDisplacement(MeshDisplacement(white)),throwsFormatException);
    expect(()=>MeshDisplacement.parse({'image':map.toJson(),'enabled':true,'strength':3,'midpoint':.5}),throwsFormatException);
  });
}
