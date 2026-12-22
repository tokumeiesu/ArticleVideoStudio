import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';

void main(){
 test('clipping raster preserves base alpha and outside',() async{
  Future<ui.Image> solid(Color color)async{final r=ui.PictureRecorder();ui.Canvas(r).drawColor(color,BlendMode.src);final p=r.endRecording();try{return await p.toImage(16,9);}finally{p.dispose();}}
  final red=await solid(const Color(0xffff0000)),green=await solid(const Color(0x8000ff00)),blue=await solid(const Color(0xff0000ff));
  final images={'red':red,'green':green,'blue':blue};
  Future<List<int>> sample(List<CanvasLayer> layers)async{final r=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(r),images,layers,null,[]);final p=r.endRecording();final img=await p.toImage(960,540);p.dispose();try{final b=(await img.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;return List.generate(4,(i)=>b.getUint8((270*960+480)*4+i));}finally{img.dispose();}}
  const base=CanvasLayer('base','green',groupScopes:[('base',1.0)]),top=CanvasLayer('top','blue',groupScopes:[('base',1.0)],clipped:true);
  try{final a=await sample([base,top]);expect(a[2],greaterThanOrEqualTo(253));expect(a[3],inInclusiveRange(127,129));final b=await sample([const CanvasLayer('outside','red'),base,top]);expect(b[0],inInclusiveRange(125,129));expect(b[1],lessThanOrEqualTo(2));expect(b[2],inInclusiveRange(126,130));expect(b[3],255);}finally{for(final image in images.values){image.dispose();}}
 });
}
