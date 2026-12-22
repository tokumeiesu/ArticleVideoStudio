import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/gpu_frame.dart';
import 'dart:convert';
void main(){
 test('scoped frame identity and native request carry group parameters',(){
  Map<String,dynamic> layer(double opacity)=>{'id':'a','path':'a.png','transform':{'opacity':opacity},'group_scopes':[{'id':'g','opacity':opacity}]};
  final a=GpuFrameSpec.from([layer(.5)],const Size(960,540))!,b=GpuFrameSpec.from([layer(.7)],const Size(960,540))!;
  expect(jsonDecode(a.request)['layers'][0]['group_scopes'][0]['opacity'],.5);
  expect(a.scene,isNot(b.scene));expect(a.content,isNot(b.content));
 });
 test('canvas scopes isolate multiply and apply opacity once',()async{
  Future<ui.Image> solid(Color color)async{final r=ui.PictureRecorder();ui.Canvas(r).drawColor(color,BlendMode.src);final p=r.endRecording();try{return await p.toImage(16,9);}finally{p.dispose();}}
  final red=await solid(const Color(0xffff0000)),green=await solid(const Color(0xff00ff00)),blue=await solid(const Color(0xff0000ff));
  final images={'red':red,'green':green,'blue':blue};
  Future<List<int>> sample(List<CanvasLayer> layers)async{final r=ui.PictureRecorder();final c=ui.Canvas(r);drawCanvasArtwork(c,images,layers,null,[]);final p=r.endRecording();final img=await p.toImage(960,540);p.dispose();try{final bytes=(await img.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;final offset=(270*960+480)*4;return List.generate(4,(i)=>bytes.getUint8(offset+i));}finally{img.dispose();}}
  try{const layers=[CanvasLayer('b','red'),CanvasLayer('g','green',blend:'multiply',groupScopes:[('g',.5)])];final a=await sample(layers);expect(a[0],inInclusiveRange(120,130));expect(a[1],inInclusiveRange(127,130));expect(a[3],255);
   final b=await sample([...layers,const CanvasLayer('u','blue',groupScopes:[('g',.5)])]);expect(b[1],inInclusiveRange(0,30));expect(b[2],inInclusiveRange(127,130));expect(b[3],255);
  }finally{for(final img in images.values){img.dispose();}}
 });
}
