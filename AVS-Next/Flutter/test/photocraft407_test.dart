import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/image_canvas.dart';
import 'package:avs_next/photo_layer_transform.dart';
import 'package:avs_next/photo_pixel_transform.dart';

void main(){
  test('selection pivot remains fixed through rotation and scale',(){
    const pose=PhotoLayerTransform(x:.1,y:-.1,sx:1.3,sy:.8,rotation:17);
    const frame=Rect.fromLTWH(90,120,180,100);
    final pivot=pose.forward(frame.center);
    final next=photoRotateSelection(pose,frame.center,pivot+const Offset(50,0),pivot+const Offset(0,50));
    expect(next.rotation,closeTo(107,1e-7));
    expect((next.forward(frame.center)-pivot).distance,lessThan(1e-7));
    final resized=next.resized(frame.topLeft,frame.bottomRight,const Offset(-20,30),horizontal:true,vertical:true,proportional:true);
    expect((resized.forward(frame.bottomRight)-next.forward(frame.bottomRight)).distance,lessThan(1e-7));
    final selection=PhotoCanvasSelection('a','rect',[const Offset(.2,.2),const Offset(.4,.4)]);
    const bounds=Rect.fromLTWH(0,0,960,540);
    final transformed=selection.transformed(bounds,next);
    expect(transformed.points.length,4);
    expect((transformed.path(bounds).getBounds().center-next.forward(const Offset(288,162))).distance,lessThan(1e-4));
  });
  testWidgets('selected pixels lift, translate, and leave unrelated pixels unchanged',(tester)async{
    await tester.runAsync(()async{
      const bounds=Rect.fromLTWH(0,0,8,4);
      final recorder=ui.PictureRecorder(),canvas=ui.Canvas(recorder);
      canvas.drawRect(const Rect.fromLTWH(0,0,2,2),Paint()..color=const Color(0xffff0000));
      canvas.drawRect(const Rect.fromLTWH(0,2,2,2),Paint()..color=Colors.green);
      canvas.drawRect(const Rect.fromLTWH(6,0,2,4),Paint()..color=Colors.blue);
      final picture=recorder.endRecording(),source=await picture.toImage(8,4);picture.dispose();
      final path=Path()..addRect(const Rect.fromLTWH(0,0,2,2));
      final lifted=await photoLiftSelection(source,bounds,path);
      Future<List<int>> render(PhotoLayerTransform pose)async{
        final rec=ui.PictureRecorder();photoDrawTransformedPixels(ui.Canvas(rec),source,lifted,bounds,path,pose,quality:FilterQuality.none);
        final p=rec.endRecording(),image=await p.toImage(8,4);p.dispose();
        try{final data=(await image.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;return data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes).toList();}finally{image.dispose();}
      }
      try{
        final original=(await source.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;
        expect(await render(const PhotoLayerTransform()),original.buffer.asUint8List(original.offsetInBytes,original.lengthInBytes));
        final output=await render(const PhotoLayerTransform().moved(const Offset(3,0)));
        List<int> at(int x,int y)=>output.sublist((y*8+x)*4,(y*8+x)*4+4);
        expect(at(0,0),[0,0,0,0]);expect(at(3,0),[255,0,0,255]);expect(at(0,3),[76,175,80,255]);expect(at(6,3),[33,150,243,255]);
        final bytes=(await lifted.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;
        expect(bytes.getUint8((3*8)*4+3),0);
      }finally{lifted.dispose();source.dispose();}
    });
  });
}
