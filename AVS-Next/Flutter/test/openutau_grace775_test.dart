import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/voice_score295.dart';
import 'package:avs_next/vocal_segments586.dart';
import 'package:avs_next/vocal_openutau587.dart';
import 'package:avs_next/mobile_openutau312.dart';

Map<String,dynamic> score({int length=30,int tempo=500000})=>{'ppq':480,'end':960,'tempos':[{'tick':0,'us':tempo}],'notes':[
 {'track':0,'channel':0,'start':0,'length':length,'pitch':60,'velocity':85,'lyric':'あ'},
 {'track':0,'channel':0,'start':length,'length':480,'pitch':64,'velocity':110,'lyric':'い'},
]};

void main(){
 test('short OpenUtau ornament reaches both adapters with its duration',(){
  final src=score();
  expect(()=>VoiceScore.fromMidi(src,0,0),throwsFormatException);
  expect(()=>splitVocalScore586(src,0,0),throwsFormatException);
  final part=openUtauParts587(splitVocalScore586(src,0,0,minNoteTicks:openUtauMinNoteTicks775)).single;
  expect(part.score.notes.first.length,30);
  expect(part.score.notes[1].start,30);
  expect(mobileOpenUtauPlan(part.score).first['Length'],30);
  expect((openUtauMidi587(part.score)['notes'] as List).first['length'],30);
 });
 test('admission uses converted duration and never pads sub-minimum notes',(){
  final tooShort=score(length:18,tempo:250000);
  expect(()=>splitVocalScore586(tooShort,0,0,minNoteTicks:openUtauMinNoteTicks775),throwsFormatException);
  final accepted=splitVocalScore586(score(length:20,tempo:250000),0,0,minNoteTicks:openUtauMinNoteTicks775);
  expect(accepted.single.score.notes.first.length,10);
 });
}