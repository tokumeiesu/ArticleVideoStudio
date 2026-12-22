
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument withGraph(GeometryGraph849 g)=>MeshDocument.initial().edit(primitive:'cube')
  .withModifiers([MeshModifier('geometry_nodes849',offset:0,count:1,graph849:g)]);
void main(){
  test('subdivision is simple and non-destructive; Level 0 and save round-trip',(){
    var g=GeometryGraph849.initial().add(GeometryKind849.subdivide_mesh,const Offset(40,220)).link(2,1,0);
    expect(withGraph(g).vertices.length,8);
    expect(withGraph(g).evaluated.vertices.length,38);
    expect(withGraph(g).evaluated.faces.length,72);
    g=g.set(g.node(2).copy(a:[2,0,0]));
    final restored=MeshDocument.parse(jsonDecode(jsonEncode(withGraph(g).toJson())));
    expect(restored.evaluated.vertices.length,146);
    expect(restored.evaluated.faces.length,288);
    expect(restored.evaluated.vertices.take(8),restored.vertices);
    final zero=withGraph(g.set(g.node(2).copy(a:[0,0,0]))).evaluated;
    expect(zero.vertices,restored.vertices);
    expect(zero.faces,restored.faces);
    expect(()=>g.set(g.node(2).copy(a:[1.5,0,0])),throwsFormatException);
    expect(()=>withGraph(g.set(g.node(2).copy(a:[6,0,0]))).evaluated,throwsFormatException);
  });
  testWidgets('Add Subdivide Mesh, link mesh, change Level and save in actual editor',(t)async{
    await t.binding.setSurfaceSize(const Size(1100,740));addTearDown(()=>t.binding.setSurfaceSize(null));
    GeometryGraph849? saved;
    await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
      saved=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(initial:GeometryGraph849.initial(),preview:(g)=>withGraph(g).evaluated));
    },child:const Text('OPEN')))));
    await t.tap(find.text('OPEN'));await t.pumpAndSettle();
    await t.tap(find.byTooltip('ノードを追加'));await t.pumpAndSettle();
    await t.tap(find.text('メッシュ細分化'));await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('geometry849-out-2')));await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('geometry849-in-1-0')));await t.pumpAndSettle();
    expect(find.text('出力：38 頂点・72 三角面'),findsOneWidget);
    await t.tap(find.byTooltip('レベルを上げる'));await t.pumpAndSettle();
    expect(find.text('出力：146 頂点・288 三角面'),findsOneWidget);
    await t.tap(find.text('グループを保存'));await t.pumpAndSettle();
    expect(saved!.node(2).a[0],2);
  });
}
