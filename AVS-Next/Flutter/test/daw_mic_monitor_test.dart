import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/daw_mic_monitor.dart';
void main(){
 test('odd chunks are reassembled and monitor gain does not change WAV',(){
  final capture=DawMicCapture();final input=Uint8List.fromList([0,128,0,0,255,127]);
  final a=capture.append(Uint8List.sublistView(input,0,1));expect(a,isEmpty);
  final b=capture.append(Uint8List.sublistView(input,1,5));expect(b,[0,128,0,0]);
  final c=capture.append(Uint8List.sublistView(input,5));expect(c,[255,127]);
  final m=ByteData.sublistView(dawMicStereo(b,2));expect(m.getFloat32(0,Endian.little),-.25);expect(m.getFloat32(4,Endian.little),-.25);expect(m.getFloat32(8,Endian.little),0);
  final wav=capture.finish();final h=ByteData.sublistView(wav);expect(h.getUint32(24,Endian.little),48000);expect(h.getUint16(22,Endian.little),1);expect(h.getUint32(40,Endian.little),6);expect(wav.sublist(44),input);
 });
 test('reject empty and incomplete input; enforce 120 second cap',(){
  expect(()=>DawMicCapture().finish(),throwsStateError);final odd=DawMicCapture()..append(Uint8List.fromList([1,2,3]));expect(odd.finish,throwsStateError);
  final capped=DawMicCapture();capped.append(Uint8List(DawMicCapture.maxFrames*2+7));expect(capped.full,isTrue);expect(capped.append(Uint8List(2)),isEmpty);expect(capped.finish().length,44+DawMicCapture.maxFrames*2);
 });
}
