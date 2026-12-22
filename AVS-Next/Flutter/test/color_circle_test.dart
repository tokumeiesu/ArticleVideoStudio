import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/color_circle.dart';
void main(){
 test('hue quadrants and clamped saturation/value',(){
  expect(colorCircleHue(const Offset(1,0)),0);
  expect(colorCircleHue(const Offset(0,1)),90);
  expect(colorCircleHue(const Offset(-1,0)),180);
  expect(colorCircleHue(const Offset(0,-1)),270);
  const square=Rect.fromLTWH(10,10,100,100);
  expect(colorCircleSV(const Offset(10,10),square),const Offset(0,1));
  expect(colorCircleSV(const Offset(110,110),square),const Offset(1,0));
  expect(colorCircleSV(const Offset(200,-10),square),const Offset(1,1));
 });
 testWidgets('confirm keeps original alpha, cancel returns null',(tester)async{
  Color? result; var called=false;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(onPressed:()async{result=await showColorCircle(context,const Color(0x80123456));called=true;},child:const Text('open'))))));
  await tester.tap(find.text('open'));await tester.pumpAndSettle();
  await tester.tap(find.text('確定'));await tester.pumpAndSettle();expect(called,true);expect(result?.toARGB32(),0x80123456);
  await tester.tap(find.text('open'));await tester.pumpAndSettle();await tester.tap(find.text('キャンセル'));await tester.pumpAndSettle();expect(result,isNull);
 });
}
