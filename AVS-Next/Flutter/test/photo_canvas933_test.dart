import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/image_canvas.dart';
import 'package:avs_next/photo_brush927.dart';
import 'package:avs_next/photo_brush_catalog928.dart';

void main(){
 testWidgets('stable rendered pixels during delayed commit and Undo, then transparent layer and switch',(t)async{
  final root=Directory.systemTemp.createTempSync('avs-canvas933-');
  addTearDown(()=>root.deleteSync(recursive:true));
  String path(String name)=>root.path+'/'+name+'.png';
  final base=path('base'),ink=path('ink'),bottom=path('bottom');
  await t.runAsync(()async{
    File(base).writeAsBytesSync(await ImageCanvasEditor.transparentPng(width:240,height:135));
    File(bottom).writeAsBytesSync(await ImageCanvasEditor.transparentPng(width:240,height:135,white:true));
  });
  final c=RasterControls()..tool('pen')..color=const Color(0xffff0000)..width=32..opacity=.5;
  addTearDown(c.dispose);
  final release=Completer<void>(),undo=Completer<void>();
  var revis=0,src=base,active='upper'; final reads=<String>[];
  late StateSetter setState;
  CanvasLayer layer(String id,String file)=>CanvasLayer(id,file);
  await t.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(context,update){
    setState=update;
    return ImageCanvasEditor(key:const ValueKey('same-project-folder'),controls:c,autoCommit:true,enabled:true,
      layers:[layer('lower',bottom),layer('upper',src)],layerId:active,basePath:active=='upper'?src:bottom,
      documentSize:const Size(240,135),revision:revis,draftKey:active+src,
      beforeDecode933:(p)async{reads.add(p);if(p==ink)await release.future;if(p==base&&revis==2)await undo.future;},
      onSave:(png)async{File(ink).writeAsBytesSync(png);setState((){src=ink;revis=1;});});
  }))));
  ImageCanvasPainter painter()=>t.widget<CustomPaint>(find.byWidgetPredicate((w)=>w is CustomPaint&&w.painter is ImageCanvasPainter)).painter! as ImageCanvasPainter;
  Future<void> tick()async{await t.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:12)));await t.pump();}
  Future<void> until(bool Function() ready)async{for(var i=0;i<120&&!ready();i++){await tick();}expect(ready(),isTrue);}
  Future<(int,int,int)> pixel(int x,int y)async=> (await t.runAsync(()async{
    final pic=ui.PictureRecorder();painter().paint(ui.Canvas(pic),const Size(960,540));
    final p=pic.endRecording(),image=await p.toImage(960,540);p.dispose();
    final b=(await image.toByteData(format:ui.ImageByteFormat.rawRgba))!;image.dispose();
    final i=(x+y*960)*4;return (b.getUint8(i),b.getUint8(i+1),b.getUint8(i+2));
  }))!;
  await until(()=>painter().images.length==2);
  final point=t.getCenter(find.byKey(const ValueKey('image-canvas-pointer')));
  final g=await t.startGesture(point,kind:ui.PointerDeviceKind.mouse);
  await t.pump();final wet=await pixel(480,270);expect(wet.$2,inInclusiveRange(126,129));
  await t.runAsync(g.up);await until(()=>reads.contains(ink));
  for(var i=0;i<6;i++){await t.pump(const Duration(milliseconds:16));expect(await pixel(480,270),wet);expect(await pixel(30,30),(255,255,255));}
  release.complete();
  await until(()=>painter().images.containsKey(ink));
  expect(await pixel(480,270),wet);expect(painter().strokes,isEmpty);
  expect(reads.where((p)=>p==bottom).length,1);
  setState((){src=base;revis=2;});await t.pump();
  for(var i=0;i<4;i++){await t.pump(const Duration(milliseconds:16));expect(await pixel(480,270),wet);}
  undo.complete();await until(()=>painter().images.containsKey(base));
  expect(await pixel(480,270),(255,255,255));
  setState((){active='lower';revis=3;});await t.pump();
  expect(await pixel(480,270),(255,255,255));
  await until(()=>painter().activeId=='lower');
  expect(c.hasDraft,isFalse);
  await t.pumpWidget(const SizedBox.shrink());await t.pump();
 });
 test('PhotoCraft soft/hard profile, flat tip and minimum pressure transfer',(){
  final (softCore,softShoulder)=photoRoundShape933(20,0,1);
  final (hardCore,hardShoulder)=photoRoundShape933(20,1,1);
  expect(softCore,0);expect(softShoulder,closeTo(13.28,1e-8));
  expect(hardCore,closeTo(18.8,1e-8));expect(hardShoulder,1.2);
  expect(photoPressure933(.25,.2),closeTo(.4,1e-8));
  final single=[(const Offset(80,60),.25)];
  final sized=photoBrushDabs927(single,28,photoBrushCatalog928[2].brush).single;
  final transfer=photoBrushDabs927(single,28,photoBrushCatalog928[6].brush).single;
  expect(sized.radius,3.5);expect(sized.alpha,1);
  expect(transfer.radius,14);expect(transfer.alpha,closeTo(.1,.00025));
  final flat=photoBrushCatalog928.firstWhere((b)=>b.name=='Calligraphy Flat');
  expect((flat.size,flat.brush.roundness,flat.brush.angle,flat.brush.spacing),(28,.2,45,.05));
 });
}
