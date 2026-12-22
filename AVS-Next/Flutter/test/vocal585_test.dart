import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_runtime.dart';
import '../lib/midi_clip585.dart';
import '../lib/voice_score295.dart';
void main(){
 test('MIDI thumbnail keeps tempo and clips source range',(){
  final score=<String,dynamic>{'ppq':480,'end':1440,'tempos':[{'tick':0,'us':500000},{'tick':480,'us':1000000}],'notes':[{'start':0,'length':960,'pitch':60},{'start':960,'length':480,'pitch':69}]};
  final notes=midiClipNotes585(score,1.0,.75);expect(notes.length,2);expect(notes.first.a,0.0);expect(notes.first.b,.75);expect(notes.last.a,.75);expect(notes.last.b,1.0);expect(notes.last.pitch,69);expect(vocalScoreSeconds585(score),2.5);
 });
 test('Japanese Teto phonemizer, not first German entry',(){
  final config=tetoConfig585({'singers':[{'id':'other','name':'Other'},{'id':'teto','name':'重音テト 通常'}],'phonemizers':['OpenUtau.Plugin.Builtin.GermanDiphonePhonemizer','OpenUtau.Plugin.Builtin.JapaneseVCVPhonemizer']});expect(config['singer'],'teto');expect(config['phonemizer'],'OpenUtau.Plugin.Builtin.JapaneseVCVPhonemizer');
 });
 test('padding preserves PCM and extends only by silence',(){final pcm=Uint8List.fromList([1,0,2,0,3,0,4,0]),wav=voiceScoreWave(pcm),out=padVocalWave585(wav,.1);expect(out.sublist(44,52),pcm);expect(out.sublist(52).every((n)=>n==0),true);expect(out.length,44+(2400+1200)*2);});
}
