import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/live_output.dart';
void main(){
  test('native frame callback bypasses RGBA and preserves the PCM clock',()async{
    final slots=<int>[];var audio=0;
    final result=await runLiveOutput(fps:24,seconds:1,current:()=>true,width:2,height:2,liveAudio:false,
      readVideo:()=>throw StateError('unexpected RGBA read'),videoSink:(_)=>throw StateError('unexpected RGBA packet'),
      nativeVideoAt:(slot)async{expect(slots.isEmpty||slot>slots.last,isTrue);slots.add(slot);},
      readAudio:(n)async=>Uint8List(n*8),audioSink:(p)async{expect(p.ptsUs,LiveOutputClock.pts(audio,48000));audio+=p.units;});
    expect(audio,48000);expect(slots.length,result.videoFrames);expect(result.videoFrames+result.droppedVideo,24);
  });
}
