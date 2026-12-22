import 'package:avs_next/caption_flow900.dart';
import 'package:avs_next/speech_production.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
 test('AI draft parser takes only bounded explicit caption text',(){
  expect(captionInstruction900('テロップ追加：「見出し」'), '見出し');
  expect(captionInstruction900('字幕を作成して:「2行\n編集はこちら」。'), '2行\n編集はこちら');
  for(final s in ['テロップ追加：「」','テロップ追加：「見出し」から既存の字幕を消す','映像から要点をテロップに','先頭を１秒カット','テロップ追加：「a\u0000b」']){
   expect(captionInstruction900(s),isNull);
  }
 });
 test('reading draft append does not overwrite existing dialogue',(){
  final speech=SpeechProduction();
  try{
   expect(speech.addTurn(0,text:'既存'),true);
   expect(speech.addTurn(0,text:'新規テロップ'),true);
   expect(speech.turns.map((v)=>v.text),['既存','新規テロップ']);
  }finally{speech.dispose();}
 });
}
