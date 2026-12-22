import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_automesh618.dart';
import 'package:avs_next/puppet_keys609.dart';
void main(){
 test('alpha grid preserves filtering margin and skips blank cells',(){
  final rgba=Uint8List(64*64*4);rgba[(16*64+16)*4+3]=1;
  final used=PuppetAutoMesh618.cells(rgba,64,64,4,4);
  expect(used.where((x)=>x).length,4);
  final doc=PuppetDocument.empty('test').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),64,64);
  final next=PuppetAutoMesh618.create(doc,1,4,4,used);expect(next.parts[1].indices.length,24);expect(next.parts[1].vertices.length,18);expect(next.tail,doc.tail);expect(next.parts[1].raw['uuid'],doc.parts[1].raw['uuid']);
  expect(()=>PuppetAutoMesh618.create(doc,1,4,4,List.filled(16,false)),throwsFormatException);
 });
 test('bound mesh is protected',(){
  final doc=PuppetDocument.empty('test').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),64,64).addParameter608(xy:false,signed:true);
  final bound=const PuppetKey609(0,1,0).write(doc,1,List.filled(8,0.0));
  expect(()=>PuppetAutoMesh618.create(bound,1,4,4,List.filled(16,true)),throwsFormatException);
 });
}
