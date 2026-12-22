import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_kra633.dart';
import 'package:avs_next/puppet_document.dart';

void main(){
  test('KRA raw/LZF layers, nested names, ordering, visibility and offsets',(){
    final bytes=File('../Tests/fixtures/niji633_layers.kra').readAsBytesSync();
    final doc=PuppetDocument.parse(PuppetKra633.convert(bytes,'Art'));
    expect(doc.textureCount,3);expect(doc.parts.map((p)=>p.name),['Root','Body','顔','Hidden','Eye']);
    final eye=doc.parts.last;expect(eye.parent,2);expect(eye.opacity,closeTo(128/255,1e-8));expect(eye.matrix[4],-119.5);expect(eye.matrix[5],15.5);expect(eye.z,2);expect(doc.parts[3].opacity,0);expect(doc.parts[1].z,0);
    expect(doc.textures[2].take(8),[137,80,78,71,13,10,26,10]);
  });
  test('LZF overlapping references and malformed input',(){
    expect(PuppetKra633.lzf(Uint8List.fromList([0,42,32,0]),4),[42,42,42,42]);
    expect(()=>PuppetKra633.lzf(Uint8List.fromList([32,0]),3),throwsFormatException);
    expect(()=>PuppetKra633.lzf(Uint8List.fromList([0,42]),2),throwsFormatException);
  });
  test('rejects unsupported tile framing',(){
    expect(()=>PuppetKra633.decodeLayer(Uint8List.fromList([0])),throwsFormatException);
  });
}
