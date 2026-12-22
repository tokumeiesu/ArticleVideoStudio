import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/transport.dart';
void main(){
 test('visual clock clamps normally and wraps in repeat mode',(){
  expect(previewTick(75,25,100),100);expect(previewTick(75,25,100,repeat:true),0);
  expect(previewTick(75,100000025,100,repeat:true),0);
 });
 test('audio clock uses consumed sample phase, not elapsed wall time',(){
  expect(pcmRepeatTick(75,1199,1000,100),99);
  expect(pcmRepeatTick(75,1200,1000,100),0);
  expect(pcmRepeatTick(75,2048,1000,100),17);
  expect(pcmRepeatTick(0,4800*1000000,1000,100),0);
  expect(pcmRepeatTick(0,4801,1001,101),100);
  expect(pcmRepeatTick(99999,0,1000000,100000),0);
  expect(()=>pcmRepeatTick(100,0,1000,100),throwsArgumentError);
 });
}
