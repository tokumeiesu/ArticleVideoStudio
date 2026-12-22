import 'dart:ui';
import 'puppet_document.dart';
import 'puppet_path_physics690.dart';

/// Fixed 128-float ABI for one PathDeformer. GPU output contains 64 floats:
/// deform offsets, angle/angular state, point/velocity state and world root.
extension PuppetPathMotionGpu740 on PuppetPathMotion690 {
  List<double>? gpuInput740(PuppetPart path, List<double> delta, double dt) {
    final n = rest.length;
    final matrix = path.matrix;
    if (n < 2 || n > 8 || matrix.length != 6 || delta.length != n * 2 ||
        !dt.isFinite || dt < 0 || matrix.any((v) => !v.isFinite) ||
        delta.any((v) => !v.isFinite || v.abs() > 1e9)) return null;
    final row = List<double>.filled(128, 0.0);
    row[0] = spec.type == 'SpringPendulum' ? 1.0 : 0.0;
    row[1] = n.toDouble();
    row[2] = dt.clamp(0.0, 0.05).toDouble();
    row[3] = spec.physicsOnly691 ? 1.0 : 0.0;
    row[4] = spec.damping;
    row[5] = spec.restore;
    row[6] = spec.gravity;
    row[7] = spec.inputScale;
    row[8] = spec.propagate;
    row[9] = spec.spring;
    row[10] = spec.restoration;
    row[11] = spec.gravityVec.dx;
    row[12] = spec.gravityVec.dy;
    for (var i = 0; i < 6; i++) { row[13 + i] = matrix[i]; }
    final previous = previousRoot;
    row[19] = previous?.dx ?? 0.0;
    row[20] = previous?.dy ?? 0.0;
    row[21] = previous == null ? 0.0 : 1.0;
    for (var i = 0; i < n; i++) {
      row[24 + i * 2] = rest[i].dx;
      row[25 + i * 2] = rest[i].dy;
      row[72 + i * 2] = positions[i].dx;
      row[73 + i * 2] = positions[i].dy;
      row[88 + i * 2] = velocities[i].dx;
      row[89 + i * 2] = velocities[i].dy;
      row[104 + i * 2] = delta[i * 2];
      row[105 + i * 2] = delta[i * 2 + 1];
    }
    for (var i = 0; i < n - 1; i++) {
      row[40 + i] = lengths[i];
      row[48 + i] = initial[i];
      row[56 + i] = angles[i];
      row[64 + i] = angular[i];
    }
    if (row.any((v) => !v.isFinite || v.abs() > 1e9)) return null;
    return row;
  }

  List<double> applyGpu740(List<double> result) {
    final n = rest.length;
    if (result.length != 64 || result.any((v) => !v.isFinite || v.abs() > 1e9)) {
      throw const FormatException('Path physics GPU result');
    }
    final nextAngles = List<double>.generate(n - 1, (i) => result[16 + i]);
    final nextAngular = List<double>.generate(n - 1, (i) => result[23 + i]);
    final nextPositions = List<Offset>.generate(n, (i) => Offset(result[30 + i * 2], result[31 + i * 2]));
    final nextVelocities = List<Offset>.generate(n, (i) => Offset(result[46 + i * 2], result[47 + i * 2]));
    if (nextAngles.any((v) => !v.isFinite || v.abs() > 1e9) ||
        nextAngular.any((v) => !v.isFinite || v.abs() > 1e9) ||
        nextPositions.any((v) => !v.dx.isFinite || !v.dy.isFinite || v.distance > 1e9) ||
        nextVelocities.any((v) => !v.dx.isFinite || !v.dy.isFinite || v.distance > 1e9)) {
      throw const FormatException('Path physics GPU state diverged');
    }
    final root = Offset(result[62], result[63]);
    if (root.distance > 1e9) throw const FormatException('Path physics GPU root diverged');
    angles = nextAngles;
    angular = nextAngular;
    positions = nextPositions;
    velocities = nextVelocities;
    previousRoot = root;
    return List<double>.generate(n * 2, (i) => result[i]);
  }
}
