import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_uv.dart';

double volume(MeshDocument d)=>d.faces.fold<double>(0,(s,f)=>s+MeshUv.dot(d.vertices[f[0]],MeshUv.cross(d.vertices[f[1]],d.vertices[f[2]]))/6);
void main(){
 test('snapshot CSG stack, round trip, apply, disable and mode change',(){
  final cube=MeshDocument.initial(),a=cube.withUv(MeshUv.unwrap(cube.vertices,cube.faces)).addMaterial();
  final b=MeshBooleanOperand.capture(cube,1,[.7,.3,.15],.8,0);
  final m=MeshModifier('mesh_boolean',axis:1,count:1,offset:0,operand:b);
  final expected=(1+.8-.7)*(1+.8-.3)*1.6;
  for(var mode=0;mode<3;mode++){
    final stage=m.edit(axis:mode),d=a.withModifiers([stage]),r=MeshDocument.parse(d.toJson());
    expect(r.vertices,a.vertices);expect(r.faces,a.faces);expect(r.uv,a.uv);
    expect(r.evaluated.faces,d.evaluated.faces);expect(r.evaluated.uv,d.evaluated.uv);
    expect(volume(r.evaluated),closeTo([8+8*.8*.8*.8-expected,8-expected,expected][mode],1e-6));
    expect(r.evaluated.boundaryEdges(),isEmpty);expect(r.evaluated.faceSlots.contains(1),isTrue);
    expect(r.applyFirstModifier().faces,r.evaluated.faces);expect(r.applyFirstModifier().modifiers,isEmpty);
    expect(r.withModifiers([stage.edit(enabled:false)]).evaluated.faces,a.faces);
    expect(()=>r.removeMaterial(1),throwsFormatException);
  }
 });
 test('invalid snapshot rejected even if disabled',(){
  final a=MeshDocument.initial(),b=MeshBooleanOperand.capture(a,0,[.7,.3,.15],.8,0),m=MeshModifier('mesh_boolean',axis:1,count:1,offset:0,operand:b,enabled:false);
  final j=m.toJson();final bad=b.toJson()..['faces']=[[0,1,2]];expect(()=>MeshModifier.parse({...j,'operand':bad}),throwsFormatException);
  expect(()=>MeshModifier.parse(j..remove('operand')),throwsFormatException);
 });
}
