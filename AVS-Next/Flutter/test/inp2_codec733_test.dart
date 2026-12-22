import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/inp2_codec733.dart';
import 'package:avs_next/puppet_document.dart';

void main() {
  test('INP2 round-trips typed values, texture blobs and vendor extensions', () {
    final base = PuppetDocument.empty('INP2 sample');
    final root = Inp2Codec733.deepCopy(base.root) as Json;
    root['vendorOpaque'] = Uint8List.fromList([0, 1, 2, 253, 254, 255]);
    final encoded = Inp2Codec733.encode(
      root,
      [Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10])],
      [0],
      {'com.example.avs': Uint8List.fromList([9, 8, 7, 6, 5])},
    );
    final document = PuppetDocument.parse(encoded);
    expect(document.formatVersion, 2);
    expect(document.root['meta']['name'], 'INP2 sample');
    expect(document.root['vendorOpaque'], Uint8List.fromList([0, 1, 2, 253, 254, 255]));
    expect(document.textureFormats, [0]);
    expect(document.textures.single, Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]));
    expect(document.extensions['com.example.avs'], Uint8List.fromList([9, 8, 7, 6, 5]));
    final again = PuppetDocument.parse(document.encode());
    expect(again.formatVersion, 2);
    expect(again.extensions['com.example.avs'], Uint8List.fromList([9, 8, 7, 6, 5]));
  });

  test('INP2 edits and image append preserve the original container version', () {
    final base = PuppetDocument.empty('Editable');
    final bytes = Inp2Codec733.encode(base.root, [], [], {'com.example.meta': Uint8List.fromList([1, 2, 3])});
    final document = PuppetDocument.parse(bytes);
    final edited = document.editRoot((root) { (root['meta'] as Json)['name'] = 'Edited'; });
    expect(edited.formatVersion, 2);
    expect(PuppetDocument.parse(edited.encode()).root['meta']['name'], 'Edited');
    final appended = edited.appendImage(0, 'Layer', Uint8List.fromList([1, 2, 3, 4]), 16, 16);
    expect(appended.formatVersion, 2);
    expect(appended.textureCount, 1);
    expect(appended.extensions['com.example.meta'], Uint8List.fromList([1, 2, 3]));
    expect(PuppetDocument.parse(appended.encode()).parts.length, 2);
  });


  test('INP2 detects and preserves the big-endian word order shown in byte examples', () {
    final base = PuppetDocument.empty('Endian');
    final bytes = Inp2Codec733.encode(base.root, [], [], {}, bigEndian: true);
    expect(bytes.sublist(8, 12), [0, 0, 2, 0x12]);
    final document = PuppetDocument.parse(bytes);
    expect(document.inp2BigEndian, isTrue);
    expect(document.encode(), bytes);
    final edited = document.editRoot((root) { (root['meta'] as Json)['name'] = 'Endian edited'; });
    expect(edited.inp2BigEndian, isTrue);
    expect(PuppetDocument.parse(edited.encode()).root['meta']['name'], 'Endian edited');
  });

  test('INP2 CRC-32 follows the published network-order example', () {
    final base = PuppetDocument.empty('CRC');
    final bytes = Inp2Codec733.encode(base.root, [], [], {'com.example.crc': Uint8List.fromList(utf8.encode('Hello, world!'))});
    final sample = Uint8List.fromList([0xeb, 0xe6, 0xc6, 0xe6]);
    expect(bytes.sublist(bytes.length - 12, bytes.length - 8), sample);
    final corrupt = Uint8List.fromList(bytes);
    corrupt[bytes.length - 12] ^= 1;
    expect(() => PuppetDocument.parse(corrupt), throwsFormatException);
  });

  test('INP2 rejects invalid texture tags and unsupported values', () {
    final base = PuppetDocument.empty('Invalid');
    expect(() => Inp2Codec733.encode(base.root, [Uint8List.fromList([1])], [255], {}), throwsFormatException);
    expect(() => Inp2Codec733.encode({...base.root, 'unsupported': Object()}, [], [], {}), throwsFormatException);
  });
}
