import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/voice_score295.dart';

Map<String,dynamic> midi()=>{'ppq':480,'tempos':[{'tick':0,'us':500000},{'tick':480,'us':1000000}], 'notes':[{'track':0,'channel':0,'start':0,'length':480,'pitch':69,'velocity':127,'lyric':'あ'},{'track':0,'channel':0,'start':720,'length':240,'pitch':72,'velocity':64,'lyric':'い'},{'track':0,'channel':1,'start':0,'length':480,'pitch':60,'velocity':100,'lyric':'う'}]};
void main(){
 test('tempo conversion, selected channel, gap and velocity',(){final s=VoiceScore.fromMidi(midi(),0,0);expect(s.notes.map((n)=>[n.start,n.length,n.intensity]),[[0,480,100],[960,480,50]]);expect(s.ticks,1440);});
 test('overlap, lyric and short notes rejected',(){for(final change in [{'start':100},{'lyric':''},{'length':1},{'pitch':97}]){final data=midi();(data['notes'] as List)[1].addAll(change);expect(()=>VoiceScore.fromMidi(data,0,0),throwsFormatException);}});
 test('legacy query scales durations and preserves unvoiced mora',(){final a={'consonant_length':.03,'vowel_length':.17,'pitch':5.0},b={'consonant_length':null,'vowel_length':.1,'pitch':0.0};final data=<String,dynamic>{'accent_phrases':[{'moras':[a,b],'pause_mora':null}]};tuneVoiceScoreQuery(data,const VoiceScoreNote(0,480,69,80,'あ'));expect((a['consonant_length'] as num)+(a['vowel_length'] as num)+(b['vowel_length'] as num),closeTo(.5,1e-9));expect(a['pitch'],closeTo(math.log(440),1e-9));expect(b['pitch'],0);expect(data['volumeScale'],.8);expect(data['outputSamplingRate'],24000);});
 test('exact duration, fades, malformed and silent PCM rejection',(){final pcm=ByteData(24000);for(var i=0;i<12000;i++)pcm.setInt16(i*2,4096,Endian.little);final wav=voiceScoreWave(pcm.buffer.asUint8List());final result=fitVoiceScoreNote(wav,12000);expect(result.length,24000);expect(ByteData.sublistView(result).getInt16(0,Endian.little),lessThan(4096));expect(()=>fitVoiceScoreNote(wav,500),throwsFormatException);expect(()=>fitVoiceScoreNote(voiceScoreWave(Uint8List(24000)),12000),throwsFormatException);});
 test('verify note signal and rests',(){const score=VoiceScore([VoiceScoreNote(240,480,69,80,'あ')],960);final pcm=ByteData(960*50);pcm.setInt16(240*50,100,Endian.little);verifyVoiceScoreWave(score,voiceScoreWave(pcm.buffer.asUint8List()));pcm.setInt16(0,100,Endian.little);expect(()=>verifyVoiceScoreWave(score,voiceScoreWave(pcm.buffer.asUint8List())),throwsFormatException);});
}
