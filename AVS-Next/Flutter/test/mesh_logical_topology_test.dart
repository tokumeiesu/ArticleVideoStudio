import 'dart:convert';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

int edge(MeshDocument d,int a,int b)=>d.edges.indexWhere((e)=>e[0]==a&&e[1]==b);
MeshDocument square()=>MeshDocument.initial().geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0]],[[0,1,2],[0,2,3]]).withUv([Offset.zero,const Offset(1,0),const Offset(1,1),Offset.zero,const Offset(1,1),const Offset(0,1)]);
void main(){
  test('recover cube quads, ring and multi-cut without cracks',(){
    final d=MeshDocument.initial(),top=d.logicalTopology;
    expect(top.groups.length,6);expect(top.hidden.length,6);expect(top.expand(0),{0,1});
    final seed=edge(d,0,1);expect(top.edgeRing(seed).length,4);
    expect(()=>top.edgeRing(edge(d,0,2)),throwsFormatException);
    for(var cuts=1;cuts<=8;cuts++){for(final slide in [-.4,0.0,.4]){final r=top.loopCut(seed,cuts:cuts,slide:slide);expect(r.vertices.length,8+4*cuts);expect(r.faces.length,12+8*cuts);expect(r.boundaryEdges(),isEmpty);expect(MeshDocument.parse(jsonDecode(jsonEncode(r.toJson()))).toJson(),r.toJson());}}
    expect(d.vertices.length,8);expect(()=>top.loopCut(seed,cuts:9),throwsFormatException);
  });
  test('recover convex N-gon and keep original triangle cache',(){
    final d=MeshDocument.initial().geometry([[0,0,0],[2,0,0],[3,1,0],[1.5,2,0],[0,1,0]],[[0,1,2],[0,2,3],[0,3,4]]),top=d.logicalTopology;
    expect(top.groups.single.boundary.length,5);expect(top.expand(2),{0,1,2});expect(top.hidden.length,2);expect(top.boundaryLoop(edge(d,0,1)).length,5);
    expect(()=>top.loopCut(edge(d,0,1)),throwsFormatException);expect(d.faces.length,3);
  });
  test('quad ring keeps independent affine chart and material',(){
    final d=square().addMaterial().assignMaterial({0,1},1),top=d.logicalTopology;
    expect(top.groups.length,1);expect(top.boundaryLoop(edge(d,0,1)).length,4);
    final r=top.loopCut(edge(d,0,1),cuts:3,slide:.2);expect(r.faces.length,8);expect(r.vertices.length,10);expect(r.boundaryEdges().length,10);
    for(var i=0;i<r.faces.length;i++){expect(r.slotAt(i),1);for(var j=0;j<3;j++){final p=r.vertices[r.faces[i][j]],u=r.uv![3*i+j];expect(u.dx,closeTo(p[0],1e-8));expect(u.dy,closeTo(p[1],1e-8));}}
    final seam=List<Offset>.of(d.uv!)..[3]=const Offset(.2,0);expect(d.withUv(seam).logicalTopology.groups.length,2);expect(d.assignMaterial({0},0).logicalTopology.groups.length,2);
    final extruded=top.extrudeRegion({0,1},.25);expect(extruded.vertices.length,8);expect(extruded.faces.length,10);expect(extruded.boundaryEdges().length,4);expect(extruded.uv!.length,30);expect(extruded.faces.every((t)=>t.length==3),isTrue);
  });
  test('ring stops with rejection at non-quad neighbor',(){
    final d=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0],[.5,-1,1]],[[0,1,2],[0,2,3],[1,0,4]]);
    expect(()=>d.logicalTopology.edgeRing(edge(d,0,1)),throwsFormatException);
  });
}
