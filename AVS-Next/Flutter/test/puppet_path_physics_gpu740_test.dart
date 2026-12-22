import 'package:flutter_test/flutter_test.dart';
import '../lib/puppet_path_physics_gpu740_bridge.dart';

void main() {
  List<double> row({double mode = 0, double points = 3, double dt = 1 / 60}) {
    final value = List<double>.filled(128, 0);
    value[0] = mode;
    value[1] = points;
    value[2] = dt;
    value[4] = 1;
    value[5] = 300;
    value[6] = 9.8;
    value[7] = .01;
    value[8] = .2;
    value[9] = 10;
    value[13] = 1;
    value[16] = 1;
    for (var i = 0; i < points.toInt(); i++) {
      value[24 + i * 2] = 0;
      value[25 + i * 2] = -10.0 * i;
      value[72 + i * 2] = 0;
      value[73 + i * 2] = -10.0 * i;
      if (i < points.toInt() - 1) value[40 + i] = 10;
    }
    return value;
  }

  test('admits bounded 2..8 point Path physics rows', () {
    expect(PuppetPathPhysicsGpu740.validBatch([row()]), isTrue);
    expect(PuppetPathPhysicsGpu740.validBatch([row(mode: 1, points: 8), row()]), isTrue);
    expect(PuppetPathPhysicsGpu740.validBatch(List.generate(32, (_) => row())), isTrue);
  });

  test('rejects malformed layouts, counts, modes and frame time', () {
    expect(PuppetPathPhysicsGpu740.validBatch([]), isFalse);
    expect(PuppetPathPhysicsGpu740.validBatch([List<double>.filled(127, 0)]), isFalse);
    expect(PuppetPathPhysicsGpu740.validBatch([row(points: 1)]), isFalse);
    expect(PuppetPathPhysicsGpu740.validBatch([row(points: 8.5)]), isFalse);
    expect(PuppetPathPhysicsGpu740.validBatch([row(mode: 2)]), isFalse);
    expect(PuppetPathPhysicsGpu740.validBatch([row(dt: .051)]), isFalse);
    expect(PuppetPathPhysicsGpu740.validBatch(List.generate(33, (_) => row())), isFalse);
  });

  test('rejects non-finite values before native dispatch', () {
    final bad = row()..[104] = double.nan;
    expect(PuppetPathPhysicsGpu740.validBatch([bad]), isFalse);
  });
}
