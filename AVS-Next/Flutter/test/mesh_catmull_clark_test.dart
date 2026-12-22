import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  const mod=MeshModifier('catmull_clark',offset:0,count:1);
  test('logical cube, repeated levels, saved groups and non-destructive apply',(){
    final base=MeshDocument.initial().logicalTopology.freeze();
    final d=base.withModifiers([mod]),e=d.evaluated;
    expect(base.logicalFaces!.length,6);expect(e.vertices.length,26);expect(e.faces.length,48);expect(e.logicalFaces!.length,24);
    for(final x in e.vertices.first){expect(x.abs(),closeTo(5/9,1e-10));}
    expect(d.vertices.length,8);expect(d.applyFirstModifier().toJson(),e.toJson());
    expect(MeshDocument.parse(jsonDecode(jsonEncode(d.toJson()))).evaluated.toJson(),e.toJson());
    final next=d.withModifiers([mod.edit(count:2)]).evaluated;expect(next.vertices.length,98);expect(next.faces.length,192);expect(next.logicalFaces!.length,96);
    expect(base.withModifiers([mod.edit(offset:1)]).evaluated.vertices.first,base.vertices.first);
    expect(()=>MeshDocument.initial().withModifiers([mod]),throwsFormatException);
  });
  test('open quad, UV and material preservation',(){
    final base=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0]],[[0,1,2],[0,2,3]])
      .addMaterial().assignMaterial({0,1},1).withUv([Offset.zero,const Offset(1,0),const Offset(1,1),Offset.zero,const Offset(1,1),const Offset(0,1)]).logicalTopology.freeze();
    final e=base.withModifiers([mod]).evaluated;expect(e.vertices.length,9);expect(e.faces.length,8);expect(e.vertices.first,[.125,.125,0]);expect(e.uv!.length,24);expect(e.uv![2],const Offset(.5,.5));expect(e.faceSlots,List.filled(8,1));
    final broken=List<Offset>.of(base.uv!);broken[3]=const Offset(.1,0);expect(()=>base.withUv(broken).withModifiers([mod]),throwsFormatException);
    expect(()=>base.assignMaterial({0},0).withModifiers([mod]),throwsFormatException);
  });
}
