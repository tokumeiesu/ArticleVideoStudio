import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/live_timeline_output.dart';
import '../lib/live_output.dart';
void main(){
  test('rational slots, nonzero start, no end overshoot',(){
    final range=LiveTimelineRange({},30,75,30);
    expect(range.tickAtSlot(1,30),31);
    expect(range.tickAtSlot(44,30),74);
    expect(range.tickAtSlot(45,30),isNull);
    expect(range.seconds,2);expect(range.audioFrames,72000);
  });
  test('fractional tick-rate sample boundaries',(){
    final range=LiveTimelineRange({},1,3,44100);
    expect(range.audioFrames,2);expect(range.seconds,1);
  });
  test('automatic finite output with indexed render',()async{
    final slots=<int>[];var audio=0;
    final result=await runLiveOutput(fps:30,seconds:null,maxSeconds:1,stop:LiveOutputStop(),current:()=>true,width:2,height:2,liveAudio:true,
      readVideo:()async=>throw StateError('unindexed render'),readVideoAt:(slot)async{slots.add(slot);return Uint8List(16);},readAudio:(n)async=>Uint8List(n*8),
      videoSink:(_)async{},audioSink:(p)async{audio+=p.units;});
    expect(audio,48000);expect(result.videoFrames+result.droppedVideo,30);
    expect(slots,orderedEquals(slots.toSet().toList()..sort()));expect(slots.last,lessThan(30));
  });
}
