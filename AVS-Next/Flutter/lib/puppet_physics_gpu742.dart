import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'platform/native_library.dart';

typedef _PhysicsRunNative742 = Int32 Function(Pointer<Float>, Uint32, Pointer<Uint32>, Pointer<Float>);
typedef _PhysicsRunDart742 = int Function(Pointer<Float>, int, Pointer<Uint32>, Pointer<Float>);

/// Persistent Connected Physics GPU bridge. Each driver's integrator state is
/// keyed by a 32-bit token and retained in the native same-device storage cache.
/// Only [dx, dy, bobX, bobY] are read back; CPU state remains the checkpoint shadow.
class PuppetPhysicsGpu742 {
  static final _PhysicsRunDart742? _run = _load();

  static _PhysicsRunDart742? _load() {
    try {
      return openNativeLibrary().lookupFunction<_PhysicsRunNative742, _PhysicsRunDart742>('avs_next_physics_batch742');
    } catch (_) { return null; }
  }

  static List<int> tokenFlags(int spring, int localOnly, int token) =>
      [spring, localOnly, token & 0xffff, (token >>> 16) & 0xffff];

  static bool validBatch(List<List<double>> drivers, List<List<int>> flags) {
    final count = drivers.length;
    if (count < 1 || count > 32 || flags.length != count) return false;
    final tokens = <int>{};
    for (var i = 0; i < count; i++) {
      final row = drivers[i], f = flags[i];
      if (row.length != 16 || row.any((v) => !v.isFinite || v.abs() > 1e9) ||
          f.length != 4 || f[0] < 0 || f[0] > 1 || f[1] < 0 || f[1] > 1 ||
          f[2] < 0 || f[2] > 65535 || f[3] < 0 || f[3] > 65535) return false;
      if (row[0].abs() > 1e6 || row[1].abs() > 1e6 || row[2].abs() > 1e6 ||
          row[3].abs() > 1e6 || row[4].abs() > 1e6 || row[5].abs() > 1e6 ||
          row[6].abs() > 1e6 || row[8].abs() > 1e6 || row[9].abs() > 1e6 ||
          row[10] < 0 || row[10] > .05 || row[11] < 0 || row[11] > 1e6 ||
          row[12] < 1 || row[12] > 100000 || row[13] < .01 || row[13] > 30 ||
          row[14] < 0 || row[14] > 5 || row[15] < 0 || row[15] > 5) return false;
      final token = f[2] | (f[3] << 16);
      if (token == 0 || !tokens.add(token)) return false;
    }
    return true;
  }

  static bool matches(List<double> gpu, {required double dx, required double dy, required double bobX, required double bobY}) {
    if (gpu.length != 4 || gpu.any((v) => !v.isFinite || v.abs() > 1e9)) return false;
    final cpu = [dx, dy, bobX, bobY];
    for (var i = 0; i < 4; i++) {
      final tolerance = .05 + cpu[i].abs() * .00002;
      if ((gpu[i] - cpu[i]).abs() > tolerance) return false;
    }
    return true;
  }

  static List<List<double>>? step(List<List<double>> drivers, List<List<int>> flags) {
    if (!validBatch(drivers, flags) || _run == null) return null;
    final count = drivers.length;
    final input = calloc<Float>(count * 16);
    final flag = calloc<Uint32>(count * 4);
    final output = calloc<Float>(count * 4);
    try {
      final inputView = input.asTypedList(count * 16);
      final flagView = flag.asTypedList(count * 4);
      for (var i = 0; i < count; i++) {
        inputView.setRange(i * 16, (i + 1) * 16, drivers[i]);
        flagView.setRange(i * 4, (i + 1) * 4, flags[i]);
      }
      if (_run!(input, count, flag, output) != 0) return null;
      final values = output.asTypedList(count * 4);
      final result = <List<double>>[];
      for (var i = 0; i < count; i++) {
        final row = List<double>.generate(4, (j) => values[i * 4 + j]);
        if (row.any((v) => !v.isFinite || v.abs() > 1e9)) return null;
        result.add(row);
      }
      return result;
    } catch (_) {
      return null;
    } finally {
      calloc.free(input);
      calloc.free(flag);
      calloc.free(output);
    }
  }
}
