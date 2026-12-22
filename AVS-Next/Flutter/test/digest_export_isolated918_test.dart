import 'package:avs_next/digest_export_controls917.dart';
import 'package:avs_next/digest_export_range917.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder k(String key)=>find.byKey(ValueKey(key));
void main(){
 for(final scenario in ['switch-modes','unavailable','becomes-stale','no-selection']){
   testWidgets('digest isolation modes: $scenario',(t)async{
     var rangeMode=scenario=='unavailable',isolated=false;
     String? reason=scenario=='unavailable'?'対応する素材の配置が変更されました。':null;
     final callbacks=<bool>[],writes=<String>[];
     late StateSetter update;
     await t.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(
       builder:(context,setState){
         update=setState;
         return Column(children:[
           DigestExportRangeControl917(
             digest:scenario=='no-selection'?null:const DigestExportRange917(7200,10900),
             rate:1000,enabled:rangeMode,isolated:isolated,isolationError:reason,
             onChanged:(v)=>update((){rangeMode=v;if(!v)isolated=false;}),
             onIsolatedChanged:scenario=='unavailable'?null:(v)=>update((){callbacks.add(v);isolated=v;})),
           ElevatedButton(onPressed:()=>writes.add(isolated?'isolated':rangeMode?'range':'default'),
             child:const Text('保存先を選ぶ')),
         ]);
       }
     ))));
     final range=k('digest-export-917-toggle'),isolate=k('digest-export-918-isolate'),
       why=k('digest-export-918-isolation-reason'),normal=k('digest-export-917-composition'),
       altern=k('digest-export-918-isolated-composition');
     expect(writes,isEmpty);expect(callbacks,isEmpty);
     if(scenario=='no-selection'){
       expect(isolate,findsNothing);
       expect(t.widget<CheckboxListTile>(range).onChanged,isNull);
       return;
     }
     if(scenario=='unavailable'){
       expect(t.widget<CheckboxListTile>(isolate).onChanged,isNull);
       expect(t.widget<Text>(why).data,contains(reason));
       expect(normal,findsOneWidget);expect(altern,findsNothing);
       return;
     }
     expect(t.widget<CheckboxListTile>(range).value,false);
     expect(t.widget<CheckboxListTile>(isolate).onChanged,isNull);
     await t.tap(range);await t.pumpAndSettle();
     expect(normal,findsOneWidget);
     expect(t.widget<CheckboxListTile>(isolate).value,false);
     expect(writes,isEmpty);
     await t.tap(isolate);await t.pumpAndSettle();
     expect(isolated,true);expect(callbacks,[true]);
     expect(normal,findsNothing);expect(altern,findsOneWidget);
     expect(find.textContaining('冒頭ナレーション'),findsOneWidget);
     expect(find.textContaining('それ以外の映像・画像・音声は含めません'),findsOneWidget);
     expect(writes,isEmpty);
     if(scenario=='becomes-stale'){
       update(()=>reason='ダイジェストの構成が変更されました。');await t.pumpAndSettle();
       expect(t.widget<CheckboxListTile>(isolate).value,true);
       expect(why,findsOneWidget);expect(altern,findsNothing);expect(normal,findsNothing);
       await t.tap(isolate);await t.pumpAndSettle();
       expect(isolated,false);expect(callbacks,[true,false]);
       expect(t.widget<CheckboxListTile>(isolate).onChanged,isNull);
       expect(normal,findsOneWidget);expect(writes,isEmpty);
       return;
     }
     await t.tap(find.text('保存先を選ぶ'));await t.pumpAndSettle();
     expect(writes,['isolated']);
     await t.tap(range);await t.pumpAndSettle();
     expect(t.widget<CheckboxListTile>(isolate).value,false);
     expect(t.widget<CheckboxListTile>(isolate).onChanged,isNull);
     expect(isolated,false);expect(writes,['isolated']);
   });
 }
}
