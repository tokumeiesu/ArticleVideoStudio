import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import '../lib/puppet_mesh_transform743.dart';

void main() {
  test('custom pivot overrides the selection centroid', () {
    final points = {
      0: const Offset(1, 0),
      1: const Offset(3, 0),
    };
    expect(
      PuppetMeshTransform743.resolvePivot(
        points,
        customPivot: const Offset(-2, 4),
      ),
      const Offset(-2, 4),
    );
    expect(PuppetMeshTransform743.resolvePivot(points), const Offset(2, 0));
  });

  test('drag rotation uses pivot-relative vectors and wraps at pi', () {
    final previous = Offset(math.cos(179 * math.pi / 180), math.sin(179 * math.pi / 180));
    final current = Offset(math.cos(-179 * math.pi / 180), math.sin(-179 * math.pi / 180));
    expect(
      PuppetMeshTransform743.rotationStep(previous, current),
      closeTo(2 * math.pi / 180, 1e-9),
    );
  });

  test('drag scale uses vector lengths without subtracting pivot twice', () {
    expect(
      PuppetMeshTransform743.scaleFactor(const Offset(2, 0), const Offset(5, 0)),
      2.5,
    );
  });

  test('numeric scale supports independent X and Y axes around custom pivot', () {
    final source = {
      0: const Offset(2, 3),
      1: const Offset(4, 7),
    };
    final pivot = const Offset(1, 1);
    final deltas = PuppetMeshTransform743.scaleDeltas(source, pivot, 2, .5);
    final result = PuppetMeshTransform743.preview(source, deltas);
    expect(result[0], const Offset(3, 2));
    expect(result[1], const Offset(7, 4));
  });

  test('invalid pivot and zero-length drag are rejected', () {
    expect(
      () => PuppetMeshTransform743.resolvePivot(
        {0: const Offset(0, 0)},
        customPivot: Offset(double.nan, 0),
      ),
      throwsFormatException,
    );
    expect(
      () => PuppetMeshTransform743.rotationStep(Offset.zero, const Offset(1, 0)),
      throwsFormatException,
    );
    expect(
      () => PuppetMeshTransform743.scaleFactor(Offset.zero, const Offset(1, 0)),
      throwsFormatException,
    );
  });
}
