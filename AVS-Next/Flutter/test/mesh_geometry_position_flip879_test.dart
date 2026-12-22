
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument apply(GeometryGraph849 g)=>MeshDocument.initial().edit(primitive:'cube')
  .withModifiers([MeshModifier('geometry_nodes849',offset:0,count:1,graph849:g)]);

void main(){
  test('Flip then offset points and unrealized instance origins; save/reopen',(){
    var g=GeometryGraph849.initial()
      .add(GeometryKind849.flip_faces,const Offset(40,200))
      .add(GeometryKind849.mesh_to_points,const Offset(220,200))
      .add(GeometryKind849.set_position,const Offset(420,200)).link(3,4,0)
      .add(GeometryKind849.cube,const Offset(50,400))
      .add(GeometryKind849.instance_on_points,const Offset(230,400)).link(4,6,0).link(2,6,1)
      .add(GeometryKind849.set_position,const Offset(415,400)).link(6,7,0).link(7,1,0);
    g=g.set(g.node(4).copy(a:[0,0,1])).set(g.node(7).copy(a:[.5,1,0]));
    final src=apply(g),out=MeshDocument.parse(jsonDecode(jsonEncode(src.toJson()))).evaluated;
    expect(out.vertices.length,64);expect(out.faces.length,96);
    final p=src.vertices.first,actual=out.vertices.first;
    expect(actual,[2*p[0]+.5,2*p[1]+1,2*p[2]-1]);
    expect(out.faces.first,[src.faces.first[0],src.faces.first[2],src.faces.first[1]]);
    final unmodified=apply(g.link(0,6,1)).evaluated;
    expect(unmodified.vertices,out.vertices);
    expect(unmodified.faces.first,src.faces.first);
  });
  testWidgets('Set Position then Flip Faces through the Geometry Nodes editor', (t)async{
    await t.binding.setSurfaceSize(const Size(1100,740));addTearDown(()=>t.binding.setSurfaceSize(null));
    GeometryGraph849? saved;
    await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
      saved=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(
        initial:GeometryGraph849.initial(),preview:(g)=>apply(g).evaluated));
    },child:const Text('OPEN')))));
    await t.tap(find.text('OPEN'));await t.pumpAndSettle();
    for(final name in ['位置設定','面を反転']){
      await t.tap(find.byTooltip('ノードを追加'));await t.pumpAndSettle();
      await t.tap(find.text(name));await t.pumpAndSettle();
    }
    await t.tap(find.textContaining('オフセット  '));await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField,'Z'),'1');
    await t.tap(find.text('確定'));await t.pumpAndSettle();
    for(final (from,to) in [(2,3),(3,1)]){
      await t.tap(find.byKey(ValueKey('geometry849-out-$from')));await t.pumpAndSettle();
      await t.tap(find.byKey(ValueKey('geometry849-in-$to-0')));await t.pumpAndSettle();
    }
    await t.tap(find.text('グループを保存'));await t.pumpAndSettle();
    final src=apply(saved!),out=src.evaluated;
    expect(out.vertices.first[1],src.vertices.first[1]+1);
    expect(out.faces.first,[src.faces.first[0],src.faces.first[2],src.faces.first[1]]);
  });
}
