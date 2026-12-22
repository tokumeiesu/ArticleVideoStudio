import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photocraft_document_adjustment.dart';
void main(){
 String sel(int relative)=>'avs-photo-adjustment://selective_color/$relative/0/selective/50,0,0,0/${List.filled(8,'0,0,0,0').join('/')}';
 test('filter and selective canonical recipes',(){
  expect(PhotoDocumentAdjustment.parse('avs-photo-adjustment://photo_filter/15501824/126')!.shaderMode,17);
  expect(PhotoDocumentAdjustment.parse('avs-photo-adjustment://photo_filter/0/202'),isNull);
  final s=PhotoDocumentAdjustment.parse(sel(0))!;expect(s.shaderMode,18);expect(s.selective!.first,[50,0,0,0]);
  expect(PhotoDocumentAdjustment.parse(sel(0).replaceFirst('50,0,0,0','101,0,0,0')),isNull);
  expect(PhotoDocumentAdjustment.parse('avs-photo-adjustment://selective_color/0/0'),isNull);
  expect(PhotoDocumentAdjustment.parse('${sel(1)}/mask/1/75/${List.filled(128*72,'80').join()}')!.mask!.density,75);
 });
 testWidgets('canvas filter and selective pixels',(tester)async{
  await tester.runAsync(()async{final program=await photoToneProgram();
   for(final (source,recipe,want) in [(const Color(0xffc8641e),'avs-photo-adjustment://photo_filter/15501824/101',[200,100,30]),(const Color(0xffc8641e),'avs-photo-adjustment://photo_filter/0/100',[0,0,0]),(const Color(0xffff0000),sel(0),[128,0,0]),(const Color(0xffff0000),sel(1),[255,0,0])]){
    final rec=ui.PictureRecorder();ui.Canvas(rec).drawColor(source,BlendMode.src);final pic=rec.endRecording();final img=await pic.toImage(16,9);pic.dispose();
    try{final rr=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(rr),{'r':img},[const CanvasLayer('lower','r',groupScopes:[('doc',1.0)]),CanvasLayer('adj',recipe,groupScopes:const [('doc',1.0)])],null,[],toneProgram:program);final pp=rr.endRecording();final out=await pp.toImage(960,540);pp.dispose();try{final b=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;final i=(270*960+480)*4;for(var c=0;c<3;c++)expect(b.getUint8(i+c),inInclusiveRange(want[c]-2,want[c]+2));expect(b.getUint8(i+3),255);}finally{out.dispose();}}finally{img.dispose();}
   }
  });
 });
}
