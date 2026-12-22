import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/live_output.dart';
void main(){
  test('graceful stop aligns audio and video, EOF once',()async{
    final stop=LiveOutputStop();var ends=0,audioEnd=0;
    final timer=Timer(const Duration(milliseconds:120),stop.request);
    try{
      final result=await runLiveOutput(fps:30,seconds:null,stop:stop,current:()=>true,width:2,height:2,liveAudio:false,
        readVideo:()async=>Uint8List(16),readAudio:(n)async=>Uint8List(n*8),
        videoSink:(_)async{},audioSink:(p)async{expect(p.ptsUs,audioEnd);audioEnd+=p.durationUs;},onAudioEnd:()async{ends++;});
      expect(ends,1);expect(result.audioFrames%48000,0);
      expect(result.audioFrames~/48000*30,result.videoFrames+result.droppedVideo);
      expect(audioEnd,result.audioFrames*1000000~/48000);
    }finally{timer.cancel();}
  });
  test('invalidation is failure rather than graceful stop',()async{
    final stop=LiveOutputStop()..request();
    await expectLater(runLiveOutput(fps:30,seconds:null,stop:stop,current:()=>false,width:2,height:2,liveAudio:false,
      readVideo:()async=>throw StateError('unexpected'),readAudio:(_)async=>throw StateError('unexpected'),videoSink:(_)async{},audioSink:(_)async{}),throwsStateError);
  });
}
