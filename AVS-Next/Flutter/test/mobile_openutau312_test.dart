import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mobile_openutau312.dart';
import 'package:avs_next/voice_score295.dart';

Uint8List wave({bool signal=true}){
 final bytes=Uint8List(48);final d=ByteData.sublistView(bytes);
 void tag(int at,String s)=>bytes.setAll(at,s.codeUnits);
 tag(0,'RIFF');d.setUint32(4,40,Endian.little);tag(8,'WAVE');tag(12,'fmt ');d.setUint32(16,16,Endian.little);d.setUint16(20,1,Endian.little);d.setUint16(22,2,Endian.little);d.setUint32(24,44100,Endian.little);d.setUint32(28,176400,Endian.little);d.setUint16(32,4,Endian.little);d.setUint16(34,16,Endian.little);tag(36,'data');d.setUint32(40,4,Endian.little);if(signal)bytes[44]=1;return bytes;
}
void main(){
 test('fixed tempo legacy plan includes rests',(){
  final plan=mobileOpenUtauPlan(const VoiceScore([VoiceScoreNote(240,240,60,100,'あ'),VoiceScoreNote(720,240,62,50,'い')],960));
  expect(plan,[{'Length':240,'Pitch':60,'Lyric':'R','Intensity':0},{'Length':240,'Pitch':60,'Lyric':'あ','Intensity':100},{'Length':240,'Pitch':60,'Lyric':'R','Intensity':0},{'Length':240,'Pitch':62,'Lyric':'い','Intensity':50}]);
 });
 test('long rests split and overly long voiced notes fail',(){
  final plan=mobileOpenUtauPlan(const VoiceScore([VoiceScoreNote(8000,240,60,100,'あ')],8240));expect(plan.first['Length'],7680);expect(plan[1]['Length'],320);
  expect(()=>mobileOpenUtauPlan(const VoiceScore([VoiceScoreNote(0,8000,60,100,'あ')],8000)),throwsFormatException);
 });
 test('per-note expression reaches only the edited mobile note',(){
  const expression={'startCents':-160,'endCents':150,'depthCents':45,'periodMs':280,'lengthPercent':70};
  final plan=mobileOpenUtauPlan(const VoiceScore([VoiceScoreNote(120,480,60,100,'あ',expression600:expression),VoiceScoreNote(600,480,62,100,'い')],1080));
  expect(plan[0]['Lyric'],'R');
  expect(plan[0].containsKey('Expression'),false);
  expect(plan[1]['Expression'],expression);
  expect(plan[2].containsKey('Expression'),false);
 });
 test('validated WAV admits PCM only and rejects silence/truncation',(){
  verifyMobileOpenUtauWave(wave());expect(()=>verifyMobileOpenUtauWave(wave(signal:false)),throwsFormatException);expect(()=>verifyMobileOpenUtauWave(Uint8List.sublistView(wave(),0,47)),throwsFormatException);
  final bad=wave();ByteData.sublistView(bad).setUint32(24,24000,Endian.little);expect(()=>verifyMobileOpenUtauWave(bad),throwsFormatException);
 });
}
