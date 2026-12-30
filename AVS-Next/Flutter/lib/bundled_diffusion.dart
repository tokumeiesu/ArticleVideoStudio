import 'avs_language822.dart';
import 'package:file_selector/file_selector.dart';
import 'local_gguf322.dart';
import 'environment_transfer_recovery.dart';
// Reuse Foundation SD descriptor/graph contract and the existing mobile LLM
// resumable transport; executable code is installed only by the signed application.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:crypto/crypto.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'bundled_diffusion_runtime.dart';
import 'environment_tasks.dart';
import 'audio_jobs.dart';
import 'inference_memory.dart';
import 'platform/native_library.dart' as platform;

const mobileDiffusionModelEnvironment='diffusion.model';
const _models={'Comfy-Org/stable-diffusion-1.5':'v1-5-pruned-emaonly-fp16.safetensors','stable-diffusion-v1-5/stable-diffusion-v1-5':'v1-5-pruned-emaonly.safetensors'};
const _hosts={'huggingface.co','cdn-lfs-us-1.hf.co','cdn-lfs-eu-1.hf.co','us.aws.cdn.hf.co','us.gcp.cdn.hf.co','cas-bridge.xethub.hf.co','cas-bridge.xethub-eu.hf.co'};
bool _busy=false;
class MobileDiffusionCancel {
 bool cancelled=false;HttpClient? client;File? marker;
 void stop(){cancelled=true;client?.close(force:true);try{marker?.writeAsStringSync('cancel',flush:true);}catch(_){/* discard result even if marker fails */}}
 void check(){if(cancelled)throw StateError('画像生成・導入を中断しました');}
}
Future<Directory> _root()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/diffusion/bundled289');
Map<String,dynamic> _validate(Object? value){
 if(value is Map&&value['source']=='local'){
  if(value.length!=4||value['file'] is! String||!(value['file'] as String).toLowerCase().endsWith('.safetensors')||value['sha'] is! String||!RegExp(r'^[0-9a-f]{64}$').hasMatch(value['sha'] as String)||value['size'] is! int||value['size']<16)throw const FormatException('ローカルsafetensors記録不正');
  return Map<String,dynamic>.from(value);
 }

 if(value is! Map||!_models.containsKey(value['repo'])||_models[value['repo']]!=value['file']||!const {'creativeml-openrail-m','openrail'}.contains(value['license'])||value['revision'] is! String||!RegExp(r'^[0-9a-f]{40}$').hasMatch(value['revision'] as String)||value['sha'] is! String||!RegExp(r'^[0-9a-f]{64}$').hasMatch(value['sha'] as String)||value['size'] is! int||value['size']<16)throw const FormatException('SDチェックポイント配布情報不正');
 return Map<String,dynamic>.from(value);
}
Map<String,dynamic> _descriptor(Object? raw,String repo,String file){
 if(raw is! Map||raw['id']!=repo||(raw['private']??false)!=false||(raw['gated']??false)!=false||(raw['disabled']??false)!=false||raw['siblings'] is! List)throw const FormatException('公開モデル配布情報不正');
 final rows=(raw['siblings'] as List).where((r)=>r is Map&&r['rfilename']==file).toList();
 if(rows.length!=1||rows.single['lfs'] is! Map||raw['cardData'] is! Map)throw const FormatException('固定safetensors情報なし');
 final lfs=rows.single['lfs'] as Map;
 return _validate({'repo':repo,'file':file,'license':raw['cardData']['license'],'revision':raw['sha'],'sha':lfs['sha256'],'size':lfs['size']});
}
File _model(Directory root,Map<String,dynamic> spec)=>File('${root.path}/${spec['sha']}.safetensors');
Future<bool> _valid(File file,Map<String,dynamic> spec)async{
 if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await file.length()!=spec['size'])return false;
 final f=await file.open();try{final bytes=await f.read(9);if(bytes.length!=9||bytes[8]!=123)return false;final length=ByteData.sublistView(bytes).getUint64(0,Endian.little);if(length<2||length>100000000||length>(spec['size'] as int)-8)return false;}finally{await f.close();}
 return (await sha256.bind(file.openRead()).first).toString()==spec['sha'];
}
Future<Map<String,dynamic>?> _selected(Directory root,{bool video444=false})async{
 try{final f=File('${root.path}/${video444?'video-selection444.json':'model-selection.json'}');if(await FileSystemEntity.type(f.path,followLinks:false)!=FileSystemEntityType.file||await f.length()>16384)return null;
 final record=jsonDecode(await f.readAsString());if(record is! Map||record['abi']!=289||(video444&&record['model'] is Map&&record['model']['source']!='local'))return null;final backend=record['backend']??'cpu';if(backend!='cpu'&&backend!=platform.environmentDiffusionGpuBackend)return null;return {'model':_validate(record['model']),'backend':backend};}catch(_){return null;}
}
Future<String> bundledDiffusionSelectedBackend()async=>((await _selected(await _root()))?['backend'] as String?) ?? 'cpu';
Future<bool> bundledDiffusionModelPresent({String? alias})async{
 try{final root=await _root(),selection=await _selected(root),spec=selection?['model'] as Map<String,dynamic>?;return spec!=null&&(alias==null||spec['file']==alias)&&await FileSystemEntity.type(_model(root,spec).path,followLinks:false)==FileSystemEntityType.file&&await _model(root,spec).length()==spec['size'];}catch(_){return false;}
}
Future<Map<String,dynamic>> _discover(MobileDiffusionCancel cancel,String? alias,void Function(String) report)async{
 final errors=<String>[];
 for(final entry in _models.entries){if(alias!=null&&entry.value!=alias)continue;cancel.check();
  try{return await retrySetupTransfer(()=>_discoverOnce(cancel,entry.key,entry.value),check:cancel.check,report:report);}catch(e){cancel.check();errors.add('$e');}
 }
 throw StateError('SDチェックポイント取得情報なし: ${errors.join(' / ')}');
}
Future<Map<String,dynamic>> _discoverOnce(MobileDiffusionCancel cancel,String repo,String file)async{
 final client=HttpClient()..connectionTimeout=const Duration(seconds:30)..autoUncompress=false;cancel.client=client;
 try{final req=await client.getUrl(Uri.https('huggingface.co','/api/models/$repo',{'blobs':'true'})).timeout(const Duration(seconds:30));req.followRedirects=false;req.headers.set('Accept-Encoding','identity');final r=await req.close().timeout(const Duration(seconds:30));if(r.statusCode!=200)throw SetupHttpError('SD metadata',r.statusCode);final data=<int>[];await for(final bytes in r.timeout(const Duration(seconds:30))){cancel.check();if(data.length+bytes.length>8*1024*1024)throw const FormatException('SD metadata上限');data.addAll(bytes);}cancel.check();return _descriptor(jsonDecode(utf8.decode(data)),repo,file);}finally{cancel.client=null;client.close(force:true);}
}
Future<File> _fetch(Directory root,Map<String,dynamic> spec,void Function(String) report,MobileDiffusionCancel cancel)=>
 retrySetupTransfer(()=>_fetchOnce(root,spec,report,cancel),check:cancel.check,report:report);
Future<File> _fetchOnce(Directory root,Map<String,dynamic> spec,void Function(String) report,MobileDiffusionCancel cancel)async{
 cancel.check();
 final target=_model(root,spec);if(await _valid(target,spec)){cancel.check();return target;}
 final targetType=await FileSystemEntity.type(target.path,followLinks:false);if(targetType!=FileSystemEntityType.file&&targetType!=FileSystemEntityType.notFound)throw StateError('不正なモデルキャッシュ');
 final part=File('${target.path}.part');final type=await FileSystemEntity.type(part.path,followLinks:false);if(type!=FileSystemEntityType.notFound&&type!=FileSystemEntityType.file)throw StateError('不正な途中ファイル');
 var offset=await part.exists()?await part.length():0;if(offset>(spec['size'] as int)){await part.delete();offset=0;}
 if(offset<(spec['size'] as int)){
  final client=HttpClient()..connectionTimeout=const Duration(seconds:30)..autoUncompress=false;
  cancel.client=client;
  try{
   cancel.check();final initial=Uri.https('huggingface.co','/${spec['repo']}/resolve/${spec['revision']}/${spec['file']}');var uri=initial;HttpClientResponse? response;
   for(var i=0;i<=6;i++){
    cancel.check();
    if(uri.scheme!='https'||!_hosts.contains(uri.host)||uri.port!=443||uri.userInfo.isNotEmpty||(uri.host==initial.host&&uri.path!=initial.path))throw StateError('モデル配布先が許可範囲外');
    final request=await client.getUrl(uri).timeout(const Duration(seconds:30));request.followRedirects=false;request.headers.set('Accept-Encoding','identity');if(offset>0)request.headers.set('Range','bytes=$offset-');
    final r=await request.close().timeout(const Duration(seconds:30));if([301,302,303,307,308].contains(r.statusCode)){final location=r.headers.value('location');if(location==null||i==6)throw StateError('モデル転送先不正');await r.drain<void>().timeout(const Duration(seconds:10));uri=uri.resolve(location);continue;}response=r;break;
   }
   final r=response;if(r==null)throw StateError('モデル応答なし');
   if(r.statusCode==206){if(r.headers.value('content-range')!='bytes $offset-${(spec['size'] as int)-1}/${(spec['size'] as int)}')throw StateError('モデル再開位置不一致');}
   else if(r.statusCode==200){offset=0;}else{if(r.statusCode==416&&offset>0)await part.delete();throw SetupHttpError('モデル',r.statusCode);}
   if(r.contentLength>=0&&r.contentLength!=(spec['size'] as int)-offset)throw StateError('モデル応答容量不一致');
   final out=await part.open(mode:offset==0?FileMode.write:FileMode.append);var count=offset,last=-1;
   try{await for(final bytes in r.timeout(const Duration(seconds:30))){cancel.check();count+=bytes.length;if(count>(spec['size'] as int))throw StateError('モデル容量上限');await out.writeFrom(bytes);final pct=count*100~/(spec['size'] as int);if(pct!=last){last=pct;report('モデル取得中 $pct%');}}await out.flush();}finally{await out.close();}
   if(count!=(spec['size'] as int))throw const SetupIncompleteTransfer('取得未完了・次回再開可能');
  }finally{cancel.client=null;client.close(force:true);}
 }
 cancel.check();if(!await _valid(part,spec)){if(await part.exists())await part.delete();throw StateError('モデルSHA-256不一致');}
 cancel.check();return publishVerifiedSetupFile(part,target,check:cancel.check);
}
// Exact desktop graph request contract; no implicit GPU fallback.
void _checkRequest(Map<String,dynamic> d,{bool video=false}){
 const base={'prompt','negative','width','height','steps','seed'},extra={'model','cfg','sampler','scheduler'};final graph=d.containsKey('model'),allowed={...base,if(graph)...extra};
 if(d.length!=allowed.length||!d.keys.every(allowed.contains))throw const FormatException('画像生成要求不正');
 for(final k in ['prompt','negative']){final v=d[k];if(v is! String||utf8.encode(v).length>8192||v.contains(RegExp(r'[\x00<>\[\]]')))throw const FormatException('プロンプト不正');}
 if((d['prompt'] as String).trim().isEmpty)throw const FormatException('プロンプトなし');
 for(final k in ['width','height','steps','seed']){if(d[k] is! int)throw const FormatException('生成数値不正');}
 for(final k in ['width','height']){final v=d[k] as int;if(v<256||v>(video?512:1024)||v%64!=0)throw const FormatException('画像寸法不正');}
 if((d['steps'] as int)<1||(d['steps'] as int)>(video?30:60)||(d['seed'] as int)<0)throw const FormatException('生成数値上限');
 if(graph){final cfg=d['cfg'];if(!_models.containsValue(d['model'])||cfg is! num||!cfg.isFinite||cfg<1||cfg>20||!const ['euler','euler_a'].contains(d['sampler'])||!const ['discrete','karras'].contains(d['scheduler']))throw const FormatException('グラフサンプリング不正');}
}
typedef _NativeJob=Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Int32,Int32,Int32,Int64,Int32,Int32,Float,Int32,Int32,Pointer<Utf8>,Int32);
typedef _DartJob=int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,int,int,int,int,int,int,double,int,int,Pointer<Utf8>,int);
typedef _NativeJob290=Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Int32,Int32,Int32,Int64,Int32,Int32,Float,Int32,Int32,Pointer<Utf8>,Int32);
typedef _DartJob290=int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,int,int,int,int,int,int,double,int,int,Pointer<Utf8>,int);
void _nativeRun(String model,String output,String marker,Map<String,dynamic> d,int threads,String backend,String? playPath){
 if(probeBundledDiffusionRuntime(backend,playPath)!=backend)throw StateError('バックエンド不一致');
 final lib=openPreparedBundledDiffusion(backend,playPath);
 final args=[model,d['prompt'] as String,d['negative'] as String,output,marker].map((s)=>s.toNativeUtf8()).toList(),error=calloc<Uint8>(4096).cast<Utf8>();
 final policy=backend.toNativeUtf8();
 try{final w=d['width'] as int,h=d['height'] as int,steps=d['steps'] as int,seed=d['seed'] as int,graph=d.containsKey('model')?1:0,cfg=(d['cfg'] as num?)?.toDouble()??7.0,sampler=d['sampler']=='euler_a'?1:0,scheduler=d['scheduler']=='karras'?1:0;
 final rc=platform.bundledDiffusionJobAbi(backend)==290?lib.lookupFunction<_NativeJob290,_DartJob290>('avs_diffusion_job290')(args[0],args[1],args[2],args[3],args[4],policy,w,h,steps,seed,threads,graph,cfg,sampler,scheduler,error,4096):lib.lookupFunction<_NativeJob,_DartJob>('avs_diffusion_job289')(args[0],args[1],args[2],args[3],args[4],w,h,steps,seed,threads,graph,cfg,sampler,scheduler,error,4096);if(rc!=1)throw StateError('同梱画像生成失敗 $rc: ${error.toDartString()}');}finally{for(final p in args)malloc.free(p);malloc.free(policy);calloc.free(error);}
}
Future<Uint8List> _infer(File model,Map<String,dynamic> d,MobileDiffusionCancel cancel,void Function(String) report,String backend)async{
 _checkRequest(d);cancel.check();final job=await Directory.systemTemp.createTemp('avs-mobile-diffusion-');
 try{final path=model.path,output='${job.path}/image.png',marker='${job.path}/cancel',threads=Platform.numberOfProcessors.clamp(1,8).toInt();cancel.marker=File(marker);cancel.check();
 report('$backend モデル読込・生成検査（処理完了までRAM予約）');final playPath=await resolveBundledDiffusionPath(backend,check:cancel.check);await inferenceMemory.runModel(InferenceWork.image,await model.length(),()=>Isolate.run(()=>_nativeRun(path,output,marker,d,threads,backend,playPath)),check:cancel.check);cancel.check();
 final f=File(output);if(await FileSystemEntity.type(output,followLinks:false)!=FileSystemEntityType.file||await f.length()>4*1024*1024)throw const FormatException('PNG出力不正');final bytes=await f.readAsBytes();
 if(bytes.length<24||!const [137,80,78,71,13,10,26,10].asMap().entries.every((e)=>bytes[e.key]==e.value)||ByteData.sublistView(bytes).getUint32(16)!=d['width']||ByteData.sublistView(bytes).getUint32(20)!=d['height'])throw const FormatException('PNG寸法不正');
 final codec=await ui.instantiateImageCodec(bytes);try{final frame=await codec.getNextFrame();try{if(frame.image.width!=d['width']||frame.image.height!=d['height'])throw const FormatException('PNGデコード不一致');}finally{frame.image.dispose();}}finally{codec.dispose();}cancel.check();return bytes;
 }finally{cancel.marker=null;await job.delete(recursive:true);}
}
Future<Uint8List> generateBundledDiffusion(Map<String,dynamic> d,MobileDiffusionCancel cancel,void Function(String) report,{String? expectedBackend})async{
 if(_busy)throw StateError('同梱画像生成処理中');_busy=true;
 try{_checkRequest(d);final root=await _root(),selection=await _selected(root),spec=selection?['model'] as Map<String,dynamic>?;if(spec==null||(d.containsKey('model')&&d['model']!=spec['file'])||!await _valid(_model(root,spec),spec))throw StateError('設定からSDモデルを再導入・検査してください');cancel.check();final backend=selection!['backend'] as String;if(expectedBackend!=null&&backend!=expectedBackend)throw StateError('画像生成演算器が変更されました');return await _infer(_model(root,spec),d,cancel,report,backend);}finally{_busy=false;}
}
typedef _VideoN289=Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Int32,Int32,Int32,Int64,Int32,Int32,Int32,Pointer<Utf8>,Int32);
typedef _VideoD289=int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,int,int,int,int,int,int,int,Pointer<Utf8>,int);
typedef _VideoN290=Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Int32,Int32,Int32,Int64,Int32,Int32,Int32,Pointer<Utf8>,Int32);
typedef _VideoD290=int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,int,int,int,int,int,int,int,Pointer<Utf8>,int);
bool bundledVideo444Available(String backend,{String? playPath}){try{if(!platform.bundledDiffusionRuntimeSupported)return false;final abi=platform.bundledDiffusionJobAbi(backend);openPreparedBundledDiffusion(backend,playPath).lookup<NativeFunction<Void Function()>>('avs_diffusion_video444_$abi');return abi==289||abi==290;}catch(_){return false;}}
Future<bool> bundledVideo444Present()async{try{final root=await _root(),sel=await _selected(root,video444:true),spec=sel?['model'] as Map<String,dynamic>?;if(spec==null)return false;final backend=sel!['backend'] as String;final path=await resolveBundledDiffusionPath(backend);return bundledVideo444Available(backend,playPath:path)&&await _model(root,spec).length()==spec['size'];}catch(_){return false;}}
void _runVideo444(String model,String output,String marker,Map<String,dynamic> d,int threads,String backend,String? playPath){
 if(probeBundledDiffusionRuntime(backend,playPath)!=backend)throw StateError('バックエンド不一致');final lib=openPreparedBundledDiffusion(backend,playPath),abi=platform.bundledDiffusionJobAbi(backend);
 final args=[model,d['prompt'] as String,d['negative'] as String,output,marker,backend].map((v)=>v.toNativeUtf8()).toList(),error=calloc<Uint8>(4096).cast<Utf8>();
 try{final w=d['width'] as int,h=d['height'] as int,steps=d['steps'] as int,seed=d['seed'] as int,frames=d['frames'] as int,fps=d['fps'] as int;
 final rc=abi==290?lib.lookupFunction<_VideoN290,_VideoD290>('avs_diffusion_video444_290')(args[0],args[1],args[2],args[3],args[4],args[5],w,h,steps,seed,threads,frames,fps,error,4096):lib.lookupFunction<_VideoN289,_VideoD289>('avs_diffusion_video444_289')(args[0],args[1],args[2],args[3],args[4],w,h,steps,seed,threads,frames,fps,error,4096);if(rc!=frames)throw StateError('同梱動画生成失敗 $rc: ${error.toDartString()}');}finally{for(final p in args)malloc.free(p);calloc.free(error);}
}
Future<(Uint8List,int)> _inferVideo444(File model,Map<String,dynamic> d,MobileDiffusionCancel cancel,void Function(String) report,String backend)async{
 _checkRequest(Map.of(d)..remove('frames')..remove('fps'),video:true);final frames=d['frames'],fps=d['fps'];if(frames is! int||![5,9,17,33].contains(frames)||fps is! int||fps<1||fps>30||d.containsKey('model'))throw const FormatException('動画要求不正');cancel.check();
 final job=await Directory.systemTemp.createTemp('avs-mobile-video444-');try{final output='${job.path}/video.avi',marker='${job.path}/cancel',path=model.path,threads=Platform.numberOfProcessors.clamp(1,8).toInt();cancel.marker=File(marker);cancel.check();report('$backend 動画モデル推論中');final playPath=await resolveBundledDiffusionPath(backend,check:cancel.check);await inferenceMemory.runModel(InferenceWork.image,await model.length(),()=>Isolate.run(()=>_runVideo444(path,output,marker,d,threads,backend,playPath)),check:cancel.check);cancel.check();
 final file=File(output);if(await file.length()>64*1024*1024)throw const FormatException('生成動画容量上限');final probe=await runAudioJob({'op':'inspect_playable_media','path':output});cancel.check();final m=probe['metadata'];if(probe['kind']!='video'||m is! Map||m['frame_count']!=frames||m['width']!=d['width']||m['height']!=d['height']||m['fps_numerator']!=fps||m['fps_denominator']!=1||m['has_audio']!=false)throw const FormatException('生成動画検査失敗');return (await file.readAsBytes(),(frames*1000+fps-1)~/fps);
 }finally{cancel.marker=null;await job.delete(recursive:true);}
}
Future<(Uint8List,int)> generateBundledVideo444(Map<String,dynamic> d,MobileDiffusionCancel cancel,void Function(String) report)async{if(_busy)throw StateError('同梱生成処理中');_busy=true;try{final root=await _root(),sel=await _selected(root,video444:true),spec=sel?['model'] as Map<String,dynamic>?;if(spec==null||!await _valid(_model(root,spec),spec))throw StateError('動画モデルを再導入してください');cancel.check();return await _inferVideo444(_model(root,spec),d,cancel,report,sel!['backend'] as String);}finally{_busy=false;}}
Future<bool> setupBundledDiffusionModel(BuildContext context,{String? alias,String backend='cpu',XFile? localModel,bool video444=false})async{
 if(!platform.bundledDiffusionRuntimeSupported||(alias!=null&&!_models.containsValue(alias))||(backend!='cpu'&&backend!=platform.environmentDiffusionGpuBackend))return false;
 if(video444&&(localModel==null||alias!=null))return false;
 final task=video444?'diffusion.video.model':backend=='cpu'?mobileDiffusionModelEnvironment:'diffusion.gpu.model';
 try{return await environmentTasks.run<bool>(task,(report)async{
 final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title:Text(video444?avsMessage822(context,'gui.86369a6af383d0f1'):avsMessage822(context,'gui.bbdd6f15575c8e68')),content:SingleChildScrollView(child:SelectableText(localModel!=null?avsFormat822(context,'format.05c51b310b6638fa',{'v1': (localModel.name).toString()}):avsFormat822(context,'format.a7ce0da1b8b80c53',{'v1': (alias??avsMessage822(context,'gui.1c79fad78b8606a8')).toString(), 'v2': (backend).toString()}))),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
 if(approved!=true||!context.mounted)return null;if(_busy)throw StateError('同梱画像生成処理中');_busy=true;final cancel=MobileDiffusionCancel();File? pending;environmentTasks.setCancellation(task,cancel.stop);
 try{final playPath=await resolveBundledDiffusionPath(backend,report:report,check:cancel.check,install:true);if(video444&&!bundledVideo444Available(backend,playPath:playPath))throw UnsupportedError('Video ABI unavailable');await Isolate.run(()=>probeBundledDiffusionRuntime(backend,playPath));cancel.check();final root=await _root();await root.create(recursive:true);final previous=(await _selected(root))?['model'] as Map<String,dynamic>?;final spec=localModel!=null?await stageLocalAiModel(localModel,root,report,cancel.check,extension:'safetensors'):previous!=null&&(alias==null||previous['file']==alias)?previous:await _discover(cancel,alias,report);
 // Memory estimate is advisory; verified model loading determines success.
 final model=spec['source']=='local'?_model(root,spec):await _fetch(root,spec,report,cancel);if(!await _valid(model,spec))throw StateError('モデル整合性不一致');cancel.check();if(video444){await _inferVideo444(model,{'prompt':'a red square','negative':'','width':256,'height':256,'steps':1,'seed':42,'frames':5,'fps':8},cancel,report,backend);}else await _infer(model,{'prompt':'a red square on a white background','negative':'','width':256,'height':256,'steps':1,'seed':42,if(spec['source']!='local')...{'model':spec['file'],'cfg':7.0,'sampler':'euler','scheduler':'discrete'}},cancel,report,backend);cancel.check();if(!await _valid(model,spec))throw StateError('モデル検査後の改変');cancel.check();
 pending=File('${root.path}/.selection-${DateTime.now().microsecondsSinceEpoch}.tmp');await pending.writeAsString(jsonEncode({'abi':289,'model':spec,'backend':backend}),flush:true);cancel.check();environmentTasks.setCancellation(task,null);await pending.rename('${root.path}/${video444?'video-selection444.json':'model-selection.json'}');return true;
 }catch(_){if(cancel.cancelled)return null;rethrow;}finally{environmentTasks.setCancellation(task,null);try{if(pending!=null&&await pending.exists())await pending.delete();}finally{_busy=false;}}
 },readyMessage:video444?'同梱$backend 動画生成検査成功':'同梱$backend SD 1.5・生成検査成功')==true;}catch(_){return false;}
}
