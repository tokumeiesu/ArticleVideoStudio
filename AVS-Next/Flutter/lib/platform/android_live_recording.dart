import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'native_live_recording.dart';
import '../gpu_frame.dart' show serializedGpuOutput;

/// Android MediaCodec + MediaMuxer session. A call is acknowledged only after
/// native input has been consumed. At most one video and one audio in flight.
class AndroidLiveRecording implements NativeLiveRecording {
  static const _channel=MethodChannel('avs.live.record.android');
  int? _id;
  bool detached=false;
  bool gpuInput=false;
  String? firstGpuRequest816;
  void Function()? onDetached;
  void _report(bool? failed){if(failed==true&&!detached){detached=true;onDetached?.call();}}
  static Future<Map<String,dynamic>> recover(String source,String path)async{
    final result=await _channel.invokeMapMethod<String,dynamic>('recover',{'source':source,'path':path});
    if(result==null)throw StateError('録画復旧に失敗しました');return result;
  }
  static Future<Map<String,dynamic>> exportFlv(String source,String path)async{
    final result=await _channel.invokeMapMethod<String,dynamic>('exportFlv',{'source':source,'path':path});
    if(result==null)throw StateError('FLV変換に失敗しました');return result;
  }
  Future<String> open({required String? path,String? streamKey,required int width,required int height,required int fps,required int bitrate,required bool hevc,required String mode,bool hybrid=false})async{
    if(_id!=null)throw StateError('録画セッションは使用中です');
    final reply=await _channel.invokeMapMethod<String,dynamic>('begin',{'path':path,'streamKey':streamKey,'width':width,'height':height,'fps':fps,'bitrate':bitrate,'hevc':hevc,'mode':mode,'hybrid':hybrid,'gpuInput':mode=='hardware',if(firstGpuRequest816!=null)'firstGpuRequest816':firstGpuRequest816});
    _id=reply?['id'] as int?;gpuInput=reply?['gpuInput']==true;
    if(_id==null)throw StateError('Android録画セッション開始失敗');
    return reply?['encoder'] as String? ?? 'MediaCodec';
  }
  Future<void> _packet(String type,Uint8List bytes,int pts)async{
    final id=_id;if(id==null)throw StateError('録画セッション未開始');
    _report(await _channel.invokeMethod<bool>(type,{'id':id,'bytes':bytes,'pts':pts}));
  }
  Future<bool> gpuVideo(String? request,int pts)async{
    final id=_id;if(id==null||!gpuInput)throw StateError('GPU録画セッション未開始');
    final detached=await serializedGpuOutput(()=>_channel.invokeMethod<bool>('gpuVideo',{'id':id,'request':request,'pts':pts}));
    _report(detached);return true;
  }
  Future<void> video(Uint8List bytes,int pts)=>_packet('video',bytes,pts);
  Future<void> audio(Uint8List bytes,int pts)=>_packet('audio',bytes,pts);
  Future<void> finish()async{
    final id=_id;if(id==null)throw StateError('録画セッション未開始');
    _report(await _channel.invokeMethod<bool>('finish',{'id':id}));_id=null;
  }
  Future<void> abort()async{
    final id=_id;_id=null;if(id!=null)await _channel.invokeMethod<void>('abort',{'id':id});
  }
}
