import 'dart:convert';
import 'package:ffi/ffi.dart';
import 'dart:ffi';
import 'portable_data.dart';
import 'dart:io';
DynamicLibrary openNativeLibrary() => DynamicLibrary.open('${File(Platform.resolvedExecutable).parent.path}/avs_ffi.dll');
Future<Directory> applicationDataRoot() => portableDataRoot();

bool get desktopEncoderProbeSupported=>false;
List<String> encoderCandidates()=>const [];

// Only the app-bundled library; target build integration is pending.
DynamicLibrary openEmbeddedPythonBridge()=>DynamicLibrary.open('${File(Platform.resolvedExecutable).parent.path}/avs_python_validation.dll');

bool get studioAdjacentLaunchSupported=>false;

// DAW platform capabilities; reuse the existing legacy worker/native MIDI paths.
bool get dawLegacyWorkerSupported=>true;
bool get dawSoundFontSourcePathCopySupported=>true;
bool get nijiMobileLifecycle=>false;
bool get nijiTrackerMobileSupported703=>false;
bool get nijiTrackerDesktopSupported703=>Abi.current()==Abi.windowsX64;
bool get nijiTrackerMacPermission702=>false;
bool get nijiTrackerMacPreviewRequired700=>false;
String get nijiTrackerLibraryName702=>'nijiexpose_embedded_tracker.dll';
String get nijiSdlLibraryName702=>'SDL3.dll';
String get nijiTrackerPlatform697=>'windows';
bool get nijiTrackerLinuxDeps697=>false;
bool get windowsShellFilePickerSupported=>true;
bool get nativePathCaseInsensitive=>true;
bool get dawLegacyMidiWorkerSupported=>true;
String get dawPythonRelativePath=>'Scripts/python.exe';
String get dawNativeMidiTransport=>'none';
Future<List<String>> dawPluginRoots()async{final env=Platform.environment,roots=<String>[];void add(String? base,String suffix){if(base!=null&&base.isNotEmpty)roots.add('$base/$suffix');}add(env['CommonProgramFiles'],'VST3');add(env['CommonProgramFiles'],'CLAP');add(env['LOCALAPPDATA'],'Programs/Common/VST3');add(env['LOCALAPPDATA'],'Programs/Common/CLAP');roots.add('${(await applicationDataRoot()).path}/plugins');return roots;}

// Media normalization capability (not live capture or encoder capability).
List<String> mediaFfmpegCandidates(){final env=Platform.environment,exe=File(Platform.resolvedExecutable).parent.path;return [if(env['AVS_FFMPEG']?.isNotEmpty==true)env['AVS_FFMPEG']!, '$exe/ffmpeg.exe',if(env['LOCALAPPDATA']!=null)"${env['LOCALAPPDATA']}/Microsoft/WinGet/Links/ffmpeg.exe",'ffmpeg.exe'];}

String get mediaNativeAudioTransport=>'none';

String get mediaNativeVideoTransport=>'none';

String get mediaMp4Transport=>'ffmpeg';
List<String> mediaMp4Encoders(bool hevc)=>[for(final suffix in ['nvenc','qsv','amf']) '${hevc?'hevc':'h264'}_$suffix',hevc?'libx265':'libx264'];

// Native indexed video backend (no decoded image cache).
bool get mediaAppleDirectSupported=>false;

// Runtime setup capability: fixed OS-specific discovery and package-manager plans.

List<String> environmentPythonCandidates(){final e=Platform.environment;return [for(final v in ['312','311','310','313']) ...[if(e['LOCALAPPDATA']!=null) "${e['LOCALAPPDATA']}/Programs/Python/Python$v/python.exe",if(e['ProgramFiles']!=null) "${e['ProgramFiles']}/Python$v/python.exe"]];}
List<String>? environmentMediaInstallCommand(){final local=Platform.environment['LOCALAPPDATA'];if(local==null)return null;final exe='$local/Microsoft/WindowsApps/winget.exe';return File(exe).existsSync()?[exe,'install','--id','Gyan.FFmpeg','--exact','--source','winget']:null;}

List<String>? environmentPythonInstallCommand(){final local=Platform.environment['LOCALAPPDATA'];if(local==null)return null;final exe='$local/Microsoft/WindowsApps/winget.exe';return File(exe).existsSync()?[exe,'install','--id','Python.Python.3.12','--exact','--source','winget','--scope','user']:null;}

String? get environmentLlamaRid=>Abi.current()==Abi.windowsX64?'win-x64':null;

// Same VS component admission as Universal Manager next_windows_setup.vswhere.
// Limit this profile to VS 2022, matching the fixed CMake generator.
List<String> _vs2022CmakeCandidates(){
 final base=Platform.environment['ProgramFiles(x86)'];if(base==null)return [];
 final exe='$base/Microsoft Visual Studio/Installer/vswhere.exe';if(!File(exe).existsSync())return [];
 try{final result=Process.runSync(exe,['-products','*','-version','[17.0,18.0)','-requires','Microsoft.VisualStudio.Component.VC.Tools.x86.x64','Microsoft.VisualStudio.Component.VC.CMake.Project','-property','installationPath','-utf8'],runInShell:false,stdoutEncoding:utf8);
 if(result.exitCode!=0)return [];return (result.stdout as String).split(RegExp(r'[\r\n]+')).where((v)=>v.isNotEmpty&&Directory(v).absolute.path==v).map((v)=>'$v/Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin/cmake.exe').toList();}catch(_){return [];}
}
// LunarG SDK uses VULKAN_SDK or the versioned system-drive VulkanSDK folder.
// Re-scan disk after WinGet so a newly installed SDK is visible in this process.
List<String> _vulkanShaderCandidates(){
 final env=Platform.environment,roots=<String>{};
 final configured=env['VULKAN_SDK'];if(configured!=null&&configured.isNotEmpty)roots.add(configured);
 final drive=env['SystemDrive'];if(drive!=null&&drive.isNotEmpty){
  final parent=Directory('$drive/VulkanSDK');
  try{final versions=parent.listSync(followLinks:false).whereType<Directory>().where((d)=>RegExp(r'^\d+\.\d+\.\d+\.\d+$').hasMatch(d.uri.pathSegments.where((s)=>s.isNotEmpty).last)).toList();
   List<int> numbers(Directory d)=>d.uri.pathSegments.where((s)=>s.isNotEmpty).last.split('.').map(int.parse).toList();
   versions.sort((a,b){final x=numbers(a),y=numbers(b);for(var i=0;i<4;i++){final c=y[i].compareTo(x[i]);if(c!=0)return c;}return 0;});
   roots.addAll(versions.map((d)=>d.path));}catch(_){/* SDK not installed */}
 }
 return [for(final root in roots)if(Directory(root).absolute.path==root&&File('$root/Include/vulkan/vulkan.h').existsSync()&&File('$root/Lib/vulkan-1.lib').existsSync()&&File('$root/Bin/glslc.exe').existsSync())'$root/Bin/glslc.exe'];
}
List<String> _cudaCompilerCandidates(){
 final env=Platform.environment,roots=<String>{};
 for(final key in ['CUDA_PATH_V12_9','CUDA_PATH_V12_8','CUDA_PATH']){final path=env[key];if(path!=null&&path.isNotEmpty)roots.add(path);}
 final pf=env['ProgramFiles'];if(pf!=null)for(final version in ['12.9','12.8'])roots.add('$pf/NVIDIA GPU Computing Toolkit/CUDA/v$version');
 return [for(final root in roots)if(RegExp(r'[\\/]v12\.(8|9)$',caseSensitive:false).hasMatch(root)&&File('$root/bin/nvcc.exe').existsSync()&&File('$root/include/cuda.h').existsSync()&&File('$root/lib/x64/cudart.lib').existsSync()&&File('$root/lib/x64/cublas.lib').existsSync()&&['cudart64_12.dll','cublas64_12.dll','cublasLt64_12.dll'].every((n)=>File('$root/bin/$n').existsSync()))'$root/bin/nvcc.exe'];
}
List<String> environmentToolCandidates(String name){final e=Platform.environment;return switch(name){
 'git'=>[if(e['ProgramFiles']!=null) "${e['ProgramFiles']}/Git/cmd/git.exe",if(e['LOCALAPPDATA']!=null) "${e['LOCALAPPDATA']}/Programs/Git/cmd/git.exe"],
 'cmake'=>_vs2022CmakeCandidates(),
 'glslc'=>_vulkanShaderCandidates(),
 'nvcc'=>_cudaCompilerCandidates(),
 'dotnet'=>[if(e['ProgramFiles']!=null) "${e['ProgramFiles']}/dotnet/dotnet.exe"],
 'bsdtar'=>[if(e['SystemRoot']!=null) "${e['SystemRoot']}/System32/tar.exe"],_=>const []};}
Future<List<String>?> environmentCudaToolkitInstallCommand() async=>null;
List<List<String>> environmentBuildInstallCommands(Set<String> missing){final local=Platform.environment['LOCALAPPDATA'];if(local==null)return [];final exe='$local/Microsoft/WindowsApps/winget.exe';if(!File(exe).existsSync())return [];return [if(missing.contains('git'))[exe,'install','--id','Git.Git','--exact','--source','winget'],if(missing.contains('cmake'))[exe,'install','--id','Microsoft.VisualStudio.2022.BuildTools','--exact','--source','winget','--override','--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended'],if(missing.contains('glslc'))[exe,'install','--id','KhronosGroup.VulkanSDK','--exact','--source','winget','--architecture','x64'],if(missing.contains('nvcc'))[exe,'install','--id','Nvidia.CUDA','--exact','--source','winget','--version','12.8','--architecture','x64','--interactive'],if(missing.contains('dotnet'))[exe,'install','--id','Microsoft.DotNet.SDK.10','--exact','--source','winget']];}

// App-private embedded CPython host, distinct from the DAW Python.
bool get environmentEmbeddedPythonSupported=>environmentLlamaRid!=null;
List<String>? environmentEmbeddedPythonSdkInstallCommand(String python)=>null;

String get environmentEmbeddedPythonPlatform=>'win32';
Map<String,String> environmentEmbeddedPythonProcessEnvironment(String? scratch)=>{for(final key in ['SystemRoot','WINDIR','PROCESSOR_ARCHITECTURE','PROCESSOR_ARCHITEW6432','TEMP','TMP']) if(Platform.environment[key]!=null) key:Platform.environment[key]!,if(scratch!=null)...{'TEMP':scratch,'TMP':scratch}};

// Signed app-bundled mobile Python, validation-only.
bool get bundledWorkflowSupported=>false;

// Only the Android adapter permits release-pinned downloaded pure-wheel probes.
bool get bundledFixedWheelExecutionSupported=>false;

String get bundledWorkflowDescription=>'同梱CPython未接続';
Future<String> prepareBundledWorkflowHome()async=>throw UnsupportedError('同梱CPython未接続');

// App-bundled Whisper native job ABI. Only supported adapter opens it.
DynamicLibrary openBundledWhisper()=>throw UnsupportedError('同梱Whisper未接続');

DynamicLibrary openBundledLlama()=>throw UnsupportedError('同梱LLM未接続');

DynamicLibrary openBundledVoice()=>throw UnsupportedError('同梱VOICEVOX未接続');
Future<String> prepareBundledVoiceDictionary()async=>throw UnsupportedError('同梱辞書未接続');
String bundledAivisOrtPath()=>throw UnsupportedError('モバイルONNX未対応');

// Explicit accelerator profile offered by the selected platform adapter.
bool get environmentDiffusionCudaSupported=>environmentLlamaRid=='win-x64';
String? get environmentDiffusionGpuBackend=>environmentLlamaRid=='win-x64'?'vulkan':null;

// MEMORYSTATUSEX: DWORD length/load, seven ULONGLONG fields (64 bytes).
Future<int?> environmentHostAvailableBytes()async{
 final data=calloc<Uint64>(8);
 try{data.cast<Uint32>().value=64;final run=DynamicLibrary.open('kernel32.dll').lookupFunction<Int32 Function(Pointer<Void>),int Function(Pointer<Void>)>('GlobalMemoryStatusEx');if(run(data.cast<Void>())==0)return null;final available=data[2];return available>=0&&available<=data[1]?available:null;}catch(_){return null;}finally{calloc.free(data);}
}

// Signed, app-bundled native image generation runtime. No downloaded executable.
bool get bundledDiffusionRuntimeSupported=>false;
DynamicLibrary openBundledDiffusion([String backend='cpu'])=>throw UnsupportedError('同梱画像生成未接続');

int bundledDiffusionJobAbi(String backend)=>throw UnsupportedError('同梱画像生成未接続');

// Foundation StudioGpuLlmR125d: single NVIDIA device, System32 NVML only.
// Return a fresh dedicated memory sample, not total capacity. No model loads.
Future<int?> environmentCudaAvailableBytes()=>_cudaProbe543(anyDevice:false);
Future<int?> _cudaProbe543({required bool anyDevice})async{
 if(!environmentDiffusionCudaSupported)return null;
 final env=Platform.environment;
 if(env.keys.any((key)=>const ['CUDA_VISIBLE_DEVICES','GGML_CUDA_VISIBLE_DEVICES','CUDA_DEVICE_ORDER'].contains(key.toUpperCase())))return null;
 final root=env['SystemRoot'];if(root==null||!RegExp(r'^[A-Za-z]:[\\/]').hasMatch(root))return null;
 final count=calloc<Uint32>(),device=calloc<Pointer<Void>>(),mem=calloc<Uint64>(3);
 var initialized=false;int Function()? shutdown;
 try{
  final lib=DynamicLibrary.open('$root/System32/nvml.dll');
  shutdown=lib.lookupFunction<Int32 Function(),int Function()>('nvmlShutdown');
  final init=lib.lookupFunction<Int32 Function(),int Function()>('nvmlInit_v2');
  final getCount=lib.lookupFunction<Int32 Function(Pointer<Uint32>),int Function(Pointer<Uint32>)>('nvmlDeviceGetCount_v2');
  final getDevice=lib.lookupFunction<Int32 Function(Uint32,Pointer<Pointer<Void>>),int Function(int,Pointer<Pointer<Void>>)>('nvmlDeviceGetHandleByIndex_v2');
  final getMemory=lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<Uint64>),int Function(Pointer<Void>,Pointer<Uint64>)>('nvmlDeviceGetMemoryInfo');
  if(init()!=0)return null;initialized=true;
  if(getCount(count)!=0||count.value==0)return null;
  if(anyDevice)return 0;
  if(count.value!=1||getDevice(0,device)!=0||device.value.address==0||getMemory(device.value,mem)!=0)return null;
  final total=mem[0],free=mem[1];return total>0&&free<=total&&total<=1024*1024*1024*1024*1024?free:null;
 }catch(_){return null;}finally{try{if(initialized&&shutdown?.call()!=0)throw StateError('NVML終了失敗');}finally{calloc.free(count);calloc.free(device);calloc.free(mem);}}
}

// ABI 311, only an app-bundled native host is permitted.
DynamicLibrary openBundledOpenUtau()=>throw UnsupportedError('モバイルOpenUtau ABIは未接続');

DynamicLibrary openBundledLlamaGpu529()=>throw UnsupportedError('同梱LLM GPU未接続');

DynamicLibrary openBundledWhisperGpu530()=>throw UnsupportedError('Whisper GPU未接続');
String get bundledWhisperGpu530Name=>'unsupported';

List<String> get desktopWhisperBackends531=>const ['cuda','vulkan'];

String get comfyWebViewErrorHint531=>' WebView2 Runtimeを確認してください。';

void terminateMediaChild532(Process process)=>process.kill();

// Common ComfyUI capability contract, not OS branches in the GUI.
bool get comfyWebViewSupported533=>true;
bool get comfyMobileSession533=>false;
bool get comfyInProcessSession533=>false;
bool get comfyMobileManagerImport533=>false;

// Live recording capabilities; common dock stays OS-independent.
bool get nativeAndroidRecording534=>false;
bool get nativeIosRecording534=>false;

// Embedded workflow host capability (537).
bool get embeddedWorkflowAndroid537=>false;
bool get embeddedWorkflowIos537=>false;

// Common export and capture UI capabilities (538).
bool get photoPrivateExport538=>false;
bool get captureWindowPicker538=>true;
bool get captureMonitorAudio538=>false;
bool get captureSystemPicker538=>false;
bool get captureSelfOnly538=>false;
bool get captureNativeAppAudio538=>false;
bool get captureMobileWebAudio538=>false;

// Native preview capability; transport details remain in the adapter.
bool get nativeGpuPreviewSupported=>Platform.environment['AVS_NEXT_WINDOWS_GPU_TEXTURE']!='0';
bool get nativeGpuPreviewSharedHandle=>true;

// Platform path comparison for validated output assets.
bool sameNativePath542(String a,String b)=>a.replaceAll('\\','/').toLowerCase()==b.replaceAll('\\','/').toLowerCase();

List<String> get comfyGpuChoices543=>['cpu',if(environmentDiffusionCudaSupported)'cuda','vulkan'];

Future<bool> environmentCudaDevicePresent543()async=>await _cudaProbe543(anyDevice:true)!=null;

bool get nativeGpuPreviewPermanentFailure544=>true;
