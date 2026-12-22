import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mobile_teto_speech314.dart';
import 'mobile_openutau312_test.dart' as fixture;
void main(){
 test('joins actual PCM payloads and applies gain once',(){
  final a=fixture.wave(),b=fixture.wave();final d=ByteData.sublistView(a),e=ByteData.sublistView(b);
  d.setInt16(44,30000,Endian.little);d.setInt16(46,-30000,Endian.little);e.setInt16(44,100,Endian.little);e.setInt16(46,-100,Endian.little);
  final j=MobileTetoWaveJoin(2)..add(a)..add(b);final wav=j.finish(),v=ByteData.sublistView(wav);
  expect(v.getUint32(40,Endian.little),8);expect(v.getUint32(4,Endian.little),44);expect(v.getUint32(24,Endian.little),44100);
  expect([for(var i=44;i<52;i+=2)v.getInt16(i,Endian.little)],[32767,-32768,200,-200]);expect(j.finish,throwsStateError);
 });
 test('rejects silent native source; explicit mute is allowed',(){
  final j=MobileTetoWaveJoin(0);expect(()=>j.add(fixture.wave(signal:false)),throwsFormatException);j.add(fixture.wave());expect(j.finish().sublist(44),[0,0,0,0]);
 });
 test('legacy midpoint-to-even gain',(){
  final a=fixture.wave(),d=ByteData.sublistView(a);d.setInt16(44,5,Endian.little);d.setInt16(46,-3,Endian.little);
  final j=MobileTetoWaveJoin(.5)..add(a);final v=ByteData.sublistView(j.finish());expect(v.getInt16(44,Endian.little),2);expect(v.getInt16(46,Endian.little),-2);
 });
}
