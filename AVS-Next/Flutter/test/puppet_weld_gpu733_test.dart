import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_weld_gpu694.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_welding673.dart';

PuppetPart part733(List<double> vertices) => PuppetPart(
  0, null, 0,
  {'type': 'Part', 'mesh': {'verts': vertices}},
  [1, 0, 0, 1, 0, 0], 1, 0,
);

void main() {
  test('more than 160 welding terms use PMDE variable-length GPU data', () {
    final xy = <double>[];
    for (var i = 0; i < 162; i++) { xy.add(i / 1000); xy.add((i % 7) / 1000); }
    final source = part733(xy), posed = part733(xy);
    final terms = <PuppetWeldTerm694>[
      for (var i = 160; i >= 0; i--) (i, xy[i * 2], xy[i * 2 + 1], 1.0),
    ];
    final geometry = PuppetWeldGpu694.build(
      source, posed, terms, List<double>.filled(xy.length, 0.5),
      List<int>.generate(162, (i) => i), 0, 0, 1, 1,
    );
    expect(geometry, isNotNull);
    expect(geometry!.grid661![3], 13);
    expect(geometry.weldTerms733!.length, 161 * 4);
    expect(geometry.weldTerms733![3], 0);
    expect(geometry.weldTerms733!.last, 160 / 8192);
    expect(geometry.large695, isNull);
    final packet = PuppetAffinePacket659.encode(320, 180, [
      {'texture': 1, 'blend': 0, 'geometry': geometry, 'masks': <Map<String, dynamic>>[]},
    ]);
    expect(packet, isNotNull);
    final bytes = packet!.packet(42);
    expect(bytes.sublist(0, 4), [0x50, 0x4d, 0x44, 0x45]); // PMDE
    final dynamicCountOffset = bytes.length - (161 * 16 + 4);
    expect(ByteData.sublistView(bytes).getUint32(dynamicCountOffset, Endian.little), 161);
    expect(packet.packetLength711, bytes.length);
  });

  test('legacy welding modes retain compact PMDC and PMDD admission', () {
    expect(PuppetWeldGpu694.capacity, 6000);
    final xy = <double>[];
    for (var i = 0; i < 162; i++) { xy.add(i / 1000); xy.add(0); }
    final source = part733(xy), posed = part733(xy);
    final terms = <PuppetWeldTerm694>[
      for (var i = 0; i < 160; i++) (i, xy[i * 2], 0, 1.0),
    ];
    final geometry = PuppetWeldGpu694.build(source, posed, terms,
      List<double>.filled(xy.length, 0.5), List<int>.generate(162, (i) => i), 0, 0, 1, 1);
    expect(geometry, isNotNull);
    expect(geometry!.grid661![3], 10);
    expect(geometry.large695, hasLength(640));
    expect(geometry.weldTerms733, isNull);
  });
}
