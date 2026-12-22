import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/gpu_frame.dart';
void main(){
 test('only live non-editing transport requests speculative frames',(){
  const request='{"width":32,"height":24,"layers":[]}';
  expect(previewFrameRequest(request,playing:false,editing:false),request);
  expect(previewFrameRequest(request,playing:true,editing:true),request);
  final actual=jsonDecode(previewFrameRequest(request,playing:true,editing:false)) as Map;
  expect(actual.remove('lookahead'),true);expect(actual,jsonDecode(request));
 });
}
