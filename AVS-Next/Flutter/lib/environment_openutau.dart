import 'avs_language822.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'environment_python.dart';
import 'environment_tasks.dart';
import 'environment_build_tools.dart';
import 'platform/native_library.dart' as platform;
const openutauEnvironment='openutau',tetoEnvironment='openutau.teto';
const _files=['openutau_install.py','OpenUtauR128/AvsCoreRenderR128.cs','OpenUtauR128a/AvsHeadlessR128a.cs','OpenUtauR128a/AvsOpenUtauHost.csproj','OpenUtauR128a/Program.cs','OpenUtauR128a/prepare.py','OpenUtauR129e/manage.py','OpenUtauR130d/gui_bridge.py','OpenUtauR141c2/voicebanks.py','MidiR129a/openutau.py','MidiR129a/expression.py','MidiR128/worker.py','MidiR121/worker.py'];
Future<bool> setupOpenUtau(BuildContext context,{bool teto=false,Map<String,String>? custom593})async{
  final rid=platform.environmentLlamaRid;if(rid==null)return false;
  try{return await environmentTasks.run<bool>(teto?tetoEnvironment:openutauEnvironment,(report)async{
    final yes=await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title:Text(custom593!=null?'UTAU音源の追加':teto?'重音テト UTAU歌唱音源導入':'OpenUtau ホスト導入'),content:Text(custom593!=null?'指定されたClassic UTAU音源のZIPを検査し、OpenUtauで歌手一覧を取得します。音源の利用条件を確認済みの場合のみ続行してください。':teto?'公式UTAU音源を取得し、専用OpenUtauホストで歌手一覧を確認します。公式利用条件 https://kasaneteto.jp/guideline/voice.html を確認してください。Python 3.11以上、ホスト未導入ならGit・.NET 10 SDKが必要です。話し声風・実歌唱検証は含みません。':'旧版の固定OpenUtau 0.1.565からAVS専用ホストを構築します。Git・.NET 10 SDK（不足時に導入確認）とネット接続が必要です。NuGet依存関係を取得します。歌手音源と合成はまだ含みません。'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('承認して導入'))]));
    if(yes!=true||!context.mounted)return null;
    final python=await resolveDesktopPython(context,report);if(python==null||!context.mounted)return null;
    final root=Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/openutau/$rid');await root.create(recursive:true);
    final lease=await File('${root.path}/install.lock').open(mode:FileMode.append);var locked=false;Directory? temp;
    try{await lease.lock(FileLock.exclusive);locked=true;final dir=await Directory.systemTemp.createTemp('avs-openutau-');temp=dir;
      for(final name in _files){final f=File('${dir.path}/$name');await f.parent.create(recursive:true);final data=await rootBundle.load('assets/daw_runtime/$name');await f.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),flush:true);}
      Map<String,String> tools={};
      if(!await File('${root.path}/receipt.json').exists()){if(!context.mounted)return null;final verified=await resolveBuildTools(context,{'git','dotnet'},report);if(verified==null)return null;tools=verified;}
      if(custom593!=null)await File('${dir.path}/custom593.json').writeAsString(jsonEncode(custom593),flush:true);
      report('OpenUtau 固定版・既存環境を検査');
      final proc=await Process.start(python,['-I','-B','-u','${dir.path}/openutau_install.py',root.path,rid,if(teto)'teto',if(custom593!=null)...['custom593','${dir.path}/custom593.json']],workingDirectory:dir.path,runInShell:false,environment:{if(tools.containsKey('git'))'AVS_SETUP_GIT':tools['git']!,if(tools.containsKey('dotnet'))'AVS_SETUP_DOTNET':tools['dotnet']!});
      final tail=<int>[];final drains=Future.wait([proc.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((line){if(line.startsWith('Building '))report('OpenUtau 専用ホストを構築中');else if(line.startsWith('Preparing '))report('重音テト公式音源を取得・検証中');}),proc.stderr.forEach((b){tail.addAll(b);if(tail.length>8192)tail.removeRange(0,tail.length-8192);})]);
      try{final code=await proc.exitCode.timeout(const Duration(minutes:60));await drains.timeout(const Duration(seconds:10));if(code!=0)throw StateError('OpenUtau 導入失敗 $code: ${utf8.decode(tail,allowMalformed:true)}\n詳細: ${root.path}/publish.log');return true;}
      finally{proc.kill();}
    }finally{if(temp!=null&&await temp.exists())await temp.delete(recursive:true);if(locked)await lease.unlock();await lease.close();}
  })==true;}catch(_){return false;}
}

// Keep the source model digest stable, and switch only the runtime bundle.
// A failed refresh is retried on the next app launch, not every keystroke.
typedef OpenUtauUpgrade596=({String path,String sha});
final _hostAttempts596=<String,Future<OpenUtauUpgrade596?>>{};
Future<OpenUtauUpgrade596?> upgradeOpenUtau596(String python,String sourceDigest,void Function(String) notice){
 final rid=platform.environmentLlamaRid;
 if(rid==null||!RegExp(r'^[0-9a-f]{64}$').hasMatch(sourceDigest))return Future.value(null);
 return _hostAttempts596.putIfAbsent('$rid:$sourceDigest',()=>_refreshHost596(python,rid,sourceDigest,notice));
}
Future<OpenUtauUpgrade596?> _refreshHost596(String python,String rid,String digest,void Function(String) notice)async{
 Directory? temp;RandomAccessFile? lease;var locked=false;
 try{
  final root=Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/openutau/$rid');
  final original=Directory('${root.path}/openutau-voices/$digest/bundle');
  // Already-new bundles are verified by the ordinary admission path.
  if(await File('${original.path}/host/avs-batch595.txt').exists())return null;
  notice('OpenUtau 高速ホストを確認・更新中（初回のみ）');
  lease=await File('${root.path}/install.lock').open(mode:FileMode.append);
  await lease.lock(FileLock.exclusive);locked=true;
  temp=await Directory.systemTemp.createTemp('avs-ou596-');
  for(final name in _files){final f=File('${temp.path}/$name');await f.parent.create(recursive:true);final data=await rootBundle.load('assets/daw_runtime/$name');await f.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),flush:true);}
  final tools=await discoverInstalledBuildTools596({'git','dotnet'});
  final proc=await Process.start(python,['-I','-B','-u','${temp.path}/openutau_install.py',root.path,rid,'upgrade596',digest],workingDirectory:temp.path,runInShell:false,environment:{if(tools['git']!=null)'AVS_SETUP_GIT':tools['git']!,if(tools['dotnet']!=null)'AVS_SETUP_DOTNET':tools['dotnet']!});
  final stdout=<String>[],stderr=<int>[];
  final drains=Future.wait([proc.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((line){if(line.startsWith('Building '))notice('OpenUtau 高速ホストを構築中（既存音源は維持）');if(stdout.length==16)stdout.removeAt(0);stdout.add(line);}),proc.stderr.forEach((b){stderr.addAll(b);if(stderr.length>8192)stderr.removeRange(0,stderr.length-8192);})]);
  try{
   final code=await proc.exitCode.timeout(const Duration(minutes:60));await drains.timeout(const Duration(seconds:10));
   if(code!=0)throw StateError('高速ホスト更新 $code: ${utf8.decode(stderr,allowMalformed:true)}');
   final row=jsonDecode(stdout.last);final sha=row['sha'],path=row['path'];
   if(row['source']!=digest||sha is! String||!RegExp(r'^[0-9a-f]{64}$').hasMatch(sha)||path is! String)throw const FormatException('OpenUtau 更新記録不正');
   notice('OpenUtau 高速ホストの音源一覧検査完了');return(path:path,sha:sha);
  }finally{proc.kill();}
 }catch(e){
  try{final root=await platform.applicationDataRoot();final f=File('${root.path}/daw/diagnostics/openutau-upgrade596-last.txt');await f.parent.create(recursive:true);await f.writeAsString('$e');}catch(_){/* advisory only */}
  notice('高速ホスト更新未完了・従来ホストで続行');return null;
 }finally{
  if(temp!=null){try{await temp.delete(recursive:true);}catch(_){}}
  if(lease!=null){try{if(locked)await lease.unlock();}catch(_){}try{await lease.close();}catch(_){}}
 }
}
