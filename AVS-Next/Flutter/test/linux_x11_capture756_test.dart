import 'package:avs_next/platform/linux_capture_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  test('EWMH picker accepts named clients, not own process or root',(){
    final rows=parseX11CaptureWindows('''
0x00000000 0 125 host Root
0x04600001 0 125 host 日本語テスト
0x04600001 0 125 host Duplicate
0x04600002 -1 17 host AVS
0x04600003 0 0 host Missing owner
0x04600004 0 444 host Alpha editor
0x04600005 0 1 host 
x11: Cannot open display
''',ownPid:17);
    expect(rows.map((r)=>r.title),['Alpha editor','日本語テスト']);
    expect(rows.last.handle,0x04600001);
    expect(rows.last.processId,125);
  });
  test('exact drawable and local display only, with no root fallback',(){
    final args=x11WindowInputArgs(':96.0',0x1234);
    expect(args.sublist(args.indexOf('-window_id')),['-window_id','4660','-i',':96.0']);
    expect(()=>x11WindowInputArgs(':0',0),throwsArgumentError);
    expect(()=>x11WindowInputArgs(':0',0x100000000),throwsArgumentError);
    for(final value in [':0+2,3','remote:0',':0\n','-f',':0.9999']){
      expect(()=>x11WindowInputArgs(value,5),throwsArgumentError);
    }
  });
  test('old FFmpeg without per-window option is unavailable',(){
    expect(hasX11WindowCapture('  -window_id <int> Window to capture'),isTrue);
    expect(hasX11WindowCapture('  -draw_mouse <int> Draw mouse'),isFalse);
  });
}
