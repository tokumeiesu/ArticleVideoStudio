import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/platform/linux_capture_adapter.dart';
void main(){
  test('monitor-only and window-only remain distinct choices',(){
    final monitor=parseWaylandScope792('AVS_WAYLAND_SCOPES 1\n');
    expect([monitor.monitor,monitor.window,monitor.error],[true,false,null]);
    final window=parseWaylandScope792('AVS_WAYLAND_SCOPES 2');
    expect([window.monitor,window.window,window.error],[false,true,null]);
    final both=parseWaylandScope792('AVS_WAYLAND_SCOPES 3');
    expect(both.monitor&&both.window,true);
  });
  test('reports embedded cursor only when explicitly advertised with a valid scope',(){
    expect(parseWaylandScope792('AVS_WAYLAND_SCOPES 3 CURSOR 2').embeddedCursor,true);
    expect(parseWaylandScope792('AVS_WAYLAND_SCOPES 3 CURSOR 0').embeddedCursor,false);
    expect(parseWaylandScope792('AVS_WAYLAND_SCOPES 0 CURSOR 2').embeddedCursor,false);
  });
  test('invalid, unsupported and ambiguous responses fail closed',(){
    for(final data in ['','AVS_WAYLAND_SCOPES 0','AVS_WAYLAND_SCOPES 4','AVS_WAYLAND_SCOPES 1\nAVS_WAYLAND_SCOPES 2']){
      final scope=parseWaylandScope792(data);
      expect(scope.monitor||scope.window,false);expect(scope.error,isNotNull);
    }
  });
}
