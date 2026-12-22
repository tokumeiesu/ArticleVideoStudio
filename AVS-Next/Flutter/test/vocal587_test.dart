import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/voice_score295.dart';
import '../lib/vocal_openutau587.dart';
import '../lib/vocal_segments586.dart';
import '../lib/vocal_wave587.dart';
import '../lib/daw_runtime.dart';
Uint8List stereo(VoiceScore s){final n=(s.ticks*44100/960).round(),out=Uint8List(44+n*4),b=ByteData.sublistView(out);void tag(int i,String t)=>out.setRange(i,i+4,t.codeUnits);tag(0,'RIFF');b.setUint32(4,out.length-8,Endian.little);tag(8,'WAVE');tag(12,'fmt ');b.setUint32(16,16,Endian.little);b.setUint16(20,1,Endian.little);b.setUint16(22,2,Endian.little);b.setUint32(24,44100,Endian.little);b.setUint32(28,176400,Endian.little);b.setUint16(32,4,Endian.little);b.setUint16(34,16,Endian.little);tag(36,'data');b.setUint32(40,n*4,Endian.little);for(var i=0;i<n;i++){b.setInt16(44+i*4,16384,Endian.little);b.setInt16(46+i*4,-16384,Endian.little);}return out;}
void main(){
 test('phrase splitting preserves all absolute note positions',(){final source=<VocalSegment586>[(offset:480,score:VoiceScore(List.generate(100,(i)=>VoiceScoreNote(i*120,100,60,80,'あ')),11980))];final p=openUtauParts587(source);expect(p.length,3);expect(p.expand((p)=>p.score.notes.map((n)=>p.offset+n.start)).toList(),List.generate(100,(i)=>480+i*120));expect(openUtauMidi587(p.first.score)['ppq'],480);});
 test('verified local chunks reuse cache, preserve rest, invalidate on model identity',()async{final p=<VocalSegment586>[(offset:960,score:const VoiceScore([VoiceScoreNote(0,960,60,80,'あ')],960)),(offset:3840,score:const VoiceScore([VoiceScoreNote(0,960,60,80,'あ')],960))];final cache=VocalPhraseCache587();var calls=0;Future<Uint8List> render(VoiceScore s)async{calls++;return stereo(s);}final w=await renderOpenUtauParts587(p,'model1',{},render,(){},(a,b){},cache:cache);expect(calls,1);expect(w.sublist(44,48),[0,0,0,0]);expect(w.sublist(44+44100*4,48+44100*4),[0,64,0,192]);await renderOpenUtauParts587(p,'model2',{},render,(){},(a,b){},cache:cache);expect(calls,2);});
 test('wave peaks are derived from PCM and preserve silence',(){final w=stereo(const VoiceScore([VoiceScoreNote(0,960,60,80,'あ')],960));final padded=padVocalWave585(w,2,forceStereo:true);final p=vocalPeaks587(padded);expect((p['peaks'] as List).first,128);expect((p['peaks'] as List).last,0);});
 test('batch deduplicates misses and pins hits through assembly',()async{
  final a=const VoiceScore([VoiceScoreNote(0,960,60,80,'あ')],960),b=const VoiceScore([VoiceScoreNote(0,960,62,80,'い')],960),cache=VocalPhraseCache587();final p=<VocalSegment586>[(offset:0,score:a),(offset:960,score:b),(offset:1920,score:b)];cache.put(cache.key('model',{},a),stereo(a));var prepared=0,calls=0;
  await renderOpenUtauParts587(p,'model',{},(s)async{calls++;return stereo(s);},(){},(a,b){},cache:cache,prepare589:(missing)async{prepared++;expect(missing.length,1);expect(missing.single.notes.single.midi,62);});expect(prepared,1);expect(calls,1);
  await renderOpenUtauParts587(p,'model',{},(s)async{throw StateError('unexpected render');},(){},(a,b){},cache:cache,prepare589:(_)async{throw StateError('unexpected batch');});
 });
}
