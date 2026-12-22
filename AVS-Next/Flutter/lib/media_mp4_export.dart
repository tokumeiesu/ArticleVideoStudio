// Foundation TimelineFrameOutputV12399 encoder selection and local-only output,
// shared GPU PNG renderer / PCM mixer; native platform encoding via one contract.
import 'dart:convert';
import 'dart:io';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'core.dart';
import 'gpu_frame.dart';
import 'audio_jobs.dart';
import 'media_import.dart' show findMediaFfmpeg;
import 'platform/native_library.dart' as platform;
import 'production_jobs.dart';

bool get mediaMp4Supported=>platform.mediaMp4Transport!='none';

List<String> mp4EncodeArgs(String frames,String audio,String output,int fps,int count,int width,int height,String codec,bool hevc)=>[
 '-hide_banner','-loglevel','error','-nostdin','-xerror','-n','-protocol_whitelist','file','-framerate','$fps','-start_number','0','-i','${frames.replaceAll('%','%%')}/frame-%06d.png',
 '-protocol_whitelist','file','-i',audio,'-map','0:v:0','-map','1:a:0',
 '-c:v',codec,if(codec=='libx264'||codec=='libx265')...['-preset','veryfast','-crf','20']else...['-b:v','${(width*height*fps/5*(hevc ? 0.65 : 1)).round().clamp(500000,100000000)}'],
 '-pix_fmt','yuv420p',if(hevc)...['-tag:v','hvc1'],
 '-c:a','aac','-b:a','192k','-ar','48000','-ac','2','-af','apad',
 '-frames:v','$count','-t',(count/fps).toStringAsFixed(9),'-movflags','+faststart','-f','mp4',output];

void _check(File cancel){if(cancel.existsSync())throw const ProductionCancelled();}
/// Shared post-encode check. Only bounded box headers are read; the video
/// payload remains on disk. Rejects partial files even if ftyp was written.
Future<void> verifyMp4Container947(File output)async{
 if(!await output.exists())throw const FormatException('MP4 output missing');
 final f=await output.open();
 try{
  final total=await f.length();var offset=0,boxes=0;var hasMovie=false,hasData=false;
  while(offset<total&&boxes<1024){
   await f.setPosition(offset);
   final first=await f.read(8);
   if(first.length!=8)throw const FormatException('Truncated MP4 box header');
   final type=ascii.decode(first.sublist(4),allowInvalid:true);
   var size=ByteData.sublistView(first).getUint32(0),header=8;
   if(size==1){
    final ext=await f.read(8);
    if(ext.length!=8)throw const FormatException('Truncated MP4 large box');
    final u=ByteData.sublistView(ext);
    if(u.getUint32(0)>0x7fffffff)throw const FormatException('MP4 box outside file');
    size=u.getInt64(0);header=16;
   }else if(size==0){size=total-offset;}
   if(size<header||size>total-offset)throw const FormatException('MP4 box outside file');
   if(boxes==0&&(type!='ftyp'||size<header+8))throw const FormatException('MP4 ftyp missing');
   if(type=='moov'&&size>=header+8)hasMovie=true;
   if(type=='mdat'&&size>header)hasData=true;
   offset+=size;boxes++;
  }
  if(offset!=total||!hasMovie||!hasData)throw const FormatException('Incomplete MP4: moov or mdat missing');
 }finally{await f.close();}
}
// Foundation continuous output: render chronological RGBA straight to encoder stdin.
Future<String> _desktopPipe(Json project,String exe,String audio,File output,Directory job,File cancel,int start,int duration,int fps,int width,int height,bool hevc)async{
 final failures=<String>[];
 for(final codec in platform.mediaMp4Encoders(hevc)){
  _check(cancel);
  final progress=File('${job.path}/progress.txt');if(await progress.exists())await progress.delete();
  try{
   await exportGpuSequence(project,{'op':'render_mp4_pipe','path':output.path,'audio':audio,'ffmpeg':exe,'codec':codec,'hevc':hevc,'start':start,'duration':duration,'fps':fps,'width':width,'height':height,'control':job.path});
   _check(cancel);await verifyMp4Container947(output);return codec;
  }catch(e){_check(cancel);failures.add('$codec: $e');if(await output.exists())await output.delete();}
 }
 throw StateError('指定コーデックのMP4ストリーミング出力失敗: ${failures.join("\n")}');
}

// Both producer and encoder run outside the GUI thread. Publish exactly one
// raw frame at a time, and stop both peers on failure before deleting files.
Future<String> _nativeQueue(Json project,Directory frames,Directory job,File cancel,File output,String audio,String transport,int start,int duration,int width,int height,int fps,int count,bool hevc)async{
 await frames.create();await File('${frames.path}/.raw-queue').writeAsString('');
 final abort=File('${frames.path}/abort'),ready=File('${frames.path}/ready');
 Object? failure;StackTrace? trace;bool producerDone=false;
 void fail(Object e,StackTrace st){failure??=e;trace??=st;abort.writeAsStringSync('',flush:true);}
 final producer=()async{try{
  await exportGpuSequence(project,{'op':'render_raw_queue','path':frames.path,'start':start,'duration':duration,'fps':fps,'width':width,'height':height,'control':job.path});
 }catch(e,st){fail(e,st);}finally{producerDone=true;}}();
 try{
  while(!await ready.exists()){_check(cancel);if(producerDone||failure!=null)throw failure??StateError('RGBA queue did not start');await Future<void>.delayed(const Duration(milliseconds:20));}
  _check(cancel);
  if(transport=='channel'){
   final ok=await const MethodChannel('avs.media.normalize').invokeMethod<bool>('mp4',{'input':frames.path,'output':output.path,'audio':audio,'cancel':cancel.path,'width':width,'height':height,'fps':fps,'count':count,'hevc':hevc});
   if(ok!=true)throw StateError('MediaCodec MP4 出力失敗');
  }else{final a=frames.path,b=audio,c=output.path,d=cancel.path;await Isolate.run(()=>_apple(a,b,c,d,width,height,fps,count,hevc));}
 }catch(e,st){fail(e,st);}finally{await producer;}
 _check(cancel);if(failure!=null)Error.throwWithStackTrace(failure!,trace!);
 return transport=='channel'?'MediaCodec / RGBA':'AVAssetWriter / RGBA';
}

/// Prefer AVFoundation on macOS for H.264/HEVC and the same AAC muxer
/// that iOS uses. The existing desktop HEVC 8K route remains FFmpeg-only.
List<String> mp4Routes948(String transport,bool highResolution)=>switch(transport){
  'ffi_ffmpeg'=>highResolution?const ['ffmpeg']:const ['native','ffmpeg'],
  'ffmpeg'=>const ['ffmpeg'],
  'ffi'||'channel'=>highResolution?const []:const ['native'],
  _=>const [],
};

Future<Json> exportMp4(Json project,String path,Directory job,int start,int duration,int rate,int fps,int width,int height,{required bool hevc,String? fxWave,required void Function(int) report})async{
 final cancel=File('${job.path}/cancel'),output=File('${job.path}/movie.partial.mp4'),destination=File(path);
 final frames=Directory('${job.path}-frames');final audio=fxWave??'${job.path}/mix.wav';
 final count=(duration*fps+rate-1)~/rate;
 if(width.isOdd||height.isOdd||count<=0||await destination.exists()||await frames.exists())throw StateError('MP4 出力設定不正');
 final transport=platform.mediaMp4Transport;
 if(transport=='none')throw UnsupportedError('MP4 エンコーダー未接続');
 final highResolution=width>4096||height>4096;
 if(highResolution&&(!hevc||!(transport=='ffmpeg'||transport=='ffi_ffmpeg')))throw UnsupportedError('8K MP4はデスクトップHEVC経路のみ対応');
 final routes=mp4Routes948(transport,highResolution);
 try{
  _check(cancel);
  if(fxWave==null)await runAudioJob({'op':'render_wave','path':audio,'start':start,'duration':duration,'preview_pcm16':true},project:project);
  _check(cancel);
  String? encoder;
  final failures=<String>[];
  for(final route in routes){
   try{
    final selected=route=='native'
      ?await _nativeQueue(project,frames,job,cancel,output,audio,transport,start,duration,width,height,fps,count,hevc)
      :await _desktopPipe(project,await findMediaFfmpeg(),audio,output,job,cancel,start,duration,fps,width,height,hevc);
    _check(cancel);await verifyMp4Container947(output);encoder=selected;break;
   }catch(e){
    _check(cancel);
    if(routes.length==1)rethrow;
    failures.add('$route: $e');
    if(await frames.exists())await frames.delete(recursive:true);
    if(await output.exists())await output.delete();
    final progress=File('${job.path}/progress.txt');if(await progress.exists())await progress.delete();
   }
  }
  if(encoder==null)throw StateError('MP4 encoder failed: ${failures.join("; ")}');
  _check(cancel);await verifyMp4Container947(output);if(await destination.exists())throw StateError('出力先がすでに存在します');await output.rename(path);report(100);
  return {'message':'MP4 (${hevc?'HEVC':'H.264'} + AAC / $encoder): $path'};
 }catch(_){_check(cancel);rethrow;}
 finally{if(await frames.exists())await frames.delete(recursive:true);if(await output.exists())await output.delete();}
}
void _apple(String frames,String audio,String output,String cancel,int w,int h,int fps,int count,bool hevc){
 final fn=platform.openNativeLibrary().lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Int32,Int32,Int32,Int32,Int32,Pointer<Char>,Int32),int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,int,int,int,int,int,Pointer<Char>,int)>('avs_next_apple_mp4_export');
 final a=frames.toNativeUtf8(allocator:calloc),b=audio.toNativeUtf8(allocator:calloc),c=output.toNativeUtf8(allocator:calloc),d=cancel.toNativeUtf8(allocator:calloc),err=calloc<Char>(4096);
 try{if(fn(a,b,c,d,w,h,fps,count,hevc?1:0,err,4096)!=count)throw StateError(err.cast<Utf8>().toDartString());}finally{calloc.free(a);calloc.free(b);calloc.free(c);calloc.free(d);calloc.free(err);}
}
