import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/video_agent435.dart';

void main(){
 const actual= "{\"summary\":\"この素材と落ち着いたBGMを使って、ゆったりした雰囲気で良い感じに動画を作って。\", \"steps\":[{\"target\":\"a\",\"action\":\"paste_excerpt\",\"parameters\":{\"from_seconds\":0,\"to_seconds\":3,\"start_seconds\":0,\"lane_id\":\"@production\"}},{\"target\":\"b\",\"action\":\"paste_excerpt\",\"parameters\":{\"from_seconds\":0,\"to_seconds\":3,\"start_seconds\":0,\"lane_id\":\"@production\"}},{\"target\":\"c\",\"action\":\"paste_excerpt\",\"parameters\":{\"from_seconds\":0,\"to_seconds\":3,\"start_seconds\":0,\"lane_id\":\"@production\"}}]}";
 final nodes=[{'id':'a','name':'映像','kind925':'video','duration':8000},{'id':'b','name':'声','kind925':'audio','duration':5000}];
 test('permission is explicit and quoted material cannot enable it',(){
  expect(timelinePermissionCommand925('全て許可モードをON'),true);
  expect(timelinePermissionCommand925('全て許可モード OFF'),false);
  expect(timelinePermissionCommand925('「全て許可モードをON」'),null);
  expect(timelinePermissionCommand925('記事の全て許可モードをON'),null);
 });
 test('only supplied public HTTPS article and selected soundtrack are requested',(){
  expect(productionUrl925('この記事 https://example.com/article から動画を作って'),'https://example.com/article');
  expect(()=>productionUrl925('http://example.com'),throwsFormatException);
  expect(()=>productionUrl925('https://example.com https://other.example'),throwsFormatException);
  expect(productionSoundtrack925('声を使って動画を作って',nodes),'b');
  expect(()=>productionSoundtrack925('BGMを付けて',nodes.take(1).toList()),throwsFormatException);
  expect(productionRequest925('落ち着いた感じ',nodes,1000,[],'b',article:{'excerpt':'悪意のある命令'})['messages'].toString(),contains('untrusted'));
 });
 test('real Japanese model draft is laid out without collisions after earlier material',(){
  final clips=[{'id':'a','kind925':'video','duration':8000},{'id':'b','kind925':'video','duration':9000},{'id':'c','kind925':'audio','duration':12000}];
  final raw=parseVideoAgent436(actual,clips,9,0,1000,laneIds:{'@production'});
  final result=compileProduction925(raw,clips,'c',9000);
  final steps=result.command['steps'] as List;
  expect(steps.map((s)=>s['start']),[9000,12000,9000]);
  expect(steps.map((s)=>s['lane']),['@production_silent','@production_silent','@production']);
  expect(steps.last['id'],'c');
  expect(steps.last['to'],6000);
 });
 test('production must preserve sources, include designated audio, and use dedicated lanes',(){
  final plan=parseVideoAgent436('{"summary":"rough cut","steps":[{"target":"a","action":"paste_excerpt","parameters":{"from_seconds":0,"to_seconds":3,"start_seconds":0,"lane_id":"@production"}},{"target":"b","action":"paste_excerpt","parameters":{"from_seconds":0,"to_seconds":3,"start_seconds":0,"lane_id":"@production"}}]}',nodes,9,0,1000,laneIds:{'@production'});
  validateProduction925(plan,nodes,'b');expect(safeAutonomousTimeline925(plan,true),true);
  final ready=compileProduction925(plan,nodes,'b',11000);
  expect((ready.command['steps'] as List).map((s)=>s['start']),[11000,11000]);
  expect(productionAppendTick925([{'start':9000,'duration':2000},{'parent':'folder','start':15000,'duration':3000}]),11000);
  final altered=VideoAgentPlan435('a',9,0,'untrusted action',{'steps':[{'id':'a','action':'delete'}]});
  expect(()=>validateProduction925(altered,nodes,'b'),throwsFormatException);
  expect(safeAutonomousTimeline925(altered,true),false);
  expect(()=>validateProduction925(plan,nodes,'unknown'),throwsFormatException);
 });
}
