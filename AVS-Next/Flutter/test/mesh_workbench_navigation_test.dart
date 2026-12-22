import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
 test('ring inverse projection and signed wrap',(){
  const r=MeshRotationRing(Offset(200,200),Offset(65,15),Offset(-20,35));
  for(var i=-180;i<=180;i++){final a=i*math.pi/180;expect(meshWrappedAngle(r.angle(r.at(a))!-a),closeTo(0,1e-9));}
  expect(meshWrappedAngle(-358*math.pi/180),closeTo(2*math.pi/180,1e-9));
  expect(meshRingHit([r],r.at(.7)),0);expect(meshRingHit([r],r.origin),isNull);
  const edge=MeshRotationRing(Offset.zero,Offset(60,0),Offset(15,0));expect(edge.angle(const Offset(10,0)),isNull);expect(meshRingHit([edge],const Offset(10,0)),isNull);
 });
 test('frame selected centers without changing the stored document',(){
  final doc=MeshDocument.initial(),before=doc.toJson();const view=MeshView(pitch:25,yaw:35,pan:Offset(300,-200));const size=Size(800,600);
  final framed=meshFrameView(doc,view,size,ids:{0});final p=framed.project(framed.transform(doc.transform(doc.vertices[0])),size);expect((p-size.center(Offset.zero)).distance,lessThan(1e-8));expect(framed.pitch,view.pitch);expect(framed.yaw,view.yaw);expect(doc.toJson(),before);
 });
 testWidgets('N sidebar stays in the viewport and T remains independent',(tester)async{
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:MeshEditor(initial:MeshDocument.initial(),onApply:(_)async{},workbenchOutliner:const Text('Scene tree'),workbenchPose:const Text('Pose'),workbenchRender:const Text('Camera')))));
  await tester.pumpAndSettle();await tester.tapAt(const Offset(270,220));await tester.sendKeyEvent(LogicalKeyboardKey.keyN);await tester.pumpAndSettle();expect(find.text('アイテム / 変形'),findsOneWidget);expect(find.text('Scene tree'),findsOneWidget);await tester.sendKeyEvent(LogicalKeyboardKey.keyT);await tester.pumpAndSettle();expect(find.text('アイテム / 変形'),findsOneWidget);await tester.sendKeyEvent(LogicalKeyboardKey.keyN);await tester.pumpAndSettle();expect(find.text('アイテム / 変形'),findsNothing);expect(tester.takeException(),isNull);
 });
}
