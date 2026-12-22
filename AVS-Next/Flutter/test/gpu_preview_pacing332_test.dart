import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/gpu_frame.dart';
void main(){
 test('playback pacing is measured from start, failures back off',(){
  int ms(bool playing,bool failed,int elapsed)=>previewRenderDelay(playing:playing,failed:failed,elapsedMs:elapsed).inMilliseconds;
  expect(ms(true,false,0),16);expect(ms(true,false,7),9);expect(ms(true,false,16),0);expect(ms(true,false,80),0);
  expect(ms(false,false,80),0);expect(ms(true,true,80),500);expect(ms(false,true,0),500);
 });
}
