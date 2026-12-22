import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:avs_next/photo_layer_transform.dart';
import 'package:avs_next/photo_pixel_transform.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photo_bicubic416.dart';

void main(){
  testWidgets('original-size warp and compositing leave unrelated source pixels intact',(tester) async {
    await tester.runAsync(() async {
      const bounds=Rect.fromLTWH(0,0,8,4);
      final rec=ui.PictureRecorder(),canvas=ui.Canvas(rec);
      canvas.drawRect(const Rect.fromLTWH(1,1,1,1),Paint()..color=const Color(0xff804020));
      canvas.drawRect(const Rect.fromLTWH(0,3,1,1),Paint()..color=const Color(0xff123456));
      final pic=rec.endRecording(),source=await pic.toImage(8,4);pic.dispose();
      final path=Path()..addRect(const Rect.fromLTWH(1,1,1,1));
      final lifted=await photoLiftSelection(source,bounds,path);
      final pose=const PhotoLayerTransform().moved(const Offset(3,0));
      try{
        final warped=await photoWarpSelection416(lifted,bounds,path.getBounds(),pose);
        try{
          final outRec=ui.PictureRecorder();photoDrawTransformedPixels(ui.Canvas(outRec),source,lifted,bounds,path,pose,quality:FilterQuality.none,warped:warped);
          final outPic=outRec.endRecording(),out=await outPic.toImage(8,4);outPic.dispose();
          try{
            final data=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;
            List<int> at(int x,int y)=>List.generate(4,(k)=>data.getUint8((y*8+x)*4+k));
            expect(at(1,1),[0,0,0,0]);expect(at(4,1),[128,64,32,255]);expect(at(0,3),[18,52,86,255]);
          }finally{out.dispose();}
        }finally{warped.dispose();}
      }finally{lifted.dispose();source.dispose();}
    });
  });
  test('Keys -0.75 kernel has cardinal samples and normalized weights',(){
    expect(photoCubicWeights416(0),[0,1,0,0]);
    expect(photoCubicWeights416(.5),[-.09375,.59375,.59375,-.09375]);
    for(var i=0;i<=100;i++){
      final t=i/100,w=photoCubicWeights416(t);
      expect(w.reduce((a,b)=>a+b),closeTo(1,1e-12));
      final reverse=photoCubicWeights416(1-t);for(var j=0;j<4;j++){expect(w[j],closeTo(reverse[3-j],1e-12));}
    }
  });
  test('integer translation retains premultiplied source and does not sample outside',(){
    final src=Uint8List(6*4);src.setRange(4,8,[80,40,20,128]);
    final warped=photoWarpBicubic416({'width':6,'height':1,'pixels':src,'inverse':<double>[-2,0,1,0,0,1],'region':[0,0,6,1]});
    expect(warped.sublist(12,16),[80,40,20,128]);
    expect(warped.sublist(4,8),[0,0,0,0]);
    expect(warped.sublist(16,20),[0,0,0,0]);
  });
  test('fractional bicubic uses premultiplied alpha and preserves colour at overshoot',(){
    final src=Uint8List.fromList([0,0,0,0,100,50,25,255,100,50,25,255,0,0,0,0]);
    final out=photoWarpBicubic416({'width':4,'height':1,'pixels':src,'inverse':<double>[.5,0,1,0,0,1],'region':[0,0,4,1]});
    expect(out.sublist(4,8),[100,50,25,255]);
    expect(out[3],greaterThan(0));
    for(var i=0;i<out.length;i+=4){for(var c=0;c<3;c++){expect(out[i+c],lessThanOrEqualTo(out[i+3]));}}
  });
  test('region clips off-canvas transformed corners',(){
    expect(photoBicubicRegion416([-4.0,-2,4.2,-1,6.2,3.2,-2,5.2],5,4),[0,0,5,4]);
  });
}
