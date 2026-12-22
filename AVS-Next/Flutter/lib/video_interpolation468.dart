import 'dart:convert';
import 'dart:io';
import 'media_import.dart' show findMediaFfmpeg;
import 'media_cancel455.dart';

// Offline desktop reference backend; deliberately NOT called DD-FG or ZeroFG.
// It synthesizes pixels using FFmpeg motion estimation, not frame duplication.
const interpolationFps468=[30,60,120];
double? _positive468(Object? raw){final v=double.tryParse('$raw');return v!=null&&v.isFinite&&v>0?v:null;}
double? _rate468(Object? raw){final p='$raw'.split('/');if(p.length!=2)return null;final a=_positive468(p[0]),b=_positive468(p[1]);return a==null||b==null?null:a/b;}
Future<Map<String,dynamic>> _probe468(String exe,String path,MediaCancel455 cancel)async{
 final probe=exe.replaceFirst(RegExp(r'ffmpeg(\.exe)?$',caseSensitive:false),'ffprobe'+(exe.toLowerCase().endsWith('.exe')?'.exe':''));
 if(probe==exe)throw StateError('FFprobeの対応パスが不明です');
 final r=await mediaProbe455(probe,['-v','error','-protocol_whitelist','file','-show_entries','stream=codec_type,avg_frame_rate,r_frame_rate,width,height,duration:stream_disposition=attached_pic:format=duration','-of','json',path],cancel);
 if(r.exitCode!=0)throw StateError('動画解析に失敗しました');
 final raw=jsonDecode(r.stdout as String);if(raw is! Map<String,dynamic>||raw['streams'] is! List)throw const FormatException('動画情報不正');return raw;
}
Map _video468(Map info)=> (info['streams'] as List).whereType<Map>().firstWhere((s)=>s['codec_type']=='video'&&(s['disposition'] as Map?)?['attached_pic']!=1,orElse:()=>throw const FormatException('動画ストリームがありません'));
List<String> interpolationArgs468(String input,String output,int fps,double duration){
 if(!interpolationFps468.contains(fps)||!duration.isFinite||duration<=0)throw const FormatException('補間設定不正');
 final seconds=duration.toStringAsFixed(6);
 return ['-hide_banner','-loglevel','error','-nostdin','-xerror','-n','-protocol_whitelist','file','-i',input,'-map','0:V:0','-map','0:a:0?','-sn','-dn','-map_metadata','-1','-vf','tpad=stop_mode=clone:stop_duration=1,minterpolate=fps=$fps:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1:scd=fdiff,trim=duration=$seconds','-t',seconds,'-fps_mode','cfr','-c:v','libx264','-preset','fast','-crf','18','-pix_fmt','yuv420p','-c:a','pcm_s16le','-f','matroska',output];
}
Future<void> interpolateMedia468(File input,File output,int fps,MediaCancel455 cancel)async{
 if(!interpolationFps468.contains(fps)||await output.exists()||!await input.exists())throw const FormatException('補間入力・出力不正');
 final exe=await findMediaFfmpeg(cancel:cancel),before=await input.stat(),info=await _probe468(exe,input.path,cancel),video=_video468(info);
 final rate=_rate468(video['avg_frame_rate'])??_rate468(video['r_frame_rate']),duration=_positive468(video['duration'])??_positive468((info['format'] as Map?)?['duration']);
 if(rate==null||rate>=fps||duration==null||duration<2/rate)throw const FormatException('元のfpsより高い出力fpsと十分な長さが必要です');
 final width=video['width'],height=video['height'];if(width is! int||height is! int||width<32||height<32||width.isOdd||height.isOdd)throw const FormatException('偶数寸法・32px以上の動画が必要です');
 final p=await Process.start(exe,interpolationArgs468(input.path,output.path,fps,duration),runInShell:false);final watch=watchMediaProcess455(p,cancel);final diagnostic=<int>[];
 try{
  final result=await waitMediaProcess455(p,p.stdout.drain<void>(),p.stderr.forEach((b){if(diagnostic.length<8192)diagnostic.addAll(b.take(8192-diagnostic.length));}));cancel.check();
  if(result[0]!=0)throw StateError('中間フレーム生成失敗: ${utf8.decode(diagnostic,allowMalformed:true)}');
  final after=await input.stat();if(after.size!=before.size||after.modified!=before.modified)throw StateError('元素材が変更されました');
  final resultInfo=await _probe468(exe,output.path,cancel),v=_video468(resultInfo),outRate=_rate468(v['avg_frame_rate'])??_rate468(v['r_frame_rate']),outDuration=_positive468(v['duration'])??_positive468((resultInfo['format'] as Map?)?['duration']);
  if(outRate==null||(outRate-fps).abs()>.01||v['width']!=width||v['height']!=height||outDuration==null||(outDuration-duration).abs()>2/fps+.05)throw StateError('補間結果のfps・寸法・長さ検査不一致');
  if((info['streams'] as List).whereType<Map>().any((s)=>s['codec_type']=='audio')&&!(resultInfo['streams'] as List).whereType<Map>().any((s)=>s['codec_type']=='audio'))throw StateError('音声が失われました');
  cancel.check();
 }finally{watch?.cancel();p.kill();}
}
