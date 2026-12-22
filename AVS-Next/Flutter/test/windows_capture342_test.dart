import 'package:flutter_test/flutter_test.dart';
import '../lib/platform/windows_capture_adapter.dart';
void main(){
 test('WGC is admitted only with all required options',(){
  const help='  hwnd value\n  dup_frames bool\n  capture_cursor bool\n  display_border bool\n  max_framerate rate\n  resize_mode mode\n  scale_aspect value\n';
  expect(hasWindowsGraphicsCapture(help),isTrue);
  expect(hasWindowsGraphicsCapture(help.replaceAll('dup_frames','other')),isFalse);
  expect(windowsCaptureGraph(0x123456),contains('hwnd=0x123456:'));
  expect(windowsCaptureGraph(0x123456),contains('display_border=1'));
  expect(()=>windowsCaptureGraph(0),throwsArgumentError);
 });
 test('unique audio endpoint, never video or ambiguous friendly name',(){
  const listing='''[dshow] "Camera" (video)
[dshow] Alternative name "@device_pnp_cam"
[dshow] "Input" (audio)
[dshow] Alternative name "@device_cm_A"
[dshow] "Input" (audio)
[dshow] Alternative name "@device_cm_B"
[dshow] "Duplicate" (audio)
[dshow] Alternative name "@device_cm_A"
[dshow] "Unsafe" (audio)
[dshow] Alternative name "@device_cm_A:video=x"
''';
  final devices=parseDirectShowAudio(listing);expect(devices.map((x)=>x.endpoint),['@device_cm_A','@device_cm_B']);
  expect(windowsAudioArgs(devices[1]),containsAll(['audio=@device_cm_B','48000','2','pcm_s16le','pipe:1']));
  expect(()=>windowsAudioArgs(const CaptureAudioDevice('invalid','@device_cm_A:video=x')),throwsArgumentError);
 });
}
