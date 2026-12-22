import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_runtime.dart';
import '../lib/vocal_queue586.dart';
import '../lib/vocal_openutau587.dart';
import '../lib/voice_score295.dart';

void main(){
 test('published files survive cleanup, missing or modified file needs regeneration',()async{
  final dir=await Directory.systemTemp.createTemp('avs-vocal603-');
  try{
   final opus=File('${dir.path}/render.opus'),receipt=File('${dir.path}/vocal-receipt.json'),score=File('${dir.path}/score.mid');
   final pcm=[1,2,3,4],midi=[5,6,7];await opus.writeAsBytes(pcm);await receipt.writeAsString('{}');await score.writeAsBytes(midi);
   await Directory('${dir.path}/batch589').create();await File('${dir.path}/render.wav').writeAsBytes([1]);
   // Score belongs outside the renderer directory in production.
   final source=File('${dir.path}-score.mid');await score.copy(source.path);
   try{
    await cleanupVocalOutput603(dir);
    expect(await opus.readAsBytes(),pcm);expect(await receipt.exists(),isTrue);expect(await File('${dir.path}/render.wav').exists(),isFalse);expect(await Directory('${dir.path}/batch589').exists(),isFalse);
    final asset={'path':source.path,'legacy':{'midi_plugin_render_v1':{'path':opus.path,'audio_sha256':sha256.convert(pcm).toString(),'source_sha256':sha256.convert(midi).toString()}}};
    expect(await vocalBindingError603(asset),isNull);
    await opus.writeAsBytes([9,9]);expect(await vocalBindingError603(asset),isNotNull);
    await opus.delete();expect(await vocalBindingError603(asset),isNotNull);
   }finally{await source.delete();}
  }finally{await dir.delete(recursive:true);}
 });
 test('natural rests split early, joined notes keep context',(){
  final score=VoiceScore([const VoiceScoreNote(0,240,60,80,'あ'),const VoiceScoreNote(240,240,62,80,'い'),const VoiceScoreNote(960,240,64,80,'う')],1200);
  final parts=openUtauParts587([(offset:100,score:score)]);
  expect(parts.map((p)=>p.offset),[100,1060]);expect(parts.first.score.notes.length,2);
 });
 test('all-zero PCM cannot be reported as a completed singer',()async{
  final dir=await Directory.systemTemp.createTemp('avs-vocal603-silent-');
  try{await expectLater(finishVocalAudio594(voiceScoreWave(Uint8List(48000)),1,'${dir.path}/render.wav'),throwsStateError);}
  finally{await dir.delete(recursive:true);}
 });
}
