import 'dart:convert';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument strip(){
  final d=MeshDocument.initial().geometry([[0,0,0],[0,1,0],[1,0,0],[1,1,0],[1,0,1],[1,1,1],[2,0,1],[2,1,1]],[[0,2,3],[0,3,1],[2,4,5],[2,5,3],[4,6,7],[4,7,5]]).withUv([for(var i=0;i<3;i++)... [const Offset(0,0),const Offset(1,0),const Offset(1,1),const Offset(0,0),const Offset(1,1),const Offset(0,1)]]);
  return MeshDocument.parse({...d.toJson(),'logical_faces':[[0,1],[2,3],[4,5]]});
}
void main(){
  test('folded chain: shared canonical crossings, UV seams and marks survive',(){
    final base=strip(),e=base.edges.indexWhere((e)=>e.contains(2)&&e.contains(3)),d=base.withWeights(base.weights.edit(base,{e},.7,edge:true,bevel:false));
    final k=MeshChainKnife(d,{0,1,2,3,4,5});expect(k.chain.length,3);expect(k.shared,[(2,3),(4,5)]);
    final r=k.cut((0,1),(6,7),[.2,.3,.7,.8]);expect(r.vertices.length,12);expect(r.faces.length,12);expect(r.logicalFaces!.length,6);expect(r.logicalTopology.groups.length,6);expect(r.boundaryEdges().length,10);expect(r.weights.edgeCrease.length,2);expect(r.weights.edgeCrease.values,everyElement(.7));
    expect(r.vertices.where((p)=>p[0]==1&&p[2]==0&& (p[1]-.3).abs()<1e-9).length,1);
    expect(r.vertices.where((p)=>p[0]==1&&p[2]==1&& (p[1]-.7).abs()<1e-9).length,1);
    expect(r.uv!.length,36);expect(MeshDocument.parse(jsonDecode(jsonEncode(r.toJson()))).toJson(),r.toJson());expect(d.vertices.length,8);
    expect(()=>k.cut((0,1),(6,7),[.2,.3,.7]),throwsFormatException);expect(()=>MeshChainKnife(d,{0,1,4,5}),throwsFormatException);expect(()=>MeshChainKnife(d,{0,1,2}),throwsFormatException);
  });
  test('saved concave knife groups stay selectable, hide only their diagonals',(){
    final d=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0]],[[0,1,2],[0,2,3]]).logicalTopology.freeze();
    final k=MeshKnife(d,{0,1}),r=k.cut(0,.3,2,.4,[k.project([.65,.5,0])]);
    expect(r.logicalTopology.groups.length,2);expect(r.logicalTopology.expand(r.logicalFaces!.first.first),r.logicalFaces!.first.toSet());
    expect(r.logicalTopology.hidden.length,r.faces.length-2);expect(r.logicalTopology.triangulate(r.logicalFaces!.first.toSet()).logicalTopology.groups.length,greaterThan(2));
  });
  test('uncut neighboring logical face with a collinear split stays one group',(){
    final d=strip(),k=MeshChainKnife(d,{0,1,2,3}),r=k.cut((0,1),(4,5),[.3,.6,.4]);
    expect(r.logicalTopology.groups.length,5);expect(r.logicalTopology.groups.any((g)=>g.boundary.length==5),isTrue);
    expect(r.vertices.length,11);expect(r.faces.length,11);
  });
}
