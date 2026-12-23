import 'avs_language822.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'environment_tasks.dart';
import 'platform/native_library.dart' as platform;

// StudioSetupRecovery445.BuildTools: fixed candidates, approval, and actual
// executable probes. Mobile remains native; never run desktop package tools.
const buildToolsEnvironment='runtime.build.tools';
Future<String> _toolRun(String exe,List<String> args,{Duration? timeout=const Duration(seconds:25)})async{
  final proc=await Process.start(exe,args,runInShell:false,workingDirectory:Directory.systemTemp.path);
  final out=<int>[],err=<int>[];
  final drain=Future.wait([proc.stdout.forEach((b){out.addAll(b.take(65536-out.length));}),proc.stderr.forEach((b){err.addAll(b.take(8192-err.length));})]);
  try{final code=timeout==null?await proc.exitCode:await proc.exitCode.timeout(timeout);await drain.timeout(const Duration(seconds:5));if(code!=0)throw StateError('実行失敗 $code: ${utf8.decode(err,allowMalformed:true)}');return utf8.decode(out,allowMalformed:true);}
  finally{proc.kill();}
}
Future<Map<String,String>> _discover(Set<String> tools,{Set<String> excluded=const {}})async{
  final result=<String,String>{};
  for(final name in tools){for(final path in platform.environmentToolCandidates(name)){
    if(excluded.contains(path)||!await File(path).exists())continue;
    try{final info=await _toolRun(path,[name=='dotnet'?'--list-sdks':'--version']);if(name=='dotnet'&&!RegExp(r'^10\.\d+\.\d+',multiLine:true).hasMatch(info))continue;if(name=='bsdtar'&&!info.toLowerCase().contains('bsdtar'))continue;if(name=='nvcc'&&platform.environmentLlamaRid=='linux-x64'){if(!RegExp(r'release 12\.(8|9),').hasMatch(info))continue;final resolved=await File(path).resolveSymbolicLinks();if(excluded.contains(resolved))continue;final sdk=File(resolved).parent.parent;if(!await File('${sdk.path}/include/cuda.h').exists()||!await File('${sdk.path}/include/cublas_v2.h').exists())continue;result[name]=resolved;}else{result[name]=path;}break;}catch(_){/* unavailable candidate */}
  }}return result;
}
// Advisory host refresh must not install OS packages without approval.
Future<Map<String,String>> discoverInstalledBuildTools596(Set<String> tools)=>_discover(tools);
// Called inside a single common gate; returns absolute verified tools, not PATH guesses.
Future<Map<String,String>?> resolveBuildTools(BuildContext context,Set<String> tools,void Function(String) report)async{
  final linuxCuda=tools.contains('nvcc')&&platform.environmentLlamaRid=='linux-x64';
  final ordinary=tools.difference({if(linuxCuda)'nvcc'});
  var found=await _discover(ordinary);final missing=ordinary.difference(found.keys.toSet());
  if(missing.isNotEmpty){if(!context.mounted)return null;final plans=platform.environmentBuildInstallCommands(missing);if(plans.isEmpty)throw StateError('不足するビルドツール: ${missing.join(', ')}。対応パッケージ管理がありません。');
    final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.f34044c3960c9654')),content:SingleChildScrollView(child:SelectableText(avsFormat822(context,'format.890860b04ee929f7',{'v1': (missing.join(', ')).toString(), 'v2': (plans.map((p)=>p.join(' ')).join("\n")).toString()}))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
    if(approved!=true||!context.mounted)return null;
    for(final plan in plans){report('不足ツールを導入中: ${missing.join(', ')}');await _toolRun(plan.first,plan.sublist(1),timeout:const Duration(minutes:30));}
    found=await _discover(ordinary);if(found.length!=ordinary.length)throw StateError('導入後も未検出: ${ordinary.difference(found.keys.toSet()).join(', ')}。OSの導入完了後に再試行してください。');
  }
  if(linuxCuda){
    if(!context.mounted)return null;
    Future<String?> verifiedCompiler()async{
      final excluded=<String>{};
      while(true){
        final candidate=(await _discover({'nvcc'},excluded:excluded))['nvcc'];
        if(candidate==null)return null;
        try{await verifyLinuxCudaToolkit543(candidate,found['c++'],report);return candidate;}
        catch(error){excluded.add(candidate);report('CUDA Toolkit候補の検査失敗: $candidate: $error');}
      }
    }
    var compiler=await verifiedCompiler();
    if(compiler==null){
      final plan=await platform.environmentCudaToolkitInstallCommand();
      if(plan==null)throw StateError('CUDA 12.8/12.9 の安全なAPT導入候補がありません。NVIDIA公式リポジトリとパッケージ索引をOS側で準備してください。ドライバーは変更しません。');
      if(!context.mounted)return null;
      final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.0d23565809022fda')),content:SelectableText(avsFormat822(context,'format.200267a0976bca65',{'v1': (plan.join(" ")).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
      if(approved!=true||!context.mounted)return null;
      report('CUDA Toolkit導入中（OSパッケージ処理を完了するまで待機）');
      await _toolRun(plan.first,plan.sublist(1),timeout:null);
      compiler=await verifiedCompiler();
    }
    if(compiler==null)throw StateError('CUDA Toolkit 12.8/12.9 の導入後検査失敗');
    found['nvcc']=compiler;
  }
  report('ビルドツール起動検査成功: ${found.keys.join(', ')}');return found;
}
Set<String> diffusionBuildTools(String rid,{String backend='cpu'})=>rid=='win-x64'?{'git','cmake',if(backend=='vulkan')'glslc',if(backend=='cuda')'nvcc'}:{'git','cmake','cc','c++',if(backend=='cuda')'nvcc'};
// Vulkan SDK admission: compile a real shader, then the native CMake build
// verifies headers/link library and the isolated backend probe verifies device.
Future<void> verifyDiffusionShaderCompiler(String glslc,void Function(String) report)async{
 final temp=await Directory.systemTemp.createTemp('avs-vulkan-shader-');
 try{final source=File('${temp.path}/probe.comp'),out=File('${temp.path}/probe.spv');await source.writeAsString('#version 450\nlayout(local_size_x=1) in;\nvoid main() {}\n');await _toolRun(glslc,[source.path,'-o',out.path]);final bytes=await out.readAsBytes();if(bytes.length<20||bytes[0]!=3||bytes[1]!=2||bytes[2]!=35||bytes[3]!=7)throw StateError('SPIR-V 検査失敗');report('Vulkan SPIR-V シェーダーコンパイル検査成功');}finally{await temp.delete(recursive:true);}
}
Set<String> whisperBuildTools(String rid)=>rid=='win-x64'?{}:{'git','cmake','cc','c++'};
Future<bool> setupBuildTools(BuildContext context)async{
 final rid=platform.environmentLlamaRid;if(rid==null)return false;
 try{return await environmentTasks.run<Map<String,String>>(buildToolsEnvironment,(report)=>resolveBuildTools(context,{'git','dotnet',...whisperBuildTools(rid)},report))!=null;}catch(_){return false;}
}

// Compile and execute a real zlib link probe before the diffusion CMake build.
Future<bool> resolveDiffusionZlib(BuildContext context,String cc,void Function(String) report)async{
  Future<bool> probe()async{
    final temp=await Directory.systemTemp.createTemp('avs-zlib-probe-');
    try{final source=File('${temp.path}/probe.c'),exe='${temp.path}/probe';await source.writeAsString('#include <zlib.h>\nint main(void){return zlibVersion()==0;}\n');await _toolRun(cc,[source.path,'-lz','-o',exe]);await _toolRun(exe,[]);return true;}catch(_){return false;}finally{await temp.delete(recursive:true);}
  }
  if(await probe()){report('zlib コンパイル・リンク検査成功');return true;}
  if(!context.mounted)return false;
  final plans=platform.environmentBuildInstallCommands({'zlib'});if(plans.isEmpty)throw StateError('zlib開発ライブラリの導入経路がありません');
  final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.bd0692999b7ffe16')),content:SelectableText(avsFormat822(context,'format.f233f74b6e63daca',{'v1': (plans.map((v)=>v.join(" ")).join("\n")).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
  if(approved!=true||!context.mounted)return false;
  for(final plan in plans){report('zlib開発環境導入中');await _toolRun(plan.first,plan.sublist(1),timeout:const Duration(minutes:30));}
  if(!await probe())throw StateError('zlibリンク検査失敗。OSの導入完了後に再試行してください。');report('zlib コンパイル・リンク検査成功');return true;
}

// Linux Vulkan dependency probe. No OS package operation without approval.
Future<bool> resolveDiffusionVulkan(BuildContext context,String cc,void Function(String) report)async{
 Future<bool> probe()async{
   final temp=await Directory.systemTemp.createTemp('avs-vulkan-probe-');
   try{final source=File('${temp.path}/probe.c'),exe='${temp.path}/probe';await source.writeAsString('#include <vulkan/vulkan.h>\nint main(void){uint32_t n=0;return vkEnumerateInstanceExtensionProperties(0,&n,0)!=VK_SUCCESS;}\n');await _toolRun(cc,[source.path,'-lvulkan','-o',exe]);await _toolRun(exe,[]);final shaders=await _discover({'glslc'});if(shaders.isEmpty)return false;await verifyDiffusionShaderCompiler(shaders['glslc']!,report);return true;}catch(_){return false;}finally{await temp.delete(recursive:true);}
 }
 if(await probe()){report('Vulkanローダー・glslc検査成功');return true;}
 if(!context.mounted)return false;
 final plans=platform.environmentBuildInstallCommands({'vulkan'});if(plans.isEmpty)throw StateError('Vulkan開発環境の導入経路がありません');
 final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.bc6fe2bcd11dae8a')),content:SelectableText(avsFormat822(context,'format.531f430e76940df7',{'v1': (plans.map((p)=>p.join(" ")).join("\n")).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
 if(approved!=true||!context.mounted)return false;
 for(final plan in plans){report('Vulkan開発環境導入中');await _toolRun(plan.first,plan.sublist(1),timeout:const Duration(minutes:30));}
 if(!await probe())throw StateError('Vulkan開発環境の検査失敗');report('Vulkanローダー・glslc検査成功');return true;
}

// Compile and link against the selected version's actual CUDA runtime and cuBLAS.
// This is a compiler check only; model/GPU execution is verified downstream.
Future<void> verifyLinuxCudaToolkit543(String nvcc,String? cxx,void Function(String) report)async{
 final temp=await Directory.systemTemp.createTemp('avs-cuda-toolkit-');
 try{
  final source=File('${temp.path}/probe.cu'),exe=File('${temp.path}/probe');
  await source.writeAsString('#include <cuda_runtime.h>\n#include <cublas_v2.h>\n__global__ void avs_probe(float* p){p[0]=1.0f;}\nint main(){cublasHandle_t h; float* p=nullptr; if(cudaMalloc(&p,sizeof(float))!=cudaSuccess)return 1; avs_probe<<<1,1>>>(p); int r=cudaDeviceSynchronize(); cudaFree(p); if(cublasCreate(&h)!=CUBLAS_STATUS_SUCCESS)return 2; cublasDestroy(h); return r;}\n');
  await _toolRun(nvcc,[if(cxx!=null)...['-ccbin',cxx],'-arch=sm_75',source.path,'-lcublas','-o',exe.path],timeout:const Duration(minutes:3));
  if(!await exe.exists()||await exe.length()==0)throw StateError('CUDAコンパイル・リンク成果物がありません');
  report('CUDA Toolkit 12.8/12.9 コンパイル・リンク検査成功（GPU実推論は別途検査）');
 }finally{await temp.delete(recursive:true);}
}
