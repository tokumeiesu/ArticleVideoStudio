import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:ffi/ffi.dart';
import 'photo_brush927.dart';
import 'photo_brush_catalog928.dart';
import 'platform/native_library.dart';

class PhotoNativeBrush934 {
  static List<BrushPreset928>? _library934;
  static List<BrushPreset928> catalog(){
    if(_library934 case final value?)return value;
    final lib=openNativeLibrary();
    final read=lib.lookupFunction<Pointer<Utf8> Function(),Pointer<Utf8> Function()>('avs_next_photocraft_presets934');
    final free=lib.lookupFunction<Void Function(Pointer<Utf8>),void Function(Pointer<Utf8>)>('avs_next_free');
    final ptr=read();
    try{
      if(ptr==nullptr)throw StateError('PhotoCraft ブラシ一覧を読み込めません');
      final data=jsonDecode(ptr.toDartString()) as Map;
      if(data['ok']!=true)throw StateError(data['error']);
      return _library934=List.unmodifiable((data['presets'] as List).map((p){
        double n(String key)=>(p[key] as num).toDouble();
        return (name:p['name'] as String,group:p['group'] as String,size:n('size'),keepsSize:p['keepsSize'] as bool,
          brush:PhotoBrush927(hardness:n('hardness'),spacing:n('spacing'),roundness:n('roundness'),angle:n('angle'),
            flow:n('flow'),smoothing:n('smoothing'),buildRate:n('buildRate'),pressureSize:p['pressureSize']==true,
            pressureOpacity:p['pressureOpacity']==true,pressureFlow:p['pressureFlow']==true));
      }));
    }finally{if(ptr!=nullptr)free(ptr);}
  }
  static Future<ui.Image> paint(Uint8List base,int w,int h,Map<String,dynamic> req,{Uint8List? mask})async{
    final packet=(w,h,jsonEncode(req),TransferableTypedData.fromList([base]),mask==null?null:TransferableTypedData.fromList([mask]));
    final frame=await Isolate.run(()=>_paintOnWorker934(packet));
    final rgba=frame.materialize().asUint8List();
    final buffer=await ui.ImmutableBuffer.fromUint8List(rgba);
    try{
      final descriptor=ui.ImageDescriptor.raw(buffer,width:w,height:h,pixelFormat:ui.PixelFormat.rgba8888);
      try{final codec=await descriptor.instantiateCodec();try{return (await codec.getNextFrame()).image;}finally{codec.dispose();}}finally{descriptor.dispose();}
    }finally{buffer.dispose();}
  }
  static final _thumbs934=<String,Future<ui.Image?>>{};
  static Future<ui.Image?> thumbnail(BrushPreset928 p,bool stroke)=>_thumbs934.putIfAbsent((stroke?'s:':'d:')+p.name,()async{
    try{
      final w=stroke?110:48,h=stroke?38:48;
      final size=p.brush.roundness<.5?25.0:18.0;
      return await paint(Uint8List(w*h*4),w,h,{'preset':p.name,'size':size,'rgb':[.95,.95,.95],
        'points':stroke?[[7,19,.18,1,true],[29,13,.48,100,true],[55,23,1.0,200,true],[82,16,.70,300,true],[103,19,.30,380,true]]:[[24,24,1.0,1,false]]});
    }catch(_){return null;}
  });
}

TransferableTypedData _paintOnWorker934((int,int,String,TransferableTypedData,TransferableTypedData?) packet){
  final (w,h,body,base,mask)=packet;
  final size=w*h*4;
  final lib=openNativeLibrary();
  final fn=lib.lookupFunction<
    Pointer<Utf8> Function(Pointer<Utf8>,Uint32,Uint32,Pointer<Uint8>,Pointer<Uint8>,Pointer<Uint8>,Uint32),
    Pointer<Utf8> Function(Pointer<Utf8>,int,int,Pointer<Uint8>,Pointer<Uint8>,Pointer<Uint8>,int)>('avs_next_photocraft_paint934');
  final free=lib.lookupFunction<Void Function(Pointer<Utf8>),void Function(Pointer<Utf8>)>('avs_next_free');
  final req=body.toNativeUtf8();
  final src=calloc<Uint8>(size),out=calloc<Uint8>(size),m=mask==null?nullptr:calloc<Uint8>(size~/4);
  Pointer<Utf8> reply=nullptr;
  try{
    src.asTypedList(size).setAll(0,base.materialize().asUint8List());
    if(mask!=null)m.asTypedList(size~/4).setAll(0,mask.materialize().asUint8List());
    reply=fn(req,w,h,src,m,out,size);
    if(reply==nullptr)throw StateError('PhotoCraft 描画応答が空です');
    final data=jsonDecode(reply.toDartString()) as Map;
    if(data['ok']!=true)throw StateError(data['error']);
    // Flutter display takes premultiplied RGBA; do that conversion off the UI isolate.
    final rgba=out.asTypedList(size);
    for(var i=0;i<rgba.length;i+=4){final a=rgba[i+3];if(a!=255){for(var c=0;c<3;c++){rgba[i+c]=(rgba[i+c]*a+127)~/255;}}}
    return TransferableTypedData.fromList([rgba]);
  }finally{
    if(reply!=nullptr)free(reply);malloc.free(req);calloc.free(src);calloc.free(out);if(m!=nullptr)calloc.free(m);
  }
}
