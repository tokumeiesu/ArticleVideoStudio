import 'avs_language822.dart';
import 'environment_whisper.dart' show stageWhisperAssets532,stageLlamaProof538;
import 'embedded_ai_runtime.dart' show bundledWorkflowAvailable,runMobileModelTransfer509;
import 'inference_memory.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'environment_tasks.dart';
import 'environment_python.dart';
import 'environment_build_tools.dart';
import 'platform/native_library.dart' as platform;

const _assets=['host.c','bridge.c','windows_host.py','probe.py','workflow_extension.py','dependency_setup.py','native_numpy.py','native_torch.py','torch_extensions475.py','comfy_models478.py','comfy_source480.py','comfy_frontend481.py','comfy_backend483.py','comfy_gpu527.py','comfy_dependencies484.py','comfy_registry485.py','install.py','avs_dependencies_e11c.py','avs_graph_e11c4c.py','Packaging-E11c-25.0.zip'];
bool get privateWorkflowSupported=>platform.environmentEmbeddedPythonSupported;
bool get _windowsHost=>platform.environmentEmbeddedPythonPlatform=='win32';
String get _hostName=>_windowsHost?'avs-python-host.exe':'avs-python-host';
String _normalizedPath(String path)=>path.replaceAll('\\','/');
bool _sameHostPath(String a,String b)=>_windowsHost?_normalizedPath(a).toLowerCase()==_normalizedPath(b).toLowerCase():_normalizedPath(a)==_normalizedPath(b);
Future<Directory> _root()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/private-python-v1');
Future<T> _lease<T>(Future<T> Function(Directory) work)async{
 final root=await _root();await root.create(recursive:true);
 final lock=await File('${root.path}/install.lock').open(mode:FileMode.append);var locked=false;
 try{await lock.lock(FileLock.exclusive);locked=true;return await work(root);}finally{if(locked)await lock.unlock();await lock.close();}
}
Future<Map<String,dynamic>> _verify(Directory root)async{
 final dir=Directory('${root.path}/installed');if(await FileSystemEntity.type(dir.path,followLinks:false)!=FileSystemEntityType.directory)throw StateError('AVS専用CPython未導入');
 final receipt=File('${dir.path}/receipt.json');if(await FileSystemEntity.type(receipt.path,followLinks:false)!=FileSystemEntityType.file||await receipt.length()>2*1024*1024)throw StateError('CPython導入記録不正');
 final m=jsonDecode(await receipt.readAsString()) as Map<String,dynamic>,files=m['files'];
 if(m['schema']!=1||files is! Map||files.isEmpty||files.length>20000||!files.containsKey(_hostName)||m['platform']!=platform.environmentEmbeddedPythonPlatform||m['host_kind']!=(_windowsHost?'windows':'native')||(_windowsHost&&!files.containsKey('windows_host.py'))||!RegExp(r'^3\.(10|11|12|13)$').hasMatch('${m['minor']}'))throw StateError('CPython導入記録不一致');
 final sources=m['sources'];if(sources is! Map||sources.length!=_assets.length+1)throw StateError('CPythonソース記録不一致');
 for(final name in [..._assets,'workflow.py']){final data=await rootBundle.load(name=='workflow.py'?'assets/ai_runtime/workflow.py':'assets/embedded_python/$name');if(sha256.convert(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes)).toString()!=sources[name])throw StateError('CPythonランタイムの再構築が必要です');}
 final seen=<String>{};
 await for(final p in dir.list(recursive:true,followLinks:false)){
   if(p is Link)throw StateError('CPython環境のリンクを拒否');if(p is Directory)continue;if(p is! File)throw StateError('CPython環境の不正ファイル');
   final name=_normalizedPath(p.path).substring(_normalizedPath(dir.path).length+1);if(name=='receipt.json')continue;
   if(!files.containsKey(name)||(await sha256.bind(p.openRead()).first).toString()!=files[name])throw StateError('CPython環境が変更されています: $name');seen.add(name);
 }
 if(seen.length!=files.length)throw StateError('CPython環境のファイル不足');return m;
}
class PrivateWorkflowJob {
 Process? _process;bool _cancelled=false;
 void cancel(){_cancelled=true;_process?.kill(ProcessSignal.sigkill);}
 void check(){if(_cancelled)throw StateError('内蔵ワークフロー中断');}
 Future<Map<String,dynamic>> run(Map<String,dynamic> request){
  final op=request['op'];
  Future<Map<String,dynamic>> work()=>_lease((root)=>_invoke(root,'execution',jsonEncode(request),owner:this,timeout:(op=='comfy_source_prepare480'||op=='comfy_frontend_plan481'||op=='comfy_frontend_stage481'||op=='comfy_frontend_serve482')?const Duration(minutes:15):(op is String&&op.startsWith('comfy_registry_'))?const Duration(hours:2):(op=='comfy_dependencies_stage484')?const Duration(hours:2):(op=='comfy_dependencies_status484')?const Duration(minutes:15):(op=='comfy_models_acquire'||op=='comfy_models_plan')?const Duration(hours:12):(op=='torch_install'&&request['torch_profile527']=='cu128')?const Duration(hours:2):(op=='torch_install'||op=='torch_wheels_acquire')?const Duration(minutes:30):null));
  // Third-party graphs may allocate arbitrary amounts; no fake model-size estimate.
  if(op is String&&(op.endsWith('_plan')||op=='import_plan'||(op=='comfy_source_prepare480'||op=='comfy_frontend_plan481'||op=='comfy_frontend_stage481'||op=='comfy_frontend_serve482')))return work();
  return inferenceMemory.runExclusiveSetup('内蔵Python推論・実行',()=>_lease((root)async{
   int? available;try{available=await platform.environmentHostAvailableBytes();}catch(_){}check();
   final nativeTensor=op is String&&(op.startsWith('numpy_')||op.startsWith('torch_'));
   if(available==null||!InferenceMemory.fits(available,(nativeTensor?1024:512)*memoryMiB,0,InferenceMemory.editingHost))debugPrint('内蔵Python推定RAM不足・実行を試行');
   final result=await _invoke(root,'execution',jsonEncode(request),owner:this,timeout:(op=='comfy_source_prepare480'||op=='comfy_frontend_plan481'||op=='comfy_frontend_stage481'||op=='comfy_frontend_serve482')?const Duration(minutes:15):(op is String&&op.startsWith('comfy_registry_'))?const Duration(hours:2):(op=='comfy_dependencies_stage484')?const Duration(hours:2):(op=='comfy_dependencies_status484')?const Duration(minutes:15):(op=='comfy_models_acquire'||op=='comfy_models_plan')?const Duration(hours:12):(op=='torch_install'&&request['torch_profile527']=='cu128')?const Duration(hours:2):(op=='torch_install'||op=='torch_wheels_acquire')?const Duration(minutes:30):null);
   if(op=='torch_install'&&result['pending'] is String){
    if(!_windowsHost||result['installed']!=false)throw StateError('PyTorch導入段階不一致');
    final pending=result['pending'] as String;
    final probe=await _invoke(root,'execution',jsonEncode({...request,'op':'torch_probe_pending','pending':pending}),owner:this,timeout:const Duration(minutes:10));
    check();if(probe['pending']!=pending||(request['torch_profile527']=='cu128'&&probe['gpu_probe527']!=true)||probe['tensor']?['passed']!=true||probe['tensor']?['pytorch_verified']!=true||probe['selected_image_probe']!=true)throw StateError('PyTorch一時環境検査失敗');
    return _invoke(root,'execution',jsonEncode({...request,'op':'torch_commit_pending','pending':pending}),owner:this,timeout:const Duration(minutes:10));
   }
   return result;
  }),check:check);
 }
}
Future<Map<String,dynamic>> _invoke(Directory root,String mode,String request,{PrivateWorkflowJob? owner,Duration? timeout})async{
 final m=await _verify(root),home=await Directory('${root.path}/installed').resolveSymbolicLinks();
 owner?.check();
 final q=mode=='execution'?jsonDecode(request):null;final fileAudio471=q is Map&&q['op']=='torch_custom_execute'&&q['audio_file471']==true;
 final scratch=mode=='execution'?await Directory.systemTemp.createTemp('avs-python-job-'):null;
 late final Process p;
 try{owner?.check();p=await Process.start('$home/$_hostName',_windowsHost?['-I','-S','-B','$home/windows_host.py',mode]:[home,mode],workingDirectory:scratch?.path??home,includeParentEnvironment:false,environment:platform.environmentEmbeddedPythonProcessEnvironment(scratch?.path));}catch(_){if(scratch!=null)await scratch.delete(recursive:true);rethrow;}
 if(owner!=null)owner._process=p;
 final out=BytesBuilder(copy:false),err=<int>[];var overflow=false;
 final drains=Future.wait([p.stdout.forEach((b){if(out.length+b.length>5242880){overflow=true;return;}if(!overflow)out.add(b);}),p.stderr.forEach((b){err.addAll(b.take(8192-err.length));})]);
 try{owner?.check();p.stdin.add(utf8.encode(request));await p.stdin.close().timeout(const Duration(seconds:15));final code=await p.exitCode.timeout(timeout??(fileAudio471?const Duration(minutes:15):mode=='dependencies'?const Duration(minutes:30):mode=='execution'?const Duration(minutes:3):const Duration(seconds:30)));await drains.timeout(const Duration(seconds:5));owner?.check();if(code!=0||overflow)throw StateError('内蔵CPython終了 $code: ${utf8.decode(err,allowMalformed:true)}');
 final result=jsonDecode(utf8.decode(out.takeBytes())) as Map<String,dynamic>;
 if(result['ok']!=true)throw FormatException('${result['error']}');
 if(fileAudio471){
  final outputs=result['outputs'];if(result['audio_file471']!=true||result['audio_executed470']!=true||result['audio_max_seconds471']!=180||outputs is! List||outputs.length!=1||outputs.single is! Map)throw const FormatException('AUDIOファイル実行記録不正');
  final o=outputs.single as Map;final rate=o['sample_rate'],channels=o['channels'],frames=o['frames'],size=o['wav_size471'],digest=o['wav_sha256471'];
  if(o['wav_file471']!='avs-audio471.wav'||o.containsKey('wav')||o.containsKey('wav_bytes471')||rate is! int||rate<8000||rate>48000||channels is! int||channels<1||channels>2||frames is! int||frames<1||frames>rate*180||size is! int||size!=44+frames*channels*2||digest is! String||!RegExp(r'^[a-f0-9]{64}$').hasMatch(digest))throw const FormatException('AUDIOファイル受領情報不正');
  final file=File('${scratch!.path}/avs-audio471.wav');if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await file.length()!=size)throw const FormatException('AUDIOファイル不正');
  // The worker is already stopped. Read only the expected byte count, then verify before cleanup.
  final bytes=await file.openRead(0,size).fold<BytesBuilder>(BytesBuilder(copy:false),(b,v)=>b..add(v));final wav=bytes.takeBytes();owner?.check();
  if(wav.length!=size||await file.length()!=size||sha256.convert(wav).toString()!=digest)throw const FormatException('AUDIOファイル照合失敗');
  o['wav_bytes471']=wav;
 }
 if(mode=='probe'){
 final paths=result['paths'];final minor=m['minor'];if(result['implementation']!='cpython'||result['bits']!=64||result['machine']!=m['machine']||jsonEncode(result['version'])!=jsonEncode(m['version'])||!['isolated','no_site','ignore_environment','no_user_site','resolver','graph'].every((k)=>result[k]==true)||paths is! List||paths.length!=2||!_sameHostPath('${paths[0]}','$home/lib/python$minor')||!_sameHostPath('${paths[1]}','$home/lib/python$minor/lib-dynload'))throw StateError('内蔵CPython実行検査不一致');
 }return result;
 }finally{p.kill(ProcessSignal.sigkill);try{await p.exitCode.timeout(const Duration(seconds:5));}finally{if(owner!=null)owner._process=null;if(scratch!=null&&await scratch.exists())await scratch.delete(recursive:true);}}
}
// A long-lived app-owned process; existing private-runtime lock and inference
// reservation are held until the child is confirmed stopped.
class PrivateComfyBackend483 {
 final _ready=Completer<Uri>();
 final _random=Random.secure();
 Process? _process;Future<void>? _work;bool _closed=false;
 Directory? _scratch532;
 String _diagnostic='';
 Directory? outputRoot528;
 Uri? outputUri528;
 Future<void> get done=>_work??Future<void>.value();
 bool get running=>_process!=null&&!_closed;
 Future<Uri> start(Map<String,dynamic> approved){
  if(_work!=null||_closed)throw StateError('ComfyUIセッションは再利用できません');
  if(!privateWorkflowSupported)throw UnsupportedError('このOSの公式バックエンドは未接続');
  final nonce=List.generate(16,(_)=>_random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
  _work=_run(approved,nonce);
  return _ready.future.timeout(Duration(minutes:approved['torch_profile527']=='cu128'?15:5));
 }
 Future<void> _run(Map<String,dynamic> approved,String nonce)async{
  ExclusiveInferenceLease? reservation;
  try{
   reservation=inferenceMemory.claimExclusive('ComfyUI公式バックエンド');
   await _lease((root)async{
    if(_closed)throw StateError('起動中断');
    await _verify(root);if(_closed)throw StateError('起動中断');
    final home=await Directory('${root.path}/installed').resolveSymbolicLinks();
    final data=approved['manager_approved489']==true?'manager-sessions490/$nonce':'comfy-models-v1';
    outputRoot528=Directory('${root.path}/$data/output');
    final scratch=await Directory.systemTemp.createTemp('avs-comfy-backend483-');_scratch532=scratch;
    Timer? pulse;Process? child;
    try{
     final rid=platform.environmentLlamaRid;
     if(approved['manager_approved489']!=true&&rid!=null){final assets=Directory('${scratch.path}/avs-native532');await assets.create();await stageWhisperAssets532(assets);await stageLlamaProof538(assets);for(final name in ['comfy_whisper532.py','comfy_diffusion533.py','comfy_llama534.py']){final bridge=await rootBundle.loadString('assets/embedded_python/$name');await File('${assets.path}/$name').writeAsString(bridge,flush:true);}for(final name in ['diffusion_job.py','inference_budget.py','llama_job.py']){await File('${assets.path}/$name').writeAsString(await rootBundle.loadString('assets/environment/$name'),flush:true);}}
     final heartbeat=File('${scratch.path}/avs-backend-heartbeat');heartbeat.writeAsStringSync(nonce,flush:true);
     pulse=Timer.periodic(const Duration(seconds:5),(_){try{heartbeat.writeAsStringSync(nonce,flush:true);}catch(_){_process?.kill(ProcessSignal.sigkill);}});
     if(_closed)throw StateError('起動中断');
     child=await Process.start('$home/$_hostName',_windowsHost?['-I','-S','-B','$home/windows_host.py','execution']:[home,'execution'],workingDirectory:scratch.path,includeParentEnvironment:false,environment:platform.environmentEmbeddedPythonProcessEnvironment(scratch.path));
     final p=child;_process=p;
     void logLine(String line){_diagnostic='$_diagnostic\n$line';if(_diagnostic.length>6000)_diagnostic=_diagnostic.substring(_diagnostic.length-6000);}
     final prefix='AVS_COMFY483 $nonce ';
     final drains=Future.wait([p.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((line){
      if(line.startsWith(prefix)){final port=int.tryParse(line.substring(prefix.length));if(port!=null&&port>0&&port<=65535&&!_ready.isCompleted&&!_closed){final uri=Uri.parse('http://127.0.0.1:$port/');outputUri528=uri.replace(queryParameters:{'avs_session':nonce});_ready.complete(uri);}}
      else{logLine(line);}
     }),p.stderr.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach(logLine)]);
     if(_closed)p.kill(ProcessSignal.sigkill);
     else{p.stdin.add(utf8.encode(jsonEncode({...approved,'op':'comfy_backend_start483','nonce':nonce,if(approved['manager_approved489']!=true&&rid!=null)'avs_native_rid532':rid})));await p.stdin.close().timeout(const Duration(seconds:15));}
     final code=await p.exitCode;await drains.timeout(const Duration(seconds:5));
     if(!_closed)throw StateError('公式バックエンド終了 ($code): $_diagnostic');
    }finally{
     pulse?.cancel();if(child!=null){child.kill(ProcessSignal.sigkill);await child.exitCode;}_process=null;
     final active=File('${scratch.path}/avs-native-active532');
     if(await active.exists()){final beat=File('${scratch.path}/avs-backend-heartbeat');if(await beat.exists())await beat.delete();await Future<void>.delayed(const Duration(seconds:16));}
     _scratch532=null;if(await scratch.exists())await scratch.delete(recursive:true);
    }
   });
  }catch(e){if(!_ready.isCompleted)_ready.completeError(e);}
  finally{reservation?.release();if(!_ready.isCompleted)_ready.completeError(StateError('公式バックエンド起動中断'));}
 }
 Future<void> close()async{_closed=true;final scratch=_scratch532;if(scratch!=null){try{await File('${scratch.path}/avs-native-stop532').writeAsString('stop',flush:true);final active=File('${scratch.path}/avs-native-active532');final until=DateTime.now().add(const Duration(seconds:18));while(await active.exists()&&DateTime.now().isBefore(until)){await Future<void>.delayed(const Duration(milliseconds:100));}}catch(_){/* orphan watchdog remains active */}}_process?.kill(ProcessSignal.sigkill);await done;}
}
Future<bool> privateWorkflowPresent()async{if(!privateWorkflowSupported)return false;try{return await _lease((root)async{await _verify(root);return true;});}catch(_){return false;}}
Future<Map<String,dynamic>> runPrivateWorkflow(String request)async=>_lease((root)async=>(await _invoke(root,'compile',request))['recipe'] as Map<String,dynamic>);
Future<void> verifyPrivateWorkflow()async{await _lease((root)=>_invoke(root,'probe','{}'));}
Future<bool> _approve(BuildContext context,String title,String message,{String action='承認して導入'})async=>await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(title:Text(title),content:SingleChildScrollView(child:SelectableText(message)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(action))]))??false;
Future<int> _runTool(String exe,List<String> args,void Function(String) report,{Duration timeout=const Duration(minutes:10),String? cwd})async{
 final p=await Process.start(exe,args,workingDirectory:cwd??Directory.systemTemp.path,runInShell:false);final err=<int>[];
 final drains=Future.wait([p.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((line)=>report(line.length>300?line.substring(0,300):line)),p.stderr.forEach((b){err.addAll(b);if(err.length>8192)err.removeRange(0,err.length-8192);})]);
 try{final code=await p.exitCode.timeout(timeout);await drains.timeout(const Duration(seconds:10));if(code!=0&&code!=42)throw StateError('CPython環境準備失敗 $code: ${utf8.decode(err,allowMalformed:true)}');return code;}finally{p.kill();}
}
Future<bool> setupPrivateWorkflow(BuildContext context)async{
 if(!privateWorkflowSupported)return false;
 try{return await environmentTasks.run<bool>(workflowEnvironment,(report)async{
   // A valid private host requires no system Python or compiler for subsequent runs.
   if(await privateWorkflowPresent()){try{await verifyPrivateWorkflow();return true;}catch(_){/* explicit repair approval below */}}
   if(!context.mounted||!await _approve(context,'内蔵CPythonの導入・修復','承認したCPythonからAVS専用ランタイムを${_windowsHost?'コピーして隔離':'構築'}し、標準ライブラリと旧版依存関係検査を再利用します。既存のPythonパッケージは変更しません。画像推論・外部ComfyUI接続は行いません。'))return null;
   if(!context.mounted)return null;final python=await resolveDesktopPython(context,report);if(python==null||!context.mounted)return null;
   final tools=_windowsHost?<String,String>{}:await resolveBuildTools(context,{'cc'},report);if(tools==null||!context.mounted)return null;
   final stage=await Directory.systemTemp.createTemp('avs-python-assets-');
   try{
    for(final name in _assets){final data=await rootBundle.load('assets/embedded_python/$name');await File('${stage.path}/$name').writeAsBytes(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),flush:true);}
    await File('${stage.path}/workflow.py').writeAsString(await rootBundle.loadString('assets/ai_runtime/workflow.py'),flush:true);
    final script='${stage.path}/install.py',args=['-I','-S','-B',script];
    if(await _runTool(python,[...args,'--sdk'],report)==42){
      final command=platform.environmentEmbeddedPythonSdkInstallCommand(python);
      if(command==null)throw StateError('選択したCPythonに対応する開発SDK（Python.h・共有ライブラリ）がありません');
      if(!context.mounted||!await _approve(context,'CPython開発SDKの導入',command.join(' ')))return null;
      if(await _runTool(command.first,command.sublist(1),report,timeout:const Duration(minutes:20))!=0||await _runTool(python,[...args,'--sdk'],report)!=0)throw StateError('対応するCPython開発SDKを確認できません');
    }
    return await _lease((root)async{report('専用CPythonを構築・実行検査中');if(await _runTool(python,[...args,root.path,_windowsHost?'unused':tools['cc']!,stage.path],report)!=0)throw StateError('CPython SDK不一致');await _invoke(root,'probe','{}');return true;});
   }finally{await stage.delete(recursive:true);}
 })==true;}catch(_){return false;}
}

const wheelEnvironment='ai.workflow.wheels';
/// Wheel acquisition itself never imports packages; execution requires separate approval.
Future<bool> setupPrivateWheelBundle(BuildContext context,{Map<String,dynamic>? numpyDescriptor,Map<String,dynamic>? torchLock,String? defaultRequirements})async{
 if(!privateWorkflowSupported)return false;
 if(!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return false;}
 if(!context.mounted)return false;
 final descriptor=torchLock??numpyDescriptor;
 final prefix=torchLock!=null?'torch_wheels_':numpyDescriptor!=null?'numpy_wheels_':'';
 Map<String,dynamic> request(String op,[Map<String,dynamic> extra=const {}])=>{'op':prefix+op,if(descriptor!=null)'descriptor':descriptor,...extra};
 try{return await environmentTasks.run<bool>(torchLock!=null?torchWheelEnvironment:numpyDescriptor==null?wheelEnvironment:numpyWheelEnvironment,(report)async{
   Map<String,dynamic>? previous;
   try{previous=await _lease((root)=>_invoke(root,'dependencies',jsonEncode(request('verify'))));}catch(_){/* explicit repair below */}
   if(!context.mounted)return null;
   if(previous!=null){
     if(defaultRequirements!=null)return true;
     final reuse=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.af9454a99ceecf01')),content:SingleChildScrollView(child:Text(avsFormat822(context,'format.a8c47c906ad7e886',{'v1': (wheelApprovalDetails(previous!["lock"] as Map)).toString()}))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.c90ce069c6910e0b'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.7fe7c79171ab26e8')))]));
     if(reuse==true)return true;if(reuse==null||!context.mounted)return null;
   }
   String input='';
   final requirements=defaultRequirements??await showDialog<String>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(title:Text(torchLock!=null?avsMessage822(context,'gui.cfe730725ba05d28'):numpyDescriptor==null?avsMessage822(context,'gui.26e4dff128412a5a'):avsMessage822(context,'gui.a7baf80b797f063f')),content:SingleChildScrollView(child:SizedBox(width:420,child:Column(mainAxisSize:MainAxisSize.min,children:[Text(torchLock!=null?avsMessage822(context,'gui.389e8d10f9adc7ae'):numpyDescriptor==null?avsMessage822(context,'gui.bc453c51d73a3624'):avsFormat822(context,'format.0600486bd2071d02',{'v1': (numpyDescriptor["version"]).toString()})),TextField(minLines:3,maxLines:6,maxLength:64000,onChanged:(v)=>input=v,decoration:const InputDecoration(hintText:'packaging==25.0'))]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,input),child: Text(avsMessage822(context,'gui.bd55533ebf4d6576')))]));
   if(requirements==null||requirements.trim().isEmpty||!context.mounted)return null;
   report('PyPI固定版・依存関係探索中');
   final plan=await _lease((root)=>_invoke(root,'dependencies',jsonEncode(request('plan',{'requirements':requirements}))));
   final lock=plan['lock'] as Map<String,dynamic>;
   if(!context.mounted||!await _approve(context,'固定wheelの取得・検証', '${wheelApprovalDetails(lock)}\nPyPIから取得してAVS専用キャッシュに保存します。パッケージコードは実行しません。'))return null;
   report('固定wheel取得・ハッシュ・依存関係検査中');
   final result=await _lease((root)=>_invoke(root,'dependencies',jsonEncode(request('acquire',{'lock':lock}))));
   if(result['validated']!=true||result['cached']!=true||result['executed']!=false)throw StateError('依存wheel検証不一致');
   return true;
 },readyMessage:'取得・依存関係検証成功（コード未実行）')==true;}catch(_){return false;}
}

const wheelExecutionEnvironment='ai.workflow.wheel.import';
List<dynamic> _approvedWheelPackages475(Map lock)=>[...(lock['packages'] as List),if(lock['extensions475'] is Map)...((lock['extensions475'] as Map)['packages'] as List)];
String wheelApprovalDetails(Map lock)=> _approvedWheelPackages475(lock).map((p)=>'${p["name"]} ${p["version"]}\n${p["sha256"]}').join('\n')+(lock['requested_extras477'] is Map ? '\n追加機能: ${jsonEncode(lock["requested_extras477"])}' : '');
Future<bool> approveWheelCode(BuildContext context,Map lock,String purpose)=>_approve(context,'第三者Pythonコードの実行', '$purpose\n\n${wheelApprovalDetails(lock)}\n\nこのコードはAVSと同じ利用者権限で実行されます。ファイルやネットワークへアクセスでき、隔離サンドボックスではありません。配布元・コード・利用条件を信頼できる場合のみ承認してください。',action:'承認して実行');
Future<void> verifyPrivateWheelImport(BuildContext context,{bool numpy=false})async{
 if(!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return;}
 Map<String,dynamic>? descriptor;
 if(numpy){descriptor=await privateNumpyDescriptor();if(descriptor==null){if(!context.mounted||!await setupPrivateNumpy(context))return;descriptor=await privateNumpyDescriptor();}if(descriptor==null)return;}
 final fixed=descriptor;
 final verifyRequest={'op':numpy?'numpy_wheels_verify':'verify',if(fixed!=null)'descriptor':fixed};
 try{await _lease((root)=>_invoke(root,'dependencies',jsonEncode(verifyRequest)));}catch(_){if(!context.mounted||!await setupPrivateWheelBundle(context,numpyDescriptor:fixed))return;}
 if(!context.mounted)return;
 try{await environmentTasks.run<bool>(numpy?numpyWheelExecutionEnvironment:wheelExecutionEnvironment,(report)async{
  String module='';final selected=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:Text(numpy?avsMessage822(context,'gui.f6679006aad694c0'):avsMessage822(context,'gui.43320d1506007593')),content:TextField(onChanged:(v)=>module=v,decoration: InputDecoration(hintText:avsMessage822(context,'gui.f6750b381ef3ce5a'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,module.trim()),child: Text(avsMessage822(context,'gui.2ad5f68a4d55d93b')))]));
  if(selected==null||selected.isEmpty)return null;
  final job=PrivateWorkflowJob(),plan=await job.run({'op':numpy?'numpy_import_plan':'import_plan','module':selected,if(fixed!=null)'descriptor':fixed});final lock=plan['lock'] as Map<String,dynamic>;
  if(!context.mounted||!await approveWheelCode(context,lock,'$selected のインポート検査${fixed==null?"":"\n${_numpyDetails(fixed)}"}'))return null;
  report('専用CPythonでインポート検査中');final result=await job.run({'op':numpy?'numpy_import_check':'import_check','module':selected,'lock':lock,'approved':true,if(fixed!=null)'descriptor':fixed});
  if(result['execution_verified']!=true)throw StateError('インポート検査失敗');return true;
 },readyMessage:'選択したモジュールのインポート検査成功');}catch(_){/* common state reports the failure */}
}
Future<bool> privateWheelsPresent()async{if(!privateWorkflowSupported)return false;try{await _lease((root)=>_invoke(root,'dependencies','{"op":"verify"}'));return true;}catch(_){return false;}}

const numpyEnvironment='ai.workflow.numpy';
const numpyWheelEnvironment='ai.workflow.numpy.wheels';
const numpyWheelExecutionEnvironment='ai.workflow.numpy.wheels.import';
String _numpyDetails(Map descriptor)=>'NumPy ${descriptor["version"]}\n${descriptor["filename"]}\nSHA-256: ${descriptor["sha256"]}\n${((descriptor["size"] as num)/1048576).toStringAsFixed(1)} MiB';
Future<Map<String,dynamic>?> privateNumpyDescriptor()async{
 if(!privateWorkflowSupported)return null;
 try{return (await _lease((root)=>_invoke(root,'dependencies','{"op":"numpy_status"}')))['descriptor'] as Map<String,dynamic>;}catch(_){return null;}
}
Future<bool> setupPrivateNumpy(BuildContext context)async{
 if(!privateWorkflowSupported)return false;
 if(!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return false;}
 if(!context.mounted)return false;
 try{return await environmentTasks.run<bool>(numpyEnvironment,(report)async{
   report('CPython ABI・固定NumPy配布情報を検査中');
   final plan=await _lease((root)=>_invoke(root,'dependencies','{"op":"numpy_plan"}'));
   final descriptor=plan['descriptor'] as Map<String,dynamic>;
   if(!context.mounted||!await _approve(context,'NumPyネイティブ環境の導入・実演算検査','${_numpyDetails(descriptor)}\n\n${plan["cached"]==true?"検証済みwheelを再利用します。":"公式PyPIから固定版を取得します。"}\n利用条件: https://numpy.org/doc/stable/license.html\nネイティブコードをAVSと同じ利用者権限で実行します。隔離サンドボックスではありません。行列・線形方程式・画像テンソルを検査し、ジョブ終了時に解放します。PyTorch・拡散推論は対象外です。',action:'承認して導入・検査'))return null;
   report('NumPy取得・整合性・実演算検査中');
   final job=PrivateWorkflowJob();environmentTasks.setCancellation(numpyEnvironment,job.cancel);
   late final Map<String,dynamic> result;try{result=await job.run({'op':'numpy_install','descriptor':descriptor,'approved':true});}finally{environmentTasks.setCancellation(numpyEnvironment,null);}
   if(result['installed']!=true||result['numeric']?['loadability_verified']!=true||result['tensor']?['passed']!=true||result['selected_image_probe']!=true)throw StateError('NumPy実演算検査不一致');
   return true;
 },readyMessage:'NumPy数値・IMAGEテンソル実行検査成功（PyTorch未対応）')==true;}catch(_){return false;}
}
Future<bool> setupNumpyWheelBundle(BuildContext context)async{
 if(!privateWorkflowSupported)return false;
 if(!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return false;}
 var descriptor=await privateNumpyDescriptor();
 if(descriptor==null){if(!context.mounted||!await setupPrivateNumpy(context))return false;descriptor=await privateNumpyDescriptor();}
 if(descriptor==null||!context.mounted)return false;
 return setupPrivateWheelBundle(context,numpyDescriptor:descriptor);
}
Future<Map<String,dynamic>?> prepareNumpyGraph(BuildContext context,Map<String,dynamic> graph,{String module='',Map<String,dynamic>? images,int mixedEdge451=128})async{
 var descriptor=await privateNumpyDescriptor();
 if(descriptor==null){if(!context.mounted||!await setupPrivateNumpy(context))return null;descriptor=await privateNumpyDescriptor();}
 if(descriptor==null||!context.mounted)return null;
 if(module.isNotEmpty){
   final job=PrivateWorkflowJob();
   try{await _lease((root)=>_invoke(root,'dependencies',jsonEncode({'op':'numpy_wheels_verify','descriptor':descriptor})));}
   catch(_){if(!context.mounted||!await setupPrivateWheelBundle(context,numpyDescriptor:descriptor))return null;}
   final plan=await job.run({'op':'numpy_custom_plan','descriptor':descriptor,'workflow':graph,'module':module,if(images!=null)'images':images,if(mixedEdge451!=128)'mixed_edge451':mixedEdge451});
   final lock=plan['lock'] as Map<String,dynamic>;
   if(mixedEdge451!=128&&plan['mixed_edge451']!=mixedEdge451)throw const FormatException('混在IMAGE計画寸法不一致');
   if(!context.mounted||!await approveWheelCode(context,lock,'$module のNumPy IMAGEカスタムノード実行\n${_numpyDetails(descriptor)}\nCPU float32 BHWC・最大${mixedEdge451}×${mixedEdge451}・batch=1。混在IMAGEは最大4出力・合計1,048,576画素。PyTorch・拡散推論非対応。'))return null;
   return {'op':'numpy_custom_execute','workflow':graph,'descriptor':descriptor,'module':module,'lock':lock,'approved':true,if(images!=null)'images':images,if(mixedEdge451!=128)'mixed_edge451':mixedEdge451};
 }
 if(!await _approve(context,'NumPy IMAGE互換ノード実行','${_numpyDetails(descriptor)}\n\n承認済みNumPyネイティブコードをAVS権限で実行します。標準IMAGE・選択画像・分岐・ブレンド・CPU float32 BHWC・最大1024×1024・入出力各合計1,048,576画素・batch=1。この標準ノード実行ではPyTorch／拡散モデルは未対応です。',action:'承認して実行'))return null;
 return {'op':images==null?'numpy_graph':'numpy_pixel_graph','workflow':graph,if(images!=null)'images':images,'descriptor':descriptor,'approved':true};
}

const torchEnvironment='ai.workflow.torch.cpu';
bool get privateTorchSupported=>privateWorkflowSupported&&const ['linux-x64','linux-arm64','win-x64','osx-arm64'].contains(platform.environmentLlamaRid);
Future<Map<String,dynamic>?> privateTorchLock({bool cuda527=false})async{
 if(!privateTorchSupported)return null;
 try{return (await _lease((root)=>_invoke(root,'dependencies',jsonEncode({'op':'torch_status',if(cuda527)'torch_profile527':'cu128'}))))['lock'] as Map<String,dynamic>;}catch(_){return null;}
}
String _torchDetails(Map<String,dynamic> lock)=>(lock['packages'] as List).map((p)=>'${p["name"]} ${p["version"]}\n${p["filename"]}\nSHA-256: ${p["sha256"]}').join('\n\n');
Future<bool> setupPrivateTorch(BuildContext context,{bool cuda527=false})async{
 if(cuda527&&platform.environmentLlamaRid!='win-x64')return false;
 if(!privateTorchSupported)return false;
 if(!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return false;}
 if(!context.mounted)return false;
 try{return await environmentTasks.run<bool>(torchEnvironment,(report)async{
  report('${cuda527?'CUDA 12.8':'CPU'} PyTorch・固定依存関係の配布情報を照合中');
  final plan=await _lease((root)=>_invoke(root,'dependencies',jsonEncode({'op':'torch_plan',if(cuda527)'torch_profile527':'cu128'})));
  final lock=plan['lock'] as Map<String,dynamic>;
  if(!context.mounted||!await _approve(context,'${cuda527?'CUDA 12.8':'CPU'} PyTorchの導入・実演算検査','${cuda527?'Windows/Linux x64 NVIDIA CUDA 12.8・空きWindows 20 GiB / Linux 35 GiB以上。CPU版とは別の保管庫に取得します。GPU検査失敗時は有効化しません。':'Windows x64・Linux x64/ARM64・macOS Apple Silicon・空き5 GiB以上。'} CPython 3.11〜3.13。PyTorch公式wheelとPyPI固定依存を取得・検証します。ネイティブコードはAVSと同じ権限で実行します（サンドボックスではありません）。\n利用条件: https://github.com/pytorch/pytorch/blob/main/LICENSE\n\n${_torchDetails(lock)}',action:'承認して導入・検査'))return null;
  report('${cuda527?'CUDA':'CPU'} PyTorch取得・展開・テンソル実演算検査中');
  final job=PrivateWorkflowJob();environmentTasks.setCancellation(torchEnvironment,job.cancel);
   late final Map<String,dynamic> result;try{result=await job.run({'op':'torch_install','lock':lock,'approved':true,if(cuda527)'torch_profile527':'cu128'});}finally{environmentTasks.setCancellation(torchEnvironment,null);}
  if(result['installed']!=true||(cuda527&&result['gpu_probe527']!=true)||result['tensor']?['pytorch_verified']!=true||result['tensor']?['passed']!=true||result['selected_image_probe']!=true)throw StateError('PyTorch実演算検査不一致');
  return true;
 },readyMessage:cuda527?'CUDA実演算検査成功（実モデル未検証）':'CPU PyTorchテンソル検査成功（拡散モデル非対応）')==true;}catch(_){return false;}
}
const torchMetalEnvironment='ai.workflow.torch.mps';
bool get privateTorchMetalSupported=>privateTorchSupported&&platform.environmentLlamaRid=='osx-arm64';
Future<bool> setupPrivateTorchMetal(BuildContext context)async{
 if(!privateTorchMetalSupported)return false;
 var lock=await privateTorchLock();
 if(lock==null){if(!context.mounted||!await setupPrivateTorch(context))return false;lock=await privateTorchLock();}
 if(lock==null||!context.mounted)return false;
 final fixed=lock;
 if(!await _approve(context,'PyTorch Metal実演算検査','既存の固定PyTorch環境でMetal (MPS) float32演算を行います。CPUへの自動切替なし・標準IMAGEのみ。\n\n${_torchDetails(fixed)}',action:'承認して検査'))return false;
 try{return await environmentTasks.run<bool>(torchMetalEnvironment,(report)async{
  final job=PrivateWorkflowJob();environmentTasks.setCancellation(torchMetalEnvironment,job.cancel);
  try{report('Metalデバイス・テンソル実演算検査中');final result=await job.run({'op':'torch_device_probe','device':'mps','lock':fixed,'approved':true});
   final tensor=result['tensor'];if(result['executed']!=true||result['tensor_device']!='mps'||tensor is! Map||tensor['device']!='mps'||tensor['passed']!=true||tensor['pytorch_verified']!=true||tensor['comfy_tensor_nodes_verified']!=true||result['selected_image_probe']!=true)throw StateError('Metal実演算検査不一致');return true;
  }finally{environmentTasks.setCancellation(torchMetalEnvironment,null);}
 },readyMessage:'Metalテンソル実演算検査成功（標準IMAGEのみ）')==true;}catch(_){return false;}
}
Future<Map<String,dynamic>?> prepareTorchGraph(BuildContext context,Map<String,dynamic> graph,{String module='',Map<String,dynamic>? images,int mixedEdge451=128})async{
 var lock=await privateTorchLock();
 if(lock==null){if(!context.mounted||!await setupPrivateTorch(context))return null;lock=await privateTorchLock();}
 if(lock==null||!context.mounted)return null;
 if(module.isNotEmpty){
   final audio470=graph.values.any((n)=>n is Map&&n['class_type']=='SaveAudio');
   final mixed453=graph.values.any((n)=>n is Map&&['ImageScale','ImageScaleBy','AVSLoadImage','AVSBlendSolidImages'].contains(n['class_type']));
   final device453=(mixed453||audio470)&&privateTorchMetalSupported?await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:Text(audio470?avsMessage822(context,'gui.b1d59b8638907750'):avsMessage822(context,'gui.e437a5392dcd0c2f')),content: Text(avsMessage822(context,'gui.123ea5b219556611')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,'cpu'),child:const Text('CPU')),TextButton(onPressed:()=>Navigator.pop(ctx,'mps'),child: Text(avsMessage822(context,'gui.f06a9c83aac4d679')))])):'cpu';
   if(device453==null||!context.mounted)return null;
   final job=PrivateWorkflowJob();
   try{await _lease((root)=>_invoke(root,'dependencies',jsonEncode({'op':'torch_wheels_verify','descriptor':lock})));}
   catch(_){if(!context.mounted||!await setupPrivateWheelBundle(context,torchLock:lock))return null;}
   final plan=await job.run({'op':'torch_custom_plan','descriptor':lock,'workflow':graph,'module':module,if(audio470)'audio_file471':true,if(device453=='mps')'device':device453,if(images!=null)'images':images,if(mixedEdge451!=128)'mixed_edge451':mixedEdge451});
   final wheels=plan['lock'] as Map<String,dynamic>;
   if(audio470&&(plan['audio_contract470']!=true||plan['audio_file471']!=true||plan['audio_max_seconds471']!=180||plan['audio_requested_device474']!=device453))throw const FormatException('AUDIO計画不一致');
   if(mixed453&&plan['mixed_requested_device453']!=device453)throw const FormatException('混在IMAGE演算器計画不一致');
   if(mixedEdge451!=128&&plan['mixed_edge451']!=mixedEdge451)throw const FormatException('混在IMAGE計画寸法不一致');
   if(!context.mounted||!await approveWheelCode(context,wheels,'$module のPyTorch $device453 ${audio470?"AUDIO":"IMAGE"}カスタムノード実行\n${_torchDetails(lock)}\n${audio470?"$device453 float32 AUDIO・最大180秒・8〜48kHz・1〜2ch・単一WAVファイル出力（実行上限15分）。波形とLATENTは指定デバイス上に必要です。":"$device453 float32 BHWC・最大${mixedEdge451}×${mixedEdge451}・batch=1。混在IMAGEは最大4出力・合計1,048,576画素。MetalではCPUへの自動切替なし。"} 拡散推論非対応。'))return null;
   return {'op':'torch_custom_execute','workflow':graph,'descriptor':lock,'module':module,'lock':wheels,'approved':true,if(images!=null)'images':images,if(mixedEdge451!=128)'mixed_edge451':mixedEdge451,if(device453=='mps')'device':device453,if(audio470)'audio_file471':true};
 }
 final device=platform.environmentLlamaRid=='osx-arm64'?await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.341b817eb540f09c')),content: Text(avsMessage822(context,'gui.fdf7dd0483aa8076')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),TextButton(onPressed:()=>Navigator.pop(ctx,'cpu'),child:const Text('CPU')),FilledButton(onPressed:()=>Navigator.pop(ctx,'mps'),child:const Text('Metal'))])):'cpu';
 if(device==null||!context.mounted)return null;
 if(!await _approve(context,'PyTorch IMAGE互換ノード実行','承認済みPyTorch ($device) をAVS権限で実行します。標準IMAGE・選択画像・分岐・ブレンド・最大4出力・float32 BHWC・最大1024×1024・入出力各合計1,048,576画素・batch=1。Metalは実演算検査後のみ利用し、CPUに自動切替しません。拡散モデルは未対応です。\n\n${_torchDetails(lock)}',action:'承認して実行'))return null;
 return {'op':images==null?'torch_graph':'torch_pixel_graph','workflow':graph,if(images!=null)'images':images,'lock':lock,'approved':true,'device':device};
}

const torchWheelEnvironment='ai.workflow.torch.wheels';
const torchWheelExecutionEnvironment='ai.workflow.torch.wheels.import';
Future<bool> setupTorchWheelBundle(BuildContext context)async{
 if(!privateTorchSupported)return false;
 var lock=await privateTorchLock();
 if(lock==null){if(!context.mounted||!await setupPrivateTorch(context))return false;lock=await privateTorchLock();}
 if(lock==null||!context.mounted)return false;
 return setupPrivateWheelBundle(context,torchLock:lock);
}
Future<void> verifyTorchWheelImport(BuildContext context)async{
 if(!privateTorchSupported)return;
 var runtime=await privateTorchLock();
 if(runtime==null){if(!context.mounted||!await setupPrivateTorch(context))return;runtime=await privateTorchLock();}
 final fixed=runtime;if(fixed==null||!context.mounted)return;
 try{await _lease((root)=>_invoke(root,'dependencies',jsonEncode({'op':'torch_wheels_verify','descriptor':fixed})));}
 catch(_){if(!context.mounted||!await setupPrivateWheelBundle(context,torchLock:fixed))return;}
 if(!context.mounted)return;
 try{await environmentTasks.run<bool>(torchWheelExecutionEnvironment,(report)async{
  String module='';final selected=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.1b5cf04304515f65')),content:TextField(onChanged:(v)=>module=v,decoration: InputDecoration(hintText:avsMessage822(context,'gui.f6750b381ef3ce5a'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,module.trim()),child: Text(avsMessage822(context,'gui.2ad5f68a4d55d93b')))]));
  if(selected==null||selected.isEmpty)return null;
  final job=PrivateWorkflowJob(),plan=await job.run({'op':'torch_import_plan','module':selected,'descriptor':fixed});final lock=plan['lock'] as Map<String,dynamic>;
  if(!context.mounted||!await approveWheelCode(context,lock,'$selected のインポート検査\n${_torchDetails(fixed)}'))return null;
  report('専用CPython・PyTorchでインポート検査中');final result=await job.run({'op':'torch_import_check','module':selected,'descriptor':fixed,'lock':lock,'approved':true});
  if(result['execution_verified']!=true)throw StateError('インポート検査失敗');return true;
 },readyMessage:'PyTorch依存モジュール実行検査成功');}catch(_){/* common state reports failure */}
}

// Catalogue inspection is third-party execution, not a passive file read.
Future<Map<String,dynamic>?> customCatalog466(BuildContext context,String module,{required bool numpy,required bool torch})async{
 if(!privateWorkflowSupported||module.isEmpty)return null;
 if(!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return null;}
 Map<String,dynamic>? fixed;
 if(torch){fixed=await privateTorchLock();if(fixed==null){if(!context.mounted||!await setupPrivateTorch(context))return null;fixed=await privateTorchLock();}}
 else if(numpy){fixed=await privateNumpyDescriptor();if(fixed==null){if(!context.mounted||!await setupPrivateNumpy(context))return null;fixed=await privateNumpyDescriptor();}}
 if((numpy||torch)&&fixed==null||!context.mounted)return null;
 final prefix=torch?'torch_':numpy?'numpy_':'';
 final job=PrivateWorkflowJob();
 try{await job.run({'op':prefix.isEmpty?'verify':'${prefix}wheels_verify',if(fixed!=null)'descriptor':fixed});}
 catch(_){if(!context.mounted||!await setupPrivateWheelBundle(context,numpyDescriptor:numpy?fixed:null,torchLock:torch?fixed:null))return null;}
 final plan=await job.run({'op':'${prefix}import_plan','module':module,if(fixed!=null)'descriptor':fixed});
 final lock=plan['lock'] as Map<String,dynamic>;
 if(!context.mounted||!await approveWheelCode(context,lock,'$module のノード一覧・INPUT_TYPES取得（第三者コード実行）'))return null;
 final result=await job.run({'op':'${prefix}import_check','module':module,'lock':lock,'approved':true,'catalog466':true,if(fixed!=null)'descriptor':fixed});
 if(result['execution_verified']!=true||result['module']!=module||result['catalog466'] is! Map)throw const FormatException('カスタムノード一覧の応答不正');
 return Map<String,dynamic>.from(result['catalog466'] as Map);
}

// Re-resolve the previously approved requirements against current PyPI releases.
// Approval is bound to the new complete wheel lock; acquisition never imports code.
Future<bool> updateTorchWheelBundle478(BuildContext context)async{
 if(!privateTorchSupported)return false;
 if(!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return false;}
 final fixed=await privateTorchLock();if(fixed==null||!context.mounted)return false;
 final job=PrivateWorkflowJob();
 return await environmentTasks.run<bool>(torchWheelEnvironment,(report)async{
  report('登録済み依存の最新版を探索中');
  final previous=await job.run({'op':'torch_wheels_verify','descriptor':fixed});
  if(!context.mounted)return null;
  final old=previous['lock'] as Map;
  if(old['requirements478'] is! String)throw StateError('旧版の依存記録です。先にカスタムノードの依存を登録し直してください。');
  environmentTasks.setCancellation(torchWheelEnvironment,job.cancel);
  try{
   final planned=await job.run({'op':'torch_wheels_update_plan','descriptor':fixed});
   final lock=planned['lock'] as Map;
   if(planned['unchanged478']==true)return true;
   if(!context.mounted||!await _approve(context,'カスタムノード依存の更新', '${wheelApprovalDetails(lock)}\n登録済み制約内の更新です。取得時に第三者コードは実行しません。',action:'承認して更新'))return null;
   job.check();report('新しい依存wheelを取得・照合中');
   final result=await job.run({'op':'torch_wheels_acquire','descriptor':fixed,'lock':lock,'previous478':old});
   if(result['validated']!=true||result['cached']!=true||result['executed']!=false)throw StateError('依存更新の照合失敗');
   return true;
  }finally{environmentTasks.setCancellation(torchWheelEnvironment,null);}
 },readyMessage:'依存関係の更新確認・検証完了（コード未実行）')==true;
}

const comfyModelsEnvironment478='ai.workflow.models478';
Future<void> acquireComfyModels478(BuildContext context,Map<String,dynamic> source)async{
 final mobile=platform.bundledWorkflowSupported;
 if(mobile?!bundledWorkflowAvailable:!privateWorkflowSupported)throw UnsupportedError('内蔵Pythonが必要です');
 if(!mobile&&!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return;}
 if(!context.mounted)return;
 final job=PrivateWorkflowJob();
 await environmentTasks.run<bool>(comfyModelsEnvironment478,(report)async{
  Future<Map<String,dynamic>> run(Map<String,dynamic> request)=>mobile?runMobileModelTransfer509(request,report:report):job.run(request);
  final plan=await run({'op':'comfy_models_plan','workflow':source});
  final rows=List<Map<String,dynamic>>.from((plan['models'] as List).map((v)=>Map<String,dynamic>.from(v as Map)));
  if(!context.mounted)return null;
  if(rows.isEmpty)throw StateError('モデルの取得情報（models）がありません。公式テンプレートのJSONを選択してください。');
  final descriptions=rows.map((m)=>'${m['directory']}/${m['name']}\n${m['state']}\n${m['url']??"URLなし"}\n${m['sha256']??"配布元ハッシュなし・未検証"}').join('\n\n');
  final missing=rows.where((m)=>m['state']=='missing').length;
  if(!await _approve(context,'不足モデルの取得 ($missing 件)', '$descriptions\n\nComfyUI用の内部モデル保管庫に保存します。既存ファイルは上書きしません。モデルの実行対応とは別です。配布元と利用条件を確認してください。',action:missing>0?'不足モデルを一括取得':'閉じる'))return null;
  if(missing==0)return true;
  if(!mobile)environmentTasks.setCancellation(comfyModelsEnvironment478,job.cancel);
  try{
   report('不足モデルを取得中（大容量ファイル対応）');
   final models=rows.map((m)=>Map<String,dynamic>.from(m)..remove('state')).toList();
   final result=await run({'op':'comfy_models_acquire','workflow':source,'models':models,'approved':true});
   if(!context.mounted)return true;
   final states=(result['models'] as List).map((m)=>'${m['name']}: ${m['state']}').join('\n');
   await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.cb6e19559d581366')),content:SingleChildScrollView(child:Text(states)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));
   return true;
  }finally{environmentTasks.setCancellation(comfyModelsEnvironment478,null);}
 },readyMessage:'モデルファイル確認完了（推論未検証）');
}
