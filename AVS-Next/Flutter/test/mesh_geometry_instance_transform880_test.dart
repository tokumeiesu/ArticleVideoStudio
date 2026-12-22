
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument apply(GeometryGraph849 g)=>MeshDocument.initial().edit(primitive:'cube')
  .withModifiers([MeshModifier('geometry_nodes849',offset:0,count:1,graph849:g)]);

GeometryGraph849 graph()=>GeometryGraph849.initial()
  .add(GeometryKind849.instance_on_points,const Offset(40,200))
  .add(GeometryKind849.scale_instances,const Offset(240,200)).link(2,3,0)
  .add(GeometryKind849.translate_instances,const Offset(440,200)).link(3,4,0).link(4,1,0);

void main(){
  test('rotated instances retain their basis after global scaling and save/reopen',(){
    var g=graph();
    g=g.set(g.node(2).copy(b:[0,90,0],c:[.25,.25,.25]))
       .set(g.node(3).copy(a:[2,1,1],b:[1,0,0],c:[0,1,1]))
       .set(g.node(4).copy(a:[1,0,0]));
    final doc=MeshDocument.parse(jsonDecode(jsonEncode(apply(g).toJson())));
    final p=doc.vertices.first,r=doc.evaluated.vertices.first;
    expect(doc.evaluated.vertices.length,64);
    expect(r[0],closeTo(2*p[0]+.5*p[2]-1,1e-9));
    expect(r[1],closeTo(1.25*p[1],1e-9));
    expect(r[2],closeTo(p[2]-.25*p[0]-.25,1e-9));
    final local=apply(g.set(g.node(3).copy(c:[1,1,1]))).evaluated.vertices.first;
    expect(local[0],closeTo(p[0]+.25*p[2],1e-9));
    expect(local[2],closeTo(p[2]-.5*p[0]-.25,1e-9));
  });
  testWidgets('Instance Scale/Center/Local Space are editable in the shared node GUI',(t)async{
    await t.binding.setSurfaceSize(const Size(1100,740));addTearDown(()=>t.binding.setSurfaceSize(null));
    GeometryGraph849? saved;
    await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
      saved=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(initial:graph(),preview:(g)=>apply(g).evaluated));
    },child:const Text('OPEN')))));
    await t.tap(find.text('OPEN'));await t.pumpAndSettle();
    await t.tap(find.text('値を編集').at(1));await t.pumpAndSettle();
    await t.tap(find.text('ローカル空間'));await t.pumpAndSettle();
    final x=find.widgetWithText(TextField,'X');
    await t.enterText(x.first,'1.5');await t.enterText(x.last,'1');
    await t.tap(find.text('確定'));await t.pumpAndSettle();
    await t.tap(find.text('グループを保存'));await t.pumpAndSettle();
    expect(saved!.node(3).a[0],1.5);expect(saved!.node(3).b[0],1);expect(saved!.node(3).c[0],0);
  });
}
