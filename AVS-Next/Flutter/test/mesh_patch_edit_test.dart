import 'dart:convert';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument square()=>MeshDocument.initial().geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0]],[[0,1,2],[0,2,3]]).withUv([Offset.zero,const Offset(1,0),const Offset(1,1),Offset.zero,const Offset(1,1),const Offset(0,1)]);
void main(){
  test('inset convex patch preserves boundary, material and affine UV',(){
    final d=square().addMaterial().assignMaterial({0,1},1),r=d.insetFaces({0,1},.2);
    expect(r.vertices.length,8);expect(r.faces.length,10);expect(r.boundaryEdges().length,4);
    for(var i=0;i<r.faces.length;i++){expect(r.slotAt(i),1);for(var j=0;j<3;j++){final p=r.vertices[r.faces[i][j]],u=r.uv![3*i+j];expect(u.dx,closeTo(p[0],1e-8));expect(u.dy,closeTo(p[1],1e-8));}}
    expect(MeshDocument.parse(jsonDecode(jsonEncode(r.toJson()))).toJson(),r.toJson());expect(d.vertices.length,4);expect(()=>d.insetFaces({0,1},.5),throwsFormatException);
  });
  test('rotate diagonal and reject UV seam / material boundary',(){
    final d=square(),i=d.edges.indexWhere((e)=>e[0]==0&&e[1]==2),r=d.rotateEdge(i);
    expect(r.edges.any((e)=>e[0]==1&&e[1]==3),isTrue);expect(r.edges.any((e)=>e[0]==0&&e[1]==2),isFalse);expect(r.boundaryEdges().length,4);
    expect(()=>d.addMaterial().assignMaterial({0},1).rotateEdge(i),throwsFormatException);
    final uv=List<Offset>.of(d.uv!);uv[3]=const Offset(.2,0);expect(()=>d.withUv(uv).rotateEdge(i),throwsFormatException);
  });
  test('all subsets of triangle edge split retain oriented area and UV',(){
    final d=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[0,1,0]],[[0,1,2]]).withUv([Offset.zero,const Offset(1,0),const Offset(0,1)]);
    for(var mask=1;mask<8;mask++){final selected={for(var i=0;i<3;i++)if((mask&(1<<i))!=0)i},r=d.splitEdges(selected);expect(r.vertices.length,3+selected.length);expect(r.faces.length,1+selected.length);expect(r.boundaryEdges().length,3+selected.length);var area=0.0;for(var i=0;i<r.faces.length;i++){final z=MeshDocument.normal(r.vertices,r.faces[i])[2];expect(z,greaterThan(0));area+=z*.5;for(var j=0;j<3;j++){final p=r.vertices[r.faces[i][j]],u=r.uv![3*i+j];expect(u,Offset(p[0],p[1]));}}expect(area,closeTo(.5,1e-8));}
    final s=square(),i=s.edges.indexWhere((e)=>e[0]==0&&e[1]==2),r=s.splitEdges({i});expect(r.vertices.length,5);expect(r.faces.length,4);expect(r.boundaryEdges().length,4);
  });
  test('bridge aligned rings creates closed prism with selected material',(){
    final d=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0],[0,0,1],[1,0,1],[1,1,1],[0,1,1]],[[0,2,1],[0,3,2],[4,5,6],[4,6,7]]).withUv(List.filled(12,Offset.zero)).addMaterial();
    final r=d.bridgeBoundaries(d.boundaryEdges(),material:1);expect(r.vertices.length,8);expect(r.faces.length,12);expect(r.boundaryEdges(),isEmpty);for(var i=4;i<12;i++){expect(r.slotAt(i),1);}expect(r.uv!.length,36);
    expect(()=>d.translate({4,5,6,7},0,.1).bridgeBoundaries(d.boundaryEdges()),throwsFormatException);
  });
}
