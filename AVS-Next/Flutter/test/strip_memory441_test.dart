import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/timeline_media430.dart';
void main(){
 test('LRU retains typed bytes, replaces entries and respects the budget',(){
  final cache=StripMemory441(maxBytes:10000,maxEntries:2);final a={'images':[Uint8List(100)]};
  cache.put('a',a);cache.put('b',a);expect(cache.get('a'),same(a));cache.put('c',a);expect(cache.get('b'),isNull);expect(cache.get('a'),same(a));
  cache.put('a',{'images':[Uint8List(10001)]});expect(cache.get('a'),isNull);expect(cache.bytes,lessThanOrEqualTo(10000));expect(cache.get('c'),same(a));
 });
 test('direct index fingerprint includes original and rejects modification',() async {
  final dir=await Directory.systemTemp.createTemp('avs-cache441');try{
   final original=File('${dir.path}/日本語.mp4');await original.writeAsBytes([1,2,3]);final st=await original.stat();final path=utf8.encode(original.path);
   final h=ByteData(64);h.buffer.asUint8List().setRange(0,8,ascii.encode('AVSD244\u0000'));h.setUint64(40,st.size,Endian.little);h.setUint64(48,st.modified.millisecondsSinceEpoch,Endian.little);h.setUint32(56,path.length,Endian.little);
   final index=File('${dir.path}/test.avd');await index.writeAsBytes([...h.buffer.asUint8List(),...path]);final stamp=await ClipStripCache.sourceStamp(index.path);expect(stamp,contains(original.path));
   await original.writeAsBytes([1,2,3,4]);await expectLater(ClipStripCache.sourceStamp(index.path),throwsStateError);
  }finally{await dir.delete(recursive:true);}
 });
}
