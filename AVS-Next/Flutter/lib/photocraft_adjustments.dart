import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// PhotoCraft-style direct pixel adjustment. This is not an adjustment layer.
/// Matrix preserves alpha; channel offsets are in 0..255 units (Flutter API).
List<double> photoCraftColorMatrix(double brightness,double contrast,double saturation,bool invert){
  final c=contrast.clamp(0.0,2.0).toDouble(),s=saturation.clamp(0.0,2.0).toDouble();
  final sign=invert?-1.0:1.0,offset=128*(1-c)+brightness.clamp(-1.0,1.0).toDouble()*255;
  const lum=[.2126,.7152,.0722];
  return [for(var i=0;i<3;i++)...[for(var j=0;j<3;j++)sign*c*((i==j?s:0.0)+(1-s)*lum[j]),0.0,sign*offset+(invert?255.0:0.0)],0.0,0.0,0.0,1.0,0.0];
}
Future<Uint8List> photoCraftAdjustPng(String path,List<double> matrix)async{
  final file=File(path);final length=await file.length();
  if(length<=0||length>64*1024*1024)throw StateError('画像ファイルの容量上限は64 MiBです');
  final bytes=await file.readAsBytes();if(bytes.length>64*1024*1024)throw StateError('画像容量上限');
  final buffer=await ui.ImmutableBuffer.fromUint8List(bytes);
  try{final descriptor=await ui.ImageDescriptor.encoded(buffer);
    try{final w=descriptor.width,h=descriptor.height;if(w<=0||h<=0||w>8192||h>8192||w*h>32*1024*1024)throw StateError('画像寸法上限：8192 px / 32 Mi画素');
      final codec=await descriptor.instantiateCodec();
      try{final frame=await codec.getNextFrame();final source=frame.image;
        try{final recorder=ui.PictureRecorder();final canvas=Canvas(recorder);canvas.drawImage(source,Offset.zero,Paint()..colorFilter=ColorFilter.matrix(matrix));
          final picture=recorder.endRecording();final ui.Image output;
          try{output=await picture.toImage(w,h);}finally{picture.dispose();}
          try{final data=await output.toByteData(format:ui.ImageByteFormat.png);if(data==null)throw StateError('PNG生成失敗');return data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes);}finally{output.dispose();}
        }finally{source.dispose();}
      }finally{codec.dispose();}
    }finally{descriptor.dispose();}
  }finally{buffer.dispose();}
}
