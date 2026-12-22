import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photocraft_document_adjustment.dart';
void main(){
 test('new adjustment recipes retain old ABI and reject invalid values',(){
  final cases=[('hue_saturation',120,20200,6),('exposure',100,1000100,7),('black_white',PhotoDocumentAdjustment.packWeights([40,60,40]),PhotoDocumentAdjustment.packWeights([60,20,80]),8),('posterize',4,0,9),('threshold',128,0,10)];
  for(final (mode,a,b,id) in cases){final r=PhotoDocumentAdjustment.parse('$photoAdjustmentPrefix$mode/$a/$b')!;expect(r.shaderMode,id);expect(r.shaderValues.take(2),[a.toDouble(),b.toDouble()]);expect(r.nonlinear,true);}
  expect(PhotoDocumentAdjustment.parse('${photoAdjustmentPrefix}saturation/25/0')!.nonlinear,false);
  for(final p in ['hue_saturation/181/0','hue_saturation/0/40401','exposure/0/1000000','black_white/16777216/0','posterize/1/0','threshold/0/0']){expect(PhotoDocumentAdjustment.parse('$photoAdjustmentPrefix$p'),isNull);}
 });
 testWidgets('master hue shift in canvas lower group',(tester)async{
  await tester.runAsync(()async{
   final program=await photoToneProgram();final rec=ui.PictureRecorder();ui.Canvas(rec).drawColor(const Color(0xffff0000),BlendMode.src);final p=rec.endRecording();final image=await p.toImage(16,9);p.dispose();
   try{final rr=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(rr),{'red':image},[const CanvasLayer('lower','red',groupScopes:[('doc',1.0)]),const CanvasLayer('adjust','avs-photo-adjustment://hue_saturation/120/20200',groupScopes:[('doc',1.0)])],null,[],toneProgram:program);final pp=rr.endRecording();final out=await pp.toImage(960,540);pp.dispose();try{final b=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;final i=(270*960+480)*4;expect(b.getUint8(i),lessThanOrEqualTo(2));expect(b.getUint8(i+1),greaterThanOrEqualTo(253));expect(b.getUint8(i+2),lessThanOrEqualTo(2));expect(b.getUint8(i+3),255);}finally{out.dispose();}}finally{image.dispose();}
  });
 });
}
