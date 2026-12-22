import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photo_layer_transform.dart';
import 'package:avs_next/image_canvas.dart';

void main(){
  test('normalized placement transform, inverse, and opposite corner anchor',(){
    const t=PhotoLayerTransform(x:.1,y:-.2,sx:2,sy:.7,rotation:27);
    const p=Offset(123,234);
    expect((t.inverse(t.forward(p))-p).distance,lessThan(1e-8));
    final handles=photoTransformHandles(const Rect.fromLTWH(300,100,360,340));
    final r=t.resized(handles[0],handles[4],const Offset(-30,-40),horizontal:true,vertical:true,proportional:true);
    expect((r.forward(handles[4])-t.forward(handles[4])).distance,lessThan(1e-8));
    expect(r.sx/r.sy,closeTo(t.sx/t.sy,1e-8));
    final move=t.moved(const Offset(24,5),constrain:true);
    expect(move.x,closeTo(t.x+24/960,1e-8));expect(move.y,closeTo(t.y,1e-8));
    final write=move.write({'scale':1,'opacity':.6,'blend':'multiply'});
    expect(write['opacity'],.6);expect(write['blend'],'multiply');
  });
  testWidgets('real canvas rendering translates image and local stroke together',(tester)async{
    await tester.runAsync(()async{
      final source=ui.PictureRecorder();ui.Canvas(source).drawColor(Colors.white,BlendMode.src);final pic=source.endRecording();final img=await pic.toImage(240,135);pic.dispose();
      final out=ui.PictureRecorder();drawCanvasArtwork(ui.Canvas(out),{'a':img},[const CanvasLayer('id','a',transform:PhotoLayerTransform(x:.25,sx:.5,sy:.5))],'id',[CanvasStroke(samples:const [CanvasSample(Offset(480,270),1)],color:const Color(0xffff0000),width:50)]);
      final rendered=out.endRecording();final result=await rendered.toImage(960,540);rendered.dispose();
      try{final data=(await result.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;List<int> at(int x,int y)=>List.generate(4,(i)=>data.getUint8((y*960+x)*4+i));expect(at(720,270),[255,0,0,255]);expect(at(100,270)[3],0);}finally{result.dispose();img.dispose();}
    });
  });
}
