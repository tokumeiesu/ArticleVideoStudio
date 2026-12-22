import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'image_canvas.dart' show canvasImageRect,drawCanvasImage;
import 'photo_layer_transform.dart';

/// Map the crop rectangle from the shared 960×540 editing coordinates to exact document pixels.
List<int> photoCropPixels(Rect r,Rect doc,int w,int h){
  int x(double a)=>((a-doc.left)*w/doc.width).round().clamp(0,w).toInt();
  int y(double a)=>((a-doc.top)*h/doc.height).round().clamp(0,h).toInt();
  final l=x(r.left),t=y(r.top),rr=x(r.right),b=y(r.bottom);
  return [l,t,rr-l,b-t];
}
Rect photoCropDrag(Rect start,Rect doc,Offset origin,Offset now,int handle){
  double x(double v)=>v.clamp(doc.left,doc.right).toDouble();
  double y(double v)=>v.clamp(doc.top,doc.bottom).toDouble();
  if(handle==8){final d=now-origin;return start.shift(Offset(d.dx.clamp(doc.left-start.left,doc.right-start.right).toDouble(),d.dy.clamp(doc.top-start.top,doc.bottom-start.bottom).toDouble()));}
  if(handle<0)return Rect.fromPoints(Offset(x(origin.dx),y(origin.dy)),Offset(x(now.dx),y(now.dy)));
  final d=now-origin;
  final l=[0,6,7].contains(handle)?math.min(start.right,x(start.left+d.dx)):start.left;
  final t=[0,1,2].contains(handle)?math.min(start.bottom,y(start.top+d.dy)):start.top;
  final rr=[2,3,4].contains(handle)?math.max(start.left,x(start.right+d.dx)):start.right;
  final b=[4,5,6].contains(handle)?math.max(start.top,y(start.bottom+d.dy)):start.bottom;
  return Rect.fromLTRB(l,t,rr,b);
}
/// Render one layer in document coordinates (without baking its opacity or blend).
/// All layers get the same crop; the caller stages each output before a single Core edit.
Future<Uint8List> renderPhotoCrop(ui.Image source,PhotoLayerTransform transform,int oldW,int oldH,List<int> crop)async{
  final w=crop[2],h=crop[3],doc=canvasImageRect(oldW,oldH);
  if(w<1||h<1||w>8192||h>8192||w*h>32*1024*1024)throw ArgumentError('切り抜き寸法');
  final recorder=ui.PictureRecorder();final canvas=ui.Canvas(recorder);
  canvas.translate(-crop[0].toDouble(),-crop[1].toDouble());
  canvas.scale(oldW/doc.width,oldH/doc.height);canvas.translate(-doc.left,-doc.top);
  canvas.clipRect(doc);canvas.transform(transform.matrix);drawCanvasImage(canvas,source);
  final picture=recorder.endRecording();final ui.Image result;
  try{result=await picture.toImage(w,h);}finally{picture.dispose();}
  try{final data=await result.toByteData(format:ui.ImageByteFormat.png);if(data==null)throw StateError('PNG生成失敗');return data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes);}finally{result.dispose();}
}
