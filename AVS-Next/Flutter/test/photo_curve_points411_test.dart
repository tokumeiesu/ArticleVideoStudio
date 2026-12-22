import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photocraft_document_adjustment.dart';
void main(){
 const path='avs-photo-adjustment://curves/21845/43690/points/0,65535/255,65280/0,16464,32958,49372,65535/0,65535';
 test('arbitrary RGB curves, endpoints and legacy paths',(){
  final r=PhotoDocumentAdjustment.parse(path)!;expect(r.shaderMode,13);expect(r.points![2].length,5);expect(r.channelTone(127/255,0),128/255);expect(r.channelTone(128/255,1),190/255);expect(r.channelTone(200/255,2),200/255);
  expect(PhotoDocumentAdjustment.parse('$path/mask/1/60/${List.filled(512*288,'ff').join()}')!.mask!.density,60);
  expect(PhotoDocumentAdjustment.parse(path.replaceFirst('0,65535','0,256,257,65535')),isNull);expect(PhotoDocumentAdjustment.parse(path.replaceFirst('0,65535','00,65535')),isNull);
  expect(PhotoDocumentAdjustment.parse('avs-photo-adjustment://curves/21845/43690')!.shaderMode,5);expect(curveTable411([0,65535]),List.generate(256,(i)=>i));
 });
 testWidgets('canvas arbitrary curve lookup', (tester)async{
  await tester.runAsync(()async{
   final program=await photoToneProgram();final rec=ui.PictureRecorder();ui.Canvas(rec).drawColor(const Color(0xff7f8080),BlendMode.src);final pic=rec.endRecording();final img=await pic.toImage(16,9);pic.dispose();
   try{final rr=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(rr),{'r':img},[const CanvasLayer('lower','r',groupScopes:[('doc',1.0)]),const CanvasLayer('adj',path,groupScopes:[('doc',1.0)])],null,[],toneProgram:program);final pp=rr.endRecording();final out=await pp.toImage(960,540);pp.dispose();try{final b=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;final i=(270*960+480)*4;expect(b.getUint8(i),inInclusiveRange(127,129));expect(b.getUint8(i+1),inInclusiveRange(189,191));expect(b.getUint8(i+2),inInclusiveRange(127,129));expect(b.getUint8(i+3),255);}finally{out.dispose();}}finally{img.dispose();}
  });
 });
}
