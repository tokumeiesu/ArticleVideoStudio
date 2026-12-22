import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/aivmx_inspection826.dart';
import '../lib/aivmx_inspection_dialog826.dart';

List<int> varint(int x){
  final b=<int>[];while(x>127){b.add(128|(x&127));x>>=7;}return [...b,x];
}
List<int> field(int id,List<int> b)=>[...varint(id*8+2),...varint(b.length),...b];
List<int> pair(String key,Object value)=>field(14,[
    ...field(1,utf8.encode(key)),...field(2,utf8.encode(jsonEncode(value)))]);
List<int> fixture()=>[
  ...field(7,List.filled(8192, 0)),
  ...pair('aivm_manifest',{'model_format':'ONNX','model_architecture':'Style-Bert-VITS2 (JP-Extra)',
        'name':'音声テスト','license':'fixture-only'}),
  ...pair('aivm_hyper_parameters',{'data':{'sampling_rate':44100}}),
];
void main(){
 late Directory tmp;late File f;
 setUp(()async{tmp=await Directory.systemTemp.createTemp('avs-aivmx826-');
   f=await File(tmp.path+'/音源.aivmx').writeAsBytes(fixture());});
 tearDown(()async{await tmp.delete(recursive:true);});
 test('standalone inspection reads metadata and verifies digest',()async{
   final i=await inspectAivmx826(f);expect(i.name,'音声テスト');expect(i.sampleRate,44100);
   expect(i.digest,sha256.convert(fixture()).toString());expect(i.license,'fixture-only');
 });
 test('truncation and duplicate metadata are rejected',()async{
   await f.writeAsBytes(fixture().sublist(0,fixture().length-1));
   await expectLater(inspectAivmx826(f),throwsFormatException);
   await f.writeAsBytes([...fixture(),...pair('aivm_manifest',{})]);
   await expectLater(inspectAivmx826(f),throwsFormatException);
 });
 testWidgets('the visible chooser opens AIVMX metadata without setup',(t)async{
   await t.pumpWidget(MaterialApp(home:Builder(builder:(c)=>Scaffold(body:
      TextButton(onPressed:()=>showAivmxInspection826(c,pick:()async=>f.path),
        child:const Text('Select model'))))));
   await t.tap(find.text('Select model'));await t.pump();await t.pump(const Duration(milliseconds:220));
   await t.runAsync(() async{
     for(var i=0;i<100&&find.byType(SelectableText).evaluate().isEmpty;i++){
       await Future<void>.delayed(const Duration(milliseconds:20));await t.pump();
     }
   });
   expect(find.text('AIVMX 音源情報'),findsOneWidget);
   expect(t.widget<SelectableText>(find.byType(SelectableText)).data,contains('fixture-only'));
 });
 final real=Platform.environment['AVS_TEST_AIVMX826'];
 test('real AIVMX reports known sample rate and exact hash',()async{
   final i=await inspectAivmx826(File(real!));expect(i.sampleRate,44100);
   expect(i.digest,Platform.environment['AVS_TEST_AIVMX_SHA826']);
   expect(i.license,isNotEmpty);
 },skip:real==null);
}
