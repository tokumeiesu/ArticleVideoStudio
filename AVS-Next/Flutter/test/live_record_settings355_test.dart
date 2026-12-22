import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/live_recording.dart';
import 'package:avs_next/platform/live_encoder.dart';
import 'package:avs_next/gpu_frame.dart';
import 'package:flutter/widgets.dart';
void main(){
  test('record settings validate dimensions, FPS and bitrate',(){
    for(final fps in LiveRecordSettings.frameRates){
      final s=LiveRecordSettings.tryCreate(1080,1920,fps,8000,manual:true)!;
      expect([s.width,s.height,s.fps,s.bitrate],[1080,1920,fps,8000]);
    }
    for(final dims in [(63,432),(769,432),(1922,1080),(1280,0),(1280,721)]){
      expect(LiveRecordSettings.tryCreate(dims.$1,dims.$2,30,4000),isNull);
    }
    expect(LiveRecordSettings.tryCreate(768,432,29,4000),isNull);
    for(final b in [null,399,50001])expect(LiveRecordSettings.tryCreate(768,432,30,b,manual:true),isNull);
    expect(LiveRecordSettings.tryCreate(768,432,30,null)!.bitrate,isNull);
  });
  test('manual bitrate reaches raw input and mux without conflicting CRF',(){
    for(final hevc in [true,false]){
      final a=liveRecordArgs(12345,12346,'test.mp4',hevc,1080,1920,60,bitrate:8000);
      expect(a[a.indexOf('-video_size')+1],'1080x1920');
      expect(a[a.indexOf('-framerate')+1],'60');
      expect(a[a.indexOf('-g')+1],'60');
      expect(a[a.indexOf('-b:v')+1],'8000k');
      expect(a,isNot(contains('-crf')));
      expect(a,contains('+hybrid_fragmented+frag_keyframe'));
      final hw=liveRecordOutputOptions(hevc,1080,1920,60,LiveEncoderPlan(hevc?'hevc_nvenc':'av1_nvenc'),bitrate:8000);
      expect(hw[hw.indexOf('-b:v')+1],'8000k');
      expect(liveRecordOutputOptions(hevc,768,432,30,null),contains('-crf'));
    }
  });
  test('portrait output is not silently scaled to its width',(){
    final s=GpuFrameSpec.from([{'path':'test.png','transform':{}}],const Size(1080,1920),maxSide:1920)!;
    expect([s.width,s.height],[1080,1920]);
  });
}
