import 'avs_language822.dart';
import 'speech_install_readiness949.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'environment_python.dart';
import 'inference_memory.dart';
import 'environment_build_tools.dart';
import 'environment_tasks.dart';
import 'platform/native_library.dart' as platform;
const aivisEnvironment='aivis';
bool _aivisClaimed=false;
void claimAivis(){if(_aivisClaimed)throw StateError('AivisSpeechは別の操作で使用中です');_aivisClaimed=true;}
void releaseAivis(){_aivisClaimed=false;}
Future<Directory> aivisRuntimeRoot()async{
  final rid=platform.environmentLlamaRid;if(rid==null)throw UnsupportedError('このOSの内蔵AivisSpeechは未接続');
  return Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/aivis/$rid');
}
Future<bool> aivisInstallPresent()async{
  try{final rid=platform.environmentLlamaRid;return rid!=null&&await desktopAivisFiles949(await aivisRuntimeRoot(),rid);}catch(_){return false;}
}
// Port of Foundation StudioSpeechProvidersR141ifix14a. An AVS-owned
// loopback process is used for the install probe, never an external endpoint.
Future<bool> setupAivisRuntime(BuildContext context)async{
  final rid=platform.environmentLlamaRid;if(rid==null)return false;
  try{return await environmentTasks.run<bool>(aivisEnvironment,(report)async{
    final yes=await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title:const Text('AivisSpeech の導入・検査'),content:const SingleChildScrollView(child:SelectableText('公式固定版 AivisSpeech Engine 1.2.0 の全分割配布物を取得・照合して、AVS管理のデータ領域へ導入します。初期音源を取得する場合があります。利用条件 https://aivis-project.com/terms/ と音源の利用条件を確認してください。導入時と読み上げ制作時にのみAVS管理下でエンジンを起動します。導入時は短い合成を検査します。導入後に読み上げ・会話制作で利用できます。')),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('承認して導入'))]));
    if(yes!=true||!context.mounted)return null;
    final python=await resolveDesktopPython(context,report);if(python==null||!context.mounted)return null;
    claimAivis();ExclusiveInferenceLease? memory;RandomAccessFile? lease;var locked=false;Directory? temp;
    try{memory=inferenceMemory.claimExclusive('AivisSpeech 導入・合成検査');final root=await aivisRuntimeRoot();await root.create(recursive:true);
      lease=await File('${root.path}/install.lock').open(mode:FileMode.append);
      await lease.lock(FileLock.exclusive);locked=true;
      var extractor='';
      if(!await Directory('${root.path}/1.2.0').exists()){if(!context.mounted)return null;final tools=await resolveBuildTools(context,{'bsdtar'},report);if(tools==null)return null;extractor=tools['bsdtar']!;}
      final dir=await Directory.systemTemp.createTemp('avs-aivis-install-');temp=dir;
      for(final name in ['llama_install.py','runtime_install.py','aivis_install.py','inference_budget.py']){await File('${dir.path}/$name').writeAsString(await rootBundle.loadString('assets/environment/$name'),flush:true);}
      report('AivisSpeech 公式配布物・既存環境を検査');
      final proc=await Process.start(python,['-I','-S','-B','-u','${dir.path}/aivis_install.py',root.path,rid,extractor],workingDirectory:dir.path,runInShell:false);
      final tail=<int>[];
      final drains=Future.wait([proc.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((line){if(line.startsWith('Download '))report('取得中 ${line.substring(9)}');else if(line.startsWith('Preparing '))report('分割配布物 ${line.substring(10)}');else if(line.startsWith('Extracting '))report('全巻照合済み・展開中');else if(line.startsWith('AivisSpeech managed startup'))report('初期音源・短い合成音声の検査');}),proc.stderr.forEach((b){tail.addAll(b);if(tail.length>8192)tail.removeRange(0,tail.length-8192);})]);
      try{final code=await proc.exitCode.timeout(const Duration(hours:3));await drains.timeout(const Duration(seconds:10));if(code!=0)throw StateError('AivisSpeech 導入失敗 $code: ${utf8.decode(tail,allowMalformed:true)}');final record=File('${root.path}/python-path.json');final staged=File('${record.path}.new');
        await staged.writeAsString(jsonEncode(File(python).absolute.path),flush:true);await staged.rename(record.path);return true;}
      finally{proc.kill();try{await proc.exitCode.timeout(const Duration(seconds:5));}catch(_){}}
    }finally{try{if(temp!=null&&await temp.exists())await temp.delete(recursive:true);}finally{try{if(locked)await lease!.unlock();}finally{try{await lease?.close();}finally{releaseAivis();memory?.release();}}}}
  })==true;}catch(_){return false;}
}
