import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_texture.dart';

void main(){
  final base=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[0,1,0]],[[0,1,2]]).addMaterial().assignMaterial({0},1).withUv([Offset.zero,const Offset(1,0),const Offset(0,1)]);
  const mirror=MeshModifier('mirror',offset:0),sub=MeshModifier('subdivide'),array=MeshModifier('array',offset:2);
  test('mirror preserves winding, plane vertices and UV order',(){
    final result=base.withModifiers([mirror]).evaluated;
    expect(result.vertices.length,4);expect(result.faces,[[0,1,2],[0,2,3]]);
    expect(result.uv!.sublist(3),[Offset.zero,const Offset(0,1),const Offset(1,0)]);
    expect(result.faceSlots,[1,1]);expect(MeshDocument.normal(result.vertices,result.faces[1])[2],greaterThan(0));
  });
  test('subdivision welds shared edges but preserves face corners',(){
    final d=base.withModifiers([mirror,sub]);final result=d.evaluated;
    expect(result.vertices.length,9);expect(result.faces.length,8);expect(result.uv!.length,24);expect(result.faceSlots,List.filled(8,1));
    expect(result.uv![1],const Offset(.5,0));expect(d.vertices.length,3);
    final restored=MeshDocument.parse(jsonDecode(jsonEncode(d.toJson())));expect(restored.evaluated.toJson(),result.toJson());
    final applied=d.applyFirstModifier();expect(applied.modifiers.length,1);expect(applied.evaluated.toJson(),result.toJson());
    expect(d.withModifiers([mirror.edit(enabled:false),sub]).evaluated.faces.length,4);
    expect(d.edit(rotation:[0,0,0]).modifiers.length,2);
    expect(d.withRender(const MeshRenderSettings()).modifiers.length,2);
  });
  test('array and ordered evaluation, bounded rejection',(){
    expect(base.withModifiers([array]).evaluated.vertices[4],[3,0,0]);
    final a=base.withModifiers([mirror,array]).evaluated,b=base.withModifiers([array,mirror]).evaluated;
    expect(a.vertices,isNot(b.vertices));
    expect(()=>base.withModifiers([array.edit(offset:8)]),throwsFormatException);
    expect(()=>base.withModifiers(List.filled(9,sub)),throwsFormatException);
    expect(()=>base.withModifiers(List.filled(7,sub)),throwsFormatException);
  });
  test('legacy displacement remains the prefix and applies independently',(){
    final white=MeshTexture.parse({'width':1,'height':1,'rgb_hex':'ffffff'});
    final d=base.withDisplacement(MeshDisplacement(white)).withModifiers([mirror,sub]);
    final next=d.applyDisplacement();expect(next.displacement,isNull);expect(next.modifiers.length,2);expect(next.evaluated.toJson(),d.evaluated.toJson());
  });
  test('Loop triangle boundary and face-corner UV preservation',(){
    final d=base.withModifiers([const MeshModifier('loop')]),e=d.evaluated;
    expect(e.vertices.length,6);expect(e.faces.length,4);expect(e.vertices[0],[.125,.125,0]);
    expect(e.vertices[3],[.5,0,0]);expect(e.faceSlots,List.filled(4,1));expect(e.uv![1],const Offset(.5,0));
    expect(d.vertices,base.vertices);expect(d.applyFirstModifier().toJson(),e.toJson());
  });
  test('smooth pins boundary and relaxes interior',(){
    final d=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0],[.5,.5,1]],[[0,1,4],[1,2,4],[2,3,4],[3,0,4]]);
    final e=d.withModifiers([const MeshModifier('smooth',offset:.5,count:2)]).evaluated;
    expect(e.vertices.take(4),d.vertices.take(4));expect(e.vertices[4],[.5,.5,.25]);expect(e.faces,d.faces);
  });
  test('box bevel is closed, outward and non-destructive',(){
    final box=MeshDocument.initial().addMaterial().assignMaterial(Set<int>.from(List.generate(12,(i)=>i)),1);
    final mod=const MeshModifier('bevel_box',offset:.1,count:1);final d=box.withModifiers([mod]),e=d.evaluated;
    expect(e.vertices.length,24);expect(e.faces.length,44);expect(e.faceSlots,List.filled(44,1));expect(d.vertices.length,8);
    final edges=<(int,int),List<int>>{};for(final f in e.faces){expect(MeshDocument.dot(MeshDocument.normal(e.vertices,f),e.vertices[f[0]]),greaterThan(0));for(var j=0;j<3;j++){final a=f[j],b=f[(j+1)%3];edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add(a<b?1:-1);}}
    expect(edges.values.every((x)=>x.length==2&&x[0]+x[1]==0),isTrue);
    expect(MeshDocument.parse(jsonDecode(jsonEncode(d.toJson()))).evaluated.toJson(),e.toJson());expect(d.applyFirstModifier().toJson(),e.toJson());
    expect(()=>box.withModifiers([mod.edit(offset:1)]),throwsFormatException);
    expect(box.withUv(List.filled(36,Offset.zero)).withModifiers([mod]).evaluated.uv!.length,132);
    expect(()=>MeshDocument.initial().edit(primitive:'sphere').withModifiers([mod]),throwsFormatException);
    expect(()=>box.assignMaterial({0},0).withModifiers([mod]),throwsFormatException);
  });
  test('rounded box bevel segments, topology and persistence',(){
    final box=MeshDocument.initial().withUv(List.filled(36,Offset.zero));
    for(var n=1;n<=8;n++){final d=box.withModifiers([MeshModifier('bevel_round_box',offset:.25,count:n)]),e=d.evaluated;
      expect(e.vertices.length,4*(n+1)*(n+2));expect(e.faces.length,8*n*n+24*n+12);expect(e.uv!.length,e.faces.length*3);
      final edges=<(int,int),List<int>>{};for(final f in e.faces){expect(MeshDocument.dot(MeshDocument.normal(e.vertices,f),e.vertices[f[0]]),greaterThan(0));for(var j=0;j<3;j++){final a=f[j],b=f[(j+1)%3];edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add(a<b?1:-1);}}
      expect(edges.values.every((x)=>x.length==2&&x[0]+x[1]==0),isTrue);expect(d.vertices.length,8);expect(MeshDocument.parse(jsonDecode(jsonEncode(d.toJson()))).evaluated.toJson(),e.toJson());
    }
    expect(box.withModifiers([const MeshModifier('bevel_box',offset:.25,count:8)]).evaluated.faces.length,44);
  });
  test('box bevel preserves planar side material and affine UV',(){
    var d=MeshDocument.initial();for(var i=0;i<5;i++){d=d.addMaterial();}
    int side(List<int> f){final a=List.generate(3,(i)=>i).firstWhere((a)=>f.every((i)=>d.vertices[i][a]==d.vertices[f.first][a]));return 2*a+(d.vertices[f.first][a]>0?1:0);}
    for(var i=0;i<6;i++){d=d.assignMaterial({for(var j=0;j<d.faces.length;j++)if(side(d.faces[j])==i)j},i);}
    d=d.withUv([for(final f in d.faces)for(final i in f)Offset((d.vertices[i][(side(f)~/2+1)%3]+1)/2,(d.vertices[i][(side(f)~/2+2)%3]+1)/2)]);
    final e=d.withModifiers([const MeshModifier('bevel_box',offset:.2)]).evaluated;
    expect(e.faceSlots.take(12),[0,0,1,1,2,2,3,3,4,4,5,5]);
    for(var i=0;i<e.faces.length;i++){final a=e.slotAt(i)~/2;for(var j=0;j<3;j++){final p=e.vertices[e.faces[i][j]],uv=e.uv![3*i+j];expect(uv.dx,closeTo((p[(a+1)%3]+1)/2,1e-10));expect(uv.dy,closeTo((p[(a+2)%3]+1)/2,1e-10));}}
    final broken=List<Offset>.of(d.uv!);broken[0]+=const Offset(.1,0);expect(()=>d.withUv(broken).withModifiers([const MeshModifier('bevel_box',offset:.2)]),throwsFormatException);
  });
  test('box booleans preserve volume and round trip without changing the base',(){
    final d=MeshDocument.initial();for(final (kind,volume) in [('boolean_union',11.0),('boolean_difference',3.0),('boolean_intersection',5.0)]){final source=d.withModifiers([MeshModifier(kind,offset:.75,count:4)]),e=source.evaluated;var sum=0.0;for(final f in e.faces){final a=e.vertices[f[0]],b=e.vertices[f[1]],c=e.vertices[f[2]];sum+=MeshDocument.dot(a,[b[1]*c[2]-b[2]*c[1],b[2]*c[0]-b[0]*c[2],b[0]*c[1]-b[1]*c[0]])/6;}expect(sum,closeTo(volume,1e-10));expect(source.vertices.length,8);expect(MeshDocument.parse(jsonDecode(jsonEncode(source.toJson()))).evaluated.toJson(),e.toJson());}
    expect(()=>d.withModifiers([const MeshModifier('boolean_intersection',offset:3,count:4)]),throwsFormatException);
    expect(()=>d.withUv(List.filled(36,Offset.zero)).withModifiers([const MeshModifier('boolean_union',offset:.75,count:4)]),throwsFormatException);
  });
  test('five subdivision stages exceed the old ceiling, not the new one',(){
    final d=base.withModifiers(List.filled(5,sub)).evaluated;expect(d.vertices.length,561);expect(d.faces.length,1024);expect(d.uv!.length,3072);expect(d.faceSlots,List.filled(1024,1));
  });
  test('solidify caps, rims, UV and material round trip',(){
    final d=base.withModifiers([const MeshModifier('solidify',offset:.2)]),e=d.evaluated;
    expect(e.vertices.length,6);expect(e.faces.length,8);expect(e.vertices[0][2],closeTo(.1,1e-12));expect(e.vertices[3][2],closeTo(-.1,1e-12));
    expect(e.faces[1],[3,5,4]);expect(e.faceSlots,List.filled(8,1));expect(e.uv!.length,24);
    expect(MeshDocument.parse(jsonDecode(jsonEncode(d.toJson()))).evaluated.toJson(),e.toJson());
    expect(()=>MeshDocument.initial().withModifiers([const MeshModifier('solidify',offset:.2)]),throwsFormatException);
  });
}
