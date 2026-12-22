import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/image_canvas.dart';

void main(){
  test('selection is bound to a real layer and inverse stays inside the source',(){
    final c=RasterControls();addTearDown(c.dispose);
    const bounds=Rect.fromLTWH(210,0,540,540);
    c.setSelection(PhotoCanvasSelection('a','rect',const [Offset(.25,.25),Offset(.75,.75)]));
    expect(c.selectionFor('b'),isNull);
    expect(c.selectionFor('a')!.path(bounds).contains(const Offset(480,270)),true);
    c.invertSelection('a');final p=c.selectionFor('a')!.path(bounds);
    expect(p.contains(const Offset(480,270)),false);expect(p.contains(const Offset(220,20)),true);expect(p.contains(const Offset(10,10)),false);
    c.tool('ellipse');expect(c.marqueeTool,'ellipse');expect(c.brushTool,false);c.tool('pen');expect(c.brushTool,true);expect(c.marqueeTool,'ellipse');
    c.resetProject();expect(c.selectionFor('a'),isNull);
  });
  testWidgets('selection clips real brush and eraser pixels',(tester)async{
    await tester.runAsync(()async{
      final sel=PhotoCanvasSelection('a','rect',const [Offset.zero,Offset(.5,1)]).path(const Rect.fromLTWH(0,0,960,540));
      final rec=ui.PictureRecorder(),canvas=ui.Canvas(rec);
      canvas.drawColor(Colors.white,BlendMode.src);
      drawCanvasStroke(canvas,CanvasStroke(samples:const [CanvasSample(Offset(480,270),1)],color:const Color(0xffff0000),width:120,selection:sel));
      drawCanvasStroke(canvas,CanvasStroke(samples:const [CanvasSample(Offset(480,270),1)],color:Colors.black,width:30,erase:true,selection:sel));
      final picture=rec.endRecording();final image=await picture.toImage(960,540);picture.dispose();
      try{final bytes=(await image.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;
        List<int> rgba(int x)=>List.generate(4,(i)=>bytes.getUint8((270*960+x)*4+i));
        expect(rgba(450),[255,0,0,255]);expect(rgba(475)[3],0);expect(rgba(485),[255,255,255,255]);expect(rgba(510),[255,255,255,255]);
      }finally{image.dispose();}
    });
  });
}
