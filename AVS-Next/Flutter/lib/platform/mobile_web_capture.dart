import 'dart:async';
import 'dart:ffi';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'native_library.dart';
import 'web_audio374.dart';

bool get mobileWebCapturePlatform=>Platform.isAndroid||Platform.isIOS;
const _channel=MethodChannel('avs.capture.web373');
const _capacity=4*1024*1024;
class MobileWebCapture {
  final _id=List.generate(16,(_)=>Random.secure().nextInt(256).toRadixString(16).padLeft(2,'0')).join();
  int _token=0;
  Pointer<Uint8>? _buffer;
  bool _closed=false;
  int Function(int,Pointer<Uint8>,int)? _poll;
  void Function(int)? _stop;
  Future<void> start(Uri url,{required bool transparent,bool audio=false})async{
    if(_closed)throw StateError('Webソースは停止済みです');
    if(Platform.isAndroid){
      await _channel.invokeMethod<void>('start',{'id':_id,'url':url.toString(),'transparent':transparent,'audio':audio,if(audio)'audioScript':webAudio374Install});
      if(_closed){await _stopAndroid();throw StateError('Webソースは停止済みです');}return;
    }
    if(audio)throw UnsupportedError('iOS Web音声は未接続です');
    if(!Platform.isIOS)throw UnsupportedError('Mobile WebView unavailable');
    final lib=openNativeLibrary();
    final start=lib.lookupFunction<Uint64 Function(Pointer<Utf8>,Int32),int Function(Pointer<Utf8>,int)>('avs_apple_web373_start');
    _poll=lib.lookupFunction<Int32 Function(Uint64,Pointer<Uint8>,Uint32),int Function(int,Pointer<Uint8>,int)>('avs_apple_web373_poll');
    _stop=lib.lookupFunction<Void Function(Uint64),void Function(int)>('avs_apple_web373_stop');
    final address=url.toString().toNativeUtf8();
    try{_token=start(address,transparent?1:0);if(_token==0)throw StateError('Webソースは使用中または非対応です');_buffer=calloc<Uint8>(_capacity);}
    catch(_){await close();rethrow;}finally{malloc.free(address);}
  }
  Future<Object?> audio()async{
    if(_closed||!Platform.isAndroid)throw StateError('Web音声は停止済みです');
    final reply=await _channel.invokeMethod<String>('audio',{'id':_id}).timeout(const Duration(seconds:3));
    if(_closed||reply==null||reply.length>32768)throw StateError('Web音声応答が不正');
    return jsonDecode(reply);
  }
  Future<Uint8List?> frame()async{
    if(_closed)throw StateError('Webソースは停止済みです');
    if(Platform.isAndroid){final png=await _channel.invokeMethod<Uint8List>('frame',{'id':_id});if(png!=null&&(png.isEmpty||png.length>_capacity))throw StateError('Web画像が不正です');return png;}
    final buffer=_buffer;if(buffer==null||_token==0)throw StateError('Webソースは停止済みです');
    final n=_poll!(_token,buffer,_capacity);if(n<0||n>_capacity)throw StateError('Web描画に失敗しました');return n==0?null:Uint8List.fromList(buffer.asTypedList(n));
  }
  Future<void> _stopAndroid()async{try{await _channel.invokeMethod<void>('stop',{'id':_id}).timeout(const Duration(seconds:2));}catch(_) {}}
  Future<void> close()async{
    if(_closed)return;_closed=true;
    if(Platform.isAndroid){await _stopAndroid();return;}
    final token=_token;_token=0;final buffer=_buffer;_buffer=null;
    if(token!=0)_stop!(token);if(buffer!=null)calloc.free(buffer);
  }
}
