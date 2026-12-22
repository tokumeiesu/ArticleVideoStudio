import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
MeshDocument withGraph(GeometryGraph849 graph)=>MeshDocument.initial().edit(primitive:'cube').withModifiers([
  MeshModifier('geometry_nodes849',offset:0,count:1,graph849:graph)
]);
void main(){
 test('Cone and reversed cone share a single tip, have a base at zero and preserve UVs and graph',(){
   final init=GeometryGraph849.initial().add(GeometryKind849.cone,const Offset(30,120)).link(2,1,0);
   expect(init.node(2).a,[32,1,1]);expect(init.node(2).b,[0,1,2]);expect(init.node(2).c.first,0);
   for(final (rt,rb,mode,vc,fc,boundary) in [(0.0,1.5,0.0,33,62,0),(1.5,0.0,1.0,34,64,0),(0.0,1.5,2.0,17,24,8),(.6,1.5,0.0,56,108,0)]){
     final g=init.set(init.node(2).copy(a:[8,2,3],b:[rt,rb,4],c:[mode,1,1]));
     final doc=withGraph(g);
     final reopened=MeshDocument.parse(jsonDecode(jsonEncode(doc.toJson())));
     final mesh=reopened.evaluated;
     expect(doc.vertices.length,8);expect(mesh.vertices.length,vc);expect(mesh.faces.length,fc);
     expect(mesh.vertices.every((v)=>v[1]>=0&&v[1]<=4),isTrue);
     if(rt==0)expect(mesh.vertices.where((v)=>v[1]==4).single,[0,4,0]);
     if(rb==0)expect(mesh.vertices.where((v)=>v[1]==0).single,[0,0,0]);
     final edges=<(int,int),int>{};
     for(final f in mesh.faces){
       final p=mesh.vertices[f[0]];
       expect(MeshDocument.dot(MeshDocument.normal(mesh.vertices,f),[p[0],p[1]-2,p[2]]),greaterThan(0));
       for(var i=0;i<3;i++){
         final a=f[i],b=f[(i+1)%3],e=a<b?(a,b):(b,a);
         edges[e]=(edges[e]??0)+1;
       }
     }
     expect(edges.values.where((v)=>v==1).length,boundary);
     expect(edges.values.every((v)=>v==1||v==2),isTrue);
     expect(mesh.uv!.length,fc*3);
     expect(mesh.uv!.every((u)=>u.dx>=0&&u.dx<=1&&u.dy>=0&&u.dy<=1),isTrue);
     expect(reopened.applyFirstModifier().faces,mesh.faces);
   }
   expect(()=>init.set(init.node(2).copy(b:[0,0,1])),throwsFormatException);
 });
 testWidgets('Cone exposes both radii and generates an editable graph from the GUI',(t)async{
   await t.binding.setSurfaceSize(const Size(1100,740));addTearDown(()=>t.binding.setSurfaceSize(null));
   GeometryGraph849? saved;
   await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
     saved=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(initial:GeometryGraph849.initial(),preview:(g)=>withGraph(g).evaluated));
   },child:const Text('OPEN')))));
   await t.tap(find.text('OPEN'));await t.pumpAndSettle();
   await t.tap(find.byTooltip('ノードを追加'));await t.pumpAndSettle();
   await t.tap(find.text('円錐'));await t.pumpAndSettle();
   await t.tap(find.text('値を編集'));await t.pumpAndSettle();
   expect(find.text('上面の半径'),findsOneWidget);expect(find.text('底面の半径'),findsOneWidget);
   await t.enterText(find.byType(TextField).at(0),'8');
   await t.enterText(find.byType(TextField).at(3),'0.5');
   await t.tap(find.text('確定'));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-out-2')));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-in-1-0')));await t.pumpAndSettle();
   expect(find.text('出力：16 頂点・28 三角面'),findsOneWidget);
   await t.tap(find.text('グループを保存'));await t.pumpAndSettle();
   expect(saved!.node(2).b,[.5,1,2]);
 });
}
