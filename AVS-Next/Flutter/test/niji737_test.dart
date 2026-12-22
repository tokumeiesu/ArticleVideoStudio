import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_skin628.dart';

void main() {
  test('PMDF grid geometry emits clip-space GPU skin packet without baked offsets', () {
    final source = List<double>.filled(20, 0.0);
    source[5] = 1.0;
    source[11] = 1.0;
    source[16] = 1.0;
    source[17] = 1.0;
    source[19] = 10.0;
    final packet = PuppetSkinGpuPacket737(
      points: List<double>.generate(16, (i) => i % 4 == 3 ? 0.0 : (i ~/ 4) / 3),
      sources: source,
      influences: 1,
      linear: false,
      rigToTarget: const [1.0, 0.0, 0.0, 1.0],
    );
    const xy = [0.2, 0.2, 0.8, 0.2, 0.2, 0.8];
    final geometry = PuppetAffineGeometry659.gridLattice662(
      xy, xy, const [0.0, 0.0, 1.0, 0.0, 0.0, 1.0], const [0, 1, 2],
      const [1.0, 0.0, 0.0, 1.0, 0.0, 0.0],
      const [1.0, 0.0, 0.0, 1.0, 0.0, 0.0],
      const [0.0, 1.0], const [0.0, 1.0], List<double>.filled(8, 0.0),
      0.0, 0.0, 1.0, 1.0, skin737: packet,
    );
    expect(geometry, isNotNull);
    expect(geometry!.grid661![3], 14.0);
    expect(geometry.grid661![10], 2.0);
    expect(geometry.skin737, isNotNull);
    expect(geometry.skin737!.clipFromRig![0], closeTo(1 / 384, 1e-12));
    expect(geometry.skin737!.clipFromRig![3], closeTo(-1 / 216, 1e-12));
    expect(geometry.lattice662, isNotNull);
    expect(geometry.lattice663, isNull);
    expect(geometry.large695, isNull);
    expect(geometry.weldTerms733, isNull);
  });

  test('PMDF packet bounds reject unsupported source and cage sizes', () {
    final source = List<double>.filled(20, 0.0);
    source[16] = 1.0;
    source[17] = 1.0;
    source[19] = 1.0;
    final base = PuppetSkinGpuPacket737(
      points: List<double>.filled(16, 0.0),
      sources: source,
      influences: 1,
      linear: false,
      rigToTarget: const [1.0, 0.0, 0.0, 1.0],
    );
    expect(base.valid, isTrue);
    expect(PuppetSkinGpuPacket737(
      points: List<double>.filled(17 * 17 * 4, 0.0),
      sources: base.sources,
      influences: 1,
      linear: false,
      rigToTarget: base.rigToTarget,
    ).valid, isTrue);
    expect(PuppetSkinGpuPacket737(
      points: List<double>.filled(18 * 18 * 4, 0.0),
      sources: base.sources,
      influences: 1,
      linear: false,
      rigToTarget: base.rigToTarget,
    ).valid, isFalse);
  });
}
