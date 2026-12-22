import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument configured(MeshDocument source,GeometryGraph849 graph)=>source.withModifiers([
 MeshModifier('geometry_nodes849',offset:0,count:1,graph849:graph),
]);
GeometryGraph849 pipeline({bool random=false,double seed=12,bool explicit=true}){
 var g=GeometryGraph849.initial()
   .add(GeometryKind849.grid,const Offset(20,220))
   .add(random?GeometryKind849.distribute_points_on_faces:GeometryKind849.mesh_to_points,const Offset(220,220))
   .add(GeometryKind849.cube,const Offset(220,380))
   .add(GeometryKind849.instance_on_points,const Offset(420,220))
   .add(GeometryKind849.realize_instances,const Offset(620,220));
 g=g.set(g.node(2).copy(b:[2,2,0])).set(g.node(4).copy(a:[.3,.3,.3]));
 if(random)g=g.set(g.node(3).copy(a:[2,0,0],b:[seed,0,0]));
 return g.link(2,3,0).link(3,5,0).link(4,5,1).link(5,6,0).link(explicit?6:5,1,0);
}

void main(){
 test('vertex points instance on each corner, collapse only in realized result',(){
   final source=MeshDocument.initial().edit(primitive:'cube');
   final a=configured(source,pipeline()),b=configured(source,pipeline(explicit:false));
   expect(a.vertices.length,8);expect(a.evaluated.vertices.length,32);expect(a.evaluated.faces.length,48);
   expect(a.evaluated.vertices,b.evaluated.vertices);
   final roundtrip=MeshDocument.parse(jsonDecode(jsonEncode(a.toJson())));
   expect(roundtrip.evaluated.vertices,a.evaluated.vertices);
   final baked=roundtrip.applyFirstModifier();expect(baked.modifiers,isEmpty);expect(baked.faces,roundtrip.evaluated.faces);
   expect(()=>configured(source,pipeline().link(3,1,0)),throwsFormatException);
 });

 test('seeded area distribution is deterministic while different seeds move centers',(){
   final source=MeshDocument.initial().edit(primitive:'cube');
   List<List<double>> v(double seed)=>configured(source,pipeline(random:true,seed:seed)).evaluated.vertices;
   final a=v(12);expect(a.length,64);expect(a,v(12));expect(a,isNot(v(13)));
   expect(a.every((p)=>p[0].abs()<=1.15&&p[1].abs()<=1.15&&p[2].abs()<=.15),isTrue);
   var g=pipeline(random:true);
   g=g.set(g.node(2).copy(a:[8,8,1])).set(g.node(3).copy(a:[128,0,0]));
   expect(()=>configured(source,g),throwsFormatException);
 });

 testWidgets('modifier graph reopens with typed instance sockets and sows/render evaluates once connected',(t)async{
   await t.binding.setSurfaceSize(const Size(1150,760));
   addTearDown(()=>t.binding.setSurfaceSize(null));
   final source=MeshDocument.initial().edit(primitive:'cube');
   final inbound=pipeline().link(0,1,0);
   GeometryGraph849? saved;
   await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(onPressed:()async{
      saved=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(
        initial: inbound,preview:(g)=>configured(source,g).evaluated));
   },child:const Text('OPEN')))));
   await t.tap(find.text('OPEN'));await t.pumpAndSettle();
   expect(find.text('出力：8 頂点・12 三角面'),findsOneWidget);
   expect(find.text('ポイントにインスタンス作成'),findsOneWidget);
   expect(find.text('●  インスタンス用メッシュ'),findsOneWidget);
   await t.tap(find.byKey(const ValueKey('geometry849-out-6')));await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('geometry849-in-1-0')));await t.pumpAndSettle();
   expect(find.text('出力：32 頂点・48 三角面'),findsOneWidget);
   await t.tap(find.text('グループを保存'));await t.pumpAndSettle();
   expect(saved!.node(1).inputs,[6]);
 });
}
