import 'dart:ffi';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'platform/native_library.dart';

const puppetRasterBytes651=768*432*4;
const puppetRasterPrefix651='avs-puppet-raster://';
/// Native owns a copy, never a Dart pointer. Scoped to the render callback.
abstract class PuppetRasterStore651 {
 int insert(Uint8List rgba,{int width=768,int height=432});
 void release(int token);
}
class NativePuppetRaster651 implements PuppetRasterStore651 {
 late final _lib=openNativeLibrary();
 late final _insert=_lib.lookupFunction<Uint64 Function(Pointer<Uint8>,Uint32),int Function(Pointer<Uint8>,int)>('avs_next_puppet_raster_insert');
 late final _insertSized=_lib.lookupFunction<Uint64 Function(Pointer<Uint8>,Uint32,Uint32,Uint32),int Function(Pointer<Uint8>,int,int,int)>('avs_next_puppet_raster_insert_sized');
 late final _release=_lib.lookupFunction<Void Function(Uint64),void Function(int)>('avs_next_puppet_raster_release');
 @override int insert(Uint8List rgba,{int width=768,int height=432}){
  if(width<320||width>1920||width%16!=0||height!=width~/16*9||rgba.length!=width*height*4)throw const FormatException('2D RGBAサイズ不正');
  final ptr=calloc<Uint8>(rgba.length);
  try{ptr.asTypedList(rgba.length).setAll(0,rgba);final token=width==768&&height==432?_insert(ptr,rgba.length):_insertSized(ptr,rgba.length,width,height);if(token<=0)throw StateError('2D RGBAメモリ登録失敗');return token;}finally{calloc.free(ptr);}
 }
 @override void release(int token)=>_release(token);
}
