import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/photocraft_cube415.dart';
import '../lib/photocraft_document_adjustment.dart';
import '../lib/image_canvas.dart';
String rgCube()=> 'TITLE "RG"\nLUT_3D_SIZE 2\n' + [for(var b=0;b<2;b++)for(var g=0;g<2;g++)for(var r=0;r<2;r++) '${r*g} $g $b'].join('\n');
void main(){
 test('cube parser red-fastest and canonical mask',(){
  final c=parseCube415(rgCube());expect(c.size,2);expect(c.linear,false);expect(c.hex.substring(18,24),'ffff00');
  final path='avs-photo-adjustment://lookup/2/0/cube/${c.hex}';expect(PhotoDocumentAdjustment.parse(path)!.shaderMode,19);
  expect(PhotoDocumentAdjustment.parse('$path/mask/1/60/${List.filled(512*288,'80').join()}')!.mask!.density,60);
  expect(PhotoDocumentAdjustment.parse('$path/extra'),isNull);expect(PhotoDocumentAdjustment.parse('avs-photo-adjustment://lookup/2/0'),isNull);
  for(final bad in ['LUT_1D_SIZE 2\n0 0 0',rgCube()+'\n1 1 1','DOMAIN_MIN -1 0 0\n${rgCube()}',rgCube().replaceFirst('0 0 0','NaN 0 0'),rgCube().replaceFirst('0 0 0','1.1 0 0')]){expect(()=>parseCube415(bad),throwsFormatException);}
 });
 testWidgets('cube canvas tetrahedral vs trilinear',(tester)async{
  await tester.runAsync(()async{final program=await photoToneProgram();final c=parseCube415(rgCube());
   final rec=ui.PictureRecorder();ui.Canvas(rec).drawColor(const Color(0xffc83232),BlendMode.src);final pic=rec.endRecording();final img=await pic.toImage(16,9);pic.dispose();
   try{for(final (mode,want) in [(0,50),(1,39)]){final rr=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(rr),{'r':img},[const CanvasLayer('lower','r',groupScopes:[('doc',1.0)]),CanvasLayer('adj','avs-photo-adjustment://lookup/2/$mode/cube/${c.hex}',groupScopes:const [('doc',1.0)])],null,[],toneProgram:program);final pp=rr.endRecording();final out=await pp.toImage(960,540);pp.dispose();try{final b=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;final i=(270*960+480)*4;expect(b.getUint8(i),inInclusiveRange(want-2,want+2));expect(b.getUint8(i+1),inInclusiveRange(48,52));expect(b.getUint8(i+2),inInclusiveRange(48,52));expect(b.getUint8(i+3),255);}finally{out.dispose();}}}finally{img.dispose();}
  });
 });
}
