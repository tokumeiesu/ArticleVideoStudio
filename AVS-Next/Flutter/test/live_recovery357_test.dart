import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/live_recording.dart';
import 'package:avs_next/platform/live_encoder.dart';
void main(){
  test('network only FIFO, strict local preflight and verified TLS',(){
    final t=LiveStreamTarget(key:'test-0000-fake-1111',height:720,bitrate:4000,hevc:true);
    final p=LiveEncoderPlan('libx265',hardware:false);
    final a=t.dualArgs(12345,12346,'/tmp/record.mp4',p);
    expect(a[a.indexOf('-fifo_options')+1],liveNetworkFifoOptions);
    expect(a.last.split('|').first,contains('onfail=abort'));
    expect(a.last.split('|').first,isNot(contains('use_fifo')));
    expect(a.last.split('|').last,contains('onfail=ignore:use_fifo=1'));
    expect(a.last,contains('tls_verify=1:verifyhost=a.rtmps.youtube.com'));
    expect(t.dualOutputOptions(p,'/tmp/a.mp4','/tmp/b.flv',localProbe:true).last,contains('onfail=abort:use_fifo=1'));
  });
  test('chunked bounded diagnostics only expose enum events',(){
    final events=<LiveNetworkEvent>[];final h=LiveNetworkHealth(onEvent:events.add);
    h.add('[fifo @ 0x01] Error opening secret'.codeUnits);h.add('-key\n[fifo @ 0x01] Recovery successful\n'.codeUnits);
    h.add('[fifo @ 0x01] FIFO queue full\n'.codeUnits);
    h.add(List.filled(5000,65));h.add('\n[tee @ 0x01] Slave muxer #1 failed: secret\n'.codeUnits);h.finish();
    expect(events,[LiveNetworkEvent.retrying,LiveNetworkEvent.recovered,LiveNetworkEvent.overflow,LiveNetworkEvent.detached]);
    expect(h.detached,isTrue);expect(h.disrupted,isTrue);expect(h.recoveries,1);
  });
}
