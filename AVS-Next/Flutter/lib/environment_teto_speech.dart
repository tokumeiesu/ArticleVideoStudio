import 'avs_language822.dart';
import 'openutau_admission.dart';
import 'mobile_teto_speech314.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'environment_openutau.dart';
import 'environment_speech.dart';
import 'environment_voice_execution.dart';
import 'environment_python.dart';
import 'inference_memory.dart';
import 'environment_tasks.dart';
import 'platform/native_library.dart' as platform;
const tetoSpeechEnvironment='teto.speech';
Future<Directory> tetoRuntimeRoot()async{
  final rid=platform.environmentLlamaRid;if(rid==null)throw UnsupportedError('モバイル重音テト未接続');
  return Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/openutau/$rid');
}
Future<bool> tetoSpeechInstallPresent()async{
  if(platform.environmentLlamaRid==null)return mobileTetoSpeechPresent();
  try{
    if(!await voicevoxInstallPresent())return false;
    final root=await tetoRuntimeRoot(),rid=platform.environmentLlamaRid!;
    final bank=await officialTetoBundle948(root,rid);
    final file=File('${root.path}/teto-speech-receipt.json');
    if(bank==null||await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||
       await file.length()>65536)return false;
    final value=jsonDecode(await file.readAsString());
    return value is Map&&value['schema']==1&&value['bundleManifestSha256']==bank.sha;
  }catch(_){return false;}
}
Future<void> stageTetoWorker(Directory temp)async{
        for(final entry in <String,String>{
          for(final f in ['teto_probe.py','PythonVoiceR117/teto_speech.py','MidiR129a/openutau.py','MidiR129a/expression.py','MidiR128/worker.py','MidiR121/worker.py']) f:'assets/daw_runtime/$f',
          'PythonVoiceR117/worker.py':'assets/environment/voice_worker.py',
          for(final f in ['llama_install.py','runtime_install.py','voice_run.py','voice_pack433.py','aivis_install.py','inference_budget.py']) 'environment/$f':'assets/environment/$f',
        }.entries){final f=File('${temp.path}/${entry.key}');await f.parent.create(recursive:true);await f.writeAsString(await rootBundle.loadString(entry.value),flush:true);}
}


// Prepare/Test341: chain the existing setup operations without nesting the
// global gate. Only the actual speech-like PCM probe earns this separate status.
Future<bool> setupTetoSpeech(BuildContext context)async{
  final rid=platform.environmentLlamaRid;if(rid==null)return setupMobileTetoSpeech(context);
  try{
    final ou=await tetoRuntimeRoot();
    if(!await voicevoxInstallPresent()){if(!context.mounted||!await setupSpeechRuntime(context,voicevoxEnvironment))return false;}
    if(await officialTetoBundle948(ou,rid)==null){if(!context.mounted||!await setupOpenUtau(context,teto:true))return false;}
    if(!context.mounted)return false;
    return await environmentTasks.run<bool>(tetoSpeechEnvironment,(report)async{
      final yes=await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title:const Text('重音テト 話し声風合成の検査'),content:const Text('VOICEVOXによる日本語韻律解析と、公式UTAU重音テト音源・OpenUtauを組み合わせて、短い話し声風WAVを実際に生成します。公式の話し声モデルではありません。音源の利用条件を確認してください。検査成功後、読み上げ・会話制作から利用できます。'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('承認して検査'))]));
      if(yes!=true||!context.mounted)return null;
      final voice=await voicevoxRuntimeRoot();final path=jsonDecode(await File('${voice.path}/python-path.json').readAsString());
      if(path is! String||path.isEmpty||File(path).absolute.path!=path||!await File(path).exists())throw StateError('VOICEVOX用Pythonを設定で再検査してください');
      await verifyDesktopPython(path);
      final memory=inferenceMemory.claimExclusive('重音テト 導入・合成検査');
      Directory? temp;
      try{
        final dir=await Directory.systemTemp.createTemp('avs-teto-probe-');temp=dir;
        await stageTetoWorker(dir);
        final job=Directory('${dir.path}/job');await job.create();report('旧版の韻律解析とOpenUtauで短い合成音声を検査中');
        final proc=await Process.start(path,['-I','-S','-B','-u','${dir.path}/teto_probe.py',voice.path,ou.path,rid,job.path],workingDirectory:dir.path,runInShell:false);
        Future<void>? closing;bool cancelled=false;
        Future<void> stop()=>closing??=proc.stdin.close().then<void>((_) {},onError:(Object _,StackTrace __){});
        environmentTasks.setCancellation(tetoSpeechEnvironment,(){cancelled=true;unawaited(stop());});
        final tail=<int>[];final drains=Future.wait([proc.stdout.drain<void>(),proc.stderr.forEach((b){tail.addAll(b);if(tail.length>8192)tail.removeRange(0,tail.length-8192);})]);
        try{final code=await proc.exitCode.timeout(const Duration(minutes:32));await drains.timeout(const Duration(seconds:10));if(cancelled)return null;if(code!=0)throw StateError('重音テト話し声風検査失敗 $code: ${utf8.decode(tail,allowMalformed:true)}');return true;}
        finally{try{try{await stop().timeout(const Duration(seconds:5));}catch(_){}try{await proc.exitCode.timeout(const Duration(seconds:25));}on TimeoutException{proc.kill();await proc.exitCode.timeout(const Duration(seconds:5));}}finally{environmentTasks.setCancellation(tetoSpeechEnvironment,null);}}
      }finally{try{if(temp!=null)await temp.delete(recursive:true);}finally{memory.release();}}
    })==true;
  }catch(_){return false;}
}
