import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/raster_preview.dart';

void main(){
 testWidgets('slide shape is visibly painted without a GPU preview', (t) async {
  final boundary=GlobalKey();
  final dir=Directory.systemTemp.createTempSync('avs-slide939-');
  addTearDown((){if(dir.existsSync())dir.deleteSync(recursive:true);});
  final f=File('${dir.path}/shape.avsv');
  f.writeAsStringSync(jsonEncode({'schema':1,'shapes':[{'kind':'rectangle','x':0.0,'y':0.0,'w':1.0,'h':1.0,'rgba':[220,17,11,255]}]}));
  await t.runAsync(() async {
   await t.pumpWidget(MaterialApp(home:Center(child:RepaintBoundary(key:boundary,child:SizedBox(width:160,height:90,child:RasterPreview(
    preferGpu:true,softwareSlideVectors:true,showDebugControls:false,visuals:[{
       'id':'shape','name':'Shape','kind':'vector','path':f.path,'source_size':[960,540],
       'transform':{'x':0.0,'y':0.0,'scale':1.0,'rotation':0.0,'opacity':1.0}
    }],
  ))))));
   await Future<void>.delayed(const Duration(milliseconds:120));
  });
  await t.pumpAndSettle();
  await t.runAsync(() async {
    final box=boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final frame=await box.toImage();
    try{
      final data=(await frame.toByteData(format:ui.ImageByteFormat.rawRgba))!;
      final i=(45*frame.width+80)*4;
      expect(List.generate(4,(n)=>data.getUint8(i+n)),[220,17,11,255]);
    }finally{frame.dispose();}
  });
  await t.pumpWidget(const SizedBox.shrink());
 });
}
