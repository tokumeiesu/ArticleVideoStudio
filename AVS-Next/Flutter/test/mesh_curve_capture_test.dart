import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  MeshCurveSpec rectangle(double r,{bool reverse=false})=>MeshCurveSpec.initial(0).edit({'kind':'poly','closed':true,'caps':false,'resolution':16,'controls':[[-r,-r,0],[r,-r,0],[r,r,0],[-r,r,0]],'reverse':reverse});
  test('capture planar closed paths and hierarchy, preserve original source',(){
    final outer=rectangle(1.2,reverse:true),hole=rectangle(.6),island=rectangle(.2),target=MeshCurveSpec.initial(0).edit({'controls':[[-1,0,0],[-.3,0,0],[.3,0,0],[1,0,0]],'resolution':4});
    final before=jsonEncode(outer.toJson());
    final xy=MeshCurveProfileCapture.section(outer);expect(xy.length,4);expect(MeshCurveTube.sectionConvex(xy),isTrue);
    final next=target.edit(MeshCurveProfileCapture.sectionSettings([hole,island,outer],target));
    expect(next.contourDepths,[1,2,0]);expect(next.sectionHierarchy,isTrue);expect(next.caps,isTrue);expect(next.ringStride,12);
    final baked=MeshCurveRecipe.parse([next.toJson()]).generate(MeshDocument.initial());
    expect(baked.vertices.length,next.vertexCount);expect(baked.faces.length,next.faceCount);
    final restored=MeshDocument.parse(jsonDecode(jsonEncode(baked.toJson())));expect(restored.curveRecipe!.toJson(),baked.curveRecipe!.toJson());
    expect(jsonEncode(outer.toJson()),before);
  });
  test('open profile replaces incompatible holes and caps without modifying source',(){
    final s=MeshCurveSpec.initial(0).edit({'kind':'poly','controls':[[-1,-1,0],[-1,1,0],[1,1,0],[1,-1,0]],'resolution':16});
    final target=MeshCurveSpec.initial(0).edit({'hole_scale':.5});
    final q=target.edit(MeshCurveProfileCapture.sectionSettings([s],target));
    expect(q.sectionOpen,isTrue);expect(q.caps,isFalse);expect(q.holeScale,0);expect(q.sectionHoles,isNull);expect(q.sides,4);
    expect(()=>MeshCurveProfileCapture.sectionSettings([s,rectangle(1)],target),throwsFormatException);
  });
  test('taper normalizes X, preserves corners, honors trim and reverse',(){
    final s=MeshCurveSpec.initial(0).edit({'kind':'poly','controls':[[-2,.5,0],[-1,1.5,0],[1,1.5,0],[2,.5,0]],'resolution':16,'reverse':true});
    final p=MeshCurveProfileCapture.taper(s,closedTarget:true);expect(p.length,4);expect(p.first,[0,.5]);expect(p.last,[1,.5]);expect(p[1][0],closeTo(.25,1e-10));expect(p[2][0],closeTo(.75,1e-10));
    final t=MeshCurveProfileCapture.taper(s.edit({'trim_start':.1,'trim_end':.9}),closedTarget:true);expect(t.first[0],0);expect(t.last[0],1);expect(t.first[1],closeTo(t.last[1],1e-10));
    expect(()=>MeshCurveProfileCapture.taper(rectangle(1),closedTarget:false),throwsFormatException);
    expect(()=>MeshCurveProfileCapture.taper(s.edit({'controls':[[-2,.5,0],[-1,1.5,0],[-1.5,1,0],[2,.5,0]]}),closedTarget:false),throwsFormatException);
    expect(()=>MeshCurveProfileCapture.taper(s.edit({'controls':[[-2,.5,0],[-1,1.5,0],[1,1.5,0],[2,1,0]]}),closedTarget:true),throwsFormatException);
  });
  test('reject out of plane, crossing, oversize and touching loops',(){
    final target=MeshCurveSpec.initial(0),outer=rectangle(1);
    expect(()=>MeshCurveProfileCapture.section(outer.edit({'controls':[[-1,-1,.2],[1,-1,.2],[1,1,.2],[-1,1,.2]]})),throwsFormatException);
    expect(()=>MeshCurveProfileCapture.section(outer.edit({'controls':[[-1,-1,0],[1,1,0],[1,-1,0],[-1,1,0]]})),throwsFormatException);
    expect(()=>MeshCurveProfileCapture.section(MeshCurveSpec.initial(0).edit({'resolution':32})),throwsFormatException);
    expect(()=>MeshCurveProfileCapture.sectionSettings([outer,outer],target),throwsFormatException);
  });
}
