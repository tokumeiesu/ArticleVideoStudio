import 'package:flutter_test/flutter_test.dart';
import '../lib/vocal_openutau587.dart';
import '../lib/vocal_queue586.dart';
import '../lib/vocal_segments586.dart';
import '../lib/voice_score295.dart';
void main(){
 test('render priority leaves absolute phrase order intact',(){
  final parts=<VocalSegment586>[for(final offset in [0,1000,2000,3000])(offset:offset,score:VoiceScore([VoiceScoreNote(0,480,60,90,'あ')],480))];
  expect(prioritizeVocalParts596(parts,1100).map((p)=>p.offset),[1000,2000,3000,0]);
  expect(prioritizeVocalParts596(parts,1800).map((p)=>p.offset),[2000,3000,1000,0]);
  expect(parts.map((p)=>p.offset),[0,1000,2000,3000]);
 });
 test('interval priority uses exclusive end',(){expect(vocalDistance596(10,10,5),0);expect(vocalDistance596(14,10,5),0);expect(vocalDistance596(15,10,5),1);expect(vocalDistance596(0,10,5),10);});
}
