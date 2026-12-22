import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/image_canvas.dart';
import 'package:avs_next/photo_brush927.dart';
import 'package:avs_next/photo_brush_catalog928.dart';
import 'package:avs_next/photo_brush_picker927.dart';
import 'package:avs_next/placement_paint.dart';

Future<ByteData> paint927(List<CanvasStroke> strokes)async{
 final recorder=ui.PictureRecorder(),c=Canvas(recorder);
 for(final stroke in strokes)drawCanvasStroke(c,stroke);
 final p=recorder.endRecording(),image=await p.toImage(240,160);p.dispose();
 try{return (await image.toByteData(format:ui.ImageByteFormat.rawRgba))!;}finally{image.dispose();}
}
int alpha927(ByteData bytes,int x,int y)=>bytes.getUint8((y*240+x)*4+3);
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('pen pressure for size, opacity and flow are independently sampled; mouse and touch stay 100%',(){
   const p=PointerDownEvent(kind:ui.PointerDeviceKind.stylus,pressure:3,pressureMin:2,pressureMax:6);
   expect(canvasPressure(p,minimum:0),.25);
   for(final device in [ui.PointerDeviceKind.mouse,ui.PointerDeviceKind.touch]){
     expect(canvasPressure(PointerDownEvent(kind:device,pressure:.15),minimum:0),1);
   }
   final sample=[(Offset.zero,.25)];
   final size=photoBrushDabs927(sample,40,const PhotoBrush927()).single;
   final opacity=photoBrushDabs927(sample,40,const PhotoBrush927(pressureSize:false,pressureOpacity:true)).single;
   final flow=photoBrushDabs927(sample,40,const PhotoBrush927(pressureSize:false,flow:.5,pressureFlow:true)).single;
   expect((size.radius,size.alpha),(7.25,1.0));expect((opacity.radius,opacity.alpha),(20.0,.25));expect((flow.radius,flow.alpha),(20.0,.125));
 });
 test('spacing is independent of event frequency and smoothing dampens a zigzag',(){
   const brush=PhotoBrush927(spacing:.20);
   final dense=[for(var x=0;x<=100;x+=2)(Offset(x.toDouble(),0),1.0)];
   final sparse=[(Offset.zero,1.0),(const Offset(100,0),1.0)];
   expect(photoBrushDabs927(dense,20,brush),photoBrushDabs927(sparse,20,brush));
   final zig=[(Offset.zero,1.0),(const Offset(50,40),1.0),(const Offset(100,0),1.0)];
   final original=photoBrushDabs927(zig,20,brush).map((p)=>p.center.dy).reduce((a,b)=>a>b?a:b);
   final smoothed=photoBrushDabs927(zig,20,brush.withSettings(smoothing:.9)).map((p)=>p.center.dy).reduce((a,b)=>a>b?a:b);
   expect(smoothed,lessThan(original));
 });
 test('real PNG renderer: opacity, rotated flat tip, soft falloff and controlled erasure',()async{
   CanvasStroke d(int x,int y,double p,PhotoBrush927 b,{bool erase=false,Color color=Colors.red})=>
     CanvasStroke(samples:[CanvasSample(Offset(x.toDouble(),y.toDouble()),p)],width:40,brush:b,color:color,erase:erase);
   final pixels=await paint927([
     d(40,50,.25,const PhotoBrush927(pressureSize:false,pressureOpacity:true)),
     d(100,50,1,const PhotoBrush927(hardness:.15)),
     d(158,50,1,const PhotoBrush927(roundness:.25,angle:90)),
     d(200,50,1,const PhotoBrush927()),
     d(200,50,.5,const PhotoBrush927(pressureSize:false,pressureOpacity:true),erase:true),
   ]);
   expect(alpha927(pixels,40,50),inInclusiveRange(62,66));
   expect(alpha927(pixels,100,50),greaterThan(alpha927(pixels,115,50)));
   expect(alpha927(pixels,115,50),greaterThan(0));
   expect(alpha927(pixels,158,65),255);
   expect(alpha927(pixels,173,50),0);
   expect(alpha927(pixels,200,50),inInclusiveRange(125,129));
 });
 test('dense round stroke at quarter pressure stays at quarter opacity at full flow',()async{
   final ink=await paint927([CanvasStroke(samples:const [CanvasSample(Offset(30,60),.25),CanvasSample(Offset(180,60),.25)],
     color:const Color(0x80ff0000),width:40,brush:const PhotoBrush927(pressureSize:false,pressureOpacity:true,spacing:.05))]);
   expect(alpha927(ink,100,60),inInclusiveRange(30,34));
   expect(alpha927(ink,100,95),0);
 });
 testWidgets('brush popup has live settings and preset updates actual state',(t)async{
   final controls=RasterControls();
   final shot=GlobalKey();
   t.view.physicalSize=const Size(1080,900);
   t.view.devicePixelRatio=1;
   addTearDown(t.view.resetPhysicalSize);
   addTearDown(t.view.resetDevicePixelRatio);
   final proof=Platform.environment['AVS_BRUSH_PROOF928'];
   if(proof!=null)await t.runAsync(()async{
     await ui.loadFontFromList(await File(r'C:\Windows\Fonts\YuGothM.ttc').readAsBytes(),fontFamily:'Proof928');
     final sdk=Platform.environment['AVS_FLUTTER_928'];
     if(sdk!=null)await ui.loadFontFromList(await File(sdk+'/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytes(),fontFamily:'MaterialIcons');
   });
   await t.pumpWidget(RepaintBoundary(key:shot,child:MaterialApp(theme:ThemeData(fontFamily:proof==null?null:"Proof928",brightness:Brightness.dark),debugShowCheckedModeBanner:false,home:Scaffold(body:Align(alignment:Alignment.topLeft,child:PhotoBrushPicker927(controls:controls,enabled:true))))));
   await t.tap(find.byKey(const ValueKey('photo-brush-picker-927')));await t.pumpAndSettle();
   if(proof!=null)await t.runAsync(()async{
    final boundary=shot.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image=await boundary.toImage();
    final bytes=(await image.toByteData(format:ui.ImageByteFormat.png))!;
    image.dispose();
    await File(proof).writeAsBytes(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes));
   });
   final search=find.byKey(const ValueKey('brush-928-search'));
   expect(photoBrushCatalog928.length,39);
   expect(photoBrushCatalog928.map((p)=>p.group).toSet().length,4);
   final width=controls.width;
   await t.enterText(search,'hard round pressure opacity and flow');await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('brush-927-preset-Hard Round Pressure Opacity and Flow')));await t.pumpAndSettle();
   expect(controls.width,width);expect(controls.brush927.hardness,.9);
   expect(controls.brush927.pressureOpacity,true);expect(controls.brush927.pressureFlow,true);
   expect(controls.brush927.pressureSize,false);
   await t.enterText(search,'calligraphy flat');await t.pumpAndSettle();
   await t.tap(find.byKey(const ValueKey('brush-927-preset-Calligraphy Flat')));await t.pumpAndSettle();
   expect(controls.width,28);expect(controls.brush927.angle,45);expect(controls.brush927.roundness,.2);
   await t.tap(find.byKey(const ValueKey('brush-928-settings')));await t.pumpAndSettle();
   final flow=find.byKey(const ValueKey('brush-927-pressure-flow'));
   await t.ensureVisible(flow);await t.tap(flow);await t.pumpAndSettle();
   expect(controls.brush927.pressureFlow,true);

 });
 test('every catalog brush paints, with distinct grain, wash and foliage silhouettes',()async{
   final fingerprints=<int>{};
   for(final p in photoBrushCatalog928){
     final b=await paint927([CanvasStroke(samples:const [CanvasSample(Offset(90,65),.68),CanvasSample(Offset(152,100),.8)],
       brush:p.brush,width:p.size.clamp(3,75).toDouble(),color:Colors.purple)]);
     expect(b.buffer.asUint8List().any((v)=>v>0),isTrue,reason:p.name);
     fingerprints.add(Object.hashAll(b.buffer.asUint8List()));
   }
   expect(fingerprints.length,greaterThan(32));
 });
 test('airbrush accumulates at a stationary press and bristle aligns to segment direction',(){
   const p=Offset(25,25);
   final b=photoBrushCatalog928.firstWhere((e)=>e.name=='Airbrush Soft').brush;
   expect(photoBrushDabs927([(p,1),(p,1),(p,1)],80,b).length,3);
   final rake=photoBrushCatalog928.firstWhere((e)=>e.name=='Rake').brush;
   expect(photoBrushDabs927([(p,1),(const Offset(25,90),1)],30,rake).first.direction,closeTo(1.571,.002));
 });
 test('actual raster writes only the front placement when an advanced brush straddles a layer',()async{
   final dir=await Directory.systemTemp.createTemp('avs-brush-routing927');
   try{
     final recorder=ui.PictureRecorder(),c=Canvas(recorder);
     c.drawColor(Colors.white,BlendMode.src);
     final p=recorder.endRecording(),im=await p.toImage(192,108);p.dispose();
     final b=await im.toByteData(format:ui.ImageByteFormat.png);im.dispose();
     final src=File(dir.path+'/base.png');await src.writeAsBytes(b!.buffer.asUint8List(b.offsetInBytes,b.lengthInBytes));
     final orig=await src.readAsBytes();
     final xf={'x':0.0,'y':0.0,'scale':1.0,'rotation':0.0,'opacity':1.0};
     final path=src.path;
     final plan=<Map<String,dynamic>>[{'id':'lower','path':path,'kind':'image','transform':xf},{'id':'top','path':path,'kind':'image','transform':xf}];
     final stroke=CanvasStroke(samples:const [CanvasSample(Offset(480,270),.55)],color:Colors.red,width:70,
       brush:const PhotoBrush927(pressureSize:false,pressureOpacity:true,hardness:.3));
     final routed=await preparePlacementPaint(plan,[stroke],dir,(_)=>true);
     expect(routed.map((v)=>v['id']),['top']);
     expect(await src.readAsBytes(),orig);
     final sc=CanvasStroke(samples:const [CanvasSample(Offset(480,270),1)],color:Colors.red,width:70,
       brush:const PhotoBrush927(pressureSize:false,scatter:3,spacing:.5));
     final stamp=await preparePlacementPaint(plan,[sc],dir,(_)=>true);
     final patched=await ui.instantiateImageCodec(await File(stamp.single['path'] as String).readAsBytes());
     try {
       final frame=await patched.getNextFrame();
       try{
         final data=(await frame.image.toByteData(format:ui.ImageByteFormat.rawRgba))!;
         expect(data.getUint8((53*192+108)*4+1),lessThan(160),
           reason:'stroke pigment outside the nominal unscattered radius must survive commit');
       }finally{frame.image.dispose();}
     }finally{patched.dispose();}
     await expectLater(preparePlacementPaint(plan,[stroke],dir,(id)=>id!='top'),throwsStateError);
   }finally{await dir.delete(recursive:true);}
 });
}
