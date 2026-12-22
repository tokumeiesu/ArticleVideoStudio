import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'audio_jobs.dart';
import 'media_vfr_import.dart';
import 'media_direct_import.dart';
import 'media_cancel455.dart';
import 'media_progress456.dart';
import 'platform/native_library.dart' as platform;

// The same import policy serves pool, live file source and repair. Retain the
// original in managed storage; only the compatible derivative is decoded.
const videoExtensions={'mp4','mov','webm','mkv','avi','avv','m4v','3gp','ts','mts','m2ts','mpg','mpeg','wmv','flv'};
const audioExtensions={'wav','mp3','flac','m4a','ogg','opus','aac','aiff','aif','wma'};
String? mediaKind(String ext)=>videoExtensions.contains(ext)?'video':audioExtensions.contains(ext)?'audio':null;
List<String> mediaNormalizeArgs(String input,String output,String kind)=>[
  '-hide_banner','-loglevel','error','-nostdin','-xerror','-n','-protocol_whitelist','file','-threads','2','-i',input,
  if(kind=='video')...[
    '-map','0:V:0','-map','0:a:0?','-sn','-dn',
    // AVI is CFR: keep the source nominal rate, including fractional rates.
    '-fps_mode','cfr',
    '-c:v','mjpeg','-q:v','5','-pix_fmt','yuvj420p','-threads:v','1',
    '-af','aresample=async=1:first_pts=0','-c:a','pcm_s16le','-ar','48000','-ac','2','-f','avi',
  ]else...['-map','0:a:0','-vn','-sn','-dn','-c:a','pcm_s16le','-ar','48000','-ac','2','-rf64','auto','-f','wav'],output];
class MediaEnvironmentMissing extends UnsupportedError { MediaEnvironmentMissing(super.message); }
Future<String> findMediaFfmpeg({MediaCancel455? cancel})async{
  cancel?.check();
  for(final path in platform.mediaFfmpegCandidates()){
    Process? p;Timer? watch;
    try{cancel?.check();p=await Process.start(path,['-version'],runInShell:false);watch=watchMediaProcess455(p,cancel);final drains=Future.wait([p.stdout.drain<void>(),p.stderr.drain<void>()]);final code=await p.exitCode.timeout(const Duration(seconds:5));await drains.timeout(const Duration(seconds:2));cancel?.check();if(code==0)return path;}
    on ProcessException{continue;}on TimeoutException{continue;}finally{watch?.cancel();p?.kill();}
  }
  cancel?.check();
  if(platform.mediaFfmpegCandidates().isEmpty)throw UnsupportedError('この素材形式のネイティブデコーダーは未接続です。AVS互換AVI・WAVを使用してください。');
  throw MediaEnvironmentMissing('FFmpeg が見つかりません。共通環境から導入してください。');
}
Future<File> _normalize(File original,File output,String kind,{MediaCancel455? cancel})async{
  cancel?.check();
  String? desktopDecoder;var triedDesktopDirect=false;
  if(kind=='video'&&platform.mediaNativeVideoTransport=='channel'){final direct=await _tryNativeDirect(original,output.parent);cancel?.check();if(direct!=null)return direct;}
  if(kind=='video'&&platform.mediaAppleDirectSupported){
    final direct=await _tryNativeDirect(original,output.parent);cancel?.check();if(direct!=null)return direct;
    // On macOS prefer another direct decoder over generating a full JPEG cache.
    if(platform.mediaFfmpegCandidates().isNotEmpty){try{final exe=await findMediaFfmpeg(cancel:cancel);desktopDecoder=exe;triedDesktopDirect=true;final fallback=await Isolate.run(()=>tryDesktopDirect(exe,original,output.parent,cancel:cancel));cancel?.check();if(fallback!=null)return fallback;}catch(_){cancel?.check();/* native compatibility fallback */}}
  }
  if(kind=='video'&&platform.mediaNativeVideoTransport!='none'){
    final spool=File('${output.path}.frames'),audio=File('${output.path}.pcm.wav');
    try{
      final bool? hasAudio;
      if(platform.mediaNativeVideoTransport=='channel'){
        hasAudio=await const MethodChannel('avs.media.normalize').invokeMethod<bool>('video',{'input':original.path,'output':spool.path,'audio':audio.path});
      }else{final input=original.path,dest=spool.path,pcm=audio.path;hasAudio=await Isolate.run(()=>_appleNormalizeVideo(input,dest,pcm));}
      cancel?.check();if(hasAudio==null)throw StateError('ネイティブ映像変換失敗');
      final f=await spool.open();final Uint8List magic;try{magic=await f.read(8);}finally{await f.close();}
      final dest=ascii.decode(magic,allowInvalid:true)=='AVSJ242\u0000'?File('${output.parent.path}/playable.avv'):output;
      try{await runAudioJob({'op':'mux_mobile_video','source':spool.path,'audio':hasAudio?audio.path:null,'path':dest.path});cancel?.check();if(!await _playable(dest,'video'))throw StateError('ネイティブ互換動画の再生検査に失敗');return dest;}catch(_){if(await dest.exists())await dest.delete();rethrow;}
    }catch(_){cancel?.check();if(platform.mediaFfmpegCandidates().isEmpty)rethrow;/* macOS: preserve FFmpeg fallback for unsupported native formats */}
    finally{if(await spool.exists())await spool.delete();if(await audio.exists())await audio.delete();}
  }
  if(kind=='audio'&&platform.mediaNativeAudioTransport=='channel'){
    final ok=await const MethodChannel('avs.media.normalize').invokeMethod<bool>('audio',{'input':original.path,'output':output.path});cancel?.check();if(ok!=true)throw StateError('ネイティブ音声変換失敗');return output;
  }
  if(kind=='audio'&&platform.mediaNativeAudioTransport=='ffi'){
    final input=original.path,dest=output.path;
    try{await Isolate.run(()=>_appleNormalizeAudio(input,dest));cancel?.check();if(!await _playable(output,'audio'))throw StateError('ネイティブ音声の再生検査に失敗');return output;}catch(_){if(await output.exists())await output.delete();cancel?.check();if(platform.mediaFfmpegCandidates().isEmpty)rethrow;}
  }
  final executable=desktopDecoder??await findMediaFfmpeg(cancel:cancel);
  if(kind=='video'){if(!triedDesktopDirect){final direct=await Isolate.run(()=>tryDesktopDirect(executable,original,output.parent,cancel:cancel));cancel?.check();if(direct!=null)return direct;}final vfr=await Isolate.run(()=>tryDesktopVfr(executable,original,output.parent,cancel:cancel));cancel?.check();if(vfr!=null)return vfr;}
  cancel?.check();MediaProgressWriter456(cancel).report('compat');final p=await Process.start(executable,mediaNormalizeArgs(original.path,output.path,kind),runInShell:false);
  final watch=watchMediaProcess455(p,cancel);final diagnostic=<int>[];final err=p.stderr.forEach((part){final left=8192-diagnostic.length;if(left>0)diagnostic.addAll(part.take(left));});
  final out=p.stdout.drain<void>();
  try{final result=await waitMediaProcess455(p,out,err);final exit=result[0] as int;cancel?.check();if(exit!=0)throw StateError('動画・音声デコード失敗: ${utf8.decode(diagnostic,allowMalformed:true)}');if(!await output.exists()||await output.length()==0)throw StateError('変換素材の出力がありません');}
  finally{watch?.cancel();p.kill();}
  return output;
}
Future<bool> _playable(File file,String kind)async{try{final probe=await runAudioJob({'op':'inspect_playable_media','path':file.path});return probe['kind']==kind;}catch(_){return false;}}
Future<File> preparePlayableMedia(File original,Directory target,String kind,{MediaCancel455? cancel})async{
  cancel?.check();
  if(!['video','audio'].contains(kind))throw ArgumentError('media kind');
  final alreadyPlayable=await _playable(original,kind);cancel?.check();if(alreadyPlayable)return original;
  var output=File('${target.path}/playable.${kind=='video'?'avi':'wav'}');
  try{output=await _normalize(original,output,kind,cancel:cancel);cancel?.check();if(!await _playable(output,kind))throw StateError('変換した素材が共通Coreの再生検査に合格しませんでした（デコーダー・ファイル構造を確認してください）');cancel?.check();return output;}
  catch(_){if(await output.exists())await output.delete();rethrow;}
}

void _appleNormalizeAudio(String input,String output){
  final fn=platform.openNativeLibrary().lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Char>,Int32),int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Char>,int)>('avs_next_apple_audio_normalize');
  final a=input.toNativeUtf8(allocator:calloc),b=output.toNativeUtf8(allocator:calloc),e=calloc<Char>(4096);
  try{if(fn(a,b,e,4096)!=0)throw StateError(e.cast<Utf8>().toDartString());}finally{calloc.free(a);calloc.free(b);calloc.free(e);}
}

bool _appleNormalizeVideo(String input,String output,String audio){
  final fn=platform.openNativeLibrary().lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Char>,Int32),int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Char>,int)>('avs_next_apple_video_normalize');
  final a=input.toNativeUtf8(allocator:calloc),b=output.toNativeUtf8(allocator:calloc),c=audio.toNativeUtf8(allocator:calloc),e=calloc<Char>(4096);
  try{final result=fn(a,b,c,e,4096);if(result<0)throw StateError(e.cast<Utf8>().toDartString());return result==1;}finally{calloc.free(a);calloc.free(b);calloc.free(c);calloc.free(e);}
}

// Same native index reader used during playback/export. If unavailable (rotation,
// HDR, unsupported decoder), discard only the attempt's files and keep fallback.
Future<File?> _tryNativeDirect(File original,Directory target)async{
  final dir=await target.createTemp('native-index-');final dest=File('${target.path}/playable.avd');var success=false;
  try{
    final before=await original.stat();final input=original.absolute.path,spool='${dir.path}/index',audio='${dir.path}/audio.wav';
    final bool? has;
    if(platform.mediaNativeVideoTransport=='channel'){
      has=await const MethodChannel('avs.media.normalize').invokeMethod<bool>('directIndex',{'input':input,'output':spool,'audio':audio});
    }else{has=await Isolate.run(()=>_appleDirectIndex(input,spool,audio));}
    if(has==null)return null;
    await runAudioJob({'op':'mux_direct_video','source':spool,'audio':has?audio:null,'original':input,'path':dest.path});
    final after=await original.stat();if(after.size!=before.size||after.modified!=before.modified)return null;
    final checked=await runAudioJob({'op':'inspect_playable_media','path':dest.path});if(checked['kind']!='video')return null;
    success=true;return dest;
  }catch(_){return null;}finally{if(!success&&await dest.exists())await dest.delete();await dir.delete(recursive:true);}
}
bool _appleDirectIndex(String input,String spool,String audio){
 final fn=platform.openNativeLibrary().lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Char>,Int32),int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Char>,int)>('avs_next_apple_direct_index');
 final a=input.toNativeUtf8(allocator:calloc),b=spool.toNativeUtf8(allocator:calloc),c=audio.toNativeUtf8(allocator:calloc),e=calloc<Char>(4096);
 try{final r=fn(a,b,c,e,4096);if(r<0)throw StateError(e.cast<Utf8>().toDartString());return r==1;}finally{calloc.free(a);calloc.free(b);calloc.free(c);calloc.free(e);}
}
