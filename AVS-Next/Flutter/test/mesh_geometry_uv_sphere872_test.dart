import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument attach(MeshDocument base,GeometryGraph849 graph,{bool enabled=true})=>base.withModifiers([
  MeshModifier('geometry_nodes849',offset:0,count:1,enabled:enabled,graph849:graph)
]);

void main(){
 test('UV Sphere owns seam UVs, closed outward triangles and a nondestructive graph',(){
   final base=MeshDocument.initial().edit(primitive:'cube');
   final init=GeometryGraph849.initial().add(GeometryKind849.uv_sphere,const Offset(30,120));
   final graph=init.set(init.node(2).copy(b:[8,4,1.5])).link(2,1,0);
   final asset=attach(base,graph);
   final reopened=MeshDocument.parse(jsonDecode(jsonEncode(asset.toJson())));
   final baked=reopened.applyFirstModifier();
   final result=reopened.evaluated;
   expect(asset.vertices,base.vertices);
   expect(result.vertices.length,26);
   expect(result.faces.length,48);
   expect(result.vertices.first,[0,1.5,0]);
   expect(result.vertices.last,[0,-1.5,0]);
   for(final v in result.vertices){expect(math.sqrt(v.fold(0.0,(a,b)=>a+b*b)),closeTo(1.5,1e-10));}
   final edgeCounts=<(int,int),int>{};
   for(final f in result.faces){
     expect(MeshDocument.dot(MeshDocument.normal(result.vertices,f),result.vertices[f[0]]),greaterThan(0));
     for(var i=0;i<3;i++){
       final a=f[i],b=f[(i+1)%3],key=(math.min(a,b),math.max(a,b));
       edgeCounts[key]=(edgeCounts[key]??0)+1;
     }
   }
   expect(edgeCounts.values.every((x)=>x==2),isTrue);
   expect(result.uv!.length,144);
   expect(result.uv!.first,const Offset(.0625,1));
   expect(result.uv![23],const Offset(1,.75));
   expect(baked.modifiers,isEmpty);
   expect(baked.faces,result.faces);
   expect(attach(base,graph,enabled:false).evaluated.vertices,base.vertices);
   expect(()=>graph.set(graph.node(2).copy(b:[128,128,1])),throwsFormatException);
   expect(()=>graph.set(graph.node(2).copy(b:[8.5,4,1])),throwsFormatException);
 });
 testWidgets('UV Sphere node editor adds, edits three Blender inputs, wires and saves', (t) async{
   await t.binding.setSurfaceSize(const Size(1100,740));
   addTearDown(()=>t.binding.setSurfaceSize(null));
   final base=MeshDocument.initial().edit(primitive:'cube');
   GeometryGraph849? saved;
   await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
     saved=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(initial:GeometryGraph849.initial(),preview:(g)=>attach(base,g).evaluated));
   },child:const Text('OPEN')))));
   await t.tap(find.text('OPEN'));await t.pumpAndSettle();
   await t.tap(find.byTooltip('ノードを追加'));await t.pumpAndSettle();
   await t.tap(find.text('UV球'));await t.pumpAndSettle();
   await t.tap(find.text('値を編集'));await t.pumpAndSettle();
   expect(find.text('セグメント'),findsOneWidget);expect(find.text('リング'),findsOneWidget);expect(find.text('半径'),findsOneWidget);
   await t.enterText(find.byType(TextField).at(0),'8');
   await t.enterText(find.byType(TextField).at(1),'4');
   await t.enterText(find.byType(TextField).at(2),'1.5');
   await t.tap(find.text('確定'));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-out-2')));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-in-1-0')));await t.pumpAndSettle();
   expect(find.text('出力：26 頂点・48 三角面'),findsOneWidget);
   await t.tap(find.text('グループを保存'));await t.pumpAndSettle();
   expect(saved!.node(2).b,[8,4,1.5]);
 });
}
