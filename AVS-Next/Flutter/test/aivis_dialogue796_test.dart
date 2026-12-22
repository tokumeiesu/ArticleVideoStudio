import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/aivis_dialogue796.dart';

Uint8List wave(Uint8List data,int rate){
 final bytes=Uint8List(44+data.length),h=ByteData.sublistView(bytes);
 bytes.setAll(0,'RIFF'.codeUnits);h.setUint32(4,bytes.length-8,Endian.little);
 bytes.setAll(8,'WAVEfmt '.codeUnits);h.setUint32(16,16,Endian.little);
 h.setUint16(20,1,Endian.little);h.setUint16(22,1,Endian.little);
 h.setUint32(24,rate,Endian.little);h.setUint32(28,rate*2,Endian.little);
 h.setUint16(32,2,Endian.little);h.setUint16(34,16,Endian.little);
 bytes.setAll(36,'data'.codeUnits);h.setUint32(40,data.length,Endian.little);bytes.setAll(44,data);
 return bytes;
}
void main(){
 final plan=[for(var i=0;i<5;i++) {'text':'あ$i','pause_ms':i==3?220:0}];
 test('native sample rate, bounded acoustic batches, punctuation across groups',()async{
  for(final rate in [24000,44100,48000]){
   final groups=<int>[];
   final out=await renderAivisDialogue796(plan,rate,(rows)async{
    groups.add(rows.length);return [for(final row in rows)wave(Uint8List.fromList([int.parse(row.substring(1))+1,0]),rate)];
   },(){},wave);
   final silent=rate*220~/1000*2;
   expect(groups,[4,1]);
   expect(out.length,44+10+silent);
   expect(ByteData.sublistView(out).getUint32(24,Endian.little),rate);
   expect(out.sublist(44,52),[1,0,2,0,3,0,4,0]);
   expect(out.sublist(52,52+silent).every((x)=>x==0),isTrue);
   expect(out.sublist(52+silent),[5,0]);
  }
 });
 test('wrong rate and missing result fail before publication',()async{
  await expectLater(renderAivisDialogue796(plan,48000,(rows)async=>[for(final _ in rows)wave(Uint8List(2),44100)],(){},wave),throwsFormatException);
  await expectLater(renderAivisDialogue796(plan,48000,(_)async=>[],(){},wave),throwsFormatException);
 });
 test('cancellation does not start another model batch or build a WAV',()async{
  var runs=0,finished=false;
  await expectLater(renderAivisDialogue796(plan,24000,(rows)async{
   runs++;return [for(final _ in rows)wave(Uint8List(2),24000)];
  },(){if(runs>0)throw StateError('cancelled');},(a,b){finished=true;return wave(a,b);}),throwsStateError);
  expect(runs,1);expect(finished,isFalse);
 });
}

