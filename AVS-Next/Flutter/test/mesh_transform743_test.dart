import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import '../lib/puppet_mesh_transform743.dart';

void main() {
  test('centroid uses only the selected vertices', () {
    expect(
      PuppetMeshTransform743.centroid({
        2: const Offset(0, 0),
        5: const Offset(4, 2),
        9: const Offset(2, 4),
      }),
      const Offset(2, 2),
    );
  });

  test('rotation returns per-vertex deltas around the selected centroid', () {
    final source = {
      0: const Offset(1, 0),
      1: const Offset(-1, 0),
      2: const Offset(0, 0),
    };
    final delta = PuppetMeshTransform743.rotateDeltas(
      source, Offset.zero, 3.141592653589793 / 2,
    );
    final moved = PuppetMeshTransform743.preview(source, delta);
    expect(moved[0]!.dx.abs(), lessThan(1e-9));
    expect(moved[0]!.dy, closeTo(1, 1e-9));
    expect(moved[1]!.dx.abs(), lessThan(1e-9));
    expect(moved[1]!.dy, closeTo(-1, 1e-9));
    expect(moved[2], Offset.zero);
  });

  test('scale preserves the pivot and applies non-uniform axes', () {
    final source = {
      0: const Offset(1, 2),
      1: const Offset(3, 4),
    };
    final delta = PuppetMeshTransform743.scaleDeltas(
      source, const Offset(1, 2), 2, .5,
    );
    final moved = PuppetMeshTransform743.preview(source, delta);
    expect(moved[0], const Offset(1, 2));
    expect(moved[1], const Offset(5, 3));
  });

  test('invalid transforms are rejected before model writes', () {
    expect(
      () => PuppetMeshTransform743.rotateDeltas(
        {0: const Offset(0, 0)}, Offset.zero, double.nan,
      ),
      throwsFormatException,
    );
    expect(
      () => PuppetMeshTransform743.scaleDeltas(
        {0: const Offset(0, 0)}, Offset.zero, 0, 1,
      ),
      throwsFormatException,
    );
  });
}
