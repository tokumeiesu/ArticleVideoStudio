import 'avs_language822.dart';
import 'package:file_selector/file_selector.dart';
import 'local_gguf322.dart';
import 'audio_jobs.dart';
import 'bundled_diffusion.dart';
import 'bundled_diffusion_runtime.dart';
import 'inference_memory.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'environment_tasks.dart';
import 'environment_python.dart';
import 'cuda_inventory545.dart';
import 'graphics_inventory546.dart';
import 'environment_build_tools.dart';
import 'platform/native_library.dart' as platform;

const diffusionEnvironment='diffusion',diffusionModelEnvironment='diffusion.model';
const _commit='e92e86fb11b3028ac9edaf63d93709801d106b12-graph271-image540';
const diffusionCheckpointAliases=['v1-5-pruned-emaonly-fp16.safetensors','v1-5-pruned-emaonly.safetensors'];
bool get diffusionAvailable=>platform.bundledDiffusionRuntimeSupported||const ['win-x64','linux-x64','linux-arm64','osx-x64','osx-arm64'].contains(platform.environmentLlamaRid);
const diffusionGpuEnvironment='diffusion.gpu.model';
bool get diffusionVideo443Available=>diffusionAvailable&&(platform.bundledDiffusionRuntimeSupported?bundledVideo444Available('cpu')||(platform.environmentDiffusionGpuBackend!=null&&bundledVideo444Available(platform.environmentDiffusionGpuBackend!)):platform.environmentLlamaRid!=null);
Future<bool> diffusionVideo443Present()async{try{if(!diffusionVideo443Available)return false;if(platform.bundledDiffusionRuntimeSupported)return await bundledVideo444Present();final backend=await _selected(),root=await _root(backend);final record=File('${root.path}/video-model.json'),python=File('${root.path}/video-python.json');if(!await record.exists()||!await python.exists()||await record.length()>32768||await python.length()>4096)return false;final m=jsonDecode(await record.readAsString()),p=jsonDecode(await python.readAsString());return m is Map&&m['source']=='local'&&p is Map&&p['runtime']==_revision(backend)&&await Directory('${root.path}/${_revision(backend)}').exists();}catch(_){return false;}}
bool get diffusionCudaAvailable=>diffusionAvailable&&platform.environmentDiffusionCudaSupported;
bool _backendAllowed(String backend)=>backend=='cpu'||backend==diffusionGpuBackend||(backend=='cuda'&&diffusionCudaAvailable);
String? get diffusionGpuBackend=>diffusionAvailable?platform.environmentDiffusionGpuBackend:null;
String _revision(String backend)=>backend=='cuda'?(platform.environmentLlamaRid=='linux-x64'?'e92e86fb11b3028ac9edaf63d93709801d106b12-graph535-linux-cuda12-proof539-device541':'e92e86fb11b3028ac9edaf63d93709801d106b12-graph302-msvc-cuda12-zlib131-proof539-device541'):backend=='cpu'?(platform.environmentLlamaRid=='win-x64'?'e92e86fb11b3028ac9edaf63d93709801d106b12-graph287-msvc-zlib131-image540':_commit):(platform.environmentLlamaRid=='win-x64'?'e92e86fb11b3028ac9edaf63d93709801d106b12-graph288-msvc-vulkan-zlib131-proof539-image540-inventory546-identity548':'e92e86fb11b3028ac9edaf63d93709801d106b12-graph539-proof-$backend-image540-inventory546${backend=='vulkan'?'-identity548':'-identity549'}');
Future<Directory> _base()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/diffusion/${platform.environmentLlamaRid}');
Future<Directory> _root(String backend)async{final base=await _base();return backend=='cpu'?base:Directory('${base.path}/$backend');}
Future<String> _selected()async{
 final base=await _base(),file=File('${base.path}/active-backend282.txt');
 if(!await file.exists())return 'cpu';
 if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await file.length()>16)throw StateError('画像生成演算器設定不正');
 final value=(await file.readAsString()).trim();if(!_backendAllowed(value))throw StateError('画像生成演算器設定不正');return value;
}
Future<String> currentDiffusionBackend()async=>platform.bundledDiffusionRuntimeSupported?bundledDiffusionSelectedBackend():_selected();
Future<void> _select(String backend,void Function() check)async{
 final base=await _base();final pending=File('${base.path}/.backend-${DateTime.now().microsecondsSinceEpoch}.tmp');
 try{await pending.writeAsString(backend,flush:true);check();await pending.rename('${base.path}/active-backend282.txt');}finally{if(await pending.exists())await pending.delete();}
}

Future<Directory> _models()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/models/diffusion');
Future<bool> diffusionModelPresent({String? modelAlias})async{
 if(platform.bundledDiffusionRuntimeSupported)return bundledDiffusionModelPresent(alias:modelAlias);
 if(!diffusionAvailable)return false;
 final backend=await _selected(),root=await _root(backend),revision=_revision(backend),record=File('${root.path}/model.json');
 if(!await Directory('${root.path}/$revision').exists()||!await record.exists()||!await File('${root.path}/python.json').exists())return false;
 try{final python=File('${root.path}/python.json');if(await record.length()>32768||await python.length()>4096)return false;final rec=jsonDecode(await record.readAsString()) as Map,setup=jsonDecode(await python.readAsString()) as Map;return (setup['runtime']==revision)&&(rec['source']=='local'||diffusionCheckpointAliases.contains(rec['file']))&&(modelAlias==null||rec['file']==modelAlias);}catch(_){return false;}
}
Future<void> _stageDiffusionSources545(Directory dir)async{
    final sources=['llama_install.py','runtime_install.py','aivis_install.py','whisper_job.py','diffusion_job.py','inference_budget.py','diffusion/CMakeLists.txt','diffusion/AvsDiffusionE11.cpp','diffusion/AvsMetalIdentity549.mm','diffusion/AvsBackendE11d.h','diffusion/AvsGpuProof537.h','diffusion/AvsSchedulerProof539.cmake','diffusion/AvsMediaE11.cpp','diffusion/AvsVolumeMeshE11e2.h','diffusion/AvsTexturedMeshE11e3.h','diffusion/AvsForegroundE11e4.h'];
    for(final name in sources){final f=File('${dir.path}/$name');await f.parent.create(recursive:true);await f.writeAsString(await rootBundle.loadString('assets/environment/$name'),flush:true);}
}
/// Query the already approved desktop Python; no model load or new installation.
Future<List<CudaDevice545>> diffusionCudaInventory545()async{
 if(!diffusionCudaAvailable||await _selected()!='cuda')throw StateError('環境設定でCUDA画像生成を選択してください');
 final root=await _root('cuda'),record=File('${root.path}/python.json');
 if(await FileSystemEntity.type(record.path,followLinks:false)!=FileSystemEntityType.file||await record.length()>4096)throw StateError('CUDA画像生成モデルを先に導入・検査してください');
 final rec=jsonDecode(await record.readAsString()),python=rec is Map&&rec['runtime']==_revision('cuda')?rec['python']:null;
 if(python is! String||File(python).absolute.path!=python||!await File(python).exists())throw StateError('CUDA画像生成環境を再検査してください');
 await verifyDesktopPython(python);final dir=await Directory.systemTemp.createTemp('avs-cuda-inventory-');
 try{await _stageDiffusionSources545(dir);return parseCudaInventory545(await desktopCudaInventory545(python,'${dir.path}/diffusion_job.py'));}finally{await dir.delete(recursive:true);}
}
bool get diffusionGraphicsInventoryAvailable546=>!platform.bundledDiffusionRuntimeSupported&&const ['vulkan','metal'].contains(diffusionGpuBackend);
Future<List<GraphicsDevice546>> diffusionGraphicsInventory546()async{
 final backend=await _selected();if(!diffusionGraphicsInventoryAvailable546||backend!=diffusionGpuBackend)throw StateError('環境設定でVulkanまたはMetal画像生成を選択してください');
 final root=await _root(backend),record=File('${root.path}/python.json');
 if(await FileSystemEntity.type(record.path,followLinks:false)!=FileSystemEntityType.file||await record.length()>4096)throw StateError('画像生成環境を先に導入・検査してください');
 final rec=jsonDecode(await record.readAsString()),python=rec is Map&&rec['runtime']==_revision(backend)?rec['python']:null;
 if(python is! String||File(python).absolute.path!=python||!await File(python).exists())throw StateError('画像生成環境を再検査してください');
 await verifyDesktopPython(python);final dir=await Directory.systemTemp.createTemp('avs-graphics-inventory-');
 try{await _stageDiffusionSources545(dir);return parseGraphicsInventory546(await desktopGraphicsInventory546(python,'${dir.path}/diffusion_job.py',root.path,platform.environmentLlamaRid!,backend),backend);}finally{await dir.delete(recursive:true);}
}
Future<File> _cudaPreference546()async=>File('${(await _base()).path}/cuda-device546.txt');
Future<String?> savedCudaDevice546()async=>readCudaPreference546(await _cudaPreference546());
Future<void> saveCudaDevice546(String? uuid)async=>writeCudaPreference546(await _cudaPreference546(),uuid);
Future<File> _vulkanPreference548()async=>File('${(await _base()).path}/vulkan-device548.txt');
Future<String?> savedVulkanDevice548()async=>readVulkanPreference548(await _vulkanPreference548());
Future<void> saveVulkanDevice548(String? uuid)async=>writeVulkanPreference548(await _vulkanPreference548(),uuid);
Future<File> _metalPreference549()async=>File('${(await _base()).path}/metal-device549.txt');
Future<String?> savedMetalDevice549()async=>readMetalPreference549(await _metalPreference549());
Future<void> saveMetalDevice549(String? id)async=>writeMetalPreference549(await _metalPreference549(),id);
class DiffusionJob {
  final _mobileCancel=MobileDiffusionCancel();
  Process? _process;bool _cancelled=false;Future<void>? _closing;Timer? _force;
  Future<void> _closeInput(Process p)=>_closing??=p.stdin.close().then<void>((_) {},onError:(Object _,StackTrace __){});
  void cancel(){_cancelled=true;_mobileCancel.stop();final p=_process;if(p!=null){unawaited(_closeInput(p));_force??=Timer(const Duration(seconds:30),()=>p.kill(ProcessSignal.sigkill));}}
  void check(){if(_cancelled)throw StateError('画像生成を中断しました');}
  Future<void> run(String python,Directory dir,String mode,void Function(String) report,{Map<String,String> tools=const {},String backend='cpu'})async{
    if(mode=='runtime'||mode=='repair'){
      if((platform.environmentLlamaRid=='win-x64'&&backend!='cpu')||(platform.environmentLlamaRid=='linux-x64'&&backend=='cuda'))return inferenceMemory.runExclusiveSetup('画像生成GPU環境検査',()=>_run(python,dir,mode,report,tools:tools,backend:backend),check:check);
      return _run(python,dir,mode,report,tools:tools,backend:backend);
    }
    if(mode=='setup'||mode=='import-local'||mode=='import-video')return inferenceMemory.runExclusiveSetup('画像生成',()=>_run(python,dir,mode,report,tools:tools,backend:backend),check:check);
    final record=File('${(await _root(backend)).path}/${mode=='generate-video'?'video-model.json':'model.json'}');
    final size=await inferenceSelectionBytes(record,null);
    if(backend=='cuda')return inferenceMemory.runExclusiveSetup('CUDA画像生成（排他予約）',()=>_run(python,dir,mode,report,tools:tools,backend:backend),check:check);
    if(backend=='vulkan'||backend=='metal')return inferenceMemory.runExclusiveSetup('GPU画像生成（排他予約）',()=>_run(python,dir,mode,report,tools:tools,backend:backend),check:check);
    return inferenceMemory.runModel(InferenceWork.image,size,()=>_run(python,dir,mode,report,tools:tools,backend:backend),check:check);
  }
  Future<void> _run(String python,Directory dir,String mode,void Function(String) report,{Map<String,String> tools=const {},String backend='cpu'})async{
    await _stageDiffusionSources545(dir);
    final root=await _root(backend),models=await _models();check();
    final p=await Process.start(python,['-I','-S','-B','-u','${dir.path}/diffusion_job.py',root.path,platform.environmentLlamaRid!,models.path,dir.path,mode,backend],workingDirectory:dir.path,runInShell:false,environment:{for(final e in tools.entries)'AVS_SETUP_${e.key.toUpperCase()}':e.value});
    _process=p;if(_cancelled)cancel();final err=<int>[];
    final drains=Future.wait([p.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((line){if(line.startsWith('Download ')||line.startsWith('Step ')||line.startsWith('Building ')||line.startsWith('Cloning '))report(line);}),p.stderr.forEach((b){err.addAll(b);if(err.length>8192)err.removeRange(0,err.length-8192);})]);
    try{final code=await p.exitCode.timeout(Duration(minutes:(mode=='runtime'||mode=='repair')?95:(mode=='setup'||mode=='import-local'||mode=='import-video')?90:45));await drains.timeout(const Duration(seconds:10));check();if(code!=0)throw StateError('拡散ランタイム検査・実行失敗 $code: ${utf8.decode(err,allowMalformed:true)}');}
    finally{await _closeInput(p);try{await p.exitCode.timeout(const Duration(seconds:35));}on TimeoutException{p.kill(ProcessSignal.sigkill);await p.exitCode.timeout(const Duration(seconds:5));}_force?.cancel();_force=null;_process=null;_closing=null;}
  }
  Future<(Uint8List,int)> generateVideo443(Map<String,dynamic> request,void Function(String) report)async{
    if(!diffusionVideo443Available)throw UnsupportedError('このOSの動画生成ABIは未接続です');if(platform.bundledDiffusionRuntimeSupported){check();return generateBundledVideo444(request,_mobileCancel,report);}
    final backend=await _selected(),root=await _root(backend),base=await _base();final rec=jsonDecode(await File('${root.path}/video-python.json').readAsString());final python=rec is Map&&rec['runtime']==_revision(backend)?rec['python']:null;
    if(python is! String||File(python).absolute.path!=python||!await File(python).exists())throw StateError('動画モデルを導入・再検査してください');
    await verifyDesktopPython(python);check();final dir=await Directory.systemTemp.createTemp('avs-diffusion-video-');RandomAccessFile? lease;var locked=false;
    try{lease=await File('${base.path}/install.lock').open(mode:FileMode.append);await lease.lock(FileLock.exclusive);locked=true;check();if(await _selected()!=backend)throw StateError('演算器が変更されました');await File('${dir.path}/request.json').writeAsString(jsonEncode(request),flush:true);await run(python,dir,'generate-video',report,backend:backend);check();
      // Core reads the native bounded DIB profile directly. No external converter.
      final out='${dir.path}/video.avi';
      final probe=await runAudioJob({'op':'inspect_playable_media','path':out});check();final meta=probe['metadata'];final frames=request['frames'] as int,fps=request['fps'] as int;
      if(probe['kind']!='video'||meta is! Map||meta['frame_count']!=frames||meta['width']!=request['width']||meta['height']!=request['height']||meta['fps_numerator']!=fps||meta['fps_denominator']!=1||meta['has_audio']!=false)throw const FormatException('生成動画の再生検査失敗（フレーム数・寸法・fps）');final file=File(out);if(await file.length()>64*1024*1024)throw const FormatException('生成動画の容量上限');return (await file.readAsBytes(),(frames*1000+fps-1)~/fps);
    }finally{try{if(locked)await lease!.unlock();}finally{try{await lease?.close();}finally{await dir.delete(recursive:true);}}}
  }
  Future<Uint8List> generate(Map<String,dynamic> request,void Function(String) report,{String? expectedBackend})async{
    if(request.containsKey('metal_boot_id549')&&(platform.bundledDiffusionRuntimeSupported||await _selected()!='metal'))throw StateError('選択したMetal GPUにはMetal画像生成環境が必要です');
    if(request.containsKey('vulkan_uuid548')&&(platform.bundledDiffusionRuntimeSupported||await _selected()!='vulkan'))throw StateError('選択したVulkan GPUにはVulkan画像生成環境が必要です');
    if(request.containsKey('graphics_device546')&&(platform.bundledDiffusionRuntimeSupported||!const ['vulkan','metal'].contains(await _selected())))throw StateError('選択したGPUにはVulkanまたはMetal画像生成環境が必要です');
    if(request.containsKey('cuda_uuid545')&&(platform.bundledDiffusionRuntimeSupported||await _selected()!='cuda'))throw StateError('選択したCUDA GPUにはCUDA画像生成環境が必要です');
    if(platform.bundledDiffusionRuntimeSupported){check();return expectedBackend==null?generateBundledDiffusion(request,_mobileCancel,report):generateBundledDiffusion(request,_mobileCancel,report,expectedBackend:expectedBackend);}
    final backend=await _selected(),root=await _root(backend),base=await _base();final rec=jsonDecode(await File('${root.path}/python.json').readAsString());final python=rec is Map&&rec['runtime']==_revision(backend)?rec['python']:null;
    if((expectedBackend!=null&&backend!=expectedBackend)||(request.containsKey('metal_boot_id549')&&backend!='metal')||(request.containsKey('vulkan_uuid548')&&backend!='vulkan')||(request.containsKey('cuda_uuid545')&&backend!='cuda')||(request.containsKey('graphics_device546')&&!const ['vulkan','metal'].contains(backend)))throw StateError('画像生成演算器が変更されました');
    if(python is! String||File(python).absolute.path!=python||!await File(python).exists())throw StateError('設定で画像生成モデルを再検査してください');
    await verifyDesktopPython(python);check();final dir=await Directory.systemTemp.createTemp('avs-diffusion-job-');
    final lease=await File('${base.path}/install.lock').open(mode:FileMode.append);var locked=false;
    try{await lease.lock(FileLock.exclusive);locked=true;check();if(await _selected()!=backend)throw StateError('画像生成演算器が変更されました');await File('${dir.path}/request.json').writeAsString(jsonEncode(request),flush:true);await run(python,dir,'generate',report,backend:backend);check();final output=File('${dir.path}/image.png');if(await output.length()>4*1024*1024)throw const FormatException('PNG容量上限');return await output.readAsBytes();}
    finally{if(locked)await lease.unlock();await lease.close();await dir.delete(recursive:true);}
  }
}
Future<bool> setupDiffusion(BuildContext context,{bool model=false,String? modelAlias,String? requestedBackend,bool repair=false,XFile? localModel,bool video443=false})async{
  if(video443&&(!diffusionVideo443Available||!model||localModel==null||modelAlias!=null||repair))return false;
  if(repair&&(requestedBackend!='cuda'||model||!diffusionCudaAvailable))return false;
  if(platform.bundledDiffusionRuntimeSupported){final backend=requestedBackend??await bundledDiffusionSelectedBackend();if(!context.mounted|| (backend!='cpu'&&backend!=diffusionGpuBackend))return false;return model?setupBundledDiffusionModel(context,alias:modelAlias,backend:backend,localModel:localModel,video444:video443):setupBundledDiffusionRuntime(context,backend:backend);}
  if(!diffusionAvailable||(modelAlias!=null&&(!model||!diffusionCheckpointAliases.contains(modelAlias))))return false;
  try{
    final backend=requestedBackend??await _selected();if(!_backendAllowed(backend))return false;final root=await _root(backend),base=await _base(),revision=_revision(backend);
    if(model&&!await Directory('${root.path}/$revision').exists()){if(!context.mounted||!await setupDiffusion(context,requestedBackend:backend))return false;}
    if(!context.mounted)return false;
    final task=video443?'diffusion.video.model':repair?'diffusion.cuda.repair':backend=='cuda'?(model?'diffusion.cuda.model':'diffusion.cuda.runtime'):backend=='cpu'?(model?diffusionModelEnvironment:diffusionEnvironment):model?diffusionGpuEnvironment:'diffusion.gpu.runtime';
    return await environmentTasks.run<bool>(task,(report)async{
      final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(title:Text(video443?'動画生成モデル導入':repair?'CUDA環境を再構築':model?'SD 1.5 モデル導入':'stable-diffusion.cpp 導入'),content:SingleChildScrollView(child:SelectableText(repair?'CUDA環境を再構築します。新しいDLLの検査成功後だけ旧環境を退避します。モデル本体は保持し、モデル生成検査を再度行う必要があります。中断された旧修復は次のCUDA環境処理時に復元します。SDKの導入・ディスク容量が必要な場合があります。':localModel!=null?'端末内 ${localModel.name} をAVSの管理領域にコピーし、整合性と実生成を検査します。利用条件は入手元で確認してください。モデル容量の事前制限はありません。':model?'${modelAlias==null?"推奨チェックポイント":modelAlias}\n旧Avalonia版推奨のSD 1.5 safetensorsを取得。CreativeML Open RAIL-M / OpenRAILの条件を確認してください。https://huggingface.co/Comfy-Org/stable-diffusion-1.5 と https://huggingface.co/stable-diffusion-v1-5/stable-diffusion-v1-5 。固定コミット・SHA-256照合後、${backend.toUpperCase()}で256px・1 stepの実生成検査を行います。多くのRAMと空き容量が必要です。':'旧Avalonia版の固定コミットからGit・CMake・C/C++で${backend.toUpperCase()}版を構築します。GPU版は利用可能な実デバイスを検出できなければ失敗し、CPUへ自動変更しません。zlib開発ライブラリを検査し、不足時は承認付きで導入します。Windows x64ではVisual Studio 2022 C++環境と固定zlibソースを利用します。Vulkan版では必要に応じて承認付きでLunarG SDKを導入します。CUDA版はWindows/Linux x64・NVIDIA GPU（個別選択・分散推論なし）・CUDA 12.8/12.9が必要です。Linuxでは既存の公式Toolkitを再利用し、不足時は設定済みAPTリポジトリから承認付きで導入します。Windowsでは不足時は承認後にNVIDIA公式の対話式Toolkit導入を開始します（ドライバー等の選択はインストーラーで確認）。GPUドライバーは別途必要です。モデルは別途導入します。')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('承認して導入'))]));
      if(approved!=true||!context.mounted)return null;
      final python=await resolveDesktopPython(context,report);if(python==null||!context.mounted)return null;
      Map<String,String> tools={};
      if(!model&&(repair||!await Directory('${root.path}/$revision').exists())){final found=await resolveBuildTools(context,diffusionBuildTools(platform.environmentLlamaRid!,backend:backend),report);if(found==null)return null;tools=found;if(!context.mounted)return null;if(tools.containsKey('cc')&&!await resolveDiffusionZlib(context,tools['cc']!,report))return null;if(backend=='vulkan'){if(tools.containsKey('glslc')){await verifyDiffusionShaderCompiler(tools['glslc']!,report);}else if(!context.mounted||!await resolveDiffusionVulkan(context,tools['cc']!,report))return null;}}
      await root.create(recursive:true);final lease=await File('${base.path}/install.lock').open(mode:FileMode.append);var locked=false;Directory? temp;
      try{await lease.lock(FileLock.exclusive);locked=true;final job=await Directory.systemTemp.createTemp('avs-diffusion-setup-');temp=job;if(modelAlias!=null)await File('${job.path}/setup.json').writeAsString(jsonEncode({'model':modelAlias}),flush:true);report(model?'モデル取得・実生成検査':'固定ソース・ABI検査');final runner=DiffusionJob();var cancelled=false;environmentTasks.setCancellation(task,(){cancelled=true;runner.cancel();});
        try{if(localModel!=null){final spec=await stageLocalAiModel(localModel,await _models(),report,runner.check,extension:'safetensors');await File('${job.path}/local-model.json').writeAsString(jsonEncode(spec),flush:true);}
        await runner.run(python,job,video443?'import-video':repair?'repair':localModel!=null?'import-local':model?'setup':'runtime',report,tools:tools,backend:backend);runner.check();
        if(model){final pending=File('${root.path}/.python-${DateTime.now().microsecondsSinceEpoch}.tmp');try{await pending.writeAsString(jsonEncode({'python':File(python).absolute.path,'runtime':revision}),flush:true);await pending.rename('${root.path}/${video443?'video-python.json':'python.json'}');runner.check();if(!video443)await _select(backend,runner.check);}finally{if(await pending.exists())await pending.delete();}}
        return true;}catch(_){if(cancelled)return null;rethrow;}finally{environmentTasks.setCancellation(task,null);}
      }finally{if(temp!=null)await temp.delete(recursive:true);if(locked)await lease.unlock();await lease.close();}
    },readyMessage:repair?'CUDA再構築済み・モデル生成検査を再実行してください':model?'モデル生成検査成功':'ABI・${backend.toUpperCase()}バックエンド検査成功（モデル未検査）')==true;
  }catch(_){return false;}
}

Future<bool> importLocalDiffusionModel(BuildContext context)async{
 if(!diffusionAvailable)return false;
 final picked=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'safetensors',extensions:['safetensors'],uniformTypeIdentifiers:['public.data'])]);
 if(picked==null||!context.mounted)return false;
 final backend=await showDialog<String>(context:context,builder:(c)=>SimpleDialog(title:const Text('画像生成の演算器'),children:[for(final b in <String>{'cpu',if(diffusionGpuBackend!=null)diffusionGpuBackend!,if(diffusionCudaAvailable)'cuda'})SimpleDialogOption(onPressed:()=>Navigator.pop(c,b),child:Text(b.toUpperCase()))]));
 if(backend==null||!context.mounted)return false;
 return setupDiffusion(context,model:true,requestedBackend:backend,localModel:picked);
}
