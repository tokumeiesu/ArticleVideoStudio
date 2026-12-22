import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photocraft_document_adjustment.dart';
void main(){
 test('adjustment matrix identity and alpha',(){final r=PhotoDocumentAdjustment.parse('avs-photo-adjustment://invert/0/0')!;expect(r.matrix(0),[1,0,0,0,0,0,1,0,0,0,0,0,1,0,0,0,0,0,1,0]);expect(r.matrix(1).sublist(15),[0,0,0,1,0]);expect(PhotoDocumentAdjustment.parse('avs-photo-adjustment://saturation/101/0'),isNull);});
 test('adjustment filters only lower scoped artwork and preserves alpha',()async{
  Future<ui.Image> solid(Color color)async{final rec=ui.PictureRecorder();ui.Canvas(rec).drawColor(color,BlendMode.src);final pic=rec.endRecording();try{return await pic.toImage(16,9);}finally{pic.dispose();}}
  final red=await solid(const Color(0xffff0000)),green=await solid(const Color(0x8000ff00)),blue=await solid(const Color(0xff0000ff));final images={'red':red,'green':green,'blue':blue};
  Future<List<int>> sample(List<CanvasLayer> layers)async{final rec=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(rec),images,layers,null,[]);final p=rec.endRecording();final img=await p.toImage(960,540);p.dispose();try{final bytes=(await img.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;final i=(270*960+480)*4;return List.generate(4,(n)=>bytes.getUint8(i+n));}finally{img.dispose();}}
  const adj=CanvasLayer('adj','avs-photo-adjustment://invert/0/0',groupScopes:[('g',1.0)]);const lower=CanvasLayer('l','green',groupScopes:[('g',1.0)]);const outside=CanvasLayer('o','red');
  try{final a=await sample([outside,lower,adj]);expect(a[0],inInclusiveRange(253,255));expect(a[1],inInclusiveRange(0,2));expect(a[2],inInclusiveRange(126,130));expect(a[3],255);expect(await sample([outside,lower,adj,const CanvasLayer('upper','blue',groupScopes:[('g',1.0)])]),[0,0,255,255]);final b=await sample([lower,adj]);expect(b[3],inInclusiveRange(127,129));}finally{for(final i in images.values){i.dispose();}}
 });
}
