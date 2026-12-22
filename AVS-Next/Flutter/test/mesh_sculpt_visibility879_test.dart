import 'dart:ui' show PointerDeviceKind;

import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mesh_sculpt_faceset_edit878_test.dart' show row878;

void main(){
  testWidgets('Sculpt H, Shift+H, Alt+H and Invert Visible retain real face visibility with Undo',
      (tester)async{
    final s=row878().addMaterial(),d=s.geometry(s.vertices,s.faces,
      assignments:[1,1,0,0,2,2],logicalMapping:[[0,1],[2,3],[4,5]]);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()=>openMeshSculpt(context,d,const MeshView()),child:const Text('Sculpt'))))));
    await tester.tap(find.text('Sculpt'));await tester.pumpAndSettle();
    final viewport=find.byWidgetPredicate((w)=>w is CustomPaint&&w.foregroundPainter.runtimeType.toString()=='_SurfaceBrushOverlay');
    Future<void> menu(String action)async{
      await tester.tap(find.text('面セット ▾'));await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(action));await tester.tap(find.text(action));await tester.pumpAndSettle();
    }
    await menu('面セットを初期化…');
    await tester.tap(find.text('マテリアルごと'));await tester.pumpAndSettle();
    dynamic painter()=>tester.widget<CustomPaint>(viewport).painter;
    expect(painter().faceSets877,[2,2,1,1,3,3]);
    final box=tester.getRect(viewport);
    final edge=92*(box.width/960<box.height/540?box.width/960:box.height/540);
    final mouse=await tester.createGesture(kind:PointerDeviceKind.mouse);
    await mouse.addPointer(location:box.center);
    await mouse.moveTo(box.center-Offset(edge,0));await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyH);await tester.pumpAndSettle();
    expect(painter().hidden879,{2});
    await mouse.moveTo(box.center+Offset(edge,0));await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyH);await tester.pumpAndSettle();
    expect(painter().hidden879,{2,3});
    await menu('表示を反転');expect(painter().hidden879,{1});
    await mouse.moveTo(box.center-Offset(edge,0));await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);await tester.pumpAndSettle();
    expect(painter().hidden879,isEmpty);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);await tester.pumpAndSettle();
    expect(painter().isolated877,2);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);await tester.pumpAndSettle();
    expect(painter().isolated877,isNull);
    final undo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Undo');
    await tester.tap(undo);await tester.pumpAndSettle();expect(painter().isolated877,2);
    // Tap route uses the same visibility transition.
    await menu('面セットを隠す (H)');
    await tester.tapAt(box.center-Offset(edge,0));await tester.pumpAndSettle();
    expect(painter().hidden879,{1,2,3});
    await menu('すべて表示');expect(painter().hidden879,isEmpty);
    final apply=find.widgetWithText(FilledButton,'適用');
    expect(tester.widget<FilledButton>(apply).onPressed,isNull);
    await mouse.removePointer();
  });
}
