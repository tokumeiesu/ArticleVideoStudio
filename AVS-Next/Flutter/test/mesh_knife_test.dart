import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_uv.dart';
void main(){
  test('closed cube cut, shared neighbor splits, material and UV seams, saved weights',(){
    final cube=MeshDocument.initial();final d=cube.addMaterial().assignMaterial({0,1},1).withUv(MeshUv.unwrap(cube.vertices,cube.faces)).logicalTopology.freeze();
    final g=d.logicalTopology.groups.firstWhere((g)=>g.boundary.length==4),k=MeshKnife(d,g.triangles.toSet());
    final a=k.loop[0],b=k.loop[1],edge=d.edges.indexWhere((e)=>e.contains(a)&&e.contains(b));
    final marked=d.withWeights(d.weights.edit(d,{edge},.7,edge:true,bevel:false));final knife=MeshKnife(marked,g.triangles.toSet());
    final out=knife.cut(0,.3,2,.6,[]);expect(out.boundaryEdges(),isEmpty);expect(out.vertices.length,d.vertices.length+2);expect(out.uv!.length,out.faces.length*3);expect(out.weights.edgeCrease.length,2);expect(out.weights.edgeCrease.values,everyElement(.7));expect(out.logicalFaces,isNotNull);expect(MeshDocument.parse(jsonDecode(jsonEncode(out.toJson()))).toJson(),out.toJson());expect(marked.vertices.length,8);
  });
  test('folded polyline across a planar quad, no duplicate interior vertex',(){
    final d=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0]],[[0,1,2],[0,2,3]]);
    final k=MeshKnife(d,{0,1});final mid=k.project([.3,.5,0]);final out=k.cut(0,.3,2,.4,[mid]);expect(out.faces.length,6);expect(out.vertices.length,7);expect(out.logicalFaces!.length,2);expect(out.boundaryEdges().length,6);expect(()=>k.cut(0,.3,0,.5,[]),throwsFormatException);expect(()=>k.cut(0,.3,2,.4,[const Offset(8,8)]),throwsFormatException);expect(()=>k.cut(0,.3,2,.4,[mid,mid]),throwsFormatException);
  });
}
