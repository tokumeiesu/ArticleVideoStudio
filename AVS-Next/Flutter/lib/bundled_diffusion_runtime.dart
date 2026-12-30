import 'dart:ffi';
import 'dart:isolate';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io' show Platform;
import 'environment_tasks.dart';
import 'platform/native_library.dart' as platform;

const isPlayDiffusionDistribution=bool.fromEnvironment('AVS_PLAY_DIFFUSION');
const _playDiffusionChannel=MethodChannel('avs/play_diffusion');

/// Missing plugin is expected on direct APKs. A Play failure must not fall
/// through to the direct distribution loader or to a network model download.
Future<String?> resolveBundledDiffusionPath(String backend,
    {void Function(String)? report, void Function()? check, bool install=false}) async {
 if(!Platform.isAndroid || !platform.bundledDiffusionRuntimeSupported || !isPlayDiffusionDistribution)return null;
 final args={'backend':backend};
 Map<String,dynamic>? status;
 try{status=await _playDiffusionChannel.invokeMapMethod<String,dynamic>('status',args);}
 on MissingPluginException{throw StateError('Google Play delivery is not available in this build.');}
 if(status?['state']!='installed' && install){
  await _playDiffusionChannel.invokeMethod<void>('request',args);
  final deadline=Stopwatch()..start();
  String? last;
  while(deadline.elapsed< const Duration(minutes:30)){
   check?.call();
   status=await _playDiffusionChannel.invokeMapMethod<String,dynamic>('status',args);
   final state=status?['state'];
   if(state=='installed')break;
   if(state=='failed'||state=='canceled')throw StateError('Google Play: $state (${status?['error']})');
   final total=status?['total'];
   final done=status?['done'];
   final suffix=total is int && total>0 && done is int?' ${(100*done/total).floor()}%':'';
   final message='Google Play: $state$suffix';
   if(message!=last){report?.call(message);last=message;}
   await Future<void>.delayed(const Duration(milliseconds:500));
  }
 }
 final path=status?['path'];
 if(status?['state']!='installed'||path is! String||!path.startsWith('/')){
  throw StateError('Install the Android diffusion runtime in AVS setup first.');
 }
 return path;
}
DynamicLibrary openPreparedBundledDiffusion(String backend,String? playPath)=>
 playPath==null?platform.openBundledDiffusion(backend):DynamicLibrary.open(playPath);

const bundledDiffusionEnvironment='diffusion';
// ABI/device probe only, never model readiness.
String probeBundledDiffusionRuntime([String backend='cpu',String? playPath]){
 final gpu=platform.environmentDiffusionGpuBackend;final jobAbi=platform.bundledDiffusionJobAbi(backend);
 if(backend!='cpu'&&backend!=gpu)throw StateError('同梱バックエンド未対応');
 final lib=openPreparedBundledDiffusion(backend,playPath);
 if(lib.lookupFunction<Int32 Function(),int Function()>('avs_diffusion_e11_abi')()!=11003||lib.lookupFunction<Int32 Function(),int Function()>('avs_diffusion_graph_abi')()!=1||lib.lookupFunction<Int32 Function(),int Function()>(jobAbi==290?'avs_diffusion_job290_abi':'avs_diffusion_job289_abi')()!=jobAbi)throw StateError('同梱画像生成ABI不一致');
 final probe=lib.lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Int32),int Function(Pointer<Utf8>,Pointer<Utf8>,int)>('avs_diffusion_e11_backend');
 final policy=backend.toNativeUtf8(),out=calloc<Uint8>(64).cast<Utf8>();
 try{if(probe(policy,out,64)!=0)throw StateError('同梱バックエンド検査失敗');final selected=out.toDartString();if(backend=='cpu'?selected!='cpu':!(backend=='metal'?RegExp(r'^metal[0-9]*$',caseSensitive:false):RegExp(r'^vulkan[0-9]+$',caseSensitive:false)).hasMatch(selected))throw StateError('同梱バックエンド不一致');return backend;}finally{malloc.free(policy);calloc.free(out);}
}
Future<bool> setupBundledDiffusionRuntime(BuildContext context,{String backend='cpu'})async{
 if(!platform.bundledDiffusionRuntimeSupported)return false;
 try{return await environmentTasks.run<bool>(backend=='cpu'?bundledDiffusionEnvironment:'diffusion.gpu.runtime',(report)async{
  report('アプリ同梱ライブラリ・ABI・$backend バックエンド検査中');
  final playPath=await resolveBundledDiffusionPath(backend,report:report,install:true);
  if(await Isolate.run(()=>probeBundledDiffusionRuntime(backend,playPath))!=backend)throw StateError('同梱画像生成検査不一致');
  return true;
 },readyMessage:'同梱$backend ABI検査成功（モデル生成未検査）')==true;}catch(_){return false;}
}
