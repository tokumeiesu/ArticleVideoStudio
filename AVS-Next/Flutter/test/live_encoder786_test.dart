import 'package:avs_next/platform/live_encoder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final hevc in [true, false]) {
    final name = hevc ? 'hevc_mf' : 'av1_mf';
    test('$name is an optional Windows hardware-only fallback', () {
      final automatic = liveEncoderCandidates('windows', hevc, LiveEncoderMode.automatic, []);
      expect(automatic[3].name, name);
      expect(automatic[3].hardware, isTrue);
      expect(automatic[4].hardware, isFalse);
      expect(liveEncoderCandidates('windows', hevc, LiveEncoderMode.hardware, []).last.name, name);
      expect(liveEncoderCandidates('windows', hevc, LiveEncoderMode.software, []).map((p)=>p.name), isNot(contains(name)));
      for (final other in ['linux','macos','ios','android']) {
        expect(liveEncoderCandidates(other, hevc, LiveEncoderMode.automatic, []).map((p)=>p.name), isNot(contains(name)));
      }
    });
    test('$name explicitly requires hardware and configures streaming', () {
      final plan = LiveEncoderPlan(name);
      final recording = plan.hardwareOptions(hevc,false,2600);
      final live = plan.hardwareOptions(hevc,true,2600);
      expect(recording, containsAllInOrder(['-c:v',name,'-hw_encoding','1','-pix_fmt','nv12','-b:v','2600k']));
      expect(live, containsAllInOrder(['-hw_encoding','1','-scenario','live_streaming','-rate_control','cbr']));
      expect(recording.contains('hvc1'), hevc);
      expect(live, isNot(contains('-tag:v')));
    });
  }
}
