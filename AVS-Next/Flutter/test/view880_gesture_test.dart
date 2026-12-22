import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
void main(){
 testWidgets('edit selection circle and lasso use the same viewport gesture routes',(t)async{
   await t.binding.setSurfaceSize(const Size(1280,900));
   addTearDown(()=>t.binding.setSurfaceSize(null));
   await t.pumpWidget(MaterialApp(home:Scaffold(body:MeshEditor(initial:MeshDocument.createPrimitive842('cube'),
     onApply:(_) async {},workbenchOutliner:const Text('Outliner')))));
   await t.pumpAndSettle();
   final vp=find.byWidgetPredicate((e)=>e is GestureDetector&&e.onSecondaryTapUp!=null&&e.onPanStart!=null).first;
   final box=t.getRect(vp);
   await t.tapAt(box.center);await t.sendKeyEvent(LogicalKeyboardKey.tab);await t.pumpAndSettle();
   await t.sendKeyEvent(LogicalKeyboardKey.keyC);await t.pumpAndSettle();
   expect(find.textContaining('サークル選択 C'),findsOneWidget);
   final drag=await t.startGesture(box.center-const Offset(102,68),kind:PointerDeviceKind.mouse);
   await drag.moveBy(const Offset(190,120));await drag.up();await t.pumpAndSettle();
   expect(find.textContaining('サークル選択 C'),findsNothing);
   final menu=await t.startGesture(box.center,kind:PointerDeviceKind.mouse,buttons:kSecondaryMouseButton);
   await menu.up();await t.pumpAndSettle();
   await t.tap(find.text('なげなわ選択').last);await t.pumpAndSettle();
   expect(find.textContaining('なげなわ選択 • ドラッグ'),findsOneWidget);
   await t.sendKeyEvent(LogicalKeyboardKey.escape);await t.pumpAndSettle();
   expect(find.textContaining('なげなわ選択 • ドラッグ'),findsNothing);
 });
}
