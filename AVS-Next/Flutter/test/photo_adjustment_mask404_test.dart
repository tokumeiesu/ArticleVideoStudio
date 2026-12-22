import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photocraft_document_adjustment.dart';
void main(){
 final hex=List.filled(adjustmentMaskHeight,List.filled(adjustmentMaskWidth~/2,'00').join()+List.filled(adjustmentMaskWidth~/2,'ff').join()).join();
 final path='${photoAdjustmentPrefix}invert/0/0/mask/1/100/$hex';
 final hdHex=List.filled(288,List.filled(256,'00').join()+List.filled(256,'ff').join()).join();
 final hdPath='${photoAdjustmentPrefix}invert/0/0/mask/1/100/$hdHex';
 test('406 upgrades legacy only on edit and paints black and white',(){final old=PhotoDocumentAdjustment.parse(path)!.mask!,hd=old.highResolution();expect(hd.width,512);expect(hd.height,288);expect(hd.pixels[0],0);expect(hd.pixels[511],255);expect(old.width,128);final base=PhotoAdjustmentMask.white();final painted=base.withDabs([[.5,.5,.04,1,0]]);expect(painted.pixels[144*512+256],lessThan(80));expect(painted.pixels[0],255);final restored=painted.withDabs([[.5,.5,.04,1,1]]);expect(restored.pixels[144*512+256],greaterThan(200));expect(base.pixels.every((v)=>v==255),isTrue);expect(PhotoDocumentAdjustment.parse(hdPath)!.mask!.toJson()['pixels'],hdHex);expect(PhotoDocumentAdjustment.parse('$hdPath'+'00'),isNull);});
 test('embedded mask parse and legacy compatibility',(){final r=PhotoDocumentAdjustment.parse(path)!;expect(r.mask!.pixels.length,128*72);expect(r.mask!.pixels[0],0);expect(r.mask!.pixels[127],255);expect(r.shaderMode,3);expect(PhotoDocumentAdjustment.parse(path.replaceFirst('/100/','/0100/')),isNull);expect(PhotoDocumentAdjustment.parse('$path/extra'),isNull);expect(PhotoDocumentAdjustment.parse('${photoAdjustmentPrefix}invert/0/0')!.nonlinear,false);});
 testWidgets('masked invert adjusts white half only',(tester)async{
  await tester.runAsync(()async{
   final program=await photoToneProgram();final rec=ui.PictureRecorder();ui.Canvas(rec).drawColor(const Color(0xffff0000),BlendMode.src);final p=rec.endRecording();final image=await p.toImage(16,9);p.dispose();
   try{for(final maskPath in [path,hdPath]){final rr=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(rr),{'red':image},[const CanvasLayer('lower','red',groupScopes:[('doc',1.0)]),CanvasLayer('adjust',maskPath,groupScopes:const [('doc',1.0)])],null,[],toneProgram:program);final pp=rr.endRecording();final out=await pp.toImage(960,540);pp.dispose();try{final b=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;List<int> px(int x)=>List.generate(4,(i)=>b.getUint8((270*960+x)*4+i));expect(px(160),[255,0,0,255]);expect(px(800),[0,255,255,255]);}finally{out.dispose();}}}finally{image.dispose();}
  });
 });
}
