
import 'dart:io';
import 'package:avs_next/gltf_action_bank867.dart';
import 'package:avs_next/gltf_nla868.dart';
import 'package:avs_next/mesh_gltf.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 testWidgets('legacy single strip opens in the stack and multiple strips can be reordered or removed', (tester) async{
  final input=await tester.runAsync(()=>File('test/fixtures/blender_actions866.glb').readAsBytes());
  final docs=await tester.runAsync(()=>Future.wait([
   MeshGltf.decode(input!,binary:true,actionIndex866:0),MeshGltf.decode(input,binary:true,actionIndex866:1)]));
  final bone=GltfActionBank867.snapshot(docs![0],'Blender Bend');
  final face=GltfActionBank867.snapshot(docs[1],'Expression');
  final raw={...docs[0].toJson(),actionBankKey867:GltfActionBank867.create(docs[0],0,[bone,face])};
  final range=ImportedNla868.span(face,raw['shape_keys852'] as List)!;
  final old=ImportedNla868.prepare(raw,1,range.$1,range.$2,100000,100)..remove('fade_in_us')..remove('fade_out_us');
  final alternate=ImportedNla868.prepare(raw,1,range.$1,range.$2,200000,50,fadeIn:300000,fadeOut:200000);
  expect(importedNlaStrips869(old).single,old);
  expect(importedNlaStrips869([old,alternate]).map((v)=>v['weight']),[100,50]);
  expect(()=>ImportedNla868.prepare(raw,1,range.$1,range.$2,0,50,fadeIn:range.$2-range.$1+1),throwsFormatException);
  List<dynamic>? result;
  await tester.pumpWidget(MaterialApp(home:Builder(builder:(ctx)=>TextButton(onPressed:()async{
    result=await showDialog<List<dynamic>>(context:ctx,builder:(_)=>ImportedNlaStackDialog869({...raw,overlayKey868:[old,alternate]}));
  },child:const Text('open')))));
  await tester.tap(find.text('open'));await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('上へ').last);await tester.pumpAndSettle();
  expect(find.text('1. Expression'),findsOneWidget);
  await tester.tap(find.byTooltip('取り除く').last);await tester.pumpAndSettle();
  await tester.tap(find.text('適用'));await tester.pumpAndSettle();
  expect(result!.single['offset_us'],200000);
  expect(result!.single['fade_in_us'],300000);
 });
}
