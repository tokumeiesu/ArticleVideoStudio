import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/platform/live_encoder.dart';
import 'package:avs_next/live_recording.dart';
void main(){
  test('platform and policy candidates do not silently change codec',(){
    expect(liveEncoderCandidates('windows',false,LiveEncoderMode.automatic,[]).map((p)=>p.name),['av1_nvenc','av1_qsv','av1_amf','av1_mf','libaom-av1','libsvtav1']);
    expect(liveEncoderCandidates('macos',false,LiveEncoderMode.hardware,[]),isEmpty);
    expect(liveEncoderCandidates('macos',true,LiveEncoderMode.automatic,[]).map((p)=>p.name),['hevc_videotoolbox','libx265']);
    expect(liveEncoderCandidates('linux',true,LiveEncoderMode.software,['/dev/dri/renderD128']).map((p)=>p.name),['libx265']);
    expect(liveEncoderCandidates('linux',true,LiveEncoderMode.hardware,List.generate(8,(i)=>'/dev/dri/renderD${128+i}')).length,7);
    expect(listedVideoEncoders(' V....D hevc_nvenc NVIDIA\n A..... aac AAC\n V..... av1_qsv Intel'),{'hevc_nvenc','av1_qsv'});
  });
  test('same output plan, hardware pixel format and options isolated',(){
    const plan=LiveEncoderPlan('hevc_vaapi',device:'/dev/dri/renderD128');
    final a=liveRecordArgs(12345,12346,'out.mp4',true,768,432,30,encoder:plan);
    expect(a.indexOf('-vaapi_device'),lessThan(a.indexOf('-i')));
    expect(a[a.indexOf('-pix_fmt')+1],'vaapi');expect(a,contains('format=nv12,hwupload'));
    expect(a, isNot(contains('libx265')));expect(a,contains('hvc1'));
    final t=LiveStreamTarget(key:'test-0000-fake-1111',height:720,bitrate:4000,hevc:true);
    final s=t.args(12345,12346,encoder:plan);
    expect(s,contains('hevc_vaapi'));expect(s,contains('4000k'));expect(s,isNot(contains('-movflags')));expect(s[s.indexOf('-tls_verify')+1],'1');
    expect(const LiveEncoderPlan('hevc_videotoolbox').hardwareOptions(true,false,2000),containsAll(['-allow_sw','0']));
  });
}
