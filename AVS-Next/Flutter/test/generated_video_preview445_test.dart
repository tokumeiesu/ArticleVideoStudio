import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/generated_video_preview445.dart';
void main(){
 final fixture=File('../Tests/native_dib444.avi').readAsBytesSync();
 test('DIB preview color order, padding, frame index and clock',(){
  final v=NativeVideoPreview445(fixture);
  expect([v.width,v.height,v.fps,v.count],[2,2,8,2]);
  expect(v.rgba(0),[255,0,0,255,0,255,0,255,0,0,255,255,255,255,255,255]);
  expect(v.rgba(1),[0,0,0,255,255,255,0,255,0,255,255,255,255,0,255,255]);
  expect(v.frameAt(124999,0),0);expect(v.frameAt(125000,0),1);expect(v.frameAt(250000,0),0);expect(v.frameAt(125000,1),0);
  expect(()=>v.rgba(2),throwsRangeError);
 });
 test('invalid headers, packet and index are rejected',(){
  for(final i in [0,4,112,176,184,224,228,272,288]){final bad=Uint8List.fromList(fixture);bad[i]^=1;expect(()=>NativeVideoPreview445(bad),throwsFormatException,reason:'offset $i');}
  expect(()=>NativeVideoPreview445(Uint8List.sublistView(fixture,0,fixture.length-1)),throwsFormatException);
 });
}
