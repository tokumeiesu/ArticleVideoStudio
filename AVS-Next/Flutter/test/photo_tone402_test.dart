import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photocraft_document_adjustment.dart';
void main(){
 test('RGB levels and curve recipes validate and preserve identity',(){
  final l=PhotoDocumentAdjustment.parse('avs-photo-adjustment://levels/16711680/255100')!;
  final c=PhotoDocumentAdjustment.parse('avs-photo-adjustment://curves/21845/43690')!;
  for(var i=0;i<=255;i++){expect(l.tone(i/255),closeTo(i/255,1e-9));expect(c.tone(i/255),closeTo(i/255,1e-9));}
  final ramp=PhotoDocumentAdjustment('levels',PhotoDocumentAdjustment.packLevels(64,0,255),192100);
  expect(ramp.tone(64/255),0);expect(ramp.tone(128/255),128/255);expect(ramp.tone(192/255),1);
  final curve=PhotoDocumentAdjustment('curves',85*256+120,170*256+220);
  expect(curve.tone(85/255),120/255);expect(curve.tone(170/255),220/255);
  expect(PhotoDocumentAdjustment.parse('avs-photo-adjustment://levels/255/255100'),isNull);
  expect(PhotoDocumentAdjustment.parse('avs-photo-adjustment://curves/21845/21845'),isNull);
 });
 testWidgets('nonlinear canvas shader affects lower group and preserves transparency',(tester)async{
  await tester.runAsync(()async{
   final shader=await photoToneProgram();
   final rec=ui.PictureRecorder();ui.Canvas(rec).drawColor(const Color(0xff4080c0),BlendMode.src);final p=rec.endRecording();final img=await p.toImage(16,9);p.dispose();
   try{
    final layers=[const CanvasLayer('lower','r',groupScopes:[('doc',1.0)]),CanvasLayer('levels','avs-photo-adjustment://levels/${PhotoDocumentAdjustment.packLevels(64,0,255)}/192100',groupScopes:const [('doc',1.0)])];
    final rr=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(rr),{'r':img},layers,null,[],toneProgram:shader);final pp=rr.endRecording();final out=await pp.toImage(960,540);pp.dispose();
    try{final b=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;final i=(270*960+480)*4;expect(b.getUint8(i),lessThanOrEqualTo(2));expect(b.getUint8(i+1),inInclusiveRange(126,130));expect(b.getUint8(i+2),greaterThanOrEqualTo(253));expect(b.getUint8(i+3),255);}finally{out.dispose();}
   }finally{img.dispose();}
  });
 });
}
