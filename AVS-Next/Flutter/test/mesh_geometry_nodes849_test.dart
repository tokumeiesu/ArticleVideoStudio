import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument attach(MeshDocument base,GeometryGraph849 graph,{bool enabled=true})=>base.withModifiers([
 MeshModifier('geometry_nodes849',offset:0,count:1,enabled:enabled,graph849:graph)
]);
void main(){
 test('connected geometry changes evaluated mesh, not signed-off source geometry',(){
   final base=MeshDocument.initial().edit(primitive:'cube');
   var g=GeometryGraph849.initial().add(GeometryKind849.grid,const Offset(10,100)).add(GeometryKind849.transform,const Offset(180,100)).add(GeometryKind849.join_geometry,const Offset(380,100));
   g=g.set(g.node(3).copy(a:[0,0,2],b:[0,0,90],c:[.5,1,1])).link(2,3,0).link(3,4,1).link(4,1,0);
   final src=attach(base,g);
   expect(src.vertices,base.vertices);
   expect(src.evaluated.vertices.length,17);expect(src.evaluated.faces.length,20);
   expect(src.evaluated.vertices[8][0],closeTo(1,1e-9));expect(src.evaluated.vertices[8][1],closeTo(-.5,1e-9));expect(src.evaluated.vertices[8][2],2);
   expect(src.evaluated.uv!.length,60);
   final reopened=MeshDocument.parse(jsonDecode(jsonEncode(src.toJson())));
   expect(reopened.modifiers.single.graph849!.toJson(),g.toJson());
   expect(reopened.evaluated.faces,src.evaluated.faces);
   expect(attach(base,g,enabled:false).evaluated.vertices,base.vertices);
   expect(reopened.applyFirstModifier().modifiers,isEmpty);
   expect(reopened.applyFirstModifier().faces,src.evaluated.faces);
   expect(()=>g.link(4,3,0),throwsFormatException);
 });
 test('mesh budgets reject branching geometry growth instead of silently dropping faces',(){
   final base=MeshDocument.initial().edit(primitive:'cube');
   var g=GeometryGraph849.initial().add(GeometryKind849.grid,const Offset(20,120));
   g=g.set(g.node(2).copy(b:[16,16,0]));var from=2;
   for(var i=0;i<5;i++){
     g=g.add(GeometryKind849.join_geometry,const Offset(50,120));final id=g.nodes.last.id;
     g=g.link(from,id,0).link(from,id,1);from=id;
   }
   g=g.link(from,1,0);
   expect(()=>attach(base,g),throwsFormatException);
 });
 testWidgets('viewport graph editor adds, wires, previews and returns a saved graph',(t)async{
   await t.binding.setSurfaceSize(const Size(1100,740));
   addTearDown(()=>t.binding.setSurfaceSize(null));
   final base=MeshDocument.initial().edit(primitive:'cube');
   GeometryGraph849? saved;
   await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
     saved=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(initial:GeometryGraph849.initial(),preview:(g)=>attach(base,g).evaluated));
   },child:const Text('OPEN')))));
   await t.tap(find.text('OPEN'));await t.pumpAndSettle();
   expect(find.text('出力：8 頂点・12 三角面'),findsOneWidget);
   await t.tap(find.byTooltip('ノードを追加'));await t.pumpAndSettle();
   await t.tap(find.text('グリッド'));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-out-2')));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-in-1-0')));await t.pumpAndSettle();
   expect(find.text('出力：9 頂点・8 三角面'),findsOneWidget);
   await t.tap(find.text('グループを保存'));await t.pumpAndSettle();
   expect(saved!.node(1).inputs,[2]);
 });
}
