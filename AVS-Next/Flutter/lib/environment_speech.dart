import 'avs_language822.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'environment_python.dart';
import 'inference_memory.dart';
import 'bundled_voice.dart';
export 'bundled_voice.dart' show bundledVoiceAvailable;
import 'environment_tasks.dart';
import 'environment_build_tools.dart';
import 'platform/native_library.dart' as platform;

const voicevoxEnvironment='voicevox',whisperEnvironment='whisper';
// The only supported targets are the same desktop ABIs as the Foundation
// installers. Mobile must use its own native engine, never desktop Python.
Future<bool> setupSpeechRuntime(BuildContext context,String kind)async{
  if(kind==voicevoxEnvironment&&bundledVoiceAvailable)return setupBundledVoice(context);
  final rid=platform.environmentLlamaRid;
  if(rid==null||(kind!=voicevoxEnvironment&&kind!=whisperEnvironment))return false;
  final voice=kind==voicevoxEnvironment;
  final label=voice?'VOICEVOX CORE':'whisper.cpp';
  final detail=voice?'CORE 0.16.4・ONNX Runtime 1.23.2・辞書・0.vvmをAVSのデータ領域に導入し、ずんだもん／四国めたんの短い合成音声を検査します。利用条件 https://voicevox.hiroshiba.jp/term/ を確認してください。対応するWindows/Linux GPUでは公式GPU版も追加取得し歌唱合成を検査します（Linux CUDAは約1.5GBの追加ダウンロード）。失敗時はCPU版を維持します。導入後に読み上げドックで利用できます。':'whisper.cpp v1.8.3を導入します。Windowsは固定ZIP、Linux・macOSはGit・CMake・C++コンパイラー（不足時に導入確認）によるCPUビルドです。モデルは設定のWhisper文字起こしモデルから導入できます。';
  try{return await environmentTasks.run<bool>(kind,(report)async{
    final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(context,'format.8a6ec57cca77cfb3',{'v1': (label).toString()})),content:SingleChildScrollView(child:SelectableText('$rid\n$detail')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
    if(approved!=true||!context.mounted)return null;
    final python=await resolveDesktopPython(context,report);if(python==null||!context.mounted)return null;
    final root=Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/$kind/$rid');await root.create(recursive:true);
    final lease=await File('${root.path}/install.lock').open(mode:FileMode.append);var locked=false;Directory? scripts;ExclusiveInferenceLease? memory;
    try{
      if(voice)memory=inferenceMemory.claimExclusive('VOICEVOX 導入・合成検査');
      await lease.lock(FileLock.exclusive);locked=true;
      final temp=await Directory.systemTemp.createTemp('avs-environment-');scripts=temp;
      for(final file in ['llama_install.py','runtime_install.py',if(voice)...['voice_worker.py','inference_budget.py']]){
        final source=await rootBundle.loadString('assets/environment/$file');await File('${temp.path}/$file').writeAsString(source,flush:true);
      }
      Map<String,String> tools={};
      if(!voice&&rid!='win-x64'&&!await Directory('${root.path}/v1.8.3').exists()){if(!context.mounted)return null;final verified=await resolveBuildTools(context,whisperBuildTools(rid),report);if(verified==null)return null;tools=verified;}
      report('$label 配布物・既存環境の検査');
      final task=await Process.start(python,['-I','-S','-B','-u','${temp.path}/runtime_install.py',root.path,rid,kind],runInShell:false,workingDirectory:root.path,environment:{for(final e in tools.entries) 'AVS_SETUP_${e.key.toUpperCase()}':e.value,if(tools.containsKey('cc'))'CC':tools['cc']!,if(tools.containsKey('c++'))'CXX':tools['c++']!});
      final err=<int>[],out=<int>[];
      final drains=Future.wait([task.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((line){final bytes=utf8.encode('$line\n');out.addAll(bytes);if(out.length>8192)out.removeRange(0,out.length-8192);if(line.startsWith('Download ')){report('取得中 ${line.substring(9)}');}else if(line.startsWith('Preparing ')){report('配布物検査 ${line.substring(10)}');}else if(line.startsWith('Building ')){report('CPUランタイム構築中');}else if(line.startsWith('Cloning ')){report('固定版ソース取得中');}else if(line.startsWith('Extracting ')){report('ハッシュ照合済み・展開中');}else if(line.startsWith('VOICEVOX synthesis')){report('短い合成音声の実行検査');}else if(line.startsWith('VOICEVOX GPU')){report(line);}}),task.stderr.forEach((bytes){err.addAll(bytes);if(err.length>8192)err.removeRange(0,err.length-8192);})]);
      try{final code=await task.exitCode.timeout(const Duration(minutes:60));await drains.timeout(const Duration(seconds:10));if(code!=0)throw StateError('$label 導入失敗 $code: ${utf8.decode(err,allowMalformed:true)}\n${utf8.decode(out,allowMalformed:true)}');if(voice){await File('${root.path}/python-path.json').writeAsString(jsonEncode(File(python).absolute.path),flush:true);}return true;}
      finally{task.kill();}
    }finally{try{if(scripts!=null&&await scripts.exists())await scripts.delete(recursive:true);if(locked)await lease.unlock();}finally{try{await lease.close();}finally{memory?.release();}}}
  })==true;}catch(_){return false;}
}
