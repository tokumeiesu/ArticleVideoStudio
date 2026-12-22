import 'dart:io';
import 'package:avs_next/photocraft_tone.dart';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_filters.dart';
import 'package:avs_next/photocraft_effect.dart';
import 'package:avs_next/image_canvas.dart';

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 Uint8List render(List<int> data,int w,int h,String mode,{List<int>? mask,double angle=0})=>
  photoFilterPixels(Uint8List.fromList(data),w,h,Uint8List.fromList(mask??List.filled(w*h,255)),
   mode:mode,radius:1,amount:50,threshold:0,strength:1,mono:false,gaussian:false,angle:angle);
 test('image average weighs selected colours and preserves alpha',(){
  expect(render([255,0,0,64,0,0,255,192],2,1,'average'),[128,0,128,64,128,0,128,192]);
  expect(render([10,40,65,255,200,10,10,10],2,1,'average',mask:[255,0]),[10,40,65,255,200,10,10,10]);
 });
 test('neighbour filters select rank and premultiplied box blur does not leak hidden colour',(){
  final row=[9,9,9,255,210,210,210,255,30,30,30,255];
  for(final (op,num) in [('minimum',9),('median',30),('maximum',210),('boxBlur',83),('motionBlur',83)]){
   expect(render(row,3,1,op)[4],num,reason:op);
   expect(render(row,3,1,op,mask:[0,0,255])[4],210,reason:op);
  }
  expect(render(row,3,1,'motionBlur',angle:90)[4],210);
  final sharp=render([255,0,0,255,0,0,255,0,0,0,255,0],3,1,'boxBlur');
  expect(sharp.sublist(4,8),[255,0,0,85]);
 });
 test('filter recipes serialize through actual stack rendering and PNG encoder',()async{
  final recorder=ui.PictureRecorder(),canvas=ui.Canvas(recorder);
  canvas.drawRect(const ui.Rect.fromLTWH(0,0,24,16),ui.Paint()..color=const ui.Color(0xffff0000));
  canvas.drawRect(const ui.Rect.fromLTWH(12,0,12,16),ui.Paint()..color=const ui.Color(0xff0000ff));
  final picture=recorder.endRecording(),source=await picture.toImage(24,16);picture.dispose();
  final raw=(await source.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!.buffer.asUint8List();
  const recipe=PhotoEffectRecipe(mode:'stack',stages:[PhotoEffectRecipe(mode:'average'),PhotoEffectRecipe(mode:'motionBlur',styleAngle:90),PhotoEffectRecipe(mode:'maximum')]);
  final back=PhotoEffectRecipe.fromJson(recipe.toJson());
  expect(back.valid,true);
  final out=photoEffectPixels(raw,24,16,back);
  expect(out.sublist(0,4),[128,0,128,255]);
  expect(out.sublist(out.length-4),[128,0,128,255]);
  final dir=await Directory.systemTemp.createTemp('avs-photo-filter929');
  try{
    final fixture=File('${dir.path}/input.png');
    final encoded=(await source.toByteData(format:ui.ImageByteFormat.png))!;
    await fixture.writeAsBytes(encoded.buffer.asUint8List(encoded.offsetInBytes,encoded.lengthInBytes));
    final identity=List.generate(3,(_)=>List.generate(256,(v)=>v));
    final result=await photoTonePng(fixture.path,identity,effect:back.toJson());
    final output=await ui.instantiateImageCodec(result.png);
    try{
      final decoded=(await output.getNextFrame()).image;
      try{
        final pixel=(await decoded.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;
        expect(pixel.buffer.asUint8List(pixel.offsetInBytes,4),[128,0,128,255]);
      }finally{decoded.dispose();}
    }finally{output.dispose();}
    expect(await fixture.readAsBytes(),encoded.buffer.asUint8List(encoded.offsetInBytes,encoded.lengthInBytes));
  }finally{await dir.delete(recursive:true);source.dispose();}
 });
 test('single-pixel marquee is exact in source coordinates at any fit and edge',(){
  final a=photoSinglePixelMarquee929('id',const ui.Offset(.64,.22),5,10,horizontal:true);
  expect(a.valid,true);
  expect(a.path(const ui.Rect.fromLTWH(100,200,500,300)).getBounds(),const ui.Rect.fromLTRB(100,260,600,290));
  final b=photoSinglePixelMarquee929('id',const ui.Offset(1,.33),5,10,horizontal:false);
  expect(b.path(const ui.Rect.fromLTWH(0,0,100,100)).getBounds(),const ui.Rect.fromLTRB(80,0,100,100));
  final controls=RasterControls()..tool('column');
  expect(controls.currentTool,'column');
  expect(controls.marqueeTool,'column');
 });
}
