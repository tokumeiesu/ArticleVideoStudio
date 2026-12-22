import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';
import 'package:ffi/ffi.dart';
import 'platform/native_library.dart' as platform;
import 'package:flutter/services.dart';

/// One external texture per preview. Caller serializes all methods with the
/// common GPU queue and validates the request/transport epoch before commit.
class NativeGpuPreview {
  NativeGpuPreview({MethodChannel? channel}):_channel=channel??const MethodChannel('avs.gpu.preview381');
  final MethodChannel _channel;
  int? _id;
  List<int>? _adapter764;
  static bool get supported=>platform.nativeGpuPreviewSupported;
  int? get id=>_id;
  Future<bool> stage(String request,int width,int height)async{
    _id??=await _channel.invokeMethod<int>('create');
    if(_id==null)throw StateError('Native texture registration failed');
    if(platform.nativeGpuPreviewSharedHandle){
      final adapter=_adapter764??=parseNativePreviewAdapter764(await _channel.invokeMethod<List<dynamic>>('adapter764'));
      final bound=bindNativePreviewAdapter764(request,adapter);
      final (owner,handle)=await Isolate.run(()=>_openShared(bound));
      try{return await _channel.invokeMethod<bool>('stage',{'id':_id,'handle':handle,'width':width,'height':height,'adapterLow764':adapter[0],'adapterHigh764':adapter[1]})==true;}
      finally{await Isolate.run(()=>_closeShared(owner));}
    }
    return await _channel.invokeMethod<bool>('stage',{'id':_id,'request':request,'width':width,'height':height})==true;
  }
  Future<bool> commit()async=>_id!=null&&await _channel.invokeMethod<bool>('commit',{'id':_id})==true;
  Future<void> discard()async{if(_id!=null)await _channel.invokeMethod<bool>('discard',{'id':_id});}
  Future<void> close()async{final id=_id;_id=null;_adapter764=null;if(id!=null)await _channel.invokeMethod<bool>('close',{'id':id});}
}

List<int> parseNativePreviewAdapter764(Object? value){
  if(value is! List||value.length!=2||value.any((x)=>x is! int||x<0||x>0xffffffff)){
    throw const FormatException('Invalid native preview adapter identity');
  }
  return List<int>.unmodifiable(value.cast<int>());
}
String bindNativePreviewAdapter764(String request,List<int> adapter){
  final body=jsonDecode(request);
  if(body is! Map<String,dynamic>||body.containsKey('adapter_luid764')){
    throw const FormatException('Invalid native preview request');
  }
  return jsonEncode({...body,'adapter_luid764':parseNativePreviewAdapter764(adapter)});
}

// Only the opaque owner address and borrowed handle cross the isolate boundary.
// The native consumer opens its own COM reference before the owner is closed.
(int,int) _openShared(String request){
  final lib=platform.openNativeLibrary();
  final open=lib.lookupFunction<Pointer<Void> Function(Pointer<Utf8>,Pointer<Pointer<Utf8>>),Pointer<Void> Function(Pointer<Utf8>,Pointer<Pointer<Utf8>>) >('avs_next_gpu_shared_open');
  final nativeHandle=lib.lookupFunction<UintPtr Function(Pointer<Void>),int Function(Pointer<Void>)>('avs_next_gpu_shared_native_handle');
  final free=lib.lookupFunction<Void Function(Pointer<Utf8>),void Function(Pointer<Utf8>)>('avs_next_free');
  final text=request.toNativeUtf8(),error=calloc<Pointer<Utf8>>();
  try{final owner=open(text,error);if(owner==nullptr)throw StateError(error.value==nullptr?'Native sharing failed':error.value.toDartString());final handle=nativeHandle(owner);if(handle<=0){_closeShared(owner.address);throw StateError('Invalid shared NT handle');}return(owner.address,handle);}
  finally{if(error.value!=nullptr)free(error.value);malloc.free(text);calloc.free(error);}
}
void _closeShared(int owner){final lib=platform.openNativeLibrary();lib.lookupFunction<Void Function(Pointer<Void>),void Function(Pointer<Void>)>('avs_next_gpu_shared_close')(Pointer<Void>.fromAddress(owner));}
