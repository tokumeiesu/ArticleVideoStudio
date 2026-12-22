import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/voice_score295.dart';
import '../lib/vocal_speech_cache605.dart';
void main(){
 test('cross-edit reuse, exact rests, moved notes and style invalidation',()async{
  final cache=SpeechNoteCache605();var rendered=0;
  Future<Uint8List> render(VoiceScore s,void Function(int,int) progress,void Function(VoiceScoreNote,Uint8List) emit)=>renderVoiceScorePieces(s,(n)async{rendered++;return voiceScoreWave(Uint8List(n.length*50)..fillRange(0,n.length*50,n.midi));},(){},progress,onNote604:emit);
  const a=VoiceScore([VoiceScoreNote(0,480,69,80,'あ'),VoiceScoreNote(720,480,72,80,'い')],1200);
  const b=VoiceScore([VoiceScoreNote(0,480,72,80,'い'),VoiceScoreNote(600,480,70,80,'あ'),VoiceScoreNote(1200,480,72,80,'い')],1800);
  Future<Uint8List> run(VoiceScore s,int style)=>renderSpeechCached605(s,'fixture',style,render,(){},(a,b){},(n,w){},cache:cache);
  verifyVoiceScoreWave(a,await run(a,1));expect(rendered,2);
  final out=await run(b,1);verifyVoiceScoreWave(b,out);expect(rendered,3);expect(out.sublist(44+480*50,44+600*50),everyElement(0));
  verifyVoiceScoreWave(b,await run(b,1));expect(rendered,3);
  await run(b,2);expect(rendered,5);
 });
 test('bounded cache rejects silent PCM',(){final c=SpeechNoteCache605(limit:25000);const n=VoiceScoreNote(0,480,69,80,'あ');expect(()=>c.put('silent',n,voiceScoreWave(Uint8List(24000))),throwsFormatException);final w=voiceScoreWave(Uint8List(24000)..fillRange(0,24000,1));c.put('a',n,w);c.put('b',n,w);expect(c.get('a'),isNull);expect(c.bytes,lessThanOrEqualTo(25000));});
}
