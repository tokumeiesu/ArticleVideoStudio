import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/nomad_iconography896.dart';

void main(){
 test('center flip recognises only the six snapped views and is opt-in',(){
  expect(nomadFlip940(0,0,false),isNull);
  expect(nomadFlip940(20,0,true),isNull);
  expect(nomadFlip940(0,12,true),isNull);
  for(final (pitch,yaw,p,y) in <(double,double,double,double)>[
   (0,0,0,180),(0,180,0,0),(0,90,0,-90),(0,-90,0,90),(90,0,-90,0),(-90,0,90,0),
  ]){expect(nomadFlip940(pitch,yaw,true),(p,y));}
 });
 testWidgets('face does not flip; opt-in center flips, long press does not', (t) async {
  var view=(0.0,0.0);var opens=0;
  Future<void> load(bool flip) async {await t.pumpWidget(MaterialApp(home:Center(child:nomadViewCube896(
    pitch:0,yaw:0,enabled:true,flip180:flip,
    orient:(a,b)=>view=(a,b),open:()=>opens++,
  ))));}
  final cube=find.byKey(const ValueKey('nomad-941-cube'));
  await load(false);
  final origin=t.getTopLeft(cube);
  await t.tapAt(origin+const Offset(36,32));expect(view,(0.0,0.0));
  await load(true);
  await t.tapAt(origin+const Offset(20,19));expect(view,(0.0,0.0));
  await t.longPressAt(origin+const Offset(36,32));expect(view,(0.0,0.0));
  await t.tapAt(origin+const Offset(36,32));expect(view,(0.0,180.0));
  await t.tap(find.byKey(const ValueKey('nomad-896-cube-menu')));expect(opens,1);
 });
 testWidgets('horizontal and vertical pan never trigger snap', (t) async {
   var turn=Offset.zero,snaps=0;
   await t.pumpWidget(MaterialApp(home:Center(child:nomadViewCube896(
     pitch:0,yaw:0,enabled:true,flip180:true,orient:(_,__)=>snaps++,orbit:(d)=>turn+=d,open:(){}))));
   final target=find.byKey(const ValueKey('nomad-941-cube'));
   await t.drag(target,const Offset(42,26));
   expect(turn.dx,greaterThan(0));expect(turn.dy,greaterThan(0));expect(snaps,0);
 });
}
