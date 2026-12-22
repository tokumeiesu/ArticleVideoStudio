import 'package:flutter_test/flutter_test.dart';
import '../lib/music_generation463.dart';
void main(){
 test('multi part score permits the same pitch across parts and preserves roles',(){
  final parts=parseArrangement464('{"parts":[[[0,4,48,90]],[[0,8,48,80]],[[0,1,36,100]]]}',2,3,maxPerPart:8);
  expect(parts.map((p)=>p.role),['主旋律','ベース','ドラム']);
  expect(()=>parts[0].notes[0][0]=1,throwsUnsupportedError);
  expect(()=>parts.clear(),throwsUnsupportedError);
  expect(GeneratedMusic463('a','b',120,2,0,const [],parts464:parts).noteCount,3);
 });
 test('invalid parts are rejected atomically',(){
  for(final raw in ['{"parts":[]}','{"parts":[[[0,4,60,90]],[[0,4,61,80]]]}','{"parts":[[[0,4,60,90],[1,4,60,90]],[[0,4,48,80]]]}','{"parts":[[[0,4,60,90]],[[0,4,48,80]]],"program":1}','{"parts":[[[0,4,60,90]],[]]}']){
   expect(()=>parseArrangement464(raw,1,2,maxPerPart:8),throwsFormatException);
  }
  expect(()=>parseArrangement464('{"parts":[[[0,4,60,90]],[[0,4,48,80]],[[0,1,34,90]]]}',1,3,maxPerPart:8),throwsFormatException);
 });
}
