import 'avs_language822.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'environment_tasks.dart';
import 'environment_python.dart';
import 'platform/native_library.dart' as platform;

/// Foundation StudioOfficialLlmR141ifix6 pinned release installer. Runtime
/// installation is not model inference. The bundled helper does not accept
/// URLs, hashes, scripts or commands from the project.
const llamaEnvironment='runtime.llama';
Future<bool> setupLlamaRuntime(BuildContext context)async{
  final rid=platform.environmentLlamaRid;if(rid==null)return false;
  try{return await environmentTasks.run<bool>(llamaEnvironment,(report)async{
    final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.0bbb670f61a550c2')),content:Text(avsFormat822(context,'format.537a59e62fc2321a',{'v1': (rid).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
    if(approved!=true||!context.mounted)return null;
    final python=await resolveDesktopPython(context,report);if(python==null||!context.mounted)return null;
    final source=await rootBundle.loadString('assets/environment/llama_install.py');
    final root=Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/llama/$rid');await root.create(recursive:true);
    final lease=await File('${root.path}/install.lock').open(mode:FileMode.append);var locked=false;
    try{
      await lease.lock(FileLock.exclusive);locked=true;report('固定配布物の取得・検査');
      final task=await Process.start(python,['-I','-S','-B','-c',source,root.path,rid],runInShell:false,workingDirectory:root.path);
      final err=<int>[];
      final drains=Future.wait([task.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((line){if(line.startsWith('Download ')){report('取得中 ${line.substring(9)}');}else if(line=='Extracting verified runtime'){report('ハッシュ照合済み・展開中');}else{report('ランタイム起動検査中');}}),task.stderr.forEach((bytes){err.addAll(bytes);if(err.length>8192)err.removeRange(0,err.length-8192);})]);
      try{final code=await task.exitCode.timeout(const Duration(minutes:45));await drains.timeout(const Duration(seconds:10));if(code!=0)throw StateError('llama.cpp 導入失敗 $code: ${utf8.decode(err,allowMalformed:true)}');return true;}
      finally{task.kill();}
    }finally{if(locked)await lease.unlock();await lease.close();}
  })==true;}catch(_){return false;}
}
