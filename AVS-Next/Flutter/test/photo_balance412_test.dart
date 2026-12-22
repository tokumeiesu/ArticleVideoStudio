import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photocraft_document_adjustment.dart';
void main(){
 final neutral=PhotoDocumentAdjustment.packWeights([0,0,0]);final highlight=PhotoDocumentAdjustment.packWeights([100,0,0]);
 final path='avs-photo-adjustment://color_balance/0/0/rgb/$neutral/0/$neutral/0/$highlight/0';
 test('balance and legacy vibrance recipes',(){
  final r=PhotoDocumentAdjustment.parse(path)!;expect(r.shaderMode,13);final t=balanceTables412(r.channels!,false);expect(t[0][155],255);expect(t[1][155],155);expect(t[2][155],155);
  for(final p in [true,false]){expect(balanceTables412(List.filled(3,(neutral,0)),p),List.generate(3,(_)=>List.generate(256,(i)=>i)));}
  expect(PhotoDocumentAdjustment.parse('$path/mask/1/60/${List.filled(512*288,'ff').join()}')!.mask!.density,60);
  expect(PhotoDocumentAdjustment.parse(path.replaceFirst('/$highlight/0','/${highlight+1}/0')),isNull);expect(PhotoDocumentAdjustment.parse('avs-photo-adjustment://vibrance/101/0'),isNull);expect(PhotoDocumentAdjustment.parse('avs-photo-adjustment://vibrance/10/-20')!.shaderMode,14);
 });
 testWidgets('canvas color balance and legacy vibrance pixels', (tester)async{
  await tester.runAsync(()async{final program=await photoToneProgram();
   for(final (source,recipe,want) in [(const Color(0xff9b6432),path,[255,100,50]),(const Color(0xffff0000),'avs-photo-adjustment://vibrance/0/-100',[146,146,146])]){
    final rec=ui.PictureRecorder();ui.Canvas(rec).drawColor(source,BlendMode.src);final pic=rec.endRecording();final img=await pic.toImage(16,9);pic.dispose();
    try{final rr=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(rr),{'r':img},[const CanvasLayer('lower','r',groupScopes:[('doc',1.0)]),CanvasLayer('adj',recipe,groupScopes:const [('doc',1.0)])],null,[],toneProgram:program);final pp=rr.endRecording();final out=await pp.toImage(960,540);pp.dispose();try{final b=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;final i=(270*960+480)*4;for(var c=0;c<3;c++)expect(b.getUint8(i+c),inInclusiveRange(want[c]-2,want[c]+2));expect(b.getUint8(i+3),255);}finally{out.dispose();}}finally{img.dispose();}
   }
  });
 });
}
