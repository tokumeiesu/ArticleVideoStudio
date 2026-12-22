import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:avs_next/video_agent435.dart';

void main(){
 test('typed ports and saved positions round trip',(){
  final graph=parseGraph435('{"a":{"class_type":"EmptyImage","inputs":{"width":256}},"b":{"class_type":"ImageInvert","inputs":{"image":["a",0]}}}');
  final restored=decodeWorkflowLayout436(encodeWorkflowLayout436(graph,{'a':const Offset(24,32),'b':const Offset(300,200)}));
  expect(restored.$1,graph);expect(restored.$2['b'],const Offset(300,200));
  graph['b']['inputs']['image']=['a',1];expect(()=>checkGraph435(graph),throwsFormatException);
  graph['b']['inputs']['image']=['a',0];graph['a']['inputs']['image']=['b',0];expect(()=>checkGraph435(graph),throwsFormatException);
 });
 test('multi clip bounded plan translates seconds, rejects foreign IDs',(){
  final nodes=[{'id':'a'},{'id':'b'}];final steps=[{'target':'a','action':'trim','parameters':{'head_seconds':1.5}},{'target':'b','action':'media','parameters':{'fade_out_seconds':1}}];
  final plan=parseVideoAgent436(jsonEncode({'summary':'編集','steps':steps}),nodes,3,8,1000);
  expect(plan.targets,['a','b']);expect(plan.command['steps'][0]['head'],1500);expect(plan.command['steps'][1]['fade_out'],1000);
  steps[0]['target']='foreign';expect(()=>parseVideoAgent436(jsonEncode({'summary':'x','steps':steps}),nodes,3,8,1000),throwsFormatException);
 });
 test('agent move and static transform are bounded',(){
  final nodes=[{'id':'a'}];final steps=[{'target':'a','action':'move','parameters':{'start_seconds':2.5}},{'target':'a','action':'transform','parameters':{'scale_x':1.5,'opacity':.8}}];
  final plan=parseVideoAgent436(jsonEncode({'summary':'編集','steps':steps}),nodes,3,0,1000);
  expect(plan.command['steps'][0]['start'],2500);expect(plan.command['steps'][1]['scale_x'],1.5);
  steps[1]['parameters']={'scale_x':0};expect(()=>parseVideoAgent436(jsonEncode({'summary':'編集','steps':steps}),nodes,3,0,1000),throwsFormatException);
 });


 test('audio requires explicit candidate and translates all timing',(){
  final nodes=[{'id':'v'}];final assets=[{'id':'music','kind':'audio','name':'BGM','path':'x.opus','legacy':{'audio_seconds':10}},{'id':'gone','kind':'audio','name':'gone','path':'x.wav','legacy':{'audio_seconds':10,'PoolRemoved':true}}];
  expect(agentAudioCatalog440(assets).map((v)=>v['id']),['music']);
  final raw=jsonEncode({'summary':'音楽配置','steps':[{'target':'v','action':'audio','parameters':{'asset_id':'music','offset_seconds':1,'duration_seconds':2,'gain':.3,'fade_out_seconds':.5}}]});
  expect(()=>parseVideoAgent436(raw,nodes,1,0,1000),throwsFormatException);
  final plan=parseVideoAgent436(raw,nodes,1,0,1000,audioIds:{'music'});expect(plan.command['steps'][0]['offset'],1000);expect(plan.command['steps'][0]['duration'],2000);expect(plan.command['steps'][0]['fade_out'],500);
 });

 test('animation action validates channel, easing and bounds',(){
  final nodes=[{'id':'v'}];final row={'target':'v','action':'animate','parameters':<String,dynamic>{'channel':'scale_x','from_seconds':0,'to_seconds':1.5,'from_value':1,'to_value':2,'ease':'ease-in-out'}};
  final p=row['parameters'] as Map<String,dynamic>;VideoAgentPlan435 parse()=>parseVideoAgent436(jsonEncode({'summary':'ズーム','steps':[row]}),nodes,7,0,1000);
  expect(parse().command['steps'][0]['to'],1500);expect(parse().command['steps'][0]['ease'],'ease-in-out');p['channel']='bogus';expect(parse,throwsFormatException);p['channel']='scale_x';p['to_value']=0;expect(parse,throwsFormatException);p['to_value']=2;p['ease']='unknown';expect(parse,throwsFormatException);p['ease']='linear';p['to_seconds']=0;expect(parse,throwsFormatException);
 });
}
