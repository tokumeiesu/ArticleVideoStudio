import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/live_recording.dart';

void main(){
  for(final hevc in [true,false]){
    test('recording and tee use only the selected MP4 mux (HEVC=$hevc)',(){
      final args=liveRecordArgs(12345,12346,'record.mp4',hevc,640,360,30,hybrid:false);
      expect(args,containsAllInOrder(['-movflags','+faststart','-f','mp4','record.mp4']));
      expect(args,isNot(contains('+hybrid_fragmented+frag_keyframe')));
      expect(liveRecordArgs(12345,12346,'record.mp4',hevc,640,360,30),contains('+hybrid_fragmented+frag_keyframe'));
      final tee=liveDualMux('record.mp4','local.flv',hevc:hevc,localProbe:true,resilient:true,hybrid:false);
      expect(tee,contains('f=mp4:movflags=+faststart'));
      expect(tee,isNot(contains('hybrid_fragmented')));
      expect(tee,contains('f=flv'));
      expect(tee,contains('use_fifo=1'));
      expect(liveDualMux('record.mp4','local.flv',hevc:hevc,localProbe:true),contains('+hybrid_fragmented+frag_keyframe'));
    });
  }
}
