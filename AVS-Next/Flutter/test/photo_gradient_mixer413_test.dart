import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photocraft_document_adjustment.dart';
void main(){
 const map='avs-photo-adjustment://gradient_map/0/16777215/rgb/16711680/128/0/0/0/0';
 final rows=[packMixer413([0,0,100,0]),packMixer413([0,100,0,0]),packMixer413([100,0,0,0])];
 String mixer(int mono)=>'avs-photo-adjustment://channel_mixer/$mono/0/rgb/${rows.map((p)=>'${p.$1}/${p.$2}').join('/')}';
 test('gradient and mixer canonical recipes',(){
  expect(PhotoDocumentAdjustment.parse(map)!.shaderMode,15);expect(PhotoDocumentAdjustment.parse(mixer(0))!.shaderMode,16);
  expect(PhotoDocumentAdjustment.parse(map.replaceFirst('/0/0/0/0','/1/0/0/0')),isNull);
  expect(PhotoDocumentAdjustment.parse('avs-photo-adjustment://gradient_map/0/16777215'),isNull);
  expect(PhotoDocumentAdjustment.parse('$map/mask/1/75/${List.filled(512*288,'80').join()}')!.mask!.density,75);
  expect(unpackMixer413(packMixer413([-200,200,0,100])),[-200,200,0,100]);expect(validMixer413(401*401,0),false);
 });
 testWidgets('canvas gradient map and mixer pixels', (tester)async{
  await tester.runAsync(()async{final program=await photoToneProgram();
   for(final (source,recipe,want) in [(const Color(0xff808080),map,[255,0,0]),(const Color(0xffc8641e),mixer(0),[30,100,200]),(const Color(0xffc8641e),mixer(1),[30,30,30])]){
    final rec=ui.PictureRecorder();ui.Canvas(rec).drawColor(source,BlendMode.src);final pic=rec.endRecording();final img=await pic.toImage(16,9);pic.dispose();
    try{final rr=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(rr),{'r':img},[const CanvasLayer('lower','r',groupScopes:[('doc',1.0)]),CanvasLayer('adj',recipe,groupScopes:const [('doc',1.0)])],null,[],toneProgram:program);final pp=rr.endRecording();final out=await pp.toImage(960,540);pp.dispose();try{final b=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;final i=(270*960+480)*4;for(var c=0;c<3;c++)expect(b.getUint8(i+c),inInclusiveRange(want[c]-2,want[c]+2));expect(b.getUint8(i+3),255);}finally{out.dispose();}}finally{img.dispose();}
   }
  });
 });
}
