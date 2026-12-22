import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/native_gpu_preview.dart';
void main(){
 test('both unsigned LUID words survive JSON binding',(){
  final v=bindNativePreviewAdapter764('{"width":65,"height":33}',[0xffffffff,0x80000000]);
  expect(jsonDecode(v),{'width':65,'height':33,'adapter_luid764':[4294967295,2147483648]});
 });
 test('untrusted or incomplete identity is rejected before native staging',(){
  for(final v in [null,[],[10],[10,20,30],[-1,0],[0,0x100000000],[0,1.5]]){
   expect(()=>parseNativePreviewAdapter764(v),throwsFormatException);
  }
  expect(()=>bindNativePreviewAdapter764('{"adapter_luid764":[1,2]}',[2,3]),throwsFormatException);
 });
}

