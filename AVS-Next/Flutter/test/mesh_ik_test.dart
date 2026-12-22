import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'dart:math' as math;
void main(){
 MeshDocument source(){final rig=MeshArmature.empty().add(null,'Root',[0,0,0]).add(1,'Mid',[1,0,0]).add(2,'Tip',[2,0,0]);final d=MeshDocument.initial().withArmature(rig);return d.withSkin(MeshSkin.bind(d));}
 double dist(List<double> a,List<double> b)=>math.sqrt(List.generate(3,(k)=>math.pow(a[k]-b[k],2).toDouble()).reduce((a,b)=>a+b));
 test('two bone IK preserves rest, lengths, weights and roundtrip',(){
  final d=source(),r=MeshIk.solve(d,3,[1,1,0],pole:[0,1,0]);
  expect(r.reached,true);expect(r.residual,lessThan(1e-6));expect(r.flexion,closeTo(90,1e-6));
  final q=MeshDocument.parse(r.document.toJson()),f=q.skin!.frames(q.armature!);
  expect(dist(f[1]!.$1,f[2]!.$1),closeTo(1,1e-8));expect(dist(f[2]!.$1,f[3]!.$1),closeTo(1,1e-8));
  expect(f[2]!.$1[1],closeTo(1,1e-7));expect(q.vertices,d.vertices);expect(q.faces,d.faces);expect(q.skin!.rows,d.skin!.rows);expect(d.skin!.pose,isEmpty);
 });
 test('unreachable target and flexion limit report residual',(){
  final d=source(),r=MeshIk.solve(d,3,[3,0,0],pole:[0,1,0],minFlex:60,maxFlex:120);
  expect(r.reached,false);expect(r.flexion,closeTo(60,1e-6));expect(r.residual,closeTo(3-math.sqrt(3),1e-6));
 });
 test('invalid chain, pole and limits reject without modifying original',(){
  final d=source();expect(()=>MeshIk.solve(d,2,[1,1,0]),throwsFormatException);
  expect(()=>MeshIk.solve(d,3,[1,0,0],pole:[2,0,0]),throwsFormatException);
  expect(()=>MeshIk.solve(d,3,[1,1,0],minFlex:90,maxFlex:60),throwsFormatException);
  expect(d.skin!.pose,isEmpty);
 });
}
