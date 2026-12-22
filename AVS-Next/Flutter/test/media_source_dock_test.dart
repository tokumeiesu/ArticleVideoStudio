import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/media_source_dock.dart';
void main(){
 test('pool source filter follows supported media, not a second registry',(){
  Json asset(String kind,String path)=>{'id':'a','name':'Asset','kind':kind,'path':path};
  expect(poolMediaSourceCandidate(asset('image','a.PNG')),isTrue);
  expect(poolMediaSourceCandidate(asset('video','a.avi')),isTrue);
  expect(poolMediaSourceCandidate(asset('audio','a.opus')),isTrue);
  expect(poolMediaSourceCandidate(asset('video','a.mp4')),isFalse);
  expect(poolMediaSourceCandidate(asset('image','a.avi')),isFalse);
  expect(poolMediaSourceCandidate(asset('vector','a.png')),isFalse);
 });
 testWidgets('pool chooser filters, selects and returns only asset identity', (tester) async {
  String? result;
  final assets=<Json>[{'id':'a','name':'Ocean','kind':'image','path':'o.png'},{'id':'b','name':'Voice','kind':'audio','path':'v.wav'},{'id':'c','name':'Unsupported','kind':'video','path':'x.mp4'}];
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(onPressed:()async{result=await choosePoolMediaSource(context,assets,start:500,rate:1000);},child:const Text('open'))))));
  await tester.tap(find.text('open'));await tester.pumpAndSettle();
  expect(find.text('Unsupported'),findsNothing);
  expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton,'選択したソースをループレーンへ追加')).onPressed,isNull);
  await tester.enterText(find.byType(TextField),'voice');await tester.pumpAndSettle();expect(find.text('Ocean'),findsNothing);
  await tester.tap(find.text('Voice'));await tester.pumpAndSettle();
  await tester.tap(find.text('選択したソースをループレーンへ追加'));await tester.pumpAndSettle();expect(result,'b');expect(tester.takeException(),isNull);
 });
 testWidgets('source actions address existing node and lane identity', (tester) async {
  final nodes=<Json>[{'id':'p','asset':'a','lane':'l','name':'Clip','duration':1000,'visible':true,'legacy':{'next_media_source':true}}, {'id':'other','asset':'a','lane':'l','name':'Ordinary'}];
  final lanes=<Json>[{'id':'l','name':'Source','loop_enabled':true,'muted':false,'gain':1.0},{'id':'back','name':'Back'}];
  final assets=<Json>[{'id':'a','kind':'video'}];final commands=<Json>[];
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:MediaSourceDock(nodes:nodes,lanes:lanes,assets:assets,selection:const [],writable:true,revision:7,rate:1000,onAdd:(){},onCommand:commands.add,onSelect:(_){},peakFor:(_)=>null))));
  expect(find.text('Clip'),findsOneWidget);expect(find.text('Ordinary'),findsNothing);
  await tester.tap(find.byTooltip('映像の表示切替'));expect(commands.last,{'op':'set_node_visibility','id':'p','visible':false,'expected_revision':7});
  await tester.tap(find.byTooltip('レーンのループ切替'));expect(commands.last,{'op':'set_lane_loop','id':'l','enabled':false,'expected_revision':7});
  await tester.tap(find.byTooltip('レーンの音声ミュート'));expect(commands.last,{'op':'set_mix','id':'l','gain':1.0,'muted':true});
  await tester.tap(find.byTooltip('ソース操作'));await tester.pumpAndSettle();await tester.tap(find.text('レーンを背面へ'));await tester.pumpAndSettle();expect(commands.last,{'op':'reorder_lane','id':'l','delta':1,'expected_revision':7});
  expect(tester.takeException(),isNull);
 });
}
