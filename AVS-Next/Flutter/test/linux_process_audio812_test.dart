import 'package:avs_next/platform/linux_capture_adapter.dart';
import 'package:avs_next/platform/windows_capture_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  test('selected playback protocol accepts only an explicit PID, without any monitor fallback',(){
    const window=CaptureWindow(42,2147483647,'Test fixture');
    expect(linuxProcessAudioArgs812('/local/helper.py',window),['/local/helper.py','--record-process','2147483647']);
    expect(()=>linuxProcessAudioArgs812('/local/helper.py',const CaptureWindow(0,42,'No window')),throwsArgumentError);
    expect(()=>linuxProcessAudioArgs812('/local/helper.py',const CaptureWindow(10,0,'No PID')),throwsArgumentError);
    expect(()=>linuxAudioArgs(const CaptureAudioDevice('App','process-loopback',processWindow:window)),throwsArgumentError);
  });
}
