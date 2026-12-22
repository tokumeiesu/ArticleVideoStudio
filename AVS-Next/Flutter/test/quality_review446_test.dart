import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/quality_review446.dart';
void main(){
 test('final composite pixel metrics',(){
  final bytes=Uint8List.fromList([0,0,0,255,255,255,255,255,128,128,128,255,255,0,0,255]);
  final m=frameMetrics446(bytes,2,2);expect(m['dark_pct'],25.0);expect(m['bright_pct'],25.0);expect(m['mean_luma'],109.2);
  expect(frameMetrics446(Uint8List(16),2,2)['dark_pct'],100.0);
  expect(()=>frameMetrics446(bytes,3,2),throwsFormatException);
 });
 test('invalid sample plans fail before GPU work',()async{
  await expectLater(sampleReview446({'rate':0,'samples':[]},(){},(_){}),throwsFormatException);
 });
}
