import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/voice_score295.dart';
import '../lib/vocal_segments586.dart';
void main(){
 test('talk batches keep every absolute offset and avoid reloads across rests',(){
  final parts=<VocalSegment586>[for(var i=0;i<12;i++)(offset:i*960,score:VoiceScore([const VoiceScoreNote(0,480,69,80,'あ')],480))];
  final batches=speechBatches604(parts);expect(batches.length,1);expect(batches.single.score.notes.map((n)=>n.start),List.generate(12,(i)=>i*960));
 });
 test('completed note emitted immediately including cached notes',()async{
  const score=VoiceScore([VoiceScoreNote(0,480,69,80,'あ'),VoiceScoreNote(720,480,69,80,'あ')],1200);var renders=0;final starts=<int>[];
  final data=await renderVoiceScorePieces(score,(n)async{renders++;return voiceScoreWave(Uint8List(n.length*50)..fillRange(0,n.length*50,1));},(){},(a,b){},onNote604:(n,wav){starts.add(n.start);expect(wav.length,44+n.length*50);});
  expect(renders,1);expect(starts,[0,720]);verifyVoiceScoreWave(score,data);
 });
}
