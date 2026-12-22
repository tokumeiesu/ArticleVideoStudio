import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/image_canvas.dart';
import 'package:avs_next/photocraft_bucket.dart';

void main(){
  Uint8List? fill({bool contiguous=true,Uint8List? mask,int alpha=255,int tolerance=0})=>photoBucket({
    'pixels':Uint8List.fromList([255,255,255,255, 0,0,0,255, 255,255,255,255]),
    'width':3,'height':1,'x':0,'y':0,'rgba':[255,0,0,alpha],'tolerance':tolerance,'contiguous':contiguous,'mask':mask});
  test('bucket contiguous, global, tolerance, opacity and selection',(){
    expect(fill(),[255,0,0,255,0,0,0,255,255,255,255,255]);
    expect(fill(contiguous:false),[255,0,0,255,0,0,0,255,255,0,0,255]);
    expect(fill(contiguous:false,mask:Uint8List.fromList([255,255,0])),fill());
    expect(fill(mask:Uint8List.fromList([0,255,255])),isNull);
    expect(fill(alpha:128)!.sublist(0,4),[255,127,127,255]);
    expect(fill(tolerance:255),[255,0,0,255,255,0,0,255,255,0,0,255]);
    expect(fill(alpha:0),isNull);
  });
  test('G group remembers tool and never becomes a brush',(){
    final c=RasterControls();addTearDown(c.dispose);c.tool('bucket');expect(c.brushTool,false);c.tool('pen');expect(c.gradientTool,'bucket');c.tool('gradient');expect(c.brushTool,false);
  });
  testWidgets('classic gradient changes selected pixels only',(tester)async{
    await tester.runAsync(()async{
      final rec=ui.PictureRecorder(),canvas=ui.Canvas(rec);canvas.drawColor(Colors.green,BlendMode.src);
      drawCanvasStroke(canvas,CanvasStroke(samples:const [CanvasSample(Offset(0,0),1)],color:Colors.black,width:1,gradientEnd:const Offset(960,0),gradientColor:Colors.white,selection:Path()..addRect(const Rect.fromLTWH(0,0,480,540))));
      final pic=rec.endRecording();final image=await pic.toImage(960,540);pic.dispose();
      try{final data=(await image.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;expect(data.getUint8(4*240),inInclusiveRange(62,66));expect(data.getUint8(4*800+1),Colors.green.green);}finally{image.dispose();}
    });
  });
}
