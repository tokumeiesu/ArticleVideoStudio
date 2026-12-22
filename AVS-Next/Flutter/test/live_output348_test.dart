import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/live_output.dart';

void main(){
  test('rational timestamps do not accumulate truncation',(){
    expect(LiveOutputClock.pts(60,30),2000000);
    expect(LiveOutputClock.pts(96000,48000),2000000);
    expect(LiveOutputClock.pts(2,30)-LiveOutputClock.pts(1,30),33333);
    expect(LiveOutputClock.pts(3,30)-LiveOutputClock.pts(2,30),33334);
  });
  test('bounded local output, contiguous PCM and monotonic video',()async{
    var audioEnd=0,videoEnd=0,video=0,audio=0;
    final result=await runLiveOutput(fps:24,seconds:1,current:()=>true,width:2,height:2,liveAudio:false,
      readVideo:()async=>Uint8List(16),readAudio:(n)async=>Uint8List(n*8),
      videoSink:(p)async{expect(p.ptsUs,greaterThanOrEqualTo(videoEnd));videoEnd=p.ptsUs+p.durationUs;video++;},
      audioSink:(p)async{expect(p.ptsUs,audioEnd);audioEnd+=p.durationUs;audio+=p.units;});
    expect(audioEnd,1000000);expect(audio,48000);expect(video,result.videoFrames);expect(video+result.droppedVideo,24);
  });
  test('invalidated session stops before reading',()async{
    await expectLater(runLiveOutput(fps:30,seconds:1,current:()=>false,width:2,height:2,liveAudio:false,
      readVideo:()async=>throw StateError('unexpected video'),readAudio:(_)async=>throw StateError('unexpected audio'),
      videoSink:(_)async{},audioSink:(_)async{}),throwsStateError);
  });
}
