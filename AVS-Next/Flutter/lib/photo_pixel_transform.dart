import 'dart:ui' as ui;
import 'dart:async';
import 'package:flutter/foundation.dart' show compute;
import 'photo_bicubic416.dart';
import 'package:flutter/material.dart';
import 'photo_layer_transform.dart';

/// Lift the selected pixels at source resolution. Filtering the isolated piece
/// cannot sample unrelated colours outside the selection. The hard selection
/// edge matches the existing 00.391 selection rasterization contract.
Future<ui.Image> photoLiftSelection(ui.Image source, Rect bounds, Path selection) async {
  final recorder=ui.PictureRecorder(),canvas=ui.Canvas(recorder);
  final w=source.width,h=source.height;
  canvas.scale(w/bounds.width,h/bounds.height);
  canvas.translate(-bounds.left,-bounds.top);
  canvas.clipRect(bounds,doAntiAlias:false);
  canvas.clipPath(selection,doAntiAlias:false);
  canvas.drawImageRect(source,Rect.fromLTWH(0,0,w.toDouble(),h.toDouble()),bounds,Paint()..filterQuality=FilterQuality.none);
  final picture=recorder.endRecording();
  try{return await picture.toImage(w,h);}finally{picture.dispose();}
}

/// Call within an isolated artwork layer, never on the composite background.
/// Preview and final PNG use the same local transform and source; a committed
/// bicubic warp may have different edge sampling from the interactive preview.
void photoDrawTransformedPixels(ui.Canvas canvas, ui.Image source, ui.Image lifted,
    Rect bounds, Path selection, PhotoLayerTransform pose, {FilterQuality quality=FilterQuality.low, ui.Image? warped}) {
  final src=Rect.fromLTWH(0,0,source.width.toDouble(),source.height.toDouble());
  canvas.save();canvas.clipRect(bounds,doAntiAlias:false);
  canvas.drawImageRect(source,src,bounds,Paint()..filterQuality=quality);
  if(pose!=const PhotoLayerTransform()){
    canvas.drawPath(selection,Paint()..blendMode=BlendMode.clear..isAntiAlias=false);
    if(warped!=null){
      canvas.drawImageRect(warped,src,bounds,Paint()..filterQuality=FilterQuality.none);
    }else{
      canvas.save();canvas.transform(pose.matrix);
      canvas.drawImageRect(lifted,src,bounds,Paint()..filterQuality=quality);
      canvas.restore();
    }
  }
  canvas.restore();
}

/// Rotate about the selection's center instead of the layer's center.
PhotoLayerTransform photoRotateSelection(PhotoLayerTransform pose,Offset anchor,Offset from,Offset to,{bool snap=false}){
  final pivot=pose.forward(anchor);
  // Existing rotation computes the angle about pose.center. Translate both
  // pointers by the same difference, then restore the fixed selection pivot.
  final shift=pose.center-pivot;
  final next=pose.rotated(from+shift,to+shift,snap:snap);
  return next.withCenter(next.center+pivot-next.forward(anchor));
}

/// Render at the original source resolution, using the exact Keys kernel on
/// premultiplied pixels rather than relying on backend-specific filterQuality.
Future<ui.Image> photoWarpSelection416(ui.Image lifted,Rect bounds,Rect selectionBounds,PhotoLayerTransform pose) async {
  final w=lifted.width,h=lifted.height,dx=bounds.width/w,dy=bounds.height/h;
  Offset sourceIndex(Offset p){final q=pose.inverse(p);return Offset((q.dx-bounds.left)/dx-.5,(q.dy-bounds.top)/dy-.5);}
  final p=Offset(bounds.left+dx/2,bounds.top+dy/2),o=sourceIndex(p);
  final u=sourceIndex(p+Offset(dx,0))-o,v=sourceIndex(p+Offset(0,dy))-o;
  // Expand by the two-pixel cubic support plus a source-pixel margin
  // for selection rasterization and rounding. Not a hard mask.
  final rect=selectionBounds.inflate(3*(dx>dy?dx:dy));
  final corners=<double>[];
  for(final c in [rect.topLeft,rect.topRight,rect.bottomRight,rect.bottomLeft]){
    final q=pose.forward(c);corners.addAll([(q.dx-bounds.left)/dx,(q.dy-bounds.top)/dy]);
  }
  final region=photoBicubicRegion416(corners,w,h);
  final data=await lifted.toByteData(format:ui.ImageByteFormat.rawRgba);
  if(data==null)throw StateError('変形画素を取得できません');
  final result=await compute(photoWarpBicubic416,<String,Object>{
    'pixels':data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),'width':w,'height':h,
    'inverse':<double>[o.dx,o.dy,u.dx,u.dy,v.dx,v.dy],'region':region});
  final done=Completer<ui.Image>();
  ui.decodeImageFromPixels(result,w,h,ui.PixelFormat.rgba8888,done.complete);
  return done.future;
}
