import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument withGraph(GeometryGraph849 graph)=>MeshDocument.initial().edit(primitive:'cube').withModifiers([
  MeshModifier('geometry_nodes849',offset:0,count:1,graph849:graph)
]);

void main(){
 test('Ico Sphere outputs a closed radial mesh with UV atlas and shared subdivided vertices',(){
   final init=GeometryGraph849.initial().add(GeometryKind849.ico_sphere,const Offset(25,120)).link(2,1,0);
   expect(init.node(2).a,[1,1,0]);
   for(var level=1;level<=5;level++){
     final g=init.set(init.node(2).copy(a:[1.2,level.toDouble(),0]));
     final src=withGraph(g);
     final reopen=MeshDocument.parse(jsonDecode(jsonEncode(src.toJson())));
     final out=reopen.evaluated,faceCount=20*(1<<(2*(level-1)));
     expect(out.vertices.length,faceCount~/2+2);
     expect(out.faces.length,faceCount);
     expect(out.vertices.first,[0,-1.2,0]);
     for(final v in out.vertices){expect(MeshDocument.dot(v,v),closeTo(1.44,1e-10));}
     final edges=<(int,int),int>{};
     for(final f in out.faces){
       expect(MeshDocument.dot(MeshDocument.normal(out.vertices,f),out.vertices[f[0]]),greaterThan(0));
       for(var j=0;j<3;j++){
         final a=f[j],b=f[(j+1)%3],e=a<b?(a,b):(b,a);
         edges[e]=(edges[e]??0)+1;
       }
     }
     expect(edges.values.every((x)=>x==2),isTrue);
     expect(out.uv!.length,3*faceCount);
     expect(out.uv!.every((p)=>p.dx>=0&&p.dx<=1&&p.dy>=0&&p.dy<=1),isTrue);
     expect(out.uv!.first.dx,closeTo(2/11,1e-9));expect(out.uv!.first.dy,1);
     expect(out.uv!.map((p)=>p.dy).reduce(math.min),closeTo(1-3*math.sqrt(3)/11,1e-9));
     expect(src.vertices.length,8);
     if(level==2)expect(reopen.applyFirstModifier().faces,out.faces);
   }
   expect(()=>init.set(init.node(2).copy(a:[1,6,0])),throwsFormatException);
 });
 testWidgets('Ico Sphere node is added, edited, wired and saved in the existing node GUI',(t)async{
   await t.binding.setSurfaceSize(const Size(1100,740));addTearDown(()=>t.binding.setSurfaceSize(null));
   GeometryGraph849? saved;
   await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
     saved=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(initial:GeometryGraph849.initial(),preview:(g)=>withGraph(g).evaluated));
   },child:const Text('OPEN')))));
   await t.tap(find.text('OPEN'));await t.pumpAndSettle();
   await t.tap(find.byTooltip('ノードを追加'));await t.pumpAndSettle();
   await t.tap(find.text('ICO球'));await t.pumpAndSettle();
   await t.tap(find.text('値を編集'));await t.pumpAndSettle();
   expect(find.text('細分化'),findsOneWidget);
   await t.enterText(find.byType(TextField).at(0),'1.2');
   await t.enterText(find.byType(TextField).at(1),'2');
   await t.tap(find.text('確定'));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-out-2')));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-in-1-0')));await t.pumpAndSettle();
   expect(find.text('出力：42 頂点・80 三角面'),findsOneWidget);
   await t.tap(find.text('グループを保存'));await t.pumpAndSettle();
   expect(saved!.node(2).a,[1.2,2,0]);
 });
}
