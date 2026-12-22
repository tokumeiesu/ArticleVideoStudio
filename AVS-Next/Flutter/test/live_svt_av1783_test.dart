import 'package:flutter_test/flutter_test.dart';
import '../lib/platform/live_encoder.dart';
import '../lib/live_recording.dart';

void main(){
 const svt=LiveEncoderPlan('libsvtav1',hardware:false);
 test('desktop SVT-AV1 fallback never becomes a hardware claim',(){
  for(final os in ['windows','linux','macos']){
   final candidates=liveEncoderCandidates(os,false,LiveEncoderMode.software,[]);
   expect(candidates.map((e)=>e.name),['libaom-av1','libsvtav1']);
   expect(candidates.every((e)=>!e.hardware),true);
   expect(liveEncoderCandidates(os,false,LiveEncoderMode.hardware,[]).any((e)=>e.name==svt.name),false);
   expect(liveEncoderCandidates(os,true,LiveEncoderMode.software,[]).map((e)=>e.name),['libx265']);
  }
 });
 test('actual recording/stream/dual argument builders use SVT-specific flags',(){
  final rec=liveRecordOutputOptions(false,640,360,30,svt);
  final target=LiveStreamTarget(key:'test-test-test-test-test',height:360,bitrate:1000,hevc:false);
  final flv=target.outputOptions(svt);
  final dual=target.dualOutputOptions(svt,'probe.mp4','probe.flv',localProbe:true);
  expect(rec,containsAll(['libsvtav1','-crf','36','+hybrid_fragmented+frag_keyframe']));
  expect(flv,containsAll(['libsvtav1','1000k','flv']));
  expect(dual,containsAll(['libsvtav1','tee','+global_header']));
  for(final args in [rec,flv,dual]){
   expect(args.any((a)=>a.startsWith('pred-struct=1')),isTrue);
   expect(args, isNot(contains('libaom-av1')));
   expect(args, isNot(contains('-cpu-used')));
  }
  expect(flv,isNot(contains('-crf')));
  expect(flv,contains('pred-struct=1:rc=2'));
  expect(flv,isNot(contains('-maxrate')));
 });
}

