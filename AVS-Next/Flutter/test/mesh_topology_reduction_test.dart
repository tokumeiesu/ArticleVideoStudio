import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
void main(){
  final base=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[0,1,0],[1,0,0],[1,1,0],[0,1,0]],[[0,1,2],[3,4,5]]).addMaterial().assignMaterial({1},1).withUv([Offset.zero,const Offset(1,0),const Offset(0,1),Offset.zero,const Offset(1,0),const Offset(1,1)]);
  test('distance weld preserves source corner UV and materials; apply round trip',(){
    final d=base.withModifiers([const MeshModifier('weld_distance',offset:.01)]),g=d.evaluated;
    expect(g.vertices.length,4);expect(g.faces,[[0,1,2],[1,3,2]]);expect(g.faceSlots,[0,1]);expect(g.uv,base.uv);expect(d.vertices.length,6);
    expect(MeshDocument.parse(jsonDecode(jsonEncode(d.toJson()))).evaluated.toJson(),g.toJson());expect(d.applyFirstModifier().toJson(),g.toJson());
    expect(()=>base.weldDistance({1,3},.01),throwsFormatException);expect(base.weldDistance({1,2,3,5},.01).vertices.length,4);
  });
  test('conservative decimation on closed sphere and locked open boundary',(){
    final sphere=MeshDocument.initial().edit(primitive:'sphere');final d=sphere.withModifiers([const MeshModifier('decimate',offset:.6,count:2)]),g=d.evaluated;
    expect(g.faces.length,lessThan(120));expect(120-g.faces.length,2*(62-g.vertices.length));expect(sphere.vertices.length,62);
    final plane=base.withModifiers([const MeshModifier('weld_distance',offset:.01)]).evaluated;expect(plane.decimate(1,32).toJson(),plane.toJson());
  });
  test('disconnected vertex fan is rejected',(){final d=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[0,1,0],[0,0,0],[-1,0,0],[0,-1,0]],[[0,1,2],[3,4,5]]);expect(()=>d.weldDistance({0,3},.01),throwsFormatException);});
}
