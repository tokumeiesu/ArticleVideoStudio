import 'avs_language822.dart';
import 'package:file_selector/file_selector.dart';
import 'local_gguf322.dart';
import 'inference_memory.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'environment_llama.dart';
import 'environment_whisper.dart' show stageLlamaProof538;
import 'environment_build_tools.dart';
import 'bundled_llama.dart';
import 'environment_python.dart';
import 'environment_tasks.dart';
import 'gpu_device547.dart';
import 'graphics_inventory546.dart';
import 'platform/native_library.dart' as platform;
export 'bundled_llama.dart' show bundledLlamaAvailable,bundledLlamaGpu529Available,bundledLlamaGpu529Name;

const llamaModelEnvironment='llama.model',llamaAcceleratorEnvironment='llama.accelerator';
bool get llamaLinuxGpu535=>const ['linux-x64','linux-arm64'].contains(platform.environmentLlamaRid);
bool get llamaAcceleratorAvailable=>platform.environmentLlamaRid=='win-x64'||llamaLinuxGpu535||platform.environmentLlamaRid=='osx-arm64'||bundledLlamaAvailable;
bool get llamaDesktopAvailable=>platform.environmentLlamaRid!=null;
bool get llamaAvailable=>llamaDesktopAvailable||bundledLlamaAvailable;
String? _llamaProofBackend547;
int _llamaProofDevice547=-1;
Future<File> _llamaCudaPreference552()async=>File('${(await _root()).path}/normal-cuda552.txt');
int get llamaOutputLimit=>bundledLlamaAvailable?bundledLlamaOutputLimit:4096;
Future<Directory> _root()async{
  final rid=platform.environmentLlamaRid;if(rid==null)throw UnsupportedError('モバイルLLM未接続');
  return Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/llama/$rid');
}
Future<Directory> _models()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/models/llama');
Future<String?> llamaModelName()async{
  if(bundledLlamaAvailable)return bundledLlamaModelName();
  if(!llamaDesktopAvailable)return null;
  try{final root=await _root();final f=File('${root.path}/llm-model.json');if(!await File('${root.path}/llm-python.json').exists()||!await f.exists()||await f.length()>16384)return null;final m=jsonDecode(await f.readAsString());return m is Map&&m['file'] is String?m['file'] as String:null;}catch(_){return null;}
}
Future<bool> llamaModelPresent()async=>await llamaModelName()!=null;
const visionModelEnvironment457='llama.vision457';
bool get visionDesktopAvailable457=>llamaDesktopAvailable&&!bundledLlamaAvailable;
bool get visionMetalAvailable461=>visionDesktopAvailable457&&platform.environmentLlamaRid=='osx-arm64';
// Session preference shared by material analysis and the editing agent.
// CPU remains the default until the user opts into the experimental route.
final visionMetal461=ValueNotifier<bool>(false);
Future<Map<String,dynamic>> _visionPair457()async{
 final root=await _root(),f=File('${root.path}/vision-selection457.json');
 if(await FileSystemEntity.type(f.path,followLinks:false)!=FileSystemEntityType.file||await f.length()>32768)throw StateError('画像対応GGUFとmmprojを登録してください');
 final raw=jsonDecode(await f.readAsString());
 if(raw is! Map||raw.length!=2)throw const FormatException('視覚モデル登録情報不正');
 for(final key in ['model','projector']){final v=raw[key];if(v is! Map||v.length!=4||v['source']!='local'||v['file'] is! String||!(v['file'] as String).toLowerCase().endsWith('.gguf')||v['size'] is! int||v['size']<24||v['sha'] is! String||!RegExp(r'^[0-9a-f]{64}$').hasMatch(v['sha'] as String))throw const FormatException('視覚モデル記録不正');}
 if(raw['model']['sha']==raw['projector']['sha'])throw const FormatException('モデルとmmprojは別のファイルを指定してください');
 return Map<String,dynamic>.from(raw);
}
Future<String?> visionPairName457()async{
 if(!visionDesktopAvailable457)return null;
 try{final pair=await _visionPair457(),models=await _models();for(final v in pair.values){final f=File('${models.path}/${v['sha']}.gguf');if(await FileSystemEntity.type(f.path,followLinks:false)!=FileSystemEntityType.file||await f.length()!=v['size'])return null;}return '${pair['model']['file']} / ${pair['projector']['file']}';}catch(_){return null;}
}
Future<bool> importVisionPair457(BuildContext context)async{
 if(!visionDesktopAvailable457)return false;
 final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.cdb28a95bfef5dbc')),content: Text(avsMessage822(context,'gui.2eb404df3b147320')),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.4aecbe36070e34de')))]));
 if(ok!=true||!context.mounted)return false;
 const types=[XTypeGroup(label:'GGUF',extensions:['gguf'],uniformTypeIdentifiers:['public.data'])];
 final model=await openFile(acceptedTypeGroups:types);if(model==null||!context.mounted)return false;
 final projector=await openFile(acceptedTypeGroups:types);if(projector==null||!context.mounted)return false;
 if(!await setupLlamaRuntime(context)||!context.mounted)return false;
 try{return await environmentTasks.run<bool>(visionModelEnvironment457,(report)async{
  final python=await resolveDesktopPython(context,report);if(python==null)return null;
  final root=await _root(),models=await _models();await root.create(recursive:true);await models.create(recursive:true);
  final runner=LlamaJob();environmentTasks.setCancellation(visionModelEnvironment457,runner.cancel);
  final modelLease=await File('${models.path}/install.lock').open(mode:FileMode.append);var locked=false;
  try{await modelLease.lock(FileLock.exclusive);locked=true;runner.check();
   final m=await stageLocalGguf(model,models,report,runner.check),p=await stageLocalGguf(projector,models,report,runner.check);
   if(m['sha']==p['sha'])throw const FormatException('同じGGUFは使用できません');
   final lease=await File('${root.path}/install.lock').open(mode:FileMode.append);var rootLocked=false;
   try{await lease.lock(FileLock.exclusive);rootLocked=true;runner.check();
    final stamp=DateTime.now().microsecondsSinceEpoch;
    final py=File('${root.path}/.vision-python-$stamp.tmp'),selection=File('${root.path}/.vision-pair-$stamp.tmp');
    try{await py.writeAsString(jsonEncode({'python':File(python).absolute.path}),flush:true);await selection.writeAsString(jsonEncode({'model':m,'projector':p}),flush:true);runner.check();await py.rename('${root.path}/vision-python457.json');await selection.rename('${root.path}/vision-selection457.json');}finally{if(await py.exists())await py.delete();if(await selection.exists())await selection.delete();}
    return true;
   }finally{if(rootLocked)await lease.unlock();await lease.close();}
  }finally{environmentTasks.setCancellation(visionModelEnvironment457,null);if(locked)await modelLease.unlock();await modelLease.close();}
 },readyMessage:'ファイル登録済み（画像推論未検査）')==true;}catch(_){return false;}
}
class LlamaJob {
  Map<String,String> proofTools538=const {};
  int proofDevice547=-1;
  String? proofPhysical552;
  final _mobile=MobileLlamaCancel();
  Process? _process;Future<void>? _closing;bool _cancelled=false;
  Future<void> _closeInput(Process p)=>_closing??=p.stdin.close().then<void>((_) {},onError:(Object _,StackTrace __){});
  void cancel(){_cancelled=true;_mobile.stop();final p=_process;if(p!=null)unawaited(_closeInput(p));}
  void check(){if(_cancelled)throw StateError('LLM処理を中断しました');}
  Future<void> run(String python,Directory dir,String mode,void Function(String) report)async{
    if(mode.startsWith('generate-proof547-'))return inferenceMemory.runExclusiveSetup('LLM GPUモデル演算完了検査',()=>_run(python,dir,mode,report),check:check);
    if(mode=='accelerator'||mode.startsWith('accelerator-'))return inferenceMemory.runExclusiveSetup('LLM GPU環境検査',()=>_run(python,dir,mode,report),check:check);
    if(mode=='setup'||mode=='import-local')return inferenceMemory.runExclusiveSetup('LLM',()=>_run(python,dir,mode,report),check:check);
    final size=await inferenceSelectionBytes(File('${(await _root()).path}/llm-model.json'),null);
    if(llamaLinuxGpu535)return inferenceMemory.runExclusiveSetup('Linux LLM（選択済み演算器）',()=>_run(python,dir,mode,report),check:check);
    if(platform.environmentLlamaRid=='win-x64'){
      final root=await _root();
      final cuda=await File('${root.path}/accelerators/cuda/83fd7dffdd782cb88fc5e456bede9e65a45ecee97ff2eb19cb4d056c0d57ee7d/.avs-receipt.json').exists();
      final vulkan=await File('${root.path}/accelerators/vulkan/71d65694e199afb2b2f7e3422c2f11726dd06c366e00bd99a0c91a462ca6486e/.avs-receipt.json').exists();
      return inferenceMemory.runWindowsLlama(size,(route)async{
        await File('${dir.path}/admission.json').writeAsString(jsonEncode({'size':size,'route':route}),flush:true);
        await _run(python,dir,route,report);
      },cuda:cuda,vulkan:vulkan,report:report,check:check);
    }
    return inferenceMemory.runModel(InferenceWork.llm,size,()=>_run(python,dir,mode,report),check:check);
  }
  Future<void> _run(String python,Directory dir,String mode,void Function(String) report)async{
    for(final name in ['llama_install.py','runtime_install.py','aivis_install.py','whisper_job.py','llama_job.py','inference_budget.py']){await File('${dir.path}/$name').writeAsString(await rootBundle.loadString('assets/environment/$name'),flush:true);}
    if(mode.startsWith('accelerator-proof538-')||mode.startsWith('generate-proof547-'))await stageLlamaProof538(dir);
    final root=await _root(),models=await _models();check();
    await root.create(recursive:true);final lease=await File('${root.path}/install.lock').open(mode:FileMode.append);var locked=false;
    try{await lease.lock(FileLock.exclusive);locked=true;check();
    final p=await Process.start(python,['-I','-S','-B','-u','${dir.path}/llama_job.py',root.path,platform.environmentLlamaRid!,models.path,dir.path,mode,if(mode.startsWith('accelerator-proof538-')||mode.startsWith('generate-proof547-'))proofPhysical552??'$proofDevice547'],workingDirectory:dir.path,runInShell:false,environment:{for(final e in proofTools538.entries)'AVS_SETUP_${e.key.toUpperCase()}':e.value});
    _process=p;if(_cancelled)cancel();final err=<int>[];
    final drains=Future.wait([p.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((line){if(line.startsWith('Download '))report('モデル取得中 ${line.substring(9)}');else if(line.startsWith('Retry model download '))report('通信エラー・自動再試行 ${line.substring(21)}');else if(line.startsWith('Repair corrupt GGUF'))report('破損モデルを検出・検証済み交換データを準備中');else if(line=='Loading model')report('内蔵モデル読込中');else if(line=='Generating')report('内蔵LLM生成中');else if(line.startsWith('Vision frame '))report(line);else if(line.startsWith('Backend '))report(line.substring(8));}),p.stderr.forEach((b){err.addAll(b);if(err.length>8192)err.removeRange(0,err.length-8192);})]);
    try{final code=await p.exitCode.timeout(Duration(minutes:(mode=='accelerator'||mode.startsWith('accelerator-'))?90:(mode=='setup'||mode=='import-local')?45:12));await drains.timeout(const Duration(seconds:10));check();if(code!=0)throw StateError('LLM実行・検査失敗 $code: ${utf8.decode(err,allowMalformed:true)}');}
    finally{await _closeInput(p);try{await p.exitCode.timeout(const Duration(seconds:50));}on TimeoutException{p.kill();await p.exitCode.timeout(const Duration(seconds:5));}_process=null;_closing=null;}
    }finally{if(locked)await lease.unlock();await lease.close();}
  }
  // Reuse the same admission broker as text inference. No new downloads,
  // no fixed model-size cap, and no retry after a route has been admitted.
  Future<String> _runVision460(String python,Directory dir,String mode,int size,void Function(String) report)async{
    if(visionMetalAvailable461&&visionMetal461.value){
      return inferenceMemory.runExclusiveSetup<String>('視覚LLM Metal（統合メモリ・排他予約）',()async{
        check();final selected='$mode-metal';
        await File('${dir.path}/admission.json').writeAsString(jsonEncode({'size':size,'route':selected}),flush:true);
        await _run(python,dir,selected,report);return 'metal';
      },check:check);
    }
    if(platform.environmentLlamaRid!='win-x64'){
      await inferenceMemory.runModel(InferenceWork.llm,size,()=>_run(python,dir,mode,report),check:check);return 'cpu';
    }
    final root=await _root();
    final cuda=await File('${root.path}/accelerators/cuda/83fd7dffdd782cb88fc5e456bede9e65a45ecee97ff2eb19cb4d056c0d57ee7d/.avs-receipt.json').exists();
    final vulkan=await File('${root.path}/accelerators/vulkan/71d65694e199afb2b2f7e3422c2f11726dd06c366e00bd99a0c91a462ca6486e/.avs-receipt.json').exists();
    return inferenceMemory.runWindowsLlama<String>(size,(route)async{
      check();final backend=route.substring('generate-'.length),selected='$mode-$backend';
      if(!const ['cpu','cuda','vulkan'].contains(backend))throw StateError('視覚LLM演算器不正');
      await File('${dir.path}/admission.json').writeAsString(jsonEncode({'size':size,'route':selected}),flush:true);
      await _run(python,dir,selected,report);return backend;
    },cuda:cuda,vulkan:vulkan,report:report,check:check);
  }
  Future<Map<String,dynamic>> vision457(Uint8List png,void Function(String) report)async{
    if(!visionDesktopAvailable457)throw UnsupportedError('画像対応モデルはデスクトップ経路のみ');
    final root=await _root(),pair=await _visionPair457();check();
    final py=File('${root.path}/vision-python457.json');if(await FileSystemEntity.type(py.path,followLinks:false)!=FileSystemEntityType.file||await py.length()>16384)throw StateError('視覚モデル環境を再登録してください');
    final record=jsonDecode(await py.readAsString()),python=record is Map?record['python']:null;
    if(python is! String||File(python).absolute.path!=python||!await File(python).exists())throw StateError('視覚モデル環境を再登録してください');
    await verifyDesktopPython(python);check();final dir=await Directory.systemTemp.createTemp('avs-vision457-');
    try{await File('${dir.path}/vision.png').writeAsBytes(png,flush:true);await File('${dir.path}/vision-pair.json').writeAsString(jsonEncode(pair),flush:true);
     final bytes=(pair['model']['size'] as int)+(pair['projector']['size'] as int);
     final backend=await _runVision460(python,dir,'vision457',bytes,report);check();
     final file=File('${dir.path}/result.json');if(await file.length()>1024*1024)throw const FormatException('視覚モデル応答容量上限');final result=jsonDecode(await file.readAsString());
     if(result is! Map||result['vision_verified457']!=true||result['backend460']!=backend||result['model_sha']!=pair['model']['sha']||result['projector_sha']!=pair['projector']['sha'])throw const FormatException('視覚モデル実行照合不一致');
     return Map<String,dynamic>.from(result);
    }finally{await dir.delete(recursive:true);}
  }
  Future<Map<String,dynamic>> visionBatch458(List<Uint8List> pngs,List<int> times,void Function(String) report)async{
    if(!visionDesktopAvailable457||pngs.isEmpty||pngs.length>4||pngs.length!=times.length)throw const FormatException('動画解析の入力不正');
    final root=await _root(),pair=await _visionPair457();check();
    final py=File('${root.path}/vision-python457.json');if(await FileSystemEntity.type(py.path,followLinks:false)!=FileSystemEntityType.file||await py.length()>16384)throw StateError('視覚モデル環境を再登録してください');
    final record=jsonDecode(await py.readAsString()),python=record is Map?record['python']:null;
    if(python is! String||File(python).absolute.path!=python||!await File(python).exists())throw StateError('視覚モデル環境を再登録してください');
    await verifyDesktopPython(python);check();final dir=await Directory.systemTemp.createTemp('avs-vision458-');
    try{for(var i=0;i<pngs.length;i++){check();await File('${dir.path}/vision-$i.png').writeAsBytes(pngs[i],flush:true);}
     await File('${dir.path}/vision-batch458.json').writeAsString(jsonEncode(times),flush:true);await File('${dir.path}/vision-pair.json').writeAsString(jsonEncode(pair),flush:true);
     final bytes=(pair['model']['size'] as int)+(pair['projector']['size'] as int);
     final backend=await _runVision460(python,dir,'vision458',bytes,report);check();
     final file=File('${dir.path}/result.json');if(await file.length()>1024*1024)throw const FormatException('視覚モデル応答容量上限');final result=jsonDecode(await file.readAsString());
     if(result is! Map||result['vision_verified458']!=true||result['backend460']!=backend||result['model_sha']!=pair['model']['sha']||result['projector_sha']!=pair['projector']['sha'])throw const FormatException('視覚モデル実行照合不一致');
     return Map<String,dynamic>.from(result);
    }finally{await dir.delete(recursive:true);}
  }
  Future<Object?> complete(Object body,void Function(String) report)async{
    if(bundledLlamaAvailable)return completeBundledLlama(body,_mobile,report);
    final root=await _root();final record=jsonDecode(await File('${root.path}/llm-python.json').readAsString());
    final python=record is Map?record['python']:null;
    if(python is! String||File(python).absolute.path!=python||!await File(python).exists())throw StateError('設定でLLMモデルを再検査してください');
    await verifyDesktopPython(python);check();
    final dir=await Directory.systemTemp.createTemp('avs-llm-job-');
    try{final saved=await readGpuPreference553(await _llamaCudaPreference552());final backend=saved!=null?(saved.startsWith('metal:')?'metal':saved.startsWith('vulkan:')?'vulkan':'cuda'):_llamaProofBackend547;proofPhysical552=saved;proofDevice547=saved!=null?-1:_llamaProofDevice547;await File('${dir.path}/request.json').writeAsString(jsonEncode(body),flush:true);await run(python,dir,backend==null?'generate':'generate-proof547-$backend',report);check();final file=File('${dir.path}/result.json');if(await file.length()>1024*1024)throw const FormatException('LLM出力上限');return jsonDecode(await file.readAsString());}
    finally{await dir.delete(recursive:true);}
  }
}
Future<bool> setupLlamaModel(BuildContext context)async{
  if(bundledLlamaAvailable)return setupBundledLlama(context);
  if(!llamaDesktopAvailable)return false;
  try{
    final root=await _root();
    // Existing runtime is verified again inside the worker. Install only when absent.
    final rid=platform.environmentLlamaRid!;
    final sha=const {'win-x64':'254cd841e581e43b2c0020d35af5658ec73019de8f3cc1a77c2ecd04763b2c2c','linux-x64':'b5d6b0b05a264a876ec7e176caf1b040fa9eea9a57ba99670e29d5049cce13c8','linux-arm64':'ebebdde2b7956004085f3f6a94e59cff0d8392dfe14f71c8a941f7ae1a04a72e','osx-x64':'3b8b29f9d0825ed62ba48ccd3f5c3e49fd4c256dac6bf6021be092b4238c8514','osx-arm64':'d5142244eeb296be84172276bc9b1ed1753a0f21f3ae517e5987cf8d7ed167f1'}[rid];
    if(sha==null)return false;
    if(!await Directory('${root.path}/$sha').exists()){if(!context.mounted||!await setupLlamaRuntime(context))return false;}
    if(!context.mounted)return false;
    return await environmentTasks.run<bool>(llamaModelEnvironment,(report)async{
      final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.2e23aa86ece53a4c')),content: Text(avsMessage822(context,'gui.676ae63680995a17')),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
      if(approved!=true||!context.mounted)return null;
      final python=await resolveDesktopPython(context,report);if(python==null)return null;
      final models=await _models();await models.create(recursive:true);
      final lease=await File('${models.path}/install.lock').open(mode:FileMode.append);var locked=false;
      final dir=await Directory.systemTemp.createTemp('avs-llm-setup-');
      try{await lease.lock(FileLock.exclusive);locked=true;report('固定モデル情報確認・取得・推論検査');final runner=LlamaJob();environmentTasks.setCancellation(llamaModelEnvironment,runner.cancel);try{await runner.run(python,dir,'setup',report);runner.check();}finally{environmentTasks.setCancellation(llamaModelEnvironment,null);}
        final pending=File('${root.path}/.llm-python-${DateTime.now().microsecondsSinceEpoch}.tmp');try{await pending.writeAsString(jsonEncode({'python':File(python).absolute.path}),flush:true);await pending.rename('${root.path}/llm-python.json');}finally{if(await pending.exists())await pending.delete();}return true;
      }finally{if(locked)await lease.unlock();await lease.close();await dir.delete(recursive:true);}
    })==true;
  }catch(_){return false;}
}

// Explicit opt-in for official GPU packages; normal jobs never download code.
Future<bool> setupLlamaAccelerator(BuildContext context)async{
  if(!llamaAcceleratorAvailable)return false;
  if(bundledLlamaAvailable){
    final choice=await showDialog<String>(context:context,builder:(c)=>SimpleDialog(title: Text(avsMessage822(context,'gui.ff82c3444ba282dc')),children:[SimpleDialogOption(onPressed:()=>Navigator.pop(c,'cpu'),child:const Text('CPU')),if(bundledLlamaGpu529Available)SimpleDialogOption(onPressed:()=>Navigator.pop(c,'gpu'),child:Text(bundledLlamaGpu529Name.toUpperCase()))]));
    if(choice==null||!context.mounted)return false;
    return setupBundledLlama(context,requestedGpu:choice=='gpu');
  }
  final rid=platform.environmentLlamaRid!;
  final proofBackends=rid=='osx-arm64'?['metal']:[if(rid!='linux-arm64')'cuda','vulkan'];
  String? savedCuda552;try{savedCuda552=await readGpuPreference553(await _llamaCudaPreference552());}catch(_){savedCuda552='invalid';}
  if(!context.mounted)return false;
  final route=await showDialog<String>(context:context,builder:(c)=>SimpleDialog(title: Text(avsMessage822(context,'gui.586533e677505fed')),children:[if(rid!='osx-arm64')SimpleDialogOption(onPressed:()=>Navigator.pop(c,'legacy'),child: Text(avsMessage822(context,'gui.b27cc38586a8babb'))),if(_llamaProofBackend547!=null||savedCuda552!=null)SimpleDialogOption(onPressed:()=>Navigator.pop(c,'reset547'),child: Text(avsMessage822(context,'gui.c4d4df64cbefe09c'))),for(final b in proofBackends)...[SimpleDialogOption(onPressed:()=>Navigator.pop(c,b),child:Text(avsFormat822(context,'format.e20630f8dc2c0878',{'v1': (b.toUpperCase()).toString()}))),SimpleDialogOption(onPressed:()=>Navigator.pop(c,'normal547-$b'),child:Text(avsFormat822(context,'format.f54aab00dec1b801',{'v1': (b.toUpperCase()).toString(), 'v2': (b=='metal'?avsMessage822(context,'gui.a1ecc5d7a562a227'):avsMessage822(context,'gui.bc22046f2a703c27')).toString()})))]]));
  if(route==null||!context.mounted)return false;
  if(route=='reset547'){try{await writeGpuPreference553(await _llamaCudaPreference552(),null);}catch(_){return false;}_llamaProofBackend547=null;_llamaProofDevice547=-1;return true;}
  if(route.startsWith('normal547-')){final backend=route.substring('normal547-'.length);final index=await chooseGpuOrdinal547(context,backend,initial:_llamaProofBackend547==backend?_llamaProofDevice547:-1,vulkanPhysical:true);if(index==null||!context.mounted)return false;final ok=await _setupLlamaProof538(context,rid,backend,deviceIndex:index,normal:true);if(ok){_llamaProofBackend547=backend;_llamaProofDevice547=index;}return ok;}
  if(route!='legacy')return _setupLlamaProof538(context,rid,route);
  if(llamaLinuxGpu535){
    final choice=await showDialog<String>(context:context,builder:(c)=>SimpleDialog(title: Text(avsMessage822(context,'gui.4d643099329aa55e')),children:[for(final b in ['cpu',if(platform.environmentLlamaRid=='linux-x64')'cuda','vulkan'])SimpleDialogOption(onPressed:()=>Navigator.pop(c,b),child:Text(b.toUpperCase()))]));
    if(choice==null||!context.mounted)return false;
    final approved=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.6e114b0d9adf6930')),content:Text(avsFormat822(context,'format.fbd8d4743750b5ff',{'v1': (choice.toUpperCase()).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
    if(approved!=true||!context.mounted)return false;
    try{return await environmentTasks.run<bool>(llamaAcceleratorEnvironment,(report)async{
      final python=await resolveDesktopPython(context,report);if(python==null)return null;
      final models=await _models();await models.create(recursive:true);
      final lease=await File('${models.path}/install.lock').open(mode:FileMode.append);var locked=false;
      final dir=await Directory.systemTemp.createTemp('avs-linux-llm-gpu-');final runner=LlamaJob();
      environmentTasks.setCancellation(llamaAcceleratorEnvironment,runner.cancel);
      try{await lease.lock(FileLock.exclusive);locked=true;runner.check();await runner.run(python,dir,'accelerator-$choice',report);return true;}
      finally{environmentTasks.setCancellation(llamaAcceleratorEnvironment,null);if(locked)await lease.unlock();await lease.close();await dir.delete(recursive:true);}
    },readyMessage:'実モデル推論検査成功（GPUカーネル証明は未検査）')==true;}catch(_){return false;}
  }
  String? summary;
  try{
    final ok=await environmentTasks.run<bool>(llamaAcceleratorEnvironment,(report)async{
      final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.4b75c617d68bac31')),content: Text(avsMessage822(context,'gui.f107db0557bff8c1')),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
      if(approved!=true||!context.mounted)return null;
      final python=await resolveDesktopPython(context,report);if(python==null)return null;
      final dir=await Directory.systemTemp.createTemp('avs-llm-gpu-');
      try{final runner=LlamaJob();environmentTasks.setCancellation(llamaAcceleratorEnvironment,runner.cancel);try{await runner.run(python,dir,'accelerator',report);runner.check();}finally{environmentTasks.setCancellation(llamaAcceleratorEnvironment,null);}summary=await File('${dir.path}/accelerator.txt').readAsString();return true;}
      finally{await dir.delete(recursive:true);}
    },readyMessage:'GPU列挙検査成功（実モデル推論未検査）');
    if(ok==true&&context.mounted&&summary!=null){await showDialog<void>(context:context,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.11cec3e3373be137')),content:SingleChildScrollView(child:SelectableText(summary!)),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));}
    return ok==true;
  }catch(_){return false;}
}

Future<bool> _setupLlamaProof538(BuildContext context,String rid,String backend,{int deviceIndex=-1,bool normal=false})async{
  final approved=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.18504364d0f44bca')),content:Text(avsFormat822(context,'format.efa125dd1051e441',{'v1': (backend.toUpperCase()).toString(), 'v2': (normal?(backend=='cuda'&&deviceIndex>=0?avsMessage822(context,'gui.f80997b2527ec2af'):backend=='metal'&&deviceIndex==0?avsMessage822(context,'gui.7078ee9461e3d069'):backend=='vulkan'&&deviceIndex>=0?avsMessage822(context,'gui.78d08f7c6ee5c421'):avsMessage822(context,'gui.15b1e889a6e8ce36')):avsMessage822(context,'gui.cabce97a2f96c8f6')).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.8340f2e9a2ac124e')))]));
  if(approved!=true||!context.mounted)return false;
  try{return await environmentTasks.run<bool>(llamaAcceleratorEnvironment,(report)async{
    final python=await resolveDesktopPython(context,report);if(python==null||!context.mounted)return null;
    final tools=await resolveBuildTools(context,{...diffusionBuildTools(rid,backend:backend),if(backend=='vulkan')'glslc'},report);if(tools==null||!context.mounted)return null;
    if(backend=='vulkan')await verifyDiffusionShaderCompiler(tools['glslc']!,report);
    final models=await _models();await models.create(recursive:true);
    final lease=await File('${models.path}/install.lock').open(mode:FileMode.append);var locked=false;
    final dir=await Directory.systemTemp.createTemp('avs-llm-proof-');final runner=LlamaJob()..proofTools538=tools..proofDevice547=deviceIndex;
    final physical=normal&&backend=='cuda'&&deviceIndex>=0;if(physical)runner.proofPhysical552='physical:$deviceIndex';final metal=normal&&backend=='metal'&&deviceIndex==0;if(metal)runner.proofPhysical552='metal:select';final vulkan=normal&&backend=='vulkan'&&deviceIndex>=0;if(vulkan)runner.proofPhysical552='vulkan:select:$deviceIndex';
    environmentTasks.setCancellation(llamaAcceleratorEnvironment,runner.cancel);
    try{await lease.lock(FileLock.exclusive);locked=true;runner.check();await runner.run(python,dir,'accelerator-proof538-$backend',report);runner.check();if(normal){final id=physical?await readCudaPreference546(File('${dir.path}/gpu-identity552.txt')):metal?await readMetalReceipt553(dir):vulkan?await readVulkanReceipt553(dir):null;if(physical&&!validCudaUuid552(id))throw StateError('CUDA UUID検査記録がありません');runner.check();await writeGpuPreference553(await _llamaCudaPreference552(),id);}return true;}
    finally{environmentTasks.setCancellation(llamaAcceleratorEnvironment,null);if(locked)await lease.unlock();await lease.close();await dir.delete(recursive:true);}
  },readyMessage:'モデル演算完了検査成功（独立カーネルトレース未検査）')==true;}catch(_){return false;}
}

Future<bool> importLocalLlamaModel(BuildContext context)async{
 if(!llamaAvailable)return false;
 final picked=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'GGUF',extensions:['gguf'],uniformTypeIdentifiers:['public.data'])]);
 if(picked==null||!context.mounted)return false;
 if(bundledLlamaAvailable)return importBundledLocalLlama(context,picked);
 if(!await setupLlamaRuntime(context)||!context.mounted)return false;
 try{return await environmentTasks.run<bool>(llamaModelEnvironment,(report)async{
   final python=await resolveDesktopPython(context,report);if(python==null)return null;
   final root=await _root(),models=await _models();await models.create(recursive:true);
   final lease=await File('${models.path}/install.lock').open(mode:FileMode.append);var locked=false;
   final dir=await Directory.systemTemp.createTemp('avs-llm-import-');final runner=LlamaJob();
   environmentTasks.setCancellation(llamaModelEnvironment,runner.cancel);
   try{await lease.lock(FileLock.exclusive);locked=true;
     final spec=await stageLocalGguf(picked,models,report,runner.check);
     await File('${dir.path}/local-model.json').writeAsString(jsonEncode(spec),flush:true);
     await runner.run(python,dir,'import-local',report);runner.check();
     final pending=File('${root.path}/.llm-python-${DateTime.now().microsecondsSinceEpoch}.tmp');try{await pending.writeAsString(jsonEncode({'python':File(python).absolute.path}),flush:true);await pending.rename('${root.path}/llm-python.json');}finally{if(await pending.exists())await pending.delete();}
     return true;
   }finally{environmentTasks.setCancellation(llamaModelEnvironment,null);if(locked)await lease.unlock();await lease.close();await dir.delete(recursive:true);}
 })==true;}catch(_){return false;}
}
