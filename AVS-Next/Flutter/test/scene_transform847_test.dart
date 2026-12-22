import 'dart:ui' as ui;
import 'package:avs_next/core.dart';
import 'package:avs_next/mesh_editor.dart' show MeshView;
import 'package:avs_next/scene_object_transform.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
Finder key(String k)=>find.byKey(ValueKey(k));
void main(){
 const p=SceneViewProjection([0,0,0],1,MeshView(yaw:33,pitch:-23));
 const size=Size(800,450);
 const origin=<double>[0,0,0];
 test('free move exactly follows screen while retaining view depth; free rotation uses view normal',(){
   const d=Offset(70,-45);
   final v=p.screenMove847(origin,size,d)!,n=p.viewAxis847(origin,size)!;
   final screen=p.world(v,size)-p.world(origin,size);
   expect((screen-d).distance,lessThan(1e-9));
   expect(v[0]*n[0]+v[1]*n[1]+v[2]*n[2],closeTo(0,1e-9));
   expect((p.world(n,size)-p.world(origin,size)).distance,lessThan(1e-9));
   final cmd=sceneGroupTransformCommand('f',12,['m'],'move',null,1,origin,vector:v)!;
   expect(cmd['operation'],'move_vector');expect(cmd['vector'],v);
   expect(sceneGroupTransformCommand('f',12,['m'],'rotate',null,40,origin,vector:n)!['operation'],'rotate_axis');
   expect(sceneGroupTransformCommand('f',12,['m'],'move',0,1,origin,vector:v),isNull);
 });
 testWidgets('G/R/X/local, touch numeric, cancel, and identity change share one command interface',(tester)async{
   final poses=<Json>[],previews=<Json>[];
   final keyG=GlobalKey<SceneObjectTransformOverlayState>();
   final focus=FocusNode();addTearDown(focus.dispose);
   Widget build(String identity)=>MaterialApp(home:Scaffold(body:Focus(
     focusNode:focus,onKeyEvent:(_,e)=>keyG.currentState?.key(e)??KeyEventResult.ignored,
     child:SceneObjectTransformOverlay(key:keyG,projection:p,
       target:SceneObjectTransformTarget(identity:identity,origin:origin,orientation:const [0,0,45],operations:const {'move','rotate','scale'},
         command:(op,a,v)=>sceneGroupTransformCommand('f',12,['m'],op,a,v,origin),
         extended:(op,a,v,local,vector)=>sceneGroupTransformCommand('f',12,['m'],op,a,v,origin,local:local,vector:vector)),
       requestFocus:focus.requestFocus,onCommit:poses.add,onPreview:(_,x){if(x!=null)previews.add(x);},
     ))));
   await tester.pumpWidget(build('original'));focus.requestFocus();await tester.pump();
   await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
   await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
   await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
   await tester.sendKeyEvent(LogicalKeyboardKey.digit2,character:'2');
   await tester.sendKeyEvent(LogicalKeyboardKey.enter);
   expect(poses.single['operation'],'move_x');expect(poses.single['amount'],2);expect(poses.single['local'],true);
   await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
   await tester.sendKeyEvent(LogicalKeyboardKey.digit9,character:'9');
   await tester.sendKeyEvent(LogicalKeyboardKey.escape);
   expect(poses,hasLength(1));
   expect(previews.any((x)=>x['operation']=='rotate_axis'),isTrue);
   await tester.pumpAndSettle();
   await tester.tap(key('blender-shelf-scale'),kind:ui.PointerDeviceKind.touch);await tester.pump();
   await tester.tap(key('transform-input847'),kind:ui.PointerDeviceKind.touch);await tester.pumpAndSettle();
   await tester.enterText(key('transform-value847'),'1.5');await tester.pump();
   await tester.tap(key('transform-commit847'),kind:ui.PointerDeviceKind.touch);
   expect(poses.last['operation'],'scale_uniform');expect(poses.last['amount'],1.5);expect(poses,hasLength(2));
   focus.requestFocus();await tester.pump();
   await tester.sendKeyEvent(LogicalKeyboardKey.keyG);await tester.pumpWidget(build('changed'));
   await tester.sendKeyEvent(LogicalKeyboardKey.enter);expect(poses,hasLength(2));
   expect(tester.takeException(),isNull);
 });
}

