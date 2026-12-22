import 'package:avs_next/narration_plan901.dart';
import 'package:avs_next/speech_production.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/production_jobs.dart';
void main(){
 test('narration recognizes complete explicit instructions without treating a compound instruction as one',(){
  expect(narrationInstruction901('読み上げ追加：「ここから本編です」'), 'ここから本編です');
  expect(narrationInstruction901('ナレーションを作成して:「説明\n次の行」。'), '説明\n次の行');
  for(final s in ['読み上げ追加：「」','読み上げ追加：「説明」してから動画を消す','音声を要約してください','テロップ追加：「説明」']){
   expect(narrationInstruction901(s),isNull);
  }
 });
 test('narration placement respects exactly the confirmed tick and does not clamp',(){
  final folder={'start':900,'duration':200};
  expect(narrationStart901(980,folder),980);
  expect(narrationStart901(0,null),0);
  expect(()=>narrationStart901(899,folder),throwsStateError);
  expect(()=>narrationStart901(1100,folder),throwsStateError);
  expect(()=>narrationStart901(-1,null),throwsFormatException);
 });
 test('stale narration voice refuses before generation without overwriting existing speech turns',()async{
  final s=SpeechProduction();
  try{
   s.addTurn(0,text:'既存の原稿');
   const voice=SpeechVoice('VOICEVOX',3,'四国めたん');
   expect(const NarrationVoice901(0,voice).matches(s.cast),false);
   final jobs=ProductionJobs();
   try{await expectLater(s.generateSingle901(jobs,() async=>throw StateError('untouched'),(_,__) {},'新規',0,voice),throwsStateError);}
   finally{jobs.close();}
   expect(s.turns.single.text,'既存の原稿');
   expect(s.generating,false);
  }finally{s.dispose();}
 });
}
