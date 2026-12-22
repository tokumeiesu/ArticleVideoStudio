import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument withGraph(GeometryGraph849 graph)=>MeshDocument.initial().edit(primitive:'cube').withModifiers([
  MeshModifier('geometry_nodes849',offset:0,count:1,graph849:graph)
]);

void main(){
 test('Cylinder cap modes produce real topology, UVs and a stored non-destructive graph',(){
   final init=GeometryGraph849.initial().add(GeometryKind849.cylinder,const Offset(30,120)).link(2,1,0);
   expect(init.node(2).a,[32,1,1]);
   expect(init.node(2).b,[1,2,0]);
   for(final (mode,vertexCount,faceCount,boundary) in [(0.0,56,108,0),(1.0,58,112,0),(2.0,24,32,16)]){
     final g=init.set(init.node(2).copy(a:[8,2,3],b:[1.5,4,mode]));
     final doc=withGraph(g);
     final reopened=MeshDocument.parse(jsonDecode(jsonEncode(doc.toJson())));
     final mesh=reopened.evaluated;
     expect(doc.vertices.length,8);
     expect(mesh.vertices.length,vertexCount);
     expect(mesh.faces.length,faceCount);
     expect(mesh.vertices[0],[1.5,2,0]);
     expect(mesh.vertices[16],[1.5,-2,0]);
     final edges=<(int,int),int>{};
     for(final f in mesh.faces){
       expect(MeshDocument.dot(MeshDocument.normal(mesh.vertices,f),mesh.vertices[f[0]]),greaterThan(0));
       for(var i=0;i<3;i++){
         final a=f[i],b=f[(i+1)%3],e=a<b?(a,b):(b,a);
         edges[e]=(edges[e]??0)+1;
       }
     }
     expect(edges.values.where((v)=>v==1).length,boundary);
     expect(edges.values.every((v)=>v==1||v==2),isTrue);
     expect(mesh.uv!.length,faceCount*3);
     expect(mesh.uv!.first,Offset(0,mode==2?1:.5));
     expect(mesh.uv![47],Offset(1,mode==2?1:.5));
     expect(reopened.applyFirstModifier().faces,mesh.faces);
   }
   expect(()=>init.set(init.node(2).copy(a:[512,512,1])),throwsFormatException);
 });
 testWidgets('Cylinder uses a cap selector and open side output in the actual graph dialog',(t)async{
   await t.binding.setSurfaceSize(const Size(1100,740));
   addTearDown(()=>t.binding.setSurfaceSize(null));
   GeometryGraph849? saved;
   await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
     saved=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(initial:GeometryGraph849.initial(),preview:(g)=>withGraph(g).evaluated));
   },child:const Text('OPEN')))));
   await t.tap(find.text('OPEN'));await t.pumpAndSettle();
   await t.tap(find.byTooltip('ノードを追加'));await t.pumpAndSettle();
   await t.tap(find.text('円柱'));await t.pumpAndSettle();
   await t.tap(find.text('値を編集'));await t.pumpAndSettle();
   expect(find.text('ふたの分割'),findsOneWidget);
   await t.tap(find.text('Nゴン'));await t.pumpAndSettle();
   await t.tap(find.text('なし'));await t.pumpAndSettle();
   expect(find.text('ふたの分割'),findsNothing);
   await t.enterText(find.byType(TextField).at(0),'8');
   await t.enterText(find.byType(TextField).at(1),'2');
   await t.enterText(find.byType(TextField).at(2),'1.5');
   await t.enterText(find.byType(TextField).at(3),'4');
   await t.tap(find.text('確定'));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-out-2')));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-in-1-0')));await t.pumpAndSettle();
   expect(find.text('出力：24 頂点・32 三角面'),findsOneWidget);
   await t.tap(find.text('グループを保存'));await t.pumpAndSettle();
   expect(saved!.node(2).b,[1.5,4,2]);
 });
}
