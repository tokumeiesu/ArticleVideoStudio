import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/voice_score295.dart';

Uint8List piece(VoiceScoreNote n,{bool silent=false}) {
 final pcm=ByteData(n.length*50);
 if(!silent)pcm.setInt16(20,n.midi*100,Endian.little);
 return voiceScoreWave(pcm.buffer.asUint8List());
}
void main(){
 const a=VoiceScoreNote(0,480,69,80,'あ'),b=VoiceScoreNote(720,480,69,80,'あ'),c=VoiceScoreNote(1440,480,72,80,'あ');
 const score=VoiceScore([a,b,c],2160);
 test('identical notes reuse PCM, pitch changes do not, gaps and progress exact',()async{
  final calls=<int>[],progress=<int>[];
  final wav=await renderVoiceScorePieces(score,(n)async{calls.add(n.midi);return piece(n);},(){},(n,total){expect(total,3);progress.add(n);});
  expect(calls,[69,72]);expect(progress,[1,2,3]);verifyVoiceScoreWave(score,wav);
  final data=ByteData.sublistView(wav);expect(data.getInt16(44+20,Endian.little),data.getInt16(44+720*50+20,Endian.little));
 });
 test('cancellation after first note rejects entire result and stops next call',()async{
  var stop=false,calls=0;
  await expectLater(renderVoiceScorePieces(score,(n)async{calls++;return piece(n);},(){if(stop)throw StateError('cancelled');},(n,_)=>stop=true),throwsStateError);expect(calls,1);
 });
 test('silent or malformed output never enters cache',()async{
  await expectLater(renderVoiceScorePieces(score,(n)async=>piece(n,silent:true),(){},(_,__){}),throwsFormatException);
 });
 test('raw cache LRU, byte limit and job reset',(){
  final cache=VoiceScoreSourceCache(limit:10);cache.put('あ',Uint8List(4));cache.put('い',Uint8List(4));expect(cache.get('あ')!.length,4);
  cache.put('う',Uint8List(4));expect(cache.get('い'),isNull);expect(cache.bytes,8);
  cache.put('あ',Uint8List(1));expect(cache.bytes,5);cache.put('大',Uint8List(11));expect(cache.get('大'),isNull);cache.clear();expect(cache.bytes,0);expect(cache.get('あ'),isNull);
 });
 test('new job never reuses previous style audio',()async{
  var calls=0;
  for(var i=0;i<2;i++){await renderVoiceScorePieces(score,(n)async{calls++;return piece(n);},(){},(_,__){});}
  expect(calls,4);
 });
}
