import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
void main(){
 test('root rotation preserves topology and rest data',(){
  final rig=MeshArmature.empty().add(null,'Root',[0,0,0]);final d=MeshDocument.initial().withArmature(rig);final bound=d.withSkin(MeshSkin.bind(d));
  expect(bound.skin!.rows.every((r)=>r.length==1&&r.first==(1,1.0)),true);
  final posed=bound.withSkin(bound.skin!.rotate(1,[0,0,90]));final restored=MeshDocument.parse(posed.toJson());
  expect(restored.vertices,d.vertices);expect(restored.evaluated.faces,d.faces);
  for(var i=0;i<d.vertices.length;i++){final p=d.vertices[i],q=restored.evaluated.vertices[i];expect(q[0],closeTo(-p[1],1e-10));expect(q[1],closeTo(p[0],1e-10));expect(q[2],closeTo(p[2],1e-10));}
  expect(restored.withRender(const MeshRenderSettings()).skin!.toJson(),restored.skin!.toJson());expect(restored.withSkin(null).vertices,d.vertices);
 });
 test('parent pose follows children and weight edit normalizes',(){
  final rig=MeshArmature.empty().add(null,'Root',[0,0,0]).add(1,'Child',[1,0,0]);final d=MeshDocument.initial().withArmature(rig);final s=MeshSkin.bind(d);final next=s.setWeight(0,2,.7);expect(next.rows[0].map((w)=>w.$2).reduce((a,b)=>a+b),closeTo(1,1e-12));expect(next.rows[0].first,(2,.7));
  final f=s.rotate(1,[0,0,90]).frames(rig);expect(f[2]!.$1[0],closeTo(0,1e-10));expect(f[2]!.$1[1],closeTo(1,1e-10));
  final bound=d.withSkin(s);expect(()=>bound.geometry(bound.vertices,bound.faces),throwsFormatException);expect(()=>bound.withArmature(rig),throwsFormatException);
 });
 test('invalid weight sum and missing joint are rejected',(){
  final rig=MeshArmature.empty().add(null,'Root',[0,0,0]);final d=MeshDocument.initial().withArmature(rig);final j=d.withSkin(MeshSkin.bind(d)).toJson();
  for(final row in [[[1,.5]],[[9,1]],[[1,.5],[1,.5]]]){final raw={...j,'skin':{'weights':[row,...List.generate(7,(_)=>[[1,1]])],'pose':[]}};expect(()=>MeshDocument.parse(raw),throwsFormatException);}
 });
}
