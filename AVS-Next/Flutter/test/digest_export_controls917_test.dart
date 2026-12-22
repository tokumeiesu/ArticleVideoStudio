import 'package:avs_next/digest_export_controls917.dart';
import 'package:avs_next/digest_export_range917.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder k(String key)=>find.byKey(ValueKey(key));
void main(){
 test('export range uses exact project ticks and shows milliseconds',(){
   expect(formatDigestExportTime917(544,240),'00:00:02.266');
   expect(formatDigestExportTime917(3600125,1000),'01:00:00.125');
   expect(formatDigestExportTime917(0,0),'—');
 });
 testWidgets('range is off by default and can be explicitly selected or cleared',(t)async{
   final modes=<bool>[],writes=<bool>[];
   bool on=false;
   await t.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(
     builder:(context,setState)=>Column(children:[
       DigestExportRangeControl917(digest:makeTestRange(),enabled:on,rate:1000,
         onChanged:(v){modes.add(v);setState(()=>on=v);}),
       ElevatedButton(onPressed:()=>writes.add(on),child:const Text('保存先を選ぶ')),
     ]),
   ))));
   final toggle=k('digest-export-917-toggle'),result=k('digest-export-917-range');
   expect(t.widget<CheckboxListTile>(toggle).value,false);
   expect(t.widget<Text>(result).data,contains('開始：00:00:07.200'));
   expect(t.widget<Text>(result).data,contains('終了：00:00:10.900'));
   expect(t.widget<Text>(result).data,contains('長さ：00:00:03.700'));
   expect(find.textContaining('ダイジェスト以外の素材も含まれます'),findsOneWidget);
   expect(modes,isEmpty);expect(writes,isEmpty);
   await t.tap(toggle);await t.pumpAndSettle();
   expect(t.widget<CheckboxListTile>(toggle).value,true);
   expect(modes,[true]);expect(writes,isEmpty);
   await t.tap(find.text('保存先を選ぶ'));await t.pumpAndSettle();
   expect(writes,[true]);
   await t.tap(toggle);await t.pumpAndSettle();
   expect(t.widget<CheckboxListTile>(toggle).value,false);
   expect(modes,[true,false]);expect(writes,[true]);
 });
 testWidgets('no selected digest cannot enable range or change normal export',(t)async{
   var calls=0;
   await t.pumpWidget(MaterialApp(home:Scaffold(body:DigestExportRangeControl917(
     digest:null,enabled:true,rate:1000,onChanged:(_)=>calls++))));
   final toggle=k('digest-export-917-toggle');
   expect(t.widget<CheckboxListTile>(toggle).value,false);
   expect(t.widget<CheckboxListTile>(toggle).onChanged,isNull);
   expect(k('digest-export-917-range'),findsNothing);
   await t.tap(toggle);await t.pumpAndSettle();
   expect(calls,0);
 });
}
DigestExportRange917 makeTestRange()=>const DigestExportRange917(7200,10900);
