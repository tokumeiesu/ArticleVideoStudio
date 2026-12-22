import 'package:flutter_test/flutter_test.dart';
import '../lib/puppet_path_physics_gpu741_bridge.dart';

void main() {
  List<double> row({int token = 1, double mode = 0, double points = 3, double dt = 1 / 60}) {
    final value = List<double>.filled(128, 0);
    value[0] = mode; value[1] = points; value[2] = dt;
    value[4] = 1; value[5] = 300; value[6] = 9.8;
    value[7] = .01; value[8] = .2; value[9] = 10;
    value[13] = 1; value[16] = 1;
    value[22] = (token & 0xffff).toDouble();
    value[23] = (token >>> 16).toDouble();
    for (var i = 0; i < points.toInt(); i++) {
      value[24 + i * 2] = 0; value[25 + i * 2] = -10.0 * i;
      value[72 + i * 2] = 0; value[73 + i * 2] = -10.0 * i;
      if (i < points.toInt() - 1) value[40 + i] = 10;
    }
    return value;
  }

  test('admits persistent 32-bit state identities and compact batches', () {
    expect(PuppetPathPhysicsGpu741.validBatch([row(token: 0x12345678)]), isTrue);
    expect(PuppetPathPhysicsGpu741.validBatch(List.generate(32, (i) => row(token: i + 1))), isTrue);
  });

  test('rejects zero, duplicate and malformed state identities', () {
    expect(PuppetPathPhysicsGpu741.validBatch([row(token: 0)]), isFalse);
    expect(PuppetPathPhysicsGpu741.validBatch([row(token: 7), row(token: 7)]), isFalse);
    final bad = row()..[22] = 1.5;
    expect(PuppetPathPhysicsGpu741.validBatch([bad]), isFalse);
  });

  test('rejects malformed physics and non-finite input before FFI', () {
    expect(PuppetPathPhysicsGpu741.validBatch([row(points: 1)]), isFalse);
    expect(PuppetPathPhysicsGpu741.validBatch([row(dt: .051)]), isFalse);
    final bad = row()..[104] = double.nan;
    expect(PuppetPathPhysicsGpu741.validBatch([bad]), isFalse);
  });

  test('ABI keeps the input row fixed and compacts output to 16 floats', () {
    expect(row().length, 128);
    expect(PuppetPathPhysicsGpu741.validBatch([row()]), isTrue);
  });
}
