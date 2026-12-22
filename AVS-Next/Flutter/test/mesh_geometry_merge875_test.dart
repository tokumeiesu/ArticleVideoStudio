import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument withGraph(MeshDocument doc,GeometryGraph849 graph)=>doc.withModifiers([
  MeshModifier('geometry_nodes849',offset:0,count:1,graph849:graph)
]);
GeometryGraph849 joined(){
  return GeometryGraph849.initial()
    .add(GeometryKind849.grid,const Offset(25,170))
    .add(GeometryKind849.join_geometry,const Offset(230,170))
    .link(2,3,0).link(2,3,1).link(3,1,0);
}

void main(){
 test('All welds disconnected near duplicates; Connected leaves those unchanged',(){
   final base=MeshDocument.initial();
   final init=joined().add(GeometryKind849.merge_by_distance,const Offset(435,170)).link(3,4,0).link(4,1,0);
   expect(init.node(4).a[0],.001);
   final doc=withGraph(base,init);
   final reopened=MeshDocument.parse(jsonDecode(jsonEncode(doc.toJson())));
   final mesh=reopened.evaluated;
   expect(mesh.vertices.length,9);expect(mesh.faces.length,8);expect(mesh.uv!.length,24);
   expect(doc.vertices,base.vertices);
   expect(reopened.applyFirstModifier().faces,mesh.faces);
   final c=withGraph(base,init.set(init.node(4).copy(a:[.001,1,0]))).evaluated;
   expect(c.vertices.length,18);expect(c.faces.length,16);
   final tooFar=init.set(init.node(4).copy(a:[6,0,0]));
   expect(()=>withGraph(base,tooFar).evaluated,throwsFormatException);
 });
 test('close connected edge is collapsed in the mesh, preserving other corner UVs',(){
   final base=MeshDocument.parse({...MeshDocument.initial().toJson(),'schema':2,
     'vertices':[[0,0,0],[1,0,0],[0,1,0],[0.02,0,0],[1,0,0],[0,1,0],[2,.5,0]],
     'faces':[[0,1,2],[3,4,5],[0,3,6]],'uv':List.filled(9,[.25,.5])});
   final init=GeometryGraph849.initial().add(GeometryKind849.merge_by_distance,const Offset(30,120)).link(2,1,0);
   final mesh=withGraph(base,init.set(init.node(2).copy(a:[.03,1,0]))).evaluated;
   expect(mesh.vertices.length,6);expect(mesh.faces.length,2);expect(mesh.vertices.first,[.01,0,0]);
   expect(mesh.uv,List.filled(6,const Offset(.25,.5)));
 });
 test('Point-cloud All welds before instancing, Connected leaves point clouds intact',(){
   final base=MeshDocument.initial();
   var g=joined().add(GeometryKind849.mesh_to_points,const Offset(30,120)).link(3,4,0)
    .add(GeometryKind849.merge_by_distance,const Offset(30,280)).link(4,5,0)
    .add(GeometryKind849.cube,const Offset(220,280))
    .add(GeometryKind849.instance_on_points,const Offset(430,300)).link(5,7,0).link(6,7,1).link(7,1,0);
   g=g.set(g.node(6).copy(a:[.1,.1,.1]));
   expect(withGraph(base,g).evaluated.vertices.length,72);
   expect(withGraph(base,g.set(g.node(5).copy(a:[.001,1,0]))).evaluated.vertices.length,144);
 });
 testWidgets('Merge by Distance is added, wired, switched and saved from actual graph dialog',(t)async{
   await t.binding.setSurfaceSize(const Size(1100,740));addTearDown(()=>t.binding.setSurfaceSize(null));
   final base=MeshDocument.initial();
   GeometryGraph849? saved;
   await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
     saved=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(initial:joined(),preview:(g)=>withGraph(base,g).evaluated));
   },child:const Text('OPEN')))));
   await t.tap(find.text('OPEN'));await t.pumpAndSettle();
   await t.tap(find.byTooltip('ノードを追加'));await t.pumpAndSettle();
   await t.tap(find.text('距離でマージ'));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-out-3')));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-in-4-0')));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-out-4')));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-in-1-0')));await t.pumpAndSettle();
   expect(find.text('出力：9 頂点・8 三角面'),findsOneWidget);
   await t.tap(find.text('値を編集').last);await t.pumpAndSettle();
   await t.tap(find.text('すべて'));await t.pumpAndSettle();
   await t.tap(find.text('接続のみ'));await t.pumpAndSettle();
   await t.tap(find.text('確定'));await t.pumpAndSettle();
   expect(find.text('出力：18 頂点・16 三角面'),findsOneWidget);
   await t.tap(find.text('グループを保存'));await t.pumpAndSettle();
   expect(saved!.node(4).a,[.001,1,0]);
 });
}
