import 'avs_language822.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'environment_tasks.dart';
import 'media_import.dart' show findMediaFfmpeg;
import 'platform/native_library.dart' as platform;

// Legacy RuntimeInstallV12514 + StudioSetupRecovery445, OS commands only
// supplied by the selected adapter. No shell, no automatic privilege grant.
Future<String> _execute(String exe,List<String> args,{Duration timeout=const Duration(seconds:30)}) async {
  final p=await Process.start(exe,args,runInShell:false);final tail=<int>[],stdout=<int>[];
  final drains=Future.wait([p.stdout.forEach((chunk){if(stdout.length<65536)stdout.addAll(chunk.take(65536-stdout.length));}),p.stderr.forEach((chunk){tail.addAll(chunk);if(tail.length>8192)tail.removeRange(0,tail.length-8192);})]);
  try{final code=await p.exitCode.timeout(timeout);await drains.timeout(const Duration(seconds:5));if(code!=0)throw StateError('終了コード $code: ${String.fromCharCodes(tail)}');return String.fromCharCodes(stdout);}
  finally{p.kill();}
}
Future<String> verifyMediaTools()async{
  final ffmpeg=await findMediaFfmpeg();final probe=ffmpeg.replaceFirst(RegExp(r'ffmpeg(\.exe)?$',caseSensitive:false),'ffprobe'+(ffmpeg.toLowerCase().endsWith('.exe')?'.exe':''));
  if(probe==ffmpeg)throw StateError('FFprobeの対応パスを確認できません');
  final temp=await Directory.systemTemp.createTemp('avs-media-probe-');
  try{final sample='${temp.path}/test.wav';await _execute(ffmpeg,['-nostdin','-hide_banner','-loglevel','error','-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-t','0.1','-c:a','pcm_s16le',sample]);
    final info=await _execute(probe,['-v','error','-show_streams',sample]);if(!info.contains('sample_rate=48000')||!info.contains('channels=2')||!info.contains('codec_name=pcm_s16le')||await File(sample).length()<100)throw StateError('PCM出力検査失敗');return ffmpeg;
  }finally{await temp.delete(recursive:true);}
}
Future<bool> setupMediaTools(BuildContext context)async{
  try{final result=await environmentTasks.run<String>(mediaEnvironment,(report)async{
    if(platform.mediaFfmpegCandidates().isEmpty)throw UnsupportedError('このOSは標準メディアアダプターを使用します');
    try{return await verifyMediaTools();}catch(_){/* approved setup below */}
    final plan=platform.environmentMediaInstallCommand();if(plan==null)throw UnsupportedError('利用できるOSパッケージ管理ツールがありません');if(!context.mounted)return null;
    final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.f7aee82046400ddd')),content:SingleChildScrollView(child:Text(avsFormat822(context,'format.e1e2846ee6371060',{'v1': (plan.join(' ')).toString()}))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
    if(approved!=true)return null;report('OSパッケージ管理で導入中');await _execute(plan.first,plan.sublist(1),timeout:const Duration(minutes:20));report('FFmpeg・FFprobe実行検査');return await verifyMediaTools();
  });return result!=null;}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.766ca224d1d3c34d',{'v1': (e).toString()}))));return false;}
}
