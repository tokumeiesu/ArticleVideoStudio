import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photocraft_document_crop.dart';
import '../lib/photo_layer_transform.dart';
void main(){
  test('crop mapping honors non-16:9 document and handles',(){
    final doc=canvasImageRect(400,400);
    final r=Rect.fromLTRB(doc.left+doc.width*.25,doc.top+doc.height*.25,doc.left+doc.width*.75,doc.top+doc.height*.75);
    expect(photoCropPixels(r,doc,400,400),[100,100,200,200]);
    final moved=photoCropDrag(r,doc,r.center,r.center+const Offset(10000,10000),8);
    expect(moved.right,doc.right);expect(moved.bottom,doc.bottom);expect(moved.size,r.size);
  });
  testWidgets('identity crop retains the correct pixel region', (tester)async{
    await tester.runAsync(() async {
    final recorder=ui.PictureRecorder();final c=Canvas(recorder);
    c.drawRect(const Rect.fromLTWH(0,0,8,8),Paint()..color=const Color(0xffff0000));
    c.drawRect(const Rect.fromLTWH(8,0,8,8),Paint()..color=const Color(0xff0000ff));
    final picture=recorder.endRecording();final img=await picture.toImage(16,8);picture.dispose();
    final png=await renderPhotoCrop(img,const PhotoLayerTransform(),16,8,[9,1,4,5]);img.dispose();
    final codec=await ui.instantiateImageCodec(png);final out=(await codec.getNextFrame()).image;codec.dispose();
    expect(out.width,4);expect(out.height,5);final data=await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba);
    expect([for (var i=0;i<4;i++) data!.getUint8(i)],[0,0,255,255]);out.dispose();
    });
    expect(tester.takeException(),isNull);
  }, timeout: const Timeout(Duration(seconds: 90)));
}
