import 'avs_language822.dart';
import 'inference_memory.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';
import 'environment_build_tools.dart';
import 'environment_python.dart';
import 'environment_speech.dart';
import 'environment_tasks.dart';
import 'bundled_whisper.dart';
import 'whisper_language797.dart';
import 'gpu_device547.dart';
import 'graphics_inventory546.dart';
import 'platform/native_library.dart' as platform;
export 'bundled_whisper.dart' show bundledWhisperAvailable,bundledWhisperGpuAvailable,bundledWhisperGpuName;

const whisperModelEnvironment='whisper.model';
String? _whisperDeviceBackend547;
int _whisperDevice547=-1;
int _whisperIndex547(String backend)=>backend!='cpu'&&backend==_whisperDeviceBackend547?_whisperDevice547:-1;
bool get whisperAvailable=>platform.environmentLlamaRid!=null||bundledWhisperAvailable;
Future<Directory> _root()async{
  final rid=platform.environmentLlamaRid;if(rid==null)throw UnsupportedError('モバイルwhisper未接続');
  return Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/whisper/$rid');
}
Future<Directory> _models()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/models/whisper');
Future<bool> whisperModelPresent()async{
  if(bundledWhisperAvailable)return bundledWhisperModelPresent();
  try{final record=jsonDecode(await File('${(await _root()).path}/model-selection.json').readAsString());if(record is! Map||!_validName(record['name'])||!['cpu',...platform.desktopWhisperBackends531].contains(record['backend']??'cpu'))return false;final name=record['name'] as String;if(!name.startsWith('local:'))return true;final m=jsonDecode(name.substring(6)) as Map;final f=File(m['path'] as String);return await f.exists()&&await f.length()==m['size'];}catch(_){return false;}
}
Future<void> stageGpuIdentity553(Directory dir)async{
  final native=Directory('${dir.path}/gpu_identity553');await native.create(recursive:true);
  for(final name in ['AvsMetalWorker553.h','AvsMetalIdentity549.mm','AvsVulkanWorker553.h']){await File('${native.path}/$name').writeAsString(await rootBundle.loadString('assets/environment/gpu_identity553/$name'),flush:true);}
}
Future<void> stageWhisperAssets532(Directory dir)async{
  await stageGpuIdentity553(dir);
  for(final name in ['llama_install.py','runtime_install.py','aivis_install.py','whisper_job.py','whisper_desktop531.py']){
    await File('${dir.path}/$name').writeAsString(await rootBundle.loadString('assets/environment/$name'),flush:true);
  }
  final native=Directory('${dir.path}/whisper');await native.create();
  for(final name in ['CMakeLists.txt','worker.cpp','AvsWhisperJob272.cpp','AvsWhisperGpu530.cpp','AvsWhisperProof530.inc']){await File('${native.path}/$name').writeAsString(await rootBundle.loadString('assets/environment/whisper/$name'),flush:true);}
}
Future<void> stageLlamaProof538(Directory dir)async{
  await stageGpuIdentity553(dir);
  await File('${dir.path}/llama_desktop538.py').writeAsString(await rootBundle.loadString('assets/environment/llama_desktop538.py'),flush:true);
  final native=Directory('${dir.path}/llama_proof');await native.create();
  for(final name in ['CMakeLists.txt','worker.cpp','AvsAiE10.cpp','AvsLlamaUtf8800.h','AvsLlamaChat801.h']){await File('${native.path}/$name').writeAsString(await rootBundle.loadString('assets/environment/llama_proof/$name'),flush:true);}
}
class WhisperJob {
  WhisperJob({String language='auto'}):language=checkedWhisperLanguage797(language);
  final String language;
  File? _nativeCancel;Process? _process;Future<void>? _closing;bool _cancelled=false;
  Future<void> _closeInput(Process p)=>_closing??=p.stdin.close().then<void>((_) {},onError:(Object _,StackTrace __){});
  void cancel(){_cancelled=true;try{_nativeCancel?.writeAsStringSync("cancel",flush:true);}catch(_){/* cancelled result still discarded; native work may finish */}final p=_process;if(p!=null)unawaited(_closeInput(p));}
  void check(){if(_cancelled)throw StateError('文字起こしを中断しました');}
  Future<void> run(String python,Directory dir,Directory job,String name,String mode,void Function(String) report,{String backend='cpu',Map<String,String> tools=const {},int deviceIndex=-1,String? physical552})async{
    final size=name.startsWith('local:')?(jsonDecode(name.substring(6)) as Map)['size'] as int:const {'tiny':77691713,'base':147951465}[name];if(size==null||size<=0)throw StateError('Whisperモデル不正');
    if(backend!='cpu')return inferenceMemory.runExclusiveSetup('Whisper GPU (${backend.toUpperCase()})',()=>_run(python,dir,job,name,mode,report,backend,tools,deviceIndex,physical552),check:check);
    return inferenceMemory.runModel(InferenceWork.whisper,size,()=>_run(python,dir,job,name,mode,report,backend,tools,deviceIndex,physical552),check:check);
  }
  Future<void> _run(String python,Directory dir,Directory job,String name,String mode,void Function(String) report,String backend,Map<String,String> tools,int deviceIndex,String? physical552)async{
    await stageWhisperAssets532(dir);final root=await _root(),models=await _models();check();
    final p=await Process.start(python,['-I','-S','-B','-u','${dir.path}/whisper_job.py',root.path,platform.environmentLlamaRid!,models.path,name,job.path,mode,backend,physical552??'$deviceIndex',language],workingDirectory:job.path,runInShell:false,environment:{for(final e in tools.entries)'AVS_SETUP_${e.key.toUpperCase()}':e.value});
    _process=p;if(_cancelled)cancel();final err=<int>[];
    final drains=Future.wait([p.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((line){if(line.startsWith('Building ')||line.startsWith('Cloning '))report(line);else if(line.startsWith('Download '))report('モデル取得中 ${line.substring(9)}');else if(line.startsWith('Retry model download '))report('通信エラー・自動再試行 ${line.substring(21)}');else if(line.startsWith('Repair corrupt Whisper'))report('破損モデルを検出・検証済み交換データを準備中');}),p.stderr.forEach((b){err.addAll(b);if(err.length>8192)err.removeRange(0,err.length-8192);})]);
    try{final code=await p.exitCode.timeout(Duration(minutes:mode=='setup'?100:40));await drains.timeout(const Duration(seconds:10));check();if(code!=0)throw StateError('Whisper検査・実行失敗 $code: ${utf8.decode(err,allowMalformed:true)}');}
    finally{await _closeInput(p);try{await p.exitCode.timeout(const Duration(seconds:50));}on TimeoutException{p.kill();await p.exitCode.timeout(const Duration(seconds:5));}_process=null;_closing=null;}
  }
  Future<(String,Object?)> transcribe(Directory job)async{
    if(bundledWhisperAvailable){check();final cancel=File("${job.path}/cancel");_nativeCancel=cancel;try{final result=await transcribeBundledWhisper(job,cancel,language:language);check();return result;}finally{_nativeCancel=null;}}
    final root=await _root(),record=jsonDecode(await File('${root.path}/model-selection.json').readAsString());
    if(record is! Map||!_validName(record['name']))throw StateError('設定でWhisperモデルを導入してください');
    final path=record['python'],name=record['name'] as String;
    if(path is! String||File(path).absolute.path!=path||!await File(path).exists())throw StateError('設定でWhisperモデルを再検査してください');
    final backend=record['backend']??'cpu';if(backend is! String||!['cpu',...platform.desktopWhisperBackends531].contains(backend))throw StateError('保存済みWhisper GPU未対応');
    final physical=savedWhisperGpu553(record);
    await verifyDesktopPython(path);check();
    final scripts=await Directory.systemTemp.createTemp('avs-whisper-worker-');
    try{await run(path,scripts,job,name,'transcribe',(_){ },backend:backend,deviceIndex:physical==null?_whisperIndex547(backend):-1,physical552:physical);check();final file=File('${job.path}/transcript.json');if(await file.length()>8*1024*1024)throw const FormatException('Whisper出力上限');return (backend=='cpu'&&!name.startsWith('local:')?'whisper-$name':'whisper-${name.startsWith('local:')?(jsonDecode(name.substring(6)) as Map)['sha256']:name}-$backend',jsonDecode(await file.readAsString()));}
    finally{await scripts.delete(recursive:true);}
  }
}
bool _validName(Object? name)=>name is String&&(const ['tiny','base'].contains(name)||name.startsWith('local:'));
Future<bool> setupWhisperModel(BuildContext context,{bool automatic=false,String? requestedBackend,int? requestedDeviceIndex})async{
  if(bundledWhisperAvailable){if(requestedBackend!=null&&requestedBackend!='cpu'&&requestedBackend!=bundledWhisperGpuName)return false;return setupBundledWhisper(context,automatic:automatic,requestedGpu:requestedBackend==null?null:requestedBackend==bundledWhisperGpuName);}
  if(platform.environmentLlamaRid==null)return false;
  try{
    final root=await _root();await root.create(recursive:true);
    Map previousRecord={};try{final v=jsonDecode(await File('${root.path}/model-selection.json').readAsString());if(v is Map)previousRecord=v;}catch(_){}
    final backend=requestedBackend??previousRecord['backend']??'cpu';if(backend is! String||!['cpu',...platform.desktopWhisperBackends531].contains(backend))throw StateError('Whisper演算器未対応');
    final deviceIndex=requestedDeviceIndex??_whisperIndex547(backend);
    if(deviceIndex< -1||deviceIndex>63||(backend=='cpu'&&deviceIndex!=-1))throw StateError('Whisper GPU番号不正');
    final String? physical=backend=='cuda'||backend=='metal'?requestedDeviceIndex!=null?(backend=='cuda'&&deviceIndex>=0?'physical:$deviceIndex':backend=='metal'&&deviceIndex==0?'metal:select':null):previousRecord['backend']==backend?savedWhisperGpu553(previousRecord):null:null;
    if(backend=='cpu'&&!await Directory('${root.path}/v1.8.3').exists()){if(!context.mounted||!await setupSpeechRuntime(context,whisperEnvironment))return false;}
    if(!context.mounted)return false;
    final success=await environmentTasks.run<bool>(whisperModelEnvironment,(report)async{
      final previous=_validName(previousRecord['name'])?previousRecord['name'] as String:null;
      var name=automatic?(previous??'tiny'):await showDialog<String>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title:const Text('Whisperモデルの導入・検証'),content:const Text('固定多言語モデル（MIT）または手持ちのWhisper GGMLモデルを選択できます。手持ちモデルは元ファイルを参照します。tiny 約78 MB、base 約148 MB。公式固定コミットとSHA-256照合後、無音PCMでモデルの読み込み・推論実行を検査します。破損モデルは検証済みデータへ交換し、通信障害時は最大2回自動再試行します。実音声の精度検査ではありません。'),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton.tonal(onPressed:()=>Navigator.pop(c,'tiny'),child:const Text('tiny')),FilledButton(onPressed:()=>Navigator.pop(c,'base'),child:const Text('base')),TextButton(onPressed:()=>Navigator.pop(c,'local'),child:const Text('手持ちモデル'))]));
      if(name==null||!context.mounted)return null;
      if(name=='local'){final picked=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'Whisper GGML',extensions:['bin'])]);if(picked==null||!context.mounted)return null;final f=File(picked.path).absolute;final size=await f.length();if(size<=0)throw StateError('空のモデル');report('モデルSHA-256計算中');final sha=(await sha256.bind(f.openRead()).first).toString();name='local:${jsonEncode({'path':f.path,'size':size,'sha256':sha})}';}
      final selectedName=name;if(!context.mounted)return null;
      Map<String,String> tools={};
      if(backend!='cpu'){final rid=platform.environmentLlamaRid!;if(backend=='vulkan'&&rid.startsWith('linux-')){final cc=await resolveBuildTools(context,{'cc'},report);if(cc==null||!context.mounted||!await resolveDiffusionVulkan(context,cc['cc']!,report))return null;}if(!context.mounted)return null;final found=await resolveBuildTools(context,{'git','cmake',if(rid!='win-x64')...{'cc','c++'},if(backend=='vulkan')'glslc',if(backend=='cuda')'nvcc'},report);if(found==null)return null;tools=found;}
      if(!context.mounted)return null;
      final python=await resolveDesktopPython(context,report);if(python==null)return null;
      final temp=await Directory.systemTemp.createTemp('avs-whisper-setup-');
      final models=await _models();await models.create(recursive:true);
      final lease=await File('${models.path}/install.lock').open(mode:FileMode.append);var locked=false;
      try{await lease.lock(FileLock.exclusive);locked=true;final job=Directory('${temp.path}/job');await job.create();report('モデル・演算器の推論起動検査');final runner=WhisperJob();environmentTasks.setCancellation(whisperModelEnvironment,runner.cancel);try{await runner.run(python,temp,job,selectedName,'setup',report,backend:backend,tools:tools,deviceIndex:deviceIndex,physical552:physical);runner.check();}finally{environmentTasks.setCancellation(whisperModelEnvironment,null);}
        final record=File('${root.path}/model-selection.json'),pending=File('${root.path}/.model-selection-${DateTime.now().microsecondsSinceEpoch}.tmp');
        try{final metal=physical?.startsWith('metal:')==true;final id=physical==null?null:metal?await readMetalReceipt553(job):await readCudaPreference546(File('${job.path}/gpu-identity552.txt'));if(physical!=null&&(id==null||!validGpuPreference553(id)))throw StateError('GPU検査記録がありません');await pending.writeAsString(jsonEncode({'name':selectedName,'python':File(python).absolute.path,'backend':backend,if(id!=null&&!metal)'cuda_uuid552':id,if(id!=null&&metal)'metal_boot553':id.substring(6)}),flush:true);await pending.rename(record.path);}finally{if(await pending.exists())await pending.delete();}return true;
      }finally{if(locked)await lease.unlock();await lease.close();await temp.delete(recursive:true);}
    })==true;
    if(success){_whisperDeviceBackend547=backend;_whisperDevice547=deviceIndex;}
    return success;
  }catch(_){return false;}
}

Future<void> setupWhisperAccelerator(BuildContext context)async{
 if(!bundledWhisperAvailable){final backends=platform.desktopWhisperBackends531;if(backends.isEmpty)return;final backend=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title:const Text('Whisper演算器'),content:const Text('選択したGPU専用ランタイムを構築し、既存モデルで実推論検査後に設定します。CUDAは対応ToolkitとGPUドライバーが必要です。失敗時は以前の設定を保持します。'),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),for(final b in ['cpu',...backends])FilledButton.tonal(onPressed:()=>Navigator.pop(c,b),child:Text(b.toUpperCase()))]));if(backend!=null&&context.mounted){final index=backend=='cpu'?-1:await chooseGpuOrdinal547(context,backend,initial:_whisperIndex547(backend));if(index!=null&&context.mounted)await setupWhisperModel(context,automatic:true,requestedBackend:backend,requestedDeviceIndex:index);}return;}
 final gpu=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Whisper演算器'),content:const Text('既存モデルを再利用し、実推論検査が成功した場合のみ設定を変更します。GPU失敗時はCPUに自動変更しません。'),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton.tonal(onPressed:()=>Navigator.pop(c,false),child:const Text('CPU')),if(bundledWhisperGpuAvailable)FilledButton(onPressed:()=>Navigator.pop(c,true),child:Text(bundledWhisperGpuName.toUpperCase()))]));
 if(gpu!=null&&context.mounted)await setupBundledWhisper(context,automatic:true,requestedGpu:gpu);
}
