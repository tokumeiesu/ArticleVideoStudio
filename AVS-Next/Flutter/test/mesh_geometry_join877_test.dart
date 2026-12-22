import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
MeshDocument withGraph(GeometryGraph849 graph)=>MeshDocument.initial().edit(primitive:'cube').withModifiers([
  MeshModifier('geometry_nodes849',offset:0,count:1,graph849:graph)
]);
void main(){
 test('multi-input Join preserves order, UVs, remove, cycle protection and saved legacy links',(){
   var g=GeometryGraph849.initial().add(GeometryKind849.grid,const Offset(20,180))
     .add(GeometryKind849.ico_sphere,const Offset(220,180))
     .add(GeometryKind849.join_geometry,const Offset(440,180))
     .link(2,4,1).link(3,4,2).link(4,1,0);
   expect(g.node(4).inputs,[0,2,3]);
   final material=withGraph(g);
   final reopened=MeshDocument.parse(jsonDecode(jsonEncode(material.toJson())));
   expect(reopened.modifiers.single.graph849!.node(4).inputs,[0,2,3]);
   expect(material.vertices.length,8);
   final out=reopened.evaluated;
   expect(out.vertices.length,29);expect(out.faces.length,40);expect(out.uv!.length,120);
   final moved=withGraph(g.moveJoinInputUp877(4,2)).evaluated;
   expect(moved.vertices[8],[0,-1,0]);
   expect(withGraph(g.removeJoinInput877(4,1)).evaluated.vertices.length,20);
   expect(()=>g.link(4,4,3),throwsFormatException);
   for(var i=3;i<8;i++){g=g.link(2,4,i);}
   expect(g.node(4).inputs.length,8);
   expect(()=>g.link(2,4,8),throwsFormatException);
   expect(withGraph(g).evaluated.vertices.length,74);
 });
 test('point cloud join and transform compose before instancing; mixed types report error',(){
   var g=GeometryGraph849.initial().add(GeometryKind849.grid,const Offset(10,120))
    .add(GeometryKind849.mesh_to_points,const Offset(20,280)).link(2,3,0)
    .add(GeometryKind849.transform,const Offset(220,280)).link(3,4,0)
    .add(GeometryKind849.join_geometry,const Offset(420,280)).link(3,5,0).link(4,5,1).link(3,5,2)
    .add(GeometryKind849.cube,const Offset(20,440))
    .add(GeometryKind849.instance_on_points,const Offset(420,440)).link(5,7,0).link(6,7,1).link(7,1,0);
   g=g.set(g.node(4).copy(a:[0,0,1])).set(g.node(6).copy(a:[.1,.1,.1]));
   final out=withGraph(g).evaluated;
   expect(out.vertices.length,216);expect(out.faces.length,324);
   expect(out.vertices[72][2]-out.vertices[0][2],closeTo(1,1e-9));
   expect(out.vertices[144],out.vertices[0]);
   expect(()=>withGraph(g.link(2,5,1)).evaluated,throwsFormatException);
 });
 testWidgets('third Join input can be connected, reordered, removed and saved in GUI',(t)async{
   await t.binding.setSurfaceSize(const Size(1100,740));addTearDown(()=>t.binding.setSurfaceSize(null));
   final g=GeometryGraph849.initial().add(GeometryKind849.grid,const Offset(20,180))
     .add(GeometryKind849.ico_sphere,const Offset(220,180))
     .add(GeometryKind849.join_geometry,const Offset(440,180))
     .link(2,4,1).link(4,1,0);
   GeometryGraph849? saved;
   await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
     saved=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(initial:g,preview:(v)=>withGraph(v).evaluated));
   },child:const Text('OPEN')))));
   await t.tap(find.text('OPEN'));await t.pumpAndSettle();
   expect(find.text('出力：17 頂点・20 三角面'),findsOneWidget);
   await t.tap(find.byKey(const ValueKey('geometry849-out-3')));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry877-join-add-4')));await t.pumpAndSettle();
   expect(find.text('出力：29 頂点・40 三角面'),findsOneWidget);
   await t.tap(find.byTooltip('入力を上へ').last);await t.pumpAndSettle();
   await t.tap(find.byTooltip('入力を削除').last);await t.pumpAndSettle();
   expect(find.text('出力：20 頂点・32 三角面'),findsOneWidget);
   await t.tap(find.text('グループを保存'));await t.pumpAndSettle();
   expect(saved!.node(4).inputs,[0,3]);
 });
}
