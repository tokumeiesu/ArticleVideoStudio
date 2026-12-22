import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/live_capture.dart';
import '../lib/platform/capture_adapter.dart';
void main(){
 test('raw chunks preserve exact frame boundaries',(){
  final frames=<Uint8List>[];final f=CaptureFramer(4);
  void emit(Uint8List bytes)=>frames.add(Uint8List.fromList(bytes));
  f.add([0,1,2],emit);expect(frames,isEmpty);f.add([3,4,5,6,7,8],emit);expect(frames,[[0,1,2,3],[4,5,6,7]]);f.add([9,10,11],emit);expect(frames.last,[8,9,10,11]);
 });
 test('local capture uses fixed RGBA pipe and no network or audio',(){
  final args=screenCaptureArgs(windows:true,display:'');expect(args,containsAll(['gdigrab','desktop','-an','rgba','pipe:1']));
  expect(screenCaptureArgs(windows:false,display:':99'),containsAll(['x11grab',':99','-an','rgba','pipe:1']));
 });
}
