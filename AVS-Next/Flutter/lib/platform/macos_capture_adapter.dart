import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'native_library.dart';

// Apple native capture ABI: separate native entry points, shared lifetime and buffers.
class _AppleCaptureApi {
  _AppleCaptureApi(DynamicLibrary lib,bool ios,{bool iosDisplay=false}):
    available=lib.lookupFunction<Int32 Function(),int Function()>(iosDisplay?'avs_apple_capture762_available':ios?'avs_apple_capture346_available':'avs_apple_capture345_available'),
    start=lib.lookupFunction<Uint64 Function(Int32),int Function(int)>(iosDisplay?'avs_apple_capture762_start':ios?'avs_apple_capture346_start':'avs_apple_capture345_start'),
    state=lib.lookupFunction<Int32 Function(Uint64),int Function(int)>(iosDisplay?'avs_apple_capture762_state':ios?'avs_apple_capture346_state':'avs_apple_capture345_state'),
    poll=lib.lookupFunction<Int32 Function(Uint64,Pointer<Uint8>,Uint32,Int32),int Function(int,Pointer<Uint8>,int,int)>(iosDisplay?'avs_apple_capture762_poll':ios?'avs_apple_capture346_poll':'avs_apple_capture345_poll'),
    stop=lib.lookupFunction<Void Function(Uint64),void Function(int)>(iosDisplay?'avs_apple_capture762_stop':ios?'avs_apple_capture346_stop':'avs_apple_capture345_stop'),
    scopedStart=ios?null:_loadScoped761(lib);
  final int Function(int,int)? scopedStart;
  final int Function() available;
  final int Function(int) start,state;
  final int Function(int,Pointer<Uint8>,int,int) poll;
  final void Function(int) stop;
}
int Function(int,int)? _loadScoped761(DynamicLibrary lib){
  try{return lib.lookupFunction<Uint64 Function(Int32,Int32),int Function(int,int)>('avs_apple_capture761_start_scoped');}
  on ArgumentError{return null;}
}
int macCaptureScopeCode761(String scope)=>switch(scope){
  'system'=>0,'monitor'=>1,'window'=>2,'application'=>3,
  _=>throw ArgumentError.value(scope,'scope'),
};
bool get macScreenCaptureScoped761=>macScreenCaptureAvailable&&_api.scopedStart!=null;
_AppleCaptureApi? _display762;
bool get iosSystemDisplayCapture762{
  if(!Platform.isIOS)return false;
  try{return (_display762??=_AppleCaptureApi(openNativeLibrary(),true,iosDisplay:true)).available()==1;}
  catch(_){return false;}
}
bool get iosSystemDisplayAudio776{
  if(!iosSystemDisplayCapture762)return false;
  try{return openNativeLibrary().lookupFunction<Int32 Function(),int Function()>('avs_apple_capture776_audio_available')()==1;}
  catch(_){return false;}
}
String iosCapturePath762(String scope,{required bool available,required bool audio,bool playbackAvailable=false}){
  if(scope=='system'&&!audio)return 'self';
  if(scope=='monitor'&&available&&(!audio||playbackAvailable))return 'display';
  throw UnsupportedError('Requested iOS screen capture is unavailable; capture will not change scope');
}
_AppleCaptureApi? _cached;
_AppleCaptureApi get _api=>_cached??=_AppleCaptureApi(openNativeLibrary(),Platform.isIOS);
bool get iosScreenCaptureAvailable {if(!Platform.isIOS)return false;try{return _api.available()==1;}catch(_){return false;}}
bool get macScreenCaptureAvailable {if(!Platform.isMacOS)return false;try{return _api.available()==1;}catch(_){return false;}}
class _Session {
  _Session(this.token,this.api);
  final _AppleCaptureApi api;
  final int token;
  final buffer=calloc<Uint8>(768*432*4);
  bool receivedAudio=false;
  void dispose(){api.stop(token);calloc.free(buffer);}
}
final _sessions=<String,_Session>{};
Future<void> startMacCapture(String id,{required bool audio,String scope='system'})async{
  if(!(macScreenCaptureAvailable||iosScreenCaptureAvailable||iosSystemDisplayCapture762)||_sessions.isNotEmpty)throw StateError('Apple画面共有が利用できないか使用中です');
  final display=Platform.isIOS?iosCapturePath762(scope,available:iosSystemDisplayCapture762,audio:audio,playbackAvailable:iosSystemDisplayAudio776)=='display':false;
  final api=display?_display762!:_api;
  final mode=Platform.isIOS?0:macCaptureScopeCode761(scope);
  final scoped=api.scopedStart;
  if(mode!=0&&scoped==null)throw UnsupportedError('Scoped macOS screen capture requires a compatible runner');
  final token=mode==0?api.start(audio?1:0):scoped!(audio?1:0,mode);if(token==0)throw StateError('画面共有が使用中です');
  late final _Session s;
  try{s=_Session(token,api);_sessions[id]=s;}catch(_){api.stop(token);rethrow;}
  try{
    final clock=Stopwatch()..start();
    while(_sessions[id]==s){final state=api.state(token);if(state==1)return;if(state<0)throw StateError('画面共有が取り消されました');if(clock.elapsed.inSeconds>=140)throw TimeoutException('画面共有選択の時間切れ');await Future<void>.delayed(const Duration(milliseconds:50));}
    throw StateError('画面共有が取り消されました');
  }catch(_){if(_sessions[id]==s)stopMacCapture(id);rethrow;}
}
Uint8List? _poll(_Session s,bool audio){final n=s.api.poll(s.token,s.buffer,audio?3840:768*432*4,audio?1:0);if(audio&&n==-2)throw const _PlaybackFailed776();if(n<0)throw StateError('画面共有が終了しました');if(n==0)return null;if(n!=(audio?3840:768*432*4))throw StateError('画面共有データのサイズが不正です');return Uint8List.fromList(s.buffer.asTypedList(n));}
Future<Uint8List?> pollMacCapture(String id)async{final s=_sessions[id];if(s==null)throw StateError('画面共有が終了しました');return _poll(s,false);}
class _PlaybackFailed776 implements Exception {const _PlaybackFailed776();}
Future<Map<Object?,Object?>> pollMacAudio(String id)async{final s=_sessions[id];if(s==null)throw StateError('画面共有が終了しました');final blocks=<Uint8List>[];for(var i=0;i<6;i++){Uint8List? b;try{b=_poll(s,true);}on _PlaybackFailed776{return {'blocks':blocks,'state':'failed'};}if(b==null)break;blocks.add(b);s.receivedAudio=true;}return {'blocks':blocks,'state':s.receivedAudio?'receiving':'waiting'};}
void stopMacCapture(String id){_sessions.remove(id)?.dispose();}
