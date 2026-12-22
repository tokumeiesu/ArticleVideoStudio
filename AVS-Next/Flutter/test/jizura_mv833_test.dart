import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/dock_registry.dart';
import 'package:avs_next/jizura_dock827.dart';
import 'package:avs_next/jizura_mv833.dart';

void main(){
 test('independent built-in movable dock identities',(){
  expect(builtinDockRegistry['JIZURA']?.title,'左JIZURAドック');
  expect(builtinDockRegistry['JIZURA 演出']?.title,'右JIZURAドック');
  expect(builtinDockRegistry['JIZURA']?.builder?.call('JIZURA'),isA<JizuraDock827>());
  expect(builtinDockRegistry['JIZURA 演出']?.builder?.call('JIZURA 演出'),isA<JizuraStyleDock833>());
 });
 test('auto cuts split a phrase into absolute intervals with distinct layout and real transform keys',(){
  final mv=JizuraMvState833(),inRows=[{'start':900,'duration':1800,'text':'雨が止む、空が光る。'}];
  final a=planJizura833(inRows,1000,mv);
  expect(a.map((c)=>[c.start,c.duration]),[[900,900],[1800,900]]);
  expect(a.first.text,'雨が止む、');expect(a.last.text,'空が光る。');
  expect(a.first.pattern,isNot(a.last.pattern));
  expect(a.first.transform(0)['x'],isNot(a.first.transform(240)['x']));
  expect(currentJizura833(a,1820)?.index,1);
  expect(currentJizura833(a,2700),isNull);
  mv.variation();expect(planJizura833(inRows,1000,mv).first.theme,isNot(a.first.theme));
  mv.dispose();
 });
 test('effect controls and line cut override drive the actual plan',(){
  final mv=JizuraMvState833();
  final rows=[{'start':0,'duration':1700,'text':'ひとつ'}];
  mv.setDensity(3);
  expect(planJizura833(rows,1000,mv).length,3);
  mv.setCutCount(0,2);
  expect(planJizura833(rows,1000,mv).length,2);
  mv.setTechnique(JizuraTechnique833.still);
  expect(planJizura833(rows,1000,mv).first.transform(0)['opacity'],1.0);
  mv.setTechnique(JizuraTechnique833.zoom);mv.setMotion(.5);
  final cut=planJizura833(rows,1000,mv).first;
  expect(cut.transform(0)['scale'],closeTo(.86,.0001));
  mv.dispose();
 });
 test('Teto/MIDI uses timed lyrics rather than needing PCM; tempo and source trim are respected',(){
  final asset={'kind':'midi','legacy':{'midi_voice_provider':'OpenUtau','midi_score':{
    'ppq':480,'tempos':[{'tick':480,'us':1000000}],
    'notes':[{'start':0,'length':480,'lyric':'あ'},
             {'start':480,'length':480,'lyric':'い'},
             {'start':960,'length':480,'lyric':''}]}}};
  final clip={'start':2000,'duration':750,'source_in':500,'legacy':{'media430':{'speed_start':2.0,'speed_end':2.0}}};
  expect(jizuraSourceRows833(asset,clip,null,1000,0),[{'start':2000,'duration':500,'text':'い'}]);
  expect(jizuraSourceRows833(asset,null,null,1000,100).map((v)=>v['start']),[100,600]);
 });
 test('audio and video use actual placement trim and speed, not pool time',(){
  final analysis={'segments':[{'start':0.0,'end':.5,'text':'trimmed'},{'start':1.0,'end':2.0,'text':'keep'}]};
  final clip={'start':3200,'duration':900,'source_in':1000,'legacy':{'media430':{'speed_start':1.0,'speed_end':2.0}}};
  for(final kind in ['audio','video']){
   final rows=jizuraSourceRows833({'kind':kind},clip,analysis,1000,0);
   expect(rows.single['start'],3200);
   expect(rows.single['duration'],716);
   expect(rows.single['text'],'keep');
  }
 });
}

