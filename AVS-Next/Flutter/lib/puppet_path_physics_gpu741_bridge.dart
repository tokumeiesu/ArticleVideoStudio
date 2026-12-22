import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'platform/native_library.dart';

typedef _PathPhysicsRunNative741 = Int32 Function(Pointer<Float>, Uint32, Pointer<Float>);
typedef _PathPhysicsRunDart741 = int Function(Pointer<Float>, int, Pointer<Float>);

/// Persistent GPU solver ABI. Each input row is 128 floats and each output
/// row is only 16 deformation offsets; integrator state remains GPU-resident.
class PuppetPathPhysicsGpu741 {
  static final _PathPhysicsRunDart741? _run = _load();
  static _PathPhysicsRunDart741? _load() {
    try {
      return openNativeLibrary().lookupFunction<_PathPhysicsRunNative741, _PathPhysicsRunDart741>('avs_next_path_physics_batch741');
    } catch (_) { return null; }
  }

  static bool _validRow(List<double> r) {
    if (r.length != 128 || r.any((v) => !v.isFinite || v.abs() > 1e9)) return false;
    if (!(r[0] == 0 || r[0] == 1) || r[1] < 2 || r[1] > 8 ||
        r[1] != r[1].roundToDouble() || r[2] < 0 || r[2] > .05 ||
        !(r[3] == 0 || r[3] == 1) || r[4] < 0 || r[4] > 5 ||
        r[5] < .01 || r[5] > 10000 || r[6].abs() > 10000 ||
        r[7] < 0 || r[7] > 100 || r[8] < 0 || r[8] > 100 ||
        r[9] < 0 || r[9] > 10000 || r[10] < 0 || r[10] > 10000 ||
        r[11].abs() > 10000 || r[12].abs() > 10000 ||
        !(r[21] == 0 || r[21] == 1) ||
        r[22] < 0 || r[22] > 65535 || r[22] != r[22].roundToDouble() ||
        r[23] < 0 || r[23] > 65535 || r[23] != r[23].roundToDouble() ||
        (r[22] == 0 && r[23] == 0)) return false;
    final points = r[1].toInt();
    for (var i = 0; i < points - 1; i++) {
      if (!r[40 + i].isFinite || r[40 + i] <= 1e-6 || r[40 + i] > 1e6) return false;
    }
    for (var i = 120; i < 128; i++) { if (r[i] != 0) return false; }
    return true;
  }

  static bool validBatch(List<List<double>> rows) {
    if (rows.isEmpty || rows.length > 32 || !rows.every(_validRow)) return false;
    final tokens = <int>{};
    for (final row in rows) {
      final token = row[22].toInt() | (row[23].toInt() << 16);
      if (!tokens.add(token)) return false;
    }
    return true;
  }

  static List<List<double>>? step(List<List<double>> rows) {
    if (!validBatch(rows) || _run == null) return null;
    final input = calloc<Float>(rows.length * 128);
    final output = calloc<Float>(rows.length * 16);
    try {
      final inputView = input.asTypedList(rows.length * 128);
      for (var i = 0; i < rows.length; i++) {
        inputView.setRange(i * 128, (i + 1) * 128, rows[i]);
      }
      if (_run!(input, rows.length, output) != 0) return null;
      final values = output.asTypedList(rows.length * 16);
      final result = <List<double>>[];
      for (var i = 0; i < rows.length; i++) {
        final row = List<double>.generate(16, (j) => values[i * 16 + j]);
        if (row.any((v) => !v.isFinite || v.abs() > 1e9)) return null;
        result.add(row);
      }
      return result;
    } catch (_) {
      return null;
    } finally {
      calloc.free(input);
      calloc.free(output);
    }
  }
}
