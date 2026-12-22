import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photo_graphic930.dart';
import 'package:avs_next/photo_subject930.dart';
import 'package:avs_next/image_canvas.dart';
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 Future<ByteData> raster(PhotoGraphic930 g)async{
  final enc=await ui.instantiateImageCodec(await renderPhotoGraphic930(g,256,128));
  try{final im=(await enc.getNextFrame()).image;try{return (await im.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;}finally{im.dispose();}}
  finally{enc.dispose();}
 }
 int alpha(ByteData p,int x,int y)=>p.getUint8((y*256+x)*4+3);
 final start=photoAnchor930(const Offset(.20,.20)),finish=photoAnchor930(const Offset(.70,.75));
 test('type raster is non-empty and recipe remains editable',()async{
   final g=PhotoGraphic930(kind:'text',text:'AVS Next',anchor:[start]);
   final decoded=PhotoGraphic930.fromMap(g.toMap());
   expect(decoded.text,'AVS Next');expect(decoded.anchor,[start]);
   final data=await raster(decoded);
   expect(data.buffer.asUint8List().any((v)=>v!=0),true);
   expect(alpha(data,5,5),0);
 });
 test('ellipse and rectangle render different corners; cubic pen respects handles',()async{
   final rect=await raster(PhotoGraphic930(kind:'rectangle',anchor:[start,finish]));
   final oval=await raster(PhotoGraphic930(kind:'ellipse',anchor:[start,finish]));
   expect(alpha(rect,55,30),255);expect(alpha(oval,55,30),0);expect(alpha(oval,115,60),255);
   final a=(p:const Offset(.1,.65),incoming:const Offset(.1,.65),outgoing:const Offset(.2,.1));
   final b=(p:const Offset(.9,.65),incoming:const Offset(.8,.1),outgoing:const Offset(.9,.65));
   final g=PhotoGraphic930(kind:'path',anchor:[a,b],stroke:.02);
   expect(photoGraphicPath930(g,const Size(256,128)).getBounds().top,lessThan(35));
   final im=await raster(g);
   expect([for(var y=20;y<45;y++)alpha(im,128,y)].any((v)=>v>0),true);
 });
 testWidgets('text tool accepts new text and returns a persistable recipe',(t)async{
   t.view.physicalSize=const Size(1000,920);t.view.devicePixelRatio=1;
   addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
   PhotoGraphic930? accepted;
   await t.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(onPressed:()async{
     accepted=await editPhotoGraphic930(context,PhotoGraphic930(kind:'text',anchor:[start]),const Size(256,128));
   },child:const Text('Open'))))));
   await t.tap(find.text('Open'));await t.pumpAndSettle();
   await t.enterText(find.byType(TextField),'PhotoCraft edit');
   await t.pumpAndSettle();await t.tap(find.text('レイヤーに反映'));await t.pumpAndSettle();
   expect(accepted?.text,'PhotoCraft edit');expect(accepted?.valid,true);
 });
 test('subject polygon is an actual concave path and rejects an empty image',(){
   const w=50,h=40;final data=Uint8List(w*h*4);
   for(var y=0;y<h;y++){for(var x=0;x<w;x++){
    final object=(x>=12&&x<31&&y>=9&&y<30&&(x<20||y>20));
    final i=(y*w+x)*4;data[i]=object?205:20;data[i+1]=object?32:20;data[i+2]=20;data[i+3]=255;
   }}
   final pts=photoSubjectOutline930(data,w,h);
   final selection=PhotoCanvasSelection('image','lasso',pts),p=selection.path(const Rect.fromLTWH(0,0,50,40));
   expect(selection.valid,true);
   expect(p.contains(const Offset(15,12)),true);expect(p.contains(const Offset(28,27)),true);
   expect(p.contains(const Offset(28,13)),false);expect(p.contains(const Offset(2,2)),false);
   for(var i=0;i<data.length;i+=4){data[i]=20;data[i+1]=20;}
   expect(photoSubjectOutline930(data,w,h),isEmpty);
 });
}
