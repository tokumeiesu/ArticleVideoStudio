import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Pure per-vertex transforms used by the Niji mesh editor. Returned values
/// are deltas, so callers can apply them to either base vertices or an armed
/// deformation key without replacing unrelated mesh metadata.
class PuppetMeshTransform743 {
  static Offset resolvePivot(Map<int, Offset> points, {Offset? customPivot}) {
    final pivot = customPivot ?? centroid(points);
    if (!pivot.dx.isFinite || !pivot.dy.isFinite ||
        pivot.dx.abs() > 1e9 || pivot.dy.abs() > 1e9) {
      throw const FormatException('メッシュ変形Pivotが不正です');
    }
    return pivot;
  }

  /// Returns the shortest signed angular step between two pivot-relative
  /// pointer vectors. Keeping this incremental avoids a discontinuity at ±π.
  static double rotationStep(Offset previous, Offset current) {
    if (!previous.dx.isFinite || !previous.dy.isFinite ||
        !current.dx.isFinite || !current.dy.isFinite ||
        previous.distance < 1e-9 || current.distance < 1e-9) {
      throw const FormatException('回転ドラッグの基準点が不正です');
    }
    var delta = math.atan2(current.dy, current.dx) -
        math.atan2(previous.dy, previous.dx);
    if (delta > math.pi) delta -= math.pi * 2;
    if (delta < -math.pi) delta += math.pi * 2;
    return delta;
  }

  static double scaleFactor(Offset start, Offset current) {
    if (!start.dx.isFinite || !start.dy.isFinite ||
        !current.dx.isFinite || !current.dy.isFinite ||
        start.distance < 1e-9) {
      throw const FormatException('Scale pivot distance is too small');
    }
    final factor = current.distance / start.distance;
    if (!factor.isFinite) throw const FormatException('スケール値が不正です');
    return factor.clamp(.01, 100.0).toDouble();
  }
  static Offset centroid(Map<int, Offset> points) {
    if (points.isEmpty) throw const FormatException('メッシュ頂点が選択されていません');
    var x = 0.0, y = 0.0;
    for (final point in points.values) {
      if (!point.dx.isFinite || !point.dy.isFinite ||
          point.dx.abs() > 1e9 || point.dy.abs() > 1e9) {
        throw const FormatException('メッシュ変形座標が不正です');
      }
      x += point.dx;
      y += point.dy;
    }
    return Offset(x / points.length, y / points.length);
  }

  static Map<int, Offset> rotateDeltas(
    Map<int, Offset> points,
    Offset pivot,
    double radians,
  ) {
    if (!radians.isFinite || radians.abs() > math.pi * 1000) {
      throw const FormatException('回転角度が不正です');
    }
    final c = math.cos(radians), s = math.sin(radians);
    return {
      for (final entry in points.entries)
        entry.key: () {
          final x = entry.value.dx - pivot.dx;
          final y = entry.value.dy - pivot.dy;
          return Offset(
            pivot.dx + c * x - s * y - entry.value.dx,
            pivot.dy + s * x + c * y - entry.value.dy,
          );
        }(),
    };
  }

  static Map<int, Offset> scaleDeltas(
    Map<int, Offset> points,
    Offset pivot,
    double scaleX,
    double scaleY,
  ) {
    if (!scaleX.isFinite || !scaleY.isFinite ||
        scaleX < .01 || scaleX > 100 || scaleY < .01 || scaleY > 100) {
      throw const FormatException('スケール値が範囲外です');
    }
    return {
      for (final entry in points.entries)
        entry.key: Offset(
          pivot.dx + (entry.value.dx - pivot.dx) * scaleX - entry.value.dx,
          pivot.dy + (entry.value.dy - pivot.dy) * scaleY - entry.value.dy,
        ),
    };
  }

  static Map<int, Offset> preview(
    Map<int, Offset> points,
    Map<int, Offset> deltas,
  ) => {
    for (final entry in points.entries)
      entry.key: entry.value + (deltas[entry.key] ?? Offset.zero),
  };
}
