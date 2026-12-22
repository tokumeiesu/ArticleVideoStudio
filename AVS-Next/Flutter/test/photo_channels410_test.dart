import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photocraft_document_adjustment.dart';
void main(){
 const path='avs-photo-adjustment://levels/16711744/255100/rgb/16711680/128100/16711680/255100/16711680/255100';
 test('RGB channel recipes and mask coexist',(){
  final r=PhotoDocumentAdjustment.parse(path)!;
  expect(r.shaderMode,11);expect(r.channelTone(128/255,0),1);expect(r.channelTone(128/255,1),85/255);expect(r.channelTone(128/255,2),85/255);
  final m=PhotoDocumentAdjustment.parse('$path/mask/1/50/${List.filled(128*72,'ff').join()}')!;
  expect(m.mask!.density,50);expect(m.channels,r.channels);expect(m.channelUniforms,r.channelUniforms);
  expect(PhotoDocumentAdjustment.parse('$path/0'),isNull);expect(PhotoDocumentAdjustment.parse(path.replaceFirst('/128100/','/0128100/')),isNull);
  final c=PhotoDocumentAdjustment.parse('avs-photo-adjustment://curves/21845/43690/rgb/21888/43690/21845/43690/21845/43690')!;
  expect(c.shaderMode,12);expect(c.channelTone(85/255,0),128/255);expect(c.channelTone(85/255,1),85/255);
 });
 testWidgets('channel levels canvas shader matches channel then master',(tester)async{
  await tester.runAsync(()async{
   final shader=await photoToneProgram();final rec=ui.PictureRecorder();ui.Canvas(rec).drawColor(const Color(0xff808080),BlendMode.src);final p=rec.endRecording();final img=await p.toImage(16,9);p.dispose();
   try{final rr=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(rr),{'r':img},[const CanvasLayer('lower','r',groupScopes:[('doc',1.0)]),const CanvasLayer('adj',path,groupScopes:[('doc',1.0)])],null,[],toneProgram:shader);final pp=rr.endRecording();final out=await pp.toImage(960,540);pp.dispose();
    try{final b=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;final i=(270*960+480)*4;expect(b.getUint8(i),greaterThanOrEqualTo(253));expect(b.getUint8(i+1),inInclusiveRange(83,87));expect(b.getUint8(i+2),inInclusiveRange(83,87));expect(b.getUint8(i+3),255);}finally{out.dispose();}
   }finally{img.dispose();}
  });
 });
}
