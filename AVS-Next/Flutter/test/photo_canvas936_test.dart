import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/photo_canvas_warp936.dart';
import '../lib/photo_graphic_canvas936.dart';
import '../lib/photo_graphic930.dart';
void main(){
 testWidgets('puppet pins are added and dragged on the host canvas, not a dialog', (tester)async{
  var closed=false,writes=0;
  final s=PhotoWarp936('puppet','id','file',42,3,(w:16,h:16,rgba:Uint8List(1024)),
   valid:()=>false,preview:(_,_)=>fail('invalid revision must not preview'),save:(_)async{writes++;},close:(_){closed=true;});
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Column(children:[PhotoWarpBar936(s),sized(PhotoWarpOverlay936(s,norm,denorm))]))));
  final o=tester.getTopLeft(find.byType(PhotoWarpOverlay936));
  await tester.tapAt(o+const Offset(30,30));await tester.tapAt(o+const Offset(66,40));await tester.pump();
  expect(s.pins.length,2);
  await tester.dragFrom(o+const Offset(66,40),const Offset(31,20));await tester.pump();
  expect(s.changed,true);
  expect(find.byType(AlertDialog),findsNothing);
  await tester.tap(find.text('キャンセル (Esc)'));await tester.pump(const Duration(milliseconds:120));
  expect(closed,true);expect(writes,0);
 });
 testWidgets('shape drag is normalized on canvas and applies once', (tester)async{
  PhotoGraphic930? applied;var close=0;
  final s=PhotoGraphicCanvas936(const PhotoGraphic930(kind:'ellipse'),'f',null,2,4,()=>true,(g)async{applied=g;},(_)=>close++);
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Column(children:[PhotoGraphicBar936(s),sized(PhotoGraphicOverlay936(s,norm,denorm))]))));
  final o=tester.getTopLeft(find.byType(PhotoGraphicOverlay936));
  await tester.dragFrom(o+const Offset(27,30),const Offset(48,33));await tester.pump();
  expect(s.g.valid,true);
  expect(s.g.anchor.first.p,const Offset(.27,.30));
  expect(find.byType(AlertDialog),findsNothing);
  await tester.tap(find.text('適用'));await tester.pumpAndSettle();
  expect(applied?.kind,'ellipse');expect(close,1);
 });
}
Widget sized(Widget w)=>SizedBox(width:100,height:100,child:w);
Offset norm(Offset p)=>p/100;
Offset denorm(Offset p)=>p*100;
