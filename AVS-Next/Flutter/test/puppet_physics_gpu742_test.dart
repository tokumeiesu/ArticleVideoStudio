import 'package:flutter_test/flutter_test.dart';
import '../lib/puppet_physics_gpu742.dart';

void main() {
  List<double> row({double anchorX = 0, double anchorY = 0, double dt = 1 / 60}) => [
    anchorX, anchorY, anchorX, anchorY + 100, 0, 0, 0, 0,
    anchorX + 10, anchorY + 20, dt, 9.8, 100, 1, .5, .5,
  ];

  test('encodes stable nonzero 32-bit state identities in two u16 words', () {
    expect(PuppetPhysicsGpu742.tokenFlags(1, 0, 0x12345678), [1, 0, 0x5678, 0x1234]);
    expect(PuppetPhysicsGpu742.validBatch([row()], [PuppetPhysicsGpu742.tokenFlags(0, 0, 1)]), isTrue);
  });

  test('admits one through 32 bounded connected drivers', () {
    final rows = List.generate(32, (i) => row(anchorX: -i.toDouble()));
    final flags = List.generate(32, (i) => PuppetPhysicsGpu742.tokenFlags(i.isEven ? 0 : 1, 0, i + 1));
    expect(PuppetPhysicsGpu742.validBatch([row()], [[0, 0, 0, 1]]), isTrue);
    expect(PuppetPhysicsGpu742.validBatch(rows, flags), isTrue);
    expect(PuppetPhysicsGpu742.validBatch([...rows, row()], [...flags, [0, 0, 0, 33]]), isFalse);
  });

  test('rejects zero and duplicate tokens, invalid flags and malformed rows', () {
    expect(PuppetPhysicsGpu742.validBatch([row()], [[0, 0, 0, 0]]), isFalse);
    expect(PuppetPhysicsGpu742.validBatch([row(), row()], [[0, 0, 7, 0], [1, 0, 7, 0]]), isFalse);
    expect(PuppetPhysicsGpu742.validBatch([row()], [[2, 0, 1, 0]]), isFalse);
    expect(PuppetPhysicsGpu742.validBatch([row(dt: .051)], [[0, 0, 1, 0]]), isFalse);
    expect(PuppetPhysicsGpu742.validBatch([row()..[8] = double.nan], [[0, 0, 1, 0]]), isFalse);
    expect(PuppetPhysicsGpu742.validBatch([row()..[12] = 0], [[0, 0, 1, 0]]), isFalse);
  });

  test('parity guard checks offsets and bob position before accepting GPU output', () {
    expect(PuppetPhysicsGpu742.matches([2, -3, 10, 20], dx: 2.001, dy: -3, bobX: 10, bobY: 20), isTrue);
    expect(PuppetPhysicsGpu742.matches([2, -3, 10, 20], dx: 2, dy: -3, bobX: 10, bobY: 21), isFalse);
    expect(PuppetPhysicsGpu742.matches([double.nan, 0, 0, 0], dx: 0, dy: 0, bobX: 0, bobY: 0), isFalse);
  });

  test('compact output contract is four floats per driver', () {
    expect(row().length, 16);
    expect(PuppetPhysicsGpu742.validBatch([row()], [[0, 0, 0, 1]]), isTrue);
  });
}
