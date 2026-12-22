import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workflow_presets468.dart';

void main(){
 testWidgets('preset popup returns selected preset, cancel returns null, no implicit execution',(tester)async{
  final root=(await tester.runAsync(()=>Directory.systemTemp.createTemp('avs-preset469-')))!;
  final store=WorkflowPresetStore468(root);
  const value=WorkflowPreset468('saved music','ACE-Step 1.5','{"a":{"class_type":"ExampleAudioNode","inputs":{}}}','','rgb',256,128,'','');
  await tester.runAsync(()=>store.save(value));
  WorkflowPreset468? selected;
  var returned=0;
  var allow=true;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(onPressed:()async{
    selected=await showDialog<WorkflowPreset468>(context:context,barrierDismissible:false,builder:(_)=>WorkflowPresetDialog469(canEdit:()=>allow,capture:(_,__)=>value,storeOverride:store));returned++;
  },child:const Text('プリセット'))))));
  Future<void> open()async{
    await tester.tap(find.text('プリセット'));await tester.pump();
    for(var i=0;i<100&&find.text('saved music').evaluate().isEmpty;i++){await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:10)));await tester.pump();}
    await tester.pumpAndSettle();
    expect(find.text('saved music'),findsOneWidget);
  }
  try{
   expect(find.byType(WorkflowPresetDialog469),findsNothing);
   await open();await tester.tap(find.text('saved music'));await tester.pumpAndSettle();
   expect(selected?.toJson(),value.toJson());expect(returned,1);expect(find.byType(WorkflowPresetDialog469),findsNothing);
   await open();await tester.tap(find.byTooltip('閉じる'));await tester.pumpAndSettle();expect(selected,isNull);expect(returned,2);
   allow=false;await open();await tester.tap(find.text('saved music'));await tester.pump();expect(returned,2);
   await tester.tap(find.byTooltip('閉じる'));await tester.pumpAndSettle();expect(returned,3);expect(selected,isNull);
  }finally{await tester.runAsync(()=>root.delete(recursive:true));}
 });
}
