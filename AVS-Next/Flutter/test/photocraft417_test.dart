import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photocraft_document_adjustment.dart';

void main(){
  test('PhotoCraft flat mask gray including ties to even',(){
    int level(Color c)=>(photoAdjustmentMaskGray417(c)*255).round();
    expect(level(const Color(0xffff0000)),76);
    expect(level(const Color(0xff00c800)),118);
    expect(level(const Color(0xff0000ff)),28);
    for(var i=0;i<256;i++){expect(level(Color.fromARGB(255,i,i,i)),i);}
  });
  test('incremental mask preview equals whole committed stroke and preserves source',(){
    final old=PhotoAdjustmentMask.white(),dabs=<List<double>>[[.2,.3,.03,.7,0],[.21,.3,.04,1,.4],[.22,.3,.01,.8,1],[.23,.3,.03,.3,0]];
    var current=old;
    for(final dab in dabs){current=current.withDabs([dab]);}
    expect(current.pixels,old.withDabs(dabs).pixels);
    expect(old.width,128);expect(old.pixels.every((v)=>v==255),isTrue);
    expect(current.width,512);
    final recipe=PhotoDocumentAdjustment('invert',0,0,mask:old),preview=recipe.withMask(current);
    expect(recipe.mask,old);expect(preview.mask,current);expect(preview.mode,recipe.mode);
    final lut=PhotoDocumentAdjustment('lookup',2,1,mask:old,lookup:'000000');
    expect(lut.withMask(current).lookup,lut.lookup);
    final points=PhotoDocumentAdjustment('curves',21845,43690,mask:old,points:List.generate(4,(_)=>[0,65535]));
    expect(points.withMask(current).points,same(points.points));
  });
  test('modal settings preview scoped by revision, epoch and owner',(){
    final controls=RasterControls(),owner=Object(),other=Object();
    final recipe=PhotoDocumentAdjustment('brightness_contrast',30,0);
    var notifications=0;controls.addListener(()=>notifications++);
    controls.setAdjustmentPreview417(owner,'adj',7,0,recipe);
    expect(controls.adjustmentPreview417('adj',7),same(recipe));
    expect(controls.adjustmentPreview417('adj',8),isNull);
    expect(controls.adjustmentPreview417('other',7),isNull);
    controls.setAdjustmentPreview417(owner,'adj',7,0,const PhotoDocumentAdjustment('brightness_contrast',30,0));
    expect(notifications,1);
    controls.clearAdjustmentPreview417(other);expect(controls.adjustmentPreview417('adj',7),same(recipe));
    controls.clearAdjustmentPreview417(owner);expect(controls.adjustmentPreview417('adj',7),isNull);
    controls.setAdjustmentPreview417(owner,'adj',7,0,recipe);
    controls.resetProject();expect(controls.adjustmentPreview417('adj',7),isNull);
    controls.setAdjustmentPreview417(owner,'adj',7,0,recipe);expect(controls.adjustmentPreview417('adj',7),isNull);
    controls.dispose();
  });
  testWidgets('settings override matches committed recipe without changing the asset path',(tester)async{
    await tester.runAsync(()async{
      final rec=ui.PictureRecorder();ui.Canvas(rec).drawColor(const Color(0xff405060),BlendMode.src);
      final pic=rec.endRecording(),image=await pic.toImage(16,9);pic.dispose();
      final path='${photoAdjustmentPrefix}brightness_contrast/0/0';
      Future<Uint8List> render(CanvasLayer layer)async{
        final recorder=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(recorder),{'image':image},[const CanvasLayer('lower','image'),layer],null,[]);
        final picture=recorder.endRecording(),out=await picture.toImage(960,540);picture.dispose();
        try{final bytes=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;return bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes);}finally{out.dispose();}
      }
      try{
        final layer=CanvasLayer('adjust',path,adjustmentOverride:const PhotoDocumentAdjustment('brightness_contrast',30,0));
        final original=await render(CanvasLayer('adjust',path));
        final live=await render(layer),committed=await render(CanvasLayer('adjust','${photoAdjustmentPrefix}brightness_contrast/30/0'));
        expect(live,committed);expect(live[0],greaterThan(original[0]));expect(layer.path,path);
      }finally{image.dispose();}
    });
  });
  testWidgets('live mask override renders identically to committed mask and cancellation restores original',(tester)async{
    await tester.runAsync(()async{
      final program=await photoToneProgram();
      final recorder=ui.PictureRecorder();ui.Canvas(recorder).drawColor(const Color(0xffff0000),BlendMode.src);
      final picture=recorder.endRecording(),image=await picture.toImage(16,9);picture.dispose();
      final base=PhotoAdjustmentMask.white();
      String path(PhotoAdjustmentMask m)=>'${photoAdjustmentPrefix}invert/0/0/mask/1/100/${m.toJson()['pixels']}';
      final stored=path(base),draft=base.withDabs([[.5,.5,.05,1,0],[.5,.5,.05,1,0]]);
      final recipe=PhotoDocumentAdjustment.parse(stored)!;
      Future<Uint8List> render(CanvasLayer layer)async{
        final rec=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(rec),{'red':image},[const CanvasLayer('lower','red',groupScopes:[('doc',1.0)]),layer], 'adjust',[],toneProgram:program);
        final p=rec.endRecording(),out=await p.toImage(960,540);p.dispose();
        try{final bytes=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;return bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes);}finally{out.dispose();}
      }
      try{
        const scope=[('doc',1.0)];
        final original=CanvasLayer('adjust',stored,groupScopes:scope);
        final live=CanvasLayer('adjust',stored,groupScopes:scope,adjustmentOverride:recipe.withMask(draft));
        final finalLayer=CanvasLayer('adjust',path(draft),groupScopes:scope);
        final before=await render(original),during=await render(live),after=await render(finalLayer),cancel=await render(original);
        expect(live.path,stored);expect(during,after);expect(cancel,before);
        final at=(270*960+480)*4;
        expect(before[at],0);expect(during[at],greaterThan(200));expect(during[at+3],255);
        expect(during.sublist(0,4),before.sublist(0,4));
      }finally{image.dispose();}
    });
  });
}
