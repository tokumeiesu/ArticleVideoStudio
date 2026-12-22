import 'package:flutter_test/flutter_test.dart';
import '../lib/music_generation463.dart';
void main(){
 test('chords and adjacent same pitch are valid; output immutable',(){
  final n=parseMusic463('{"notes":[[4,4,60,80],[0,4,64,70],[0,4,60,90]]}',1);
  expect(n,[[0,4,60,90],[0,4,64,70],[4,4,60,80]]);
  expect(()=>n[0][0]=1,throwsUnsupportedError);
  expect(()=>n.add([0,1,70,80]),throwsUnsupportedError);
  expect(GeneratedMusic463('a','b',120,2,0,n).seconds,4);
 });
 test('reject arbitrary fields, overlaps, nonintegers and out-of-range notes',(){
  for(final raw in ['{"notes":[],"op":"delete"}','{"notes":[]}','{"notes":[[0,4,60,90],[1,4,60,80]]}','{"notes":[[15,2,60,90]]}','{"notes":[[0,1,60,0]]}','{"notes":[[0,1,97,90]]}','{"notes":[[0.0,1,60,90]]}','{"notes":[[-1,1,60,90]]}']){
   expect(()=>parseMusic463(raw,1),throwsFormatException);
  }
  expect(()=>parseMusic463('{"notes":[[0,1,60,90],[1,1,60,90]]}',1,maxNotes:1),throwsFormatException);
 });
}
