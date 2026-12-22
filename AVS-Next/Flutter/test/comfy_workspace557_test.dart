import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/comfy_workspace557.dart';
import 'package:avs_next/workflow_canvas435.dart';

void main(){
 test('Run routes existing API graph formats, never empty or malformed JSON',(){
  String graph(List<String> types)=>jsonEncode({for(var i=0;i<types.length;i++)'$i':{'class_type':types[i],'inputs':<String,dynamic>{}}});
  expect(comfyRunRoute557(''),ComfyRunRoute557.invalid);
  expect(comfyRunRoute557('{}'),ComfyRunRoute557.invalid);
  expect(comfyRunRoute557('{"1":1}'),ComfyRunRoute557.invalid);
  expect(comfyRunRoute557(graph(['EmptyImage','SaveImage'])),ComfyRunRoute557.compatible);
  expect(comfyRunRoute557(graph(['CheckpointLoaderSimple','KSampler','SaveImage'])),ComfyRunRoute557.diffusion);
  expect(comfyRunRoute557(graph(['KSampler','SaveImage','SaveImage'])),ComfyRunRoute557.batch);
  expect(comfyRunRoute557(jsonEncode({'prompt':jsonDecode(graph(['SaveImage']))})),ComfyRunRoute557.compatible);
 });
 testWidgets('bounded graph remains mounted while opening utility panels and switching official mode',(tester)async{
  final controller=TextEditingController(text:jsonEncode({'1':{'class_type':'EmptyImage','inputs':{'width':256,'height':256,'batch_size':1,'color':0}},'2':{'class_type':'SaveImage','inputs':{'images':['1',0],'filename_prefix':'AVS'}}}));
  var runs=0,stops=0;
  const graphKey=ValueKey('test-graph');
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:ComfyWorkspace557(enabled:true,run:()=>runs++,runLabel:'互換',active:true,progress:.5,stop:()=>stops++,status:'実行中',resultCount:0,preset:(){},runActions:const [Text('実行選択')],templates:const [Text('テンプレート内容')],settings:const [Text('設定内容')],advanced:const [Text('JSON内容')],results:const [Text('結果内容')],nativeCanvas:WorkflowCanvas435(key:graphKey,controller:controller,enabled:true,fillViewport:true),officialCanvas:const Center(child:Text('公式GUIテスト'))))));
  await tester.pump();
  expect(tester.takeException(),isNull);
  final state=tester.state(find.byKey(graphKey));
  expect(find.byType(InteractiveViewer),findsOneWidget);
  await tester.tap(find.byKey(const ValueKey('comfy-run557')));await tester.pump();expect(runs,1);
  await tester.tap(find.byTooltip('中断'));await tester.pump();expect(stops,1);
  await tester.tap(find.byTooltip('設定・拡張機能'));await tester.pump();expect(find.text('設定内容'),findsOneWidget);
  expect(tester.state(find.byKey(graphKey)),same(state));
  await tester.tap(find.byTooltip('パネルを閉じる'));await tester.pump();expect(find.text('設定内容'),findsNothing);
  await tester.tap(find.text('Graph / 公式GUI ▾'));await tester.pump();expect(find.text('公式GUIテスト'),findsOneWidget);
  await tester.tap(find.text('公式 ComfyUI ▾'));await tester.pump();await tester.pump(const Duration(milliseconds:350));await tester.tap(find.text('戻る'));await tester.pump();await tester.pump(const Duration(milliseconds:350));
  expect(tester.state(find.byKey(graphKey)),same(state));expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox.shrink());controller.dispose();
 });
 testWidgets('narrow dock fits graph and optional settings panel',(tester)async{
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Align(alignment:Alignment.topLeft,child:SizedBox(width:320,height:300,child:ComfyWorkspace557(enabled:true,run:(){},runLabel:'互換',active:false,stop:(){},status:'',resultCount:0,preset:(){},runActions:const [],templates:const [],settings:const [Text('設定内容')],advanced:const [],results:const [],nativeCanvas:const ColoredBox(color:Colors.black),officialCanvas:const SizedBox.shrink()))))));
  await tester.tap(find.byTooltip('設定'));await tester.pump();expect(find.text('設定内容'),findsOneWidget);expect(tester.takeException(),isNull);
 });
}
