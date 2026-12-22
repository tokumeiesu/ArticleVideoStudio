import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/reference_media.dart';
void main(){
 test('video replies retain sample identity and bound descriptions',(){
  final rows=visionRows458([{'time_us':0,'text':'海'},{'time_us':2000000,'text':List.filled(600,'船').join()}],[0,2000000]);
  expect(rows.length,2);expect((rows.last['text'] as String).runes.length,350);
  expect(()=>visionRows458([{'time_us':1,'text':'海'}],[0]),throwsFormatException);
  expect(()=>visionRows458([{'time_us':0,'text':'<think>bad'}],[0]),throwsFormatException);
 });
 test('only samples inside the used source range are forwarded',(){
  final asset={'name':'video','kind':'video','legacy':{'VisionDescription':'whole','VisionFrames458':[{'time_us':0,'text':'before'},{'time_us':2000000,'text':'inside'},{'time_us':4000000,'text':'end'}]}};
  final c=videoMaterialContext438(asset,{'source_in':1000,'duration':1500,'legacy':{'media430':{'speed_start':1,'speed_end':3}}},1000);
  expect(c['visual_samples'],[{'seconds':2.0,'text':'inside'}]);expect(c['visual_samples_only'],true);expect(c.containsKey('visual_description'),false);
 });
}
