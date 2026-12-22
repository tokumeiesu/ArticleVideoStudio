
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/nomad_iconography896.dart';

void main(){
 testWidgets('face shortcuts support mouse and touch, full menu, and lockout', (tester) async {
   final events=<(double,double)>[];
   var menus=0;
   Future<void> mount(bool enabled,{double pitch=0,double yaw=0})=>tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(
     child:nomadViewCube896(pitch:pitch,yaw:yaw,enabled:enabled,
       orient:(a,b)=>events.add((a,b)),open:()=>menus++),
   ))));
   final cube=find.byKey(const ValueKey('nomad-941-cube'));
   final menu=find.byKey(const ValueKey('nomad-896-cube-menu'));
   Offset projectedCenter()=>tester.getTopLeft(cube)+const Offset(36,32);
   // Only visible faces have hit areas. Turn the camera to show each of the
   // three faces and use the position corresponding to the painted projection.
   for(final (pitch,yaw,device) in [(0.0,0.0,PointerDeviceKind.touch),(0.0,90.0,PointerDeviceKind.mouse),(90.0,0.0,PointerDeviceKind.touch)]){
     await mount(true,pitch:pitch,yaw:yaw);
     await tester.tapAt(projectedCenter(),kind:device);
     expect(events.last,(pitch,yaw));
   }
   await tester.tap(menu,kind:PointerDeviceKind.mouse);
   expect(menus,1);expect(events.length,3);
   await tester.longPressAt(projectedCenter());
   expect(menus,1);expect(events.length,3); // Long press does not masquerade as a tap or menu key.
   await mount(false);
   await tester.tapAt(projectedCenter());
   await tester.tapAt(tester.getCenter(menu));
   expect(events.length,3);expect(menus,1);
 });
 testWidgets('known glyphs are vectors, unknown tools use the requested fallback', (tester) async {
   final names=['Clay','Brush','Move','Drag','Smooth','Flatten','Pinch','Group','Hide'];
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:Row(children:[
     for(final name in names) nomadToolGlyph896(name,Icons.abc,Colors.amber),
     nomadToolGlyph896('unknown',Icons.view_quilt,Colors.white),
   ]))));
   expect(find.byIcon(Icons.abc),findsOneWidget); // Group does not alias Face Group.
   expect(find.byIcon(Icons.view_quilt),findsOneWidget);
   expect(tester.takeException(),isNull);
 });
}

