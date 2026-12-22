import 'package:avs_next/video_agent435.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
 final clip={'id':'video-a','start':2000,'duration':6000};
 test('fast-path matches complete messages and converts absolute playhead to clip time',(){
  final p=quickVideoEdit899('再生ヘッドで分割してください。',[clip],11,3500,1000)!;
  expect(p.targets,['video-a']);
  expect(p.revision,11);
  expect(p.tick,3500);
  expect((p.command['steps'] as List).single['at'],1500);
  expect(quickVideoEdit899('split at playhead',[clip],11,3500,1000)!.command,p.command);
 });
 test('trim uses the selected clip and normalizes wide digits',(){
  final p=quickVideoEdit899('末尾を１．５秒カット',[clip],11,3500,1000)!;
  expect((p.command['steps'] as List).single['tail'],1500);
  expect((quickVideoEdit899('先頭を１秒カット',[clip],11,3500,1000)!.command['steps'] as List).single['head'],1000);
 });
 test('no partial matching and no targets outside selection',(){
  for(final input in ['再生ヘッドで分割してから全部消して','再生ヘッドで分割しないで','先頭を１秒カットし、音を追加','powershell']){
   expect(quickVideoEdit899(input,[clip],11,3500,1000),isNull);
  }
  expect(quickVideoEdit899('再生ヘッドで分割',[clip,clip],11,3500,1000),isNull);
  expect(()=>quickVideoEdit899('再生ヘッドで分割',[clip],11,2000,1000),throwsFormatException);
  expect(()=>quickVideoEdit899('末尾を６秒カット',[clip],11,3500,1000),throwsFormatException);
 });
}
