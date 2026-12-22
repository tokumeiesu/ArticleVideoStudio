import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/preview_resolution.dart';

void main(){
 test('degrade rapidly, recover slowly, reset on transport transition',(){
  final p=PreviewResolutionPolicy();
  for(var i=0;i<2;i++)p.observe(40);expect(p.tier,0);
  p.observe(40);expect(p.tier,1);
  for(var i=0;i<3;i++)p.observe(65);expect(p.tier,2);
  for(var i=0;i<23;i++)p.observe(18);expect(p.tier,2);
  p.observe(18);expect(p.tier,1);
  for(var i=0;i<24;i++)p.observe(12);expect(p.tier,0);
  for(var i=0;i<2;i++)p.observe(50);p.observe(25);p.observe(50);expect(p.tier,0);
  for(var i=0;i<3;i++)p.observe(50);expect(p.tier,1);p.reset();expect(p.tier,0);
 });
 test('resize only playback canvas, preserve source timestamps and transforms',(){
  final data={'width':768,'height':432,'layers':[{'path':'v.mp4','source_time':[1001,30000],'transform':{'x':0.5}}],'lookahead':true};
  final request=jsonEncode(data);final resized=previewSizedRequest(request,768,432,1);
  expect([resized.width,resized.height,resized.percent],[576,324,75]);
  expect(jsonDecode(resized.request),{...data,'width':576,'height':324});
  final half=previewSizedRequest(request,768,432,2);expect([half.width,half.height],[384,216]);
  final paused=jsonEncode({...data,'lookahead':false});expect(previewSizedRequest(paused,768,432,2).request,paused);
  final scene=jsonEncode({...data,'scene':{'camera':{}}});expect(previewSizedRequest(scene,768,432,2).request,scene);
  final tiny=previewSizedRequest('{"width":1,"height":1,"layers":[],"lookahead":true}',1,1,2);expect([tiny.width,tiny.height],[1,1]);
 });
}
