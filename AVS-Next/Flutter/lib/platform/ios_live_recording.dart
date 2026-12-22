import 'dart:async';
import 'dart:ffi';
import 'dart:isolate';
import '../gpu_frame.dart' show serializedGpuOutput;
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'native_library.dart' as platform;
import 'native_live_recording.dart';

// Top-level worker: no UI, encoder instance or native pointer crosses isolates.
int _gpuVideo382(int token,String? request,int pts){
 final fn=platform.openNativeLibrary().lookupFunction<Int32 Function(Uint64,Pointer<Utf8>,Int64),int Function(int,Pointer<Utf8>,int)>('avs_apple_live382_gpu_video');
 final p=request==null?nullptr.cast<Utf8>():request.toNativeUtf8();
 try{return fn(token,p,pts);}finally{if(p!=nullptr)malloc.free(p);}
}
/// Encoded RTMP message body, not FLV framing or a network connection.
class IosLivePacket {
  final int type,timestampMs;
  final Uint8List body;
  IosLivePacket(this.type,this.timestampMs,this.body);
}

/// AVFoundation automatic mode, or opt-in direct HEVC/AAC recording.
class IosLiveRecording implements NativeLiveRecording {
  final bool directAudio;
  IosLiveRecording({this.directAudio=false});
  final _lib=platform.openNativeLibrary();
  late final _streamOnlyOpen=_lib.lookupFunction<Uint64 Function(Int32,Int32,Int32,Int32),int Function(int,int,int,int)>('avs_apple_live372_open_stream');
  late final _open=_lib.lookupFunction<Uint64 Function(Pointer<Utf8>,Int32,Int32,Int32,Int32),int Function(Pointer<Utf8>,int,int,int,int)>('avs_apple_live365_open');
  late final _direct=_lib.lookupFunction<Uint64 Function(Pointer<Utf8>,Int32,Int32,Int32,Int32),int Function(Pointer<Utf8>,int,int,int,int)>('avs_apple_live366_open_direct');
  late final _directBoth=_lib.lookupFunction<Uint64 Function(Pointer<Utf8>,Int32,Int32,Int32,Int32),int Function(Pointer<Utf8>,int,int,int,int)>('avs_apple_live367_open_direct');
  late final _hybrid=_lib.lookupFunction<Uint64 Function(Pointer<Utf8>,Int32,Int32,Int32,Int32,Int32),int Function(Pointer<Utf8>,int,int,int,int,int)>('avs_apple_live368_open_hybrid');
  late final _video=_lib.lookupFunction<Int32 Function(Uint64,Pointer<Uint8>,Uint32,Int64),int Function(int,Pointer<Uint8>,int,int)>('avs_apple_live365_video');
  late final _audio=_lib.lookupFunction<Int32 Function(Uint64,Pointer<Uint8>,Uint32,Int64),int Function(int,Pointer<Uint8>,int,int)>('avs_apple_live365_audio');
  late final _finish=_lib.lookupFunction<Int32 Function(Uint64),int Function(int)>('avs_apple_live365_finish');
  late final _state=_lib.lookupFunction<Int32 Function(Uint64),int Function(int)>('avs_apple_live365_state');
  late final _abort=_lib.lookupFunction<Void Function(Uint64),void Function(int)>('avs_apple_live365_abort');
  late final _tapEnable=_lib.lookupFunction<Int32 Function(Uint64),int Function(int)>('avs_apple_live369_enable');
  late final _tapPeek=_lib.lookupFunction<Int32 Function(Uint64),int Function(int)>('avs_apple_live369_peek');
  late final _tapPop=_lib.lookupFunction<Int32 Function(Uint64,Pointer<Uint8>,Uint32,Pointer<Uint32>,Pointer<Uint32>),int Function(int,Pointer<Uint8>,int,Pointer<Uint32>,Pointer<Uint32>)>('avs_apple_live369_pop');
  late final _tapDisable=_lib.lookupFunction<Void Function(Uint64),void Function(int)>('avs_apple_live369_disable');
  late final _pubStart=_lib.lookupFunction<Int32 Function(Uint64,Pointer<Utf8>),int Function(int,Pointer<Utf8>)>('avs_apple_live371_start');
  late final _pubStatus=_lib.lookupFunction<Int32 Function(Uint64),int Function(int)>('avs_apple_live371_status');
  late final _pubCancel=_lib.lookupFunction<Void Function(Uint64),void Function(int)>('avs_apple_live371_cancel');
  int? _id;
  bool _publishing=false,_detached=false,_streamOnly=false;
  void Function()? _onDetached;
  void _checkPublication(){if(_publishing&&!_detached&&_id!=null&&_pubStatus(_id!)<0){_detached=true;_onDetached?.call();}}
  Future<void> startPublication(String key,bool Function() current)async{
    final id=_id;if(id==null||!directAudio||_publishing)throw StateError('iOS配信初期化不可');
    final p=key.toNativeUtf8();
    try{if(_pubStart(id,p)!=1)throw StateError('iOS配信初期化失敗');}finally{malloc.free(p);}
    _publishing=true;
    final timer=Stopwatch()..start();
    while(_id==id&&current()&&timer.elapsedMilliseconds<16000){
      final state=_pubStatus(id);if(state==1)return;if(state<0)break;
      await Future<void>.delayed(const Duration(milliseconds:20));
    }
    _pubCancel(id);throw StateError('iOS配信接続失敗・中止');
  }
  // Internal transport contract. No GUI invokes this yet. Attach after open,
  // before video; consume continuously and drain before finish releases token.
  bool enablePacketTap(){final id=_id;return id!=null&&_tapEnable(id)==1;}
  int get packetTapStatus{final id=_id;return id==null?-1:_tapPeek(id);}
  IosLivePacket? pollPacket(){
    final id=_id;if(id==null)return null;
    final n=_tapPeek(id);if(n<=0)return null;
    if(n>0xffffff){_tapDisable(id);return null;}
    final data=calloc<Uint8>(n);final meta=calloc<Uint32>(2);
    try{
      final result=_tapPop(id,data,n,meta,meta.elementAt(1));
      if(result!=n){_tapDisable(id);return null;}
      return IosLivePacket(meta[0],meta[1],Uint8List.fromList(data.asTypedList(n)));
    }finally{calloc.free(meta);calloc.free(data);}
  }
  void disablePacketTap(){final id=_id;if(id!=null)_tapDisable(id);}
  @override set onDetached(void Function()? callback){_onDetached=callback;}
  @override
  Future<String> open({required String? path,String? streamKey,required int width,required int height,required int fps,required int bitrate,required bool hevc,required String mode,bool hybrid=false})async{
    if(_id!=null||streamKey!=null||!hevc||(mode!='automatic'&&mode!='hardware'))throw UnsupportedError('iOSはHEVC録画のみ対応');
    if(path==null){
      if(mode!='hardware'||!directAudio||hybrid)throw UnsupportedError('iOS配信単独は直接HEVC・AACのみ対応');
      final token=_streamOnlyOpen(width,height,fps,bitrate);
      if(token==0)throw StateError('iOS配信エンコーダー初期化失敗');
      _id=token;_streamOnly=true;return 'VideoToolbox HEVC＋AudioToolbox AAC（配信単独・試験版）';
    }
    final p=path.toNativeUtf8();
    try{final token=hybrid?_hybrid(p,width,height,fps,bitrate,mode=='hardware'?(directAudio?2:1):0):(mode=='hardware'?(directAudio?_directBoth:_direct):_open)(p,width,height,fps,bitrate);if(token==0)throw StateError('iOS HEVC録画の初期化に失敗しました');_id=token;}
    finally{malloc.free(p);}
    final name=mode=='hardware'?(directAudio?'VideoToolbox HEVC＋AudioToolbox AAC（試験版）':'VideoToolbox HEVC（ハードウェアのみ・試験版）'):'AVFoundation HEVC（OS自動選択）';
    return hybrid?'$name / Hybrid MP4（試験版）':name;
  }
  Future<void> _send(Uint8List bytes,int pts,int Function(int,Pointer<Uint8>,int,int) send,int deadlineMs)async{
    final id=_id;if(id==null||bytes.isEmpty)throw StateError('iOS録画セッション未開始');
    final data=calloc<Uint8>(bytes.length);data.asTypedList(bytes.length).setAll(0,bytes);
    final timer=Stopwatch()..start();
    try{
      while(_id==id){
        final status=send(id,data,bytes.length,pts);
        if(status==1){_checkPublication();if(_streamOnly&&_detached)throw StateError('iOS配信切断');return;}
        if(status!=0||timer.elapsedMilliseconds>=deadlineMs)throw StateError('iOS録画入力が停止または遅延しました');
        await Future<void>.delayed(const Duration(milliseconds:4));
      }throw StateError('iOS録画中止');
    }finally{calloc.free(data);}
  }
  /// Only false (-2) is safe for first-frame RGBA fallback. All accepted or
  /// ambiguous encoder failures must not be submitted twice.
  Future<bool> gpuVideo(String? request,int pts)async{
    final token=_id;if(token==null)throw StateError('iOS録画未開始');
    final timer=Stopwatch()..start();
    while(_id==token){
      final status=await serializedGpuOutput(()=>Isolate.run(()=>_gpuVideo382(token,request,pts)));
      if(_id!=token)throw StateError('iOS録画中止');
      if(status==1){_checkPublication();if(_streamOnly&&_detached)throw StateError('iOS配信切断');return true;}
      if(status==-2)return false;
      if(status!=0||timer.elapsedMilliseconds>=1000)throw StateError('iOS GPU映像入力停止・遅延');
      await Future<void>.delayed(const Duration(milliseconds:4));
    }throw StateError('iOS録画中止');
  }
  @override Future<void> video(Uint8List bytes,int pts)=>_send(bytes,pts,_video,1000);
  @override Future<void> audio(Uint8List bytes,int pts)=>_send(bytes,pts,_audio,200);
  @override Future<void> finish()async{
    final id=_id;if(id==null)throw StateError('iOS録画セッション未開始');
    final drain=Stopwatch()..start();
    while(_id==id){final status=_finish(id);if(status==1)break;
      if(status!=0||drain.elapsedMilliseconds>=3000)throw StateError('iOS録画終了時刻または音声確定が不正です');
      await Future<void>.delayed(const Duration(milliseconds:4));
    }
    if(_id!=id)throw StateError('iOS録画中止');
    // EOS is produced by native finish, but the token must stay alive until
    // the network worker drains or is cancelled. File finalization is independent.
    if(_publishing){
      final deadline=Stopwatch()..start();
      while(_id==id){final status=_pubStatus(id);if(status==2||status<0)break;
        if(deadline.elapsedMilliseconds>=6000){_pubCancel(id);break;}
        await Future<void>.delayed(const Duration(milliseconds:20));
      }
      _checkPublication();
      if(_streamOnly&&(_id!=id||_pubStatus(id)!=2))throw StateError('iOS配信終了失敗');
    }
    final timer=Stopwatch()..start();
    while(_id==id){final status=_state(id);if(status==1){_id=null;return;}
      if(status<0||timer.elapsedMilliseconds>=30000)throw StateError(_streamOnly?'iOS配信終了失敗':'iOS MP4確定に失敗しました');
      await Future<void>.delayed(const Duration(milliseconds:20));
    }throw StateError('iOS録画中止');
  }
  @override Future<void> abort()async{final id=_id;_id=null;if(id!=null){if(_publishing)_pubCancel(id);_abort(id);}}
}
