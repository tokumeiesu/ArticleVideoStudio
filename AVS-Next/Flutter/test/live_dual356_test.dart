import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/live_recording.dart';
import 'package:avs_next/platform/live_encoder.dart';
void main(){
  test('tee quotes full file token including separators and apostrophe',(){
    expect(liveTeeQuote(r"a|b\c'd"),r"'a|b\c'\''d'");
  });
  test('shared encoder and isolated mux options',(){
    for(final hevc in [true,false]){
      final target=LiveStreamTarget(key:'test-0000-fake-1111',height:720,bitrate:4000,hevc:hevc);
      final plan=LiveEncoderPlan(hevc?'libx265':'libaom-av1',hardware:false);
      final args=target.dualArgs(12345,12346,r'C:\AVS\output.mp4',plan);
      expect(args.where((v)=>v=='-c:v').length,1);
      expect(args.where((v)=>v=='-c:a').length,1);
      expect(args[args.indexOf('-flags')+1],'+global_header');
      expect(args.last,contains(r"'file:C:\AVS\output.mp4'"));
      expect(args.last,contains('tls_verify=1:verifyhost=a.rtmps.youtube.com'));
      expect(args.last,contains('rtmp_enhanced_codecs=${hevc?'hvc1':'av01'}'));
      expect(args.last,contains('onfail=abort'));
      expect(args.last,contains('+hybrid_fragmented+frag_keyframe'));
      final probe=target.dualOutputOptions(plan,'/tmp/probe.mp4','/tmp/probe.flv',localProbe:true);
      expect(probe.last,contains('file:/tmp/probe.flv'));
      expect(probe.last,isNot(contains('rtmps')));
      expect(probe.last,isNot(contains('test-0000-fake-1111')));
    }
  });
}
