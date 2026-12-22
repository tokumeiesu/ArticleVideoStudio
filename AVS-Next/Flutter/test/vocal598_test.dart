import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/voice_score295.dart';
import '../lib/vocal_audition598.dart';
import '../lib/vocal_openutau587.dart';
import '../lib/vocal_segments586.dart';
import 'vocal587_test.dart' show stereo;
void main(){
 const a=VoiceScore([VoiceScoreNote(0,960,60,80,'あ')],960),b=VoiceScore([VoiceScoreNote(0,960,64,80,'い')],960);
 test('prioritized mobile generation keeps absolute placement and delivers first phrase',()async{
  final p=<VocalSegment586>[(offset:0,score:a),(offset:1920,score:b)],order=<int>[],preview=<int>[];
  final w=await renderOpenUtauParts587(p,'fixture',{},(s)async{order.add(s.notes.first.midi);return stereo(s);},(){},(_,__){},priorityTick596:2000,onPhrase598:(s,_)=>preview.add(s.notes.first.midi));
  expect(order,[64,60]);expect(preview,order);expect(w.sublist(44+44100*4,48+44100*4),[0,0,0,0]);expect(w.sublist(44+88200*4,48+88200*4),[0,64,0,192]);
 });
 test('audition is checked, exact duration, and independent of render',(){final w=stereo(a),audio=vocalAudition598(w,a,openUtau:true);expect(audio.frames,44100);expect(audio.bytes.length,44+44100*4);expect(audio.bytes,w);expect(()=>vocalAudition598(Uint8List(w.length),a,openUtau:true),throwsFormatException);});
 test('mono verification preserves header and rejects invalid data',(){final data=Uint8List(a.ticks*50)..[0]=1;final wav=voiceScoreWave(data);verifyVoiceScoreWave(a,wav);final audio=vocalAudition598(wav,a,openUtau:false);expect(audio.frames,24000);wav[22]=2;expect(()=>verifyVoiceScoreWave(a,wav),throwsFormatException);});
}
