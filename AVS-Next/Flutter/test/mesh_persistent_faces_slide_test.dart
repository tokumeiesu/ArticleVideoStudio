import 'dart:convert';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument square()=>MeshDocument.initial().geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0]],[[0,1,2],[0,2,3]]).withUv([Offset.zero,const Offset(1,0),const Offset(1,1),Offset.zero,const Offset(1,1),const Offset(0,1)]);
int edge(MeshDocument d,int a,int b)=>d.edges.indexWhere((e)=>e.contains(a)&&e.contains(b));
void main(){
  test('explicit grouping roundtrip, join, triangulate and automatic recovery',(){
    final d=square(),f=d.logicalTopology.freeze();expect(f.logicalFaces,[[0,1]]);
    final s=f.logicalTopology.triangulate({0});expect(s.logicalFaces,[[0],[1]]);expect(s.logicalTopology.hidden,isEmpty);
    final j=s.logicalTopology.joinFaces({0,1});expect(j.logicalFaces,[[0,1]]);expect(j.logicalTopology.hidden.length,1);
    final r=MeshDocument.parse(jsonDecode(jsonEncode(j.toJson())));expect(r.toJson(),j.toJson());expect(r.withRender(const MeshRenderSettings()).logicalFaces,j.logicalFaces);
    expect(r.edit(rotation:[0,0,0]).logicalFaces,j.logicalFaces);expect(r.logicalTopology.autoGroups().logicalFaces,isNull);
    expect(()=>MeshDocument.parse({...j.toJson(),'logical_faces':[[0,0],[1]]}),throwsFormatException);
    expect(()=>MeshDocument.parse({...j.toJson(),'logical_faces':[[0]]}),throwsFormatException);
    expect(()=>MeshDocument.parse({...j.toJson(),'logical_faces':null}),throwsFormatException);
  });
  test('repeated ring cuts preserve explicit quad strips',(){
    final d=square(),r=d.logicalTopology.loopCut(edge(d,0,1),cuts:2);
    expect(r.logicalFaces!.length,3);expect(r.logicalTopology.groups.length,3);expect(r.logicalTopology.groups.every((g)=>g.boundary.length==4),isTrue);
    final first=MeshDocument.parse(jsonDecode(jsonEncode(r.toJson())));final s=first.logicalTopology.loopCut(edge(first,0,4));
    expect(s.logicalTopology.groups.length,4);expect(s.faces.length,8);expect(s.logicalFaces!.every((g)=>g.length==2),isTrue);
    expect(s.logicalFaces!.expand((g)=>g).toSet().length,s.faces.length);
  });
  test('vertex slide preserves topology and corner UV, refuses hidden diagonal',(){
    final d=square().logicalTopology.freeze(),r=d.logicalTopology.slideVertex(0,1,.25);
    expect(r.vertices[0],[.25,0,0]);expect(r.faces,d.faces);expect(r.uv,d.uv);expect(r.logicalFaces,d.logicalFaces);
    expect(()=>d.logicalTopology.slideVertex(0,2,.25),throwsFormatException);
    expect(()=>d.logicalTopology.slideVertex(0,1,1),throwsFormatException);
    final bent=d.translate({0},2,.2);expect(bent.logicalFaces,d.logicalFaces);expect(bent.logicalTopology.groups.length,2);
    expect(bent.translate({0},2,-.2).logicalTopology.groups.length,1);
    expect(d.splitEdges({edge(d,0,1)}).logicalFaces,isNull);
  });
  test('interior edge slide follows adjacent rails, preserves UVs and groups',(){
    final d=square(),r=d.logicalTopology.loopCut(edge(d,0,1));
    final id=r.edges.indexWhere((e)=>r.logicalTopology.incidence[MeshLogicalTopology.key(e[0],e[1])]?.length==2&&!r.logicalTopology.isHidden(e));
    expect(id,isNonNegative);final a=r.logicalTopology.slideEdges({id},.5),b=r.logicalTopology.slideEdges({id},-.5);
    for(final i in r.edges[id]){expect((a.vertices[i][0]-.5).abs(),closeTo(.25,1e-8));expect(a.vertices[i][0]+b.vertices[i][0],closeTo(1,1e-8));expect(a.vertices[i][1],r.vertices[i][1]);}
    expect(a.faces,r.faces);expect(a.uv,r.uv);expect(a.logicalFaces,r.logicalFaces);expect(a.logicalTopology.groups.length,2);
    expect(()=>r.logicalTopology.slideEdges({r.boundaryEdges().first},.5),throwsFormatException);
  });
}
