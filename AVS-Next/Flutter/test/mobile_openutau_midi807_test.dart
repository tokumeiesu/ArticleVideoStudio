import 'dart:typed_data';
import 'package:avs_next/vocal_openutau587.dart';
import 'package:avs_next/voice_score295.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String,dynamic> score(List<int> starts,{int length=240,bool tempo=false})=>{
 'ppq':480,'end':starts.last+length,
 'tempos':[{'tick':0,'us':500000},if(tempo){'tick':960,'us':1000000}],
 'notes':[for(var i=0;i<starts.length;i++){'start':starts[i],'length':length,'track':0,'channel':0,'velocity':96,'pitch':60,'lyric':'あ',
  if(i==0)'expression600':{'startCents':-10,'endCents':10,'depthCents':20,'periodMs':200,'lengthPercent':50}}],
};
Uint8List wave(int ticks){
 final bytes=Uint8List(44+(ticks*44100/960).round()*4),b=ByteData.sublistView(bytes);
 void tag(int offset,String text)=>bytes.setRange(offset,offset+text.length,text.codeUnits);
 tag(0,'RIFF');b.setUint32(4,bytes.length-8,Endian.little);tag(8,'WAVEfmt ');b.setUint32(16,16,Endian.little);
 b.setUint16(20,1,Endian.little);b.setUint16(22,2,Endian.little);b.setUint32(24,44100,Endian.little);
 b.setUint32(28,176400,Endian.little);b.setUint16(32,4,Endian.little);b.setUint16(34,16,Endian.little);
 tag(36,'data');b.setUint32(40,bytes.length-44,Endian.little);bytes.fillRange(44,bytes.length,1);return bytes;
}
void main(){
 test('standalone mobile MIDI now handles >128 notes using admitted phrases',(){
  final s=score(List.generate(140,(i)=>i*20),length:20);
  expect(()=>VoiceScore.fromMidi(s,0,0,minNoteTicks:openUtauMinNoteTicks775),throwsFormatException);
  final parts=mobileOpenUtauMidiParts807(s,0,0);
  expect(parts.expand((p)=>p.score.notes).length,140);
  expect(parts.every((p)=>p.score.notes.length<=48),isTrue);
  expect(parts.expand((p)=>p.score.notes.map((n)=>p.offset+n.start)),List.generate(140,(i)=>i*20));
  expect(mobileOpenUtauPlan807(parts.first.score).first['Expression'],isNotNull);
 });
 test('tempo and long rests determine PCM placement; no success after cancellation',()async{
  final s=score([0,16000],tempo:true);
  expect(()=>VoiceScore.fromMidi(s,0,0,minNoteTicks:openUtauMinNoteTicks775),throwsFormatException);
  final parts=mobileOpenUtauMidiParts807(s,0,0);
  expect(parts.map((p)=>p.offset).toList(),[0,31040]);
  final progress=<int>[];
  final wav=await renderOpenUtauParts587(parts,'mobile-fixture',{},(p)async=>wave(p.ticks),(){},(a,b)=>progress.add(a));
  expect(()=>openUtauPcm587(wav),throwsFormatException);
  verifyAssembledOpenUtau807(wav,31520);
  expect(()=>verifyAssembledOpenUtau807(wav,31530),throwsFormatException);
  final broken=Uint8List.fromList(wav)..[0]=0;
  expect(()=>verifyAssembledOpenUtau807(broken,31520),throwsFormatException);
  expect(progress,[1,2]);
  expect(wav.length,44+((31040+480)*44100/960).round()*4);
  expect(wav[44+44100*4],0);
  expect(wav[44+((31040*44100/960).round())*4],1);
  var stop=false;
  await expectLater(renderOpenUtauParts587(parts,'mobile-fixture',{},(p)async{stop=true;return wave(p.ticks);},(){if(stop)throw StateError('cancelled');},(a,b){}),throwsStateError);
 });
}
