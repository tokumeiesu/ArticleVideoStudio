import 'dart:ffi';
import 'dart:isolate';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'environment_tasks.dart';
import 'platform/native_library.dart' as platform;

const bundledDiffusionEnvironment='diffusion';
// ABI/device probe only, never model readiness.
String probeBundledDiffusionRuntime([String backend='cpu']){
 final gpu=platform.environmentDiffusionGpuBackend;final jobAbi=platform.bundledDiffusionJobAbi(backend);
 if(backend!='cpu'&&backend!=gpu)throw StateError('同梱バックエンド未対応');
 final lib=platform.openBundledDiffusion(backend);
 if(lib.lookupFunction<Int32 Function(),int Function()>('avs_diffusion_e11_abi')()!=11003||lib.lookupFunction<Int32 Function(),int Function()>('avs_diffusion_graph_abi')()!=1||lib.lookupFunction<Int32 Function(),int Function()>(jobAbi==290?'avs_diffusion_job290_abi':'avs_diffusion_job289_abi')()!=jobAbi)throw StateError('同梱画像生成ABI不一致');
 final probe=lib.lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Int32),int Function(Pointer<Utf8>,Pointer<Utf8>,int)>('avs_diffusion_e11_backend');
 final policy=backend.toNativeUtf8(),out=calloc<Uint8>(64).cast<Utf8>();
 try{if(probe(policy,out,64)!=0)throw StateError('同梱バックエンド検査失敗');final selected=out.toDartString();if(backend=='cpu'?selected!='cpu':!(backend=='metal'?RegExp(r'^metal[0-9]*$',caseSensitive:false):RegExp(r'^vulkan[0-9]+$',caseSensitive:false)).hasMatch(selected))throw StateError('同梱バックエンド不一致');return backend;}finally{malloc.free(policy);calloc.free(out);}
}
Future<bool> setupBundledDiffusionRuntime(BuildContext context,{String backend='cpu'})async{
 if(!platform.bundledDiffusionRuntimeSupported)return false;
 try{return await environmentTasks.run<bool>(backend=='cpu'?bundledDiffusionEnvironment:'diffusion.gpu.runtime',(report)async{
  report('アプリ同梱ライブラリ・ABI・$backend バックエンド検査中');
  if(await Isolate.run(()=>probeBundledDiffusionRuntime(backend))!=backend)throw StateError('同梱画像生成検査不一致');
  return true;
 },readyMessage:'同梱$backend ABI検査成功（モデル生成未検査）')==true;}catch(_){return false;}
}
