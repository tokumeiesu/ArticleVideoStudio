import 'puppet_document.dart' show PuppetPart;
import 'puppet_path_physics690.dart';
import 'puppet_path_physics_gpu740.dart';

/// Per-motion identity for the renderer's 32-slot persistent GPU state cache.
/// A new token invalidates any GPU state after reset, restore or CPU fallback.
class PuppetPathPhysicsGpuState741 {
  static int _nextToken = 1;
  static final Expando<int> _tokens = Expando<int>('AVS Path Physics GPU state 741');

  static int _allocate() {
    final value = _nextToken;
    _nextToken = (_nextToken + 1) & 0xffffffff;
    if (_nextToken == 0) _nextToken = 1;
    return value;
  }

  static int tokenFor(PuppetPathMotion690 motion) {
    final current = _tokens[motion];
    if (current != null) return current;
    final next = _allocate();
    _tokens[motion] = next;
    return next;
  }

  static void invalidate(PuppetPathMotion690 motion) {
    _tokens[motion] = _allocate();
  }
}

extension PuppetPathMotionGpu741 on PuppetPathMotion690 {
  List<double>? gpuInput741(PuppetPart path, List<double> delta, double dt) {
    final row = gpuInput740(path, delta, dt);
    if (row == null) return null;
    final token = PuppetPathPhysicsGpuState741.tokenFor(this);
    row[22] = (token & 0xffff).toDouble();
    row[23] = (token >>> 16).toDouble();
    return row;
  }

  void invalidateGpuState741() => PuppetPathPhysicsGpuState741.invalidate(this);

  bool gpuOffsetsMatch741(List<double> gpu, List<double> canonicalCpu) {
    final needed = rest.length * 2;
    if (gpu.length != 16 || canonicalCpu.length != needed ||
        gpu.any((v) => !v.isFinite || v.abs() > 1e9) ||
        canonicalCpu.any((v) => !v.isFinite || v.abs() > 1e9)) return false;
    for (var i = 0; i < needed; i++) {
      final tolerance = 0.025 + canonicalCpu[i].abs() * 0.00002;
      if ((gpu[i] - canonicalCpu[i]).abs() > tolerance) return false;
    }
    for (var i = needed; i < 16; i++) {
      if (gpu[i].abs() > 1e-5) return false;
    }
    return true;
  }

  List<double> gpuOffsets741(List<double> gpu) {
    if (gpu.length != 16 || gpu.any((v) => !v.isFinite || v.abs() > 1e9)) {
      throw const FormatException('Persistent Path physics GPU offsets');
    }
    return List<double>.generate(rest.length * 2, (i) => gpu[i]);
  }
}
