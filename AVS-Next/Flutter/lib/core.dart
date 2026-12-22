import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';
import 'platform/native_library.dart';
import 'package:ffi/ffi.dart';

typedef Json = Map<String, dynamic>;
class Core {
  late final DynamicLibrary _library;
  late final Pointer<Void> _handle;
  late final Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>) _call;
  late final void Function(Pointer<Utf8>) _free;
  late final void Function(Pointer<Void>) _close;
  bool _closed = false;
  Core() {
    _library = openNativeLibrary();
    final abi = _library.lookupFunction<Uint32 Function(), int Function()>('avs_next_abi_version');
    if (abi() != 1) throw StateError('Native ABI mismatch');
    _call = _library.lookupFunction<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>), Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>)>('avs_next_call');
    _free = _library.lookupFunction<Void Function(Pointer<Utf8>), void Function(Pointer<Utf8>)>('avs_next_free');
    _close = _library.lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>('avs_next_close');
    _handle = _library.lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>('avs_next_open')();
    if (_handle == nullptr) throw StateError('Native engine open failed');
  }
  Json call(Json command) {
    if (_closed) throw StateError('Engine closed');
    final request = jsonEncode(command).toNativeUtf8();
    Pointer<Utf8> response = nullptr;
    try {
      response = _call(_handle, request);
      if (response == nullptr) throw StateError('Empty native reply');
      final reply = jsonDecode(response.toDartString()) as Json;
      if (reply['ok'] != true) throw StateError(reply['error'].toString());
      return reply['state'] as Json;
    } finally {
      if (response != nullptr) _free(response);
      malloc.free(request);
    }
  }
  /// Opens a detached snapshot for block consumers. Run preparation on a worker isolate.
  PcmReader openPcm(int start,int duration,{bool repeat=false,int repeatFloor848=0}) {
    if (_closed) throw StateError('Engine closed');
    return PcmReader._(_library,_handle,start,duration,repeat,repeatFloor848);
  }
  void close() { if (!_closed) { _closed = true; _close(_handle); } }
}

/// One owner, 48 kHz interleaved stereo. Not an OS audio player.
/// No native buffer is exposed after close; readInto copies into caller-owned Dart storage.
class PcmReader {
  final DynamicLibrary _lib;
  late final Pointer<Void> _session;
  late final Pointer<Float> _buffer;
  late final int Function(Pointer<Void>,Pointer<Float>,int) _pull;
  late final void Function(Pointer<Void>) _close;
  late final Pointer<Utf8> Function(Pointer<Void>,Pointer<Utf8>) _mix;
  late final Pointer<Utf8> Function(Pointer<Void>) _meters;
  late final void Function(Pointer<Utf8>) _freeReply;
  bool _closed=false;
  PcmReader._(DynamicLibrary lib,Pointer<Void> engine,int start,int duration,bool repeat,int repeatFloor848):_lib=lib{
    final open=lib.lookupFunction<Pointer<Void> Function(Pointer<Void>,Int64,Int64,Pointer<Pointer<Utf8>>),Pointer<Void> Function(Pointer<Void>,int,int,Pointer<Pointer<Utf8>>)>(repeat?'avs_next_pcm_open_repeat':'avs_next_pcm_open');
    final free=lib.lookupFunction<Void Function(Pointer<Utf8>),void Function(Pointer<Utf8>)>('avs_next_free');
    _pull=lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<Float>,Uint32),int Function(Pointer<Void>,Pointer<Float>,int)>('avs_next_pcm_pull');
    _close=lib.lookupFunction<Void Function(Pointer<Void>),void Function(Pointer<Void>)>('avs_next_pcm_close');
    _mix=lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>,Pointer<Utf8>),Pointer<Utf8> Function(Pointer<Void>,Pointer<Utf8>)>('avs_next_pcm_mix');
    _meters=lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>),Pointer<Utf8> Function(Pointer<Void>)>('avs_next_pcm_meters');
    _freeReply=free;
    final err=calloc<Pointer<Utf8>>();
    try{
      if(repeat&&repeatFloor848>0){
        final ranged=lib.lookupFunction<Pointer<Void> Function(Pointer<Void>,Int64,Int64,Int64,Pointer<Pointer<Utf8>>),Pointer<Void> Function(Pointer<Void>,int,int,int,Pointer<Pointer<Utf8>>)>(
          'avs_next_pcm_open_range_repeat848');
        _session=ranged(engine,start,repeatFloor848,start+duration,err);
      }else{_session=open(engine,start,repeat?start+duration:duration,err);}
      if(_session==nullptr){throw StateError(err.value==nullptr?'PCM open failed':err.value.toDartString());}}finally{if(err.value!=nullptr)free(err.value);calloc.free(err);}
    try{_buffer=calloc<Float>(8192);}catch(_){_close(_session);rethrow;}
  }
  Json _decodeReply(Pointer<Utf8> reply){
    if(reply==nullptr)throw StateError('Empty PCM reply');
    try{final value=jsonDecode(reply.toDartString()) as Json;if(value['ok']!=true)throw StateError(value['error'].toString());return value;}finally{_freeReply(reply);}
  }
  void updateMix(List<Json> settings){
    if(_closed)throw StateError('PCM stream closed');
    final request=jsonEncode(settings).toNativeUtf8();
    try{_decodeReply(_mix(_session,request));}finally{malloc.free(request);}
  }
  Json meters(){if(_closed)throw StateError('PCM stream closed');return _decodeReply(_meters(_session))['meters'] as Json;}
  int readInto(Float32List out){
    if(_closed)throw StateError('PCM stream closed');
    if(out.isEmpty||out.length.isOdd||out.length>8192)throw ArgumentError('1..4096 stereo frames required');
    final n=_pull(_session,_buffer,out.length~/2);if(n<0)throw StateError('PCM pull failed: $n');
    out.setAll(0,_buffer.asTypedList(out.length));return n;
  }
  int prepareLane(String lane,Float32List out){
    if(_closed||out.isEmpty||out.length.isOdd||out.length>8192)throw StateError('Invalid lane PCM request');
    final fn=_lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<Utf8>,Pointer<Float>,Uint32),int Function(Pointer<Void>,Pointer<Utf8>,Pointer<Float>,int)>('avs_next_pcm_prepare_lane');
    final id=lane.toNativeUtf8();try{final n=fn(_session,id,_buffer,out.length~/2);if(n<0)throw StateError('Lane PCM prepare failed: $n');out.setAll(0,_buffer.asTypedList(out.length));return n;}finally{malloc.free(id);}
  }
  int stageLane(Float32List wet){
    if(_closed||wet.isEmpty||wet.length.isOdd||wet.length>8192)throw StateError('Invalid staged lane PCM');
    final fn=_lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<Float>,Uint32),int Function(Pointer<Void>,Pointer<Float>,int)>('avs_next_pcm_stage_lane');
    _buffer.asTypedList(wet.length).setAll(0,wet);final n=fn(_session,_buffer,wet.length~/2);if(n!=wet.length~/2)throw StateError('Lane PCM stage failed: $n');return n;
  }
  int finishLane(Float32List wet){
    if(_closed||wet.isEmpty||wet.length.isOdd||wet.length>8192)throw StateError('Invalid lane PCM result');
    final fn=_lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<Float>,Uint32),int Function(Pointer<Void>,Pointer<Float>,int)>('avs_next_pcm_finish_lane');
    _buffer.asTypedList(wet.length).setAll(0,wet);final n=fn(_session,_buffer,wet.length~/2);if(n!=wet.length~/2)throw StateError('Lane PCM finish failed: $n');wet.setAll(0,_buffer.asTypedList(wet.length));return n;
  }
  // Additive ABI: staged buses, called on the same owner isolate as lane pulls.
  int beginBusBlock(int frames){
    if(_closed||frames<1||frames>4096)throw StateError('Invalid bus PCM capacity');
    final fn=_lib.lookupFunction<Int32 Function(Pointer<Void>,Uint32),int Function(Pointer<Void>,int)>('avs_next_pcm_begin_bus');
    final n=fn(_session,frames);if(n<0||n>frames)throw StateError('Bus PCM begin failed: $n');return n;
  }
  int prepareBusStage(Float32List out){
    if(_closed||out.isEmpty||out.length.isOdd||out.length>8192)throw StateError('Invalid bus PCM request');
    final fn=_lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<Float>,Uint32),int Function(Pointer<Void>,Pointer<Float>,int)>('avs_next_pcm_prepare_bus');
    final id=fn(_session,_buffer,out.length~/2);if(id<0||id>64)throw StateError('Bus PCM prepare failed: $id');
    if(id>0)out.setAll(0,_buffer.asTypedList(out.length));return id;
  }
  void commitBusStage(int id,Float32List wet){
    if(_closed||id<1||id>64||wet.isEmpty||wet.length.isOdd||wet.length>8192)throw StateError('Invalid bus PCM result');
    final fn=_lib.lookupFunction<Int32 Function(Pointer<Void>,Uint32,Pointer<Float>,Uint32),int Function(Pointer<Void>,int,Pointer<Float>,int)>('avs_next_pcm_commit_bus');
    _buffer.asTypedList(wet.length).setAll(0,wet);final n=fn(_session,id,_buffer,wet.length~/2);if(n!=wet.length~/2)throw StateError('Bus PCM commit failed: $n');
  }
  void finishBusBlock(Float32List out){
    if(_closed||out.isEmpty||out.length.isOdd||out.length>8192)throw StateError('Invalid bus PCM output');
    final fn=_lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<Float>,Uint32),int Function(Pointer<Void>,Pointer<Float>,int)>('avs_next_pcm_finish_bus');
    final n=fn(_session,_buffer,out.length~/2);if(n!=out.length~/2)throw StateError('Bus PCM finish failed: $n');out.setAll(0,_buffer.asTypedList(out.length));
  }
  void close(){if(!_closed){_closed=true;_close(_session);calloc.free(_buffer);}}
}

/// Explicit still-frame GPU proof. Invoke on a worker; no engine handle crosses isolates.
Json renderGpuFrame(String request,int width,int height) =>
  _renderGpuFrame767(request,width,height,(pixels)=>Uint8List.fromList(pixels));

/// Copy directly from the live native view into isolate-transferable storage.
/// Conversion is synchronous within the allocation lifetime; only success can publish.
Json renderGpuFrameTransfer767(String request,int width,int height,{DynamicLibrary? library}) =>
  _renderGpuFrame767(request,width,height,(pixels)=>TransferableTypedData.fromList([pixels]),library:library);

Json _renderGpuFrame767(String request,int width,int height,Object Function(Uint8List) own,{DynamicLibrary? library}){
  if(width<1||height<1||width>1920||height>1920)throw ArgumentError('GPU frame size');
  final lib=library??openNativeLibrary();
  final render=lib.lookupFunction<Pointer<Utf8> Function(Pointer<Utf8>,Pointer<Uint8>,Uint32),Pointer<Utf8> Function(Pointer<Utf8>,Pointer<Uint8>,int)>('avs_next_gpu_frame_private');
  final free=lib.lookupFunction<Void Function(Pointer<Utf8>),void Function(Pointer<Utf8>)>('avs_next_free');
  final input=request.toNativeUtf8();
  // Private, initialized native output: never read or publish it before ok=true.
  Pointer<Uint8> buffer=nullptr;Pointer<Utf8> response=nullptr;
  try{
    final count=width*height*4;buffer=calloc<Uint8>(count);
    response=render(input,buffer,count);if(response==nullptr)throw StateError('GPU returned no reply');
    final result=jsonDecode(response.toDartString()) as Json;
    if(result['ok']!=true)throw StateError(result['error'].toString());
    return {...result,'rgba':own(buffer.asTypedList(count))};
  }finally{if(response!=nullptr)free(response);if(buffer!=nullptr)calloc.free(buffer);malloc.free(input);}
}

void releaseGpuRenderer(){
  openNativeLibrary().lookupFunction<Void Function(),void Function()>('avs_next_gpu_release')();
}
