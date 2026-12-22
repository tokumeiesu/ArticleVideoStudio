import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:avs_next/production_jobs.dart';

void main(){
 final graph=<String,dynamic>{'a':{'class_type':'CheckpointLoaderSimple','inputs':{'ckpt_name':'model.safetensors'}},'b':{'class_type':'CLIPTextEncode','inputs':{'text':'test','clip':['a',1]}}};
 test('visual v0.4 round trip preserves widget values and edges, remaps IDs',(){
  final text=encodeComfyVisual558(graph,{'a':const Offset(24,24),'b':const Offset(324,24)});
  final decoded=decodeComfyVisual558(text);
  expect(decoded.$1['1']['inputs']['ckpt_name'],'model.safetensors');
  expect(decoded.$1['2']['inputs']['clip'],['1',1]);
  expect(decoded.$1['2']['inputs']['text'],'test');
  expect(decoded.$2['2'],const Offset(324,24));
 });
 test('reject unknown node, muted node and mismatched links',(){
  final text=encodeComfyVisual558(graph,{});
  for(final mutate in <void Function(Map)>[(r)=>r['nodes'][0]['type']='Unknown',(r)=>r['nodes'][0]['mode']=2,(r)=>r['links'][0][2]=0,(r)=>r['groups']=[{}]]){
   final raw=jsonDecode(text) as Map;mutate(raw);expect(()=>decodeComfyVisual558(jsonEncode(raw)),throwsFormatException);
  }
 });
 test('shared job history contains only real terminal jobs and is bounded',()async{
  final jobs=ProductionJobs();
  await jobs.run<void>('a',(r)async{r.report(40);expect(jobs.history558,isEmpty);});
  expect(jobs.history558.single.status,ProductionStatus.succeeded);
  await expectLater(jobs.run<void>('a',(_)async=>throw StateError('failed')),throwsStateError);
  expect(jobs.history558.last.status,ProductionStatus.failed);
  for(var i=0;i<100;i++){await jobs.run<void>('a',(_)async{});}
  expect(jobs.history558.length,100);jobs.close();
 });
}
