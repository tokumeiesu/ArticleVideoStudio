import 'dart:ui' show PointerDeviceKind;
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mesh_sculpt_test.dart' show sheet;

void main(){
  test('Clay builds and subtracts toward the selected tangent plane', (){
    final d=sheet(),b=MeshSculpt(d);
    final positive=b.dab(0,[0,0,0],mode:MeshSculptMode.clay);
    final negative=b.dab(0,[0,0,0],mode:MeshSculptMode.claySub);
    final draw=b.dab(0,[0,0,0],mode:MeshSculptMode.draw);
    expect(positive.vertices[4][2],greaterThan(0));
    expect(negative.vertices[4][2],lessThan(0));
    expect(positive.vertices[4][2],isNot(closeTo(draw.vertices[4][2],1e-8)));
  });

  testWidgets('Nomad touch Clay, mouse Sub, two fingers and project history', (t) async {
    final s=sheet();
    final saved=<MeshDocument>[];
    var undos=0,redos=0;
    await t.pumpWidget(MaterialApp(home:Scaffold(body:NomadSculptWorkspace893(
      source:s,initialView:const MeshView(),onApply:(mesh) async{saved.add(mesh);},
      onUndo:()=>undos++,onRedo:()=>redos++,
    ))));
    final region=find.byKey(const ValueKey('nomad-893-viewport'));
    final center=t.getCenter(region);
    expect(find.byKey(const ValueKey('nomad-radius893')),findsOneWidget);
    expect(find.byKey(const ValueKey('nomad-intensity893')),findsOneWidget);
    final first=await t.startGesture(center);
    await first.moveBy(const Offset(8,0));await t.pump();
    expect(saved,isEmpty);
    await first.up();await t.pumpAndSettle();
    expect(saved.single.vertices[4][2],greaterThan(0));
    await t.tap(find.byKey(const ValueKey('nomad-sub893')));await t.pumpAndSettle();
    final mouse=await t.startGesture(center,kind:PointerDeviceKind.mouse);
    await mouse.moveBy(const Offset(5,0));await mouse.up();await t.pumpAndSettle();
    expect(saved.length,2);
    expect(saved.last.vertices[4][2],lessThan(saved.first.vertices[4][2]));
    final a=await t.startGesture(center+const Offset(-30,0),pointer:57);
    final b=await t.startGesture(center+const Offset(30,0),pointer:58);
    await b.moveBy(const Offset(22,5));await a.up();await b.up();await t.pumpAndSettle();
    expect(saved.length,2);
    await t.tap(find.byKey(const ValueKey('nomad-undo893')));await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('nomad-redo893')));await t.pumpAndSettle();
    expect([undos,redos],[1,1]);
  });
}

