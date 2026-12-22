import 'memory_probe.dart';
import 'dart:io';
import 'dart:ffi';
import 'package:flutter/services.dart';
import 'portable_data.dart';
DynamicLibrary openNativeLibrary() => DynamicLibrary.open('libavs_ffi.so');
Future<Directory> applicationDataRoot() => sandboxDataRoot();

bool get desktopEncoderProbeSupported=>false;
List<String> encoderCandidates()=>const [];

// Only the app-bundled library; target build integration is pending.
DynamicLibrary openEmbeddedPythonBridge()=>DynamicLibrary.open('libavs_python_validation.so');

bool get studioAdjacentLaunchSupported=>true;

// DAW platform capabilities; reuse the existing legacy worker/native MIDI paths.
bool get dawLegacyWorkerSupported=>false;
bool get dawSoundFontSourcePathCopySupported=>false;
bool get nijiMobileLifecycle=>true;
bool get nijiTrackerMobileSupported703=>Abi.current()==Abi.androidArm64;
bool get nijiTrackerDesktopSupported703=>false;
bool get nijiTrackerMacPermission702=>false;
bool get nijiTrackerMacPreviewRequired700=>false;
String get nijiTrackerLibraryName702=>'libnijiexpose_embedded_tracker.so';
String get nijiSdlLibraryName702=>'libSDL3.so.0';
String get nijiTrackerPlatform697=>'android';
bool get nijiTrackerLinuxDeps697=>false;
bool get windowsShellFilePickerSupported=>false;
bool get nativePathCaseInsensitive=>Platform.isWindows;
bool get dawLegacyMidiWorkerSupported=>false;
String get dawPythonRelativePath=>'bin/python';
String get dawNativeMidiTransport=>'channel';
Future<List<String>> dawPluginRoots()async=>const [];

// Media normalization capability (not live capture or encoder capability).
List<String> mediaFfmpegCandidates()=>const [];

String get mediaNativeAudioTransport=>'channel';

String get mediaNativeVideoTransport=>'channel';

String get mediaMp4Transport=>'channel';
List<String> mediaMp4Encoders(bool hevc)=>const [];

// Native indexed video backend (no decoded image cache).
bool get mediaAppleDirectSupported=>false;

// Runtime setup capability: fixed OS-specific discovery and package-manager plans.

List<String> environmentPythonCandidates()=>const [];
List<String>? environmentMediaInstallCommand()=>null;

List<String>? environmentPythonInstallCommand()=>null;

String? get environmentLlamaRid=>null;

List<String> environmentToolCandidates(String name)=>const [];
Future<List<String>?> environmentCudaToolkitInstallCommand() async=>null;
List<List<String>> environmentBuildInstallCommands(Set<String> missing)=>const [];

// App-private embedded CPython host, distinct from the DAW Python.
bool get environmentEmbeddedPythonSupported=>false;
List<String>? environmentEmbeddedPythonSdkInstallCommand(String python)=>null;

String get environmentEmbeddedPythonPlatform=>'unsupported';
Map<String,String> environmentEmbeddedPythonProcessEnvironment(String? scratch)=>{'LANG':'C.UTF-8','LC_ALL':'C.UTF-8',if(scratch!=null)'TMPDIR':scratch};

// Signed app-bundled mobile Python, validation-only.
bool get bundledWorkflowSupported=>true;

// Only the Android adapter permits release-pinned downloaded pure-wheel probes.
bool get bundledFixedWheelExecutionSupported=>true;

String get bundledWorkflowDescription=>'APK同梱CPython 3.14.10（ARM64・API 26+）';
Future<String> prepareBundledWorkflowHome()async{
 final home=await const MethodChannel('avs.python.bundled').invokeMethod<String>('prepare');
 if(home==null||home.isEmpty)throw StateError('同梱CPython展開失敗');return home;
}

// App-bundled Whisper native job ABI. Only supported adapter opens it.
DynamicLibrary openBundledWhisper()=>DynamicLibrary.open('libavs_whisper_e10d.so');

DynamicLibrary openBundledLlama()=>Abi.current()==Abi.androidArm64?DynamicLibrary.open('libavs_llama274.so'):(throw UnsupportedError('ARM64のみ'));

DynamicLibrary openBundledVoice()=>Abi.current()==Abi.androidArm64?DynamicLibrary.open('libavs_voice275.so'):(throw UnsupportedError('ARM64のみ'));
Future<String> prepareBundledVoiceDictionary()async{final dir=await const MethodChannel('avs.voice.bundled').invokeMethod<String>('prepare');if(dir==null||dir.isEmpty)throw StateError('同梱辞書展開失敗');return dir;}
String bundledAivisOrtPath()=> 'libvoicevox_onnxruntime.so';

// Explicit accelerator profile offered by the selected platform adapter.
bool get environmentDiffusionCudaSupported=>false;
String? get environmentDiffusionGpuBackend=>bundledDiffusionRuntimeSupported?'vulkan':null;

Future<int?> environmentHostAvailableBytes()=>procAvailableBytes();

// Signed, app-bundled native image generation runtime. No downloaded executable.
bool get bundledDiffusionRuntimeSupported=>Abi.current()==Abi.androidArm64;
DynamicLibrary openBundledDiffusion([String backend='cpu']){
 if(!bundledDiffusionRuntimeSupported)throw UnsupportedError('ARM64のみ');
 if(backend=='cpu')return DynamicLibrary.open('libavs_diffusion_e11.so');
 if(backend!='vulkan')throw UnsupportedError('Android画像生成バックエンド未対応');
 int api=0;try{api=DynamicLibrary.open('libc.so').lookupFunction<Int32 Function(),int Function()>('android_get_device_api_level')();}catch(_){}
 if(api<29)throw UnsupportedError('Vulkan画像生成にはAndroid API 29以上が必要です');
 try{return DynamicLibrary.open('libavs_diffusion_vulkan291.so');}catch(e){throw StateError('Vulkan画像生成ライブラリを利用できません。Vulkan SDK・NDK環境を準備してAPKを再ビルドしてください: $e');}
}

int bundledDiffusionJobAbi(String backend)=>backend=='vulkan'?290:289;

Future<int?> environmentCudaAvailableBytes()async=>null;

// ABI 311, only an app-bundled native host is permitted.
DynamicLibrary openBundledOpenUtau(){
 if(Abi.current()!=Abi.androidArm64)throw UnsupportedError('ARM64のみ');
 int api=0;try{api=DynamicLibrary.open('libc.so').lookupFunction<Int32 Function(),int Function()>('android_get_device_api_level')();}catch(_){}
 // android_get_device_api_level is exported by bionic only from API 29.
 if(api<29)throw UnsupportedError('試験的OpenUtauホストにはAndroid API 29以上が必要です');
 // Bionic NativeAOT requires the app-owned OpenSSL (not the OS BoringSSL).
 final crypto=DynamicLibrary.open('libcrypto.so');
 final ssl=DynamicLibrary.open('libssl.so');
 final version=crypto.lookupFunction<Uint64 Function(),int Function()>('OpenSSL_version_num')();
 final sslVersion=ssl.lookupFunction<Uint64 Function(),int Function()>('OpenSSL_version_num')();
 if(version!=0x305000a0||sslVersion!=version)throw StateError('OpenUtau OpenSSL 3.5.10 不一致');
 ssl.lookup<NativeFunction<Pointer<Void> Function(Pointer<Void>)>>('SSL_CTX_new');
 return DynamicLibrary.open('libavs_openutau.so');
}

DynamicLibrary openBundledLlamaGpu529()=>Abi.current()==Abi.androidArm64?DynamicLibrary.open('libavs_llama_vulkan529.so'):(throw UnsupportedError('ARM64のみ'));

DynamicLibrary openBundledWhisperGpu530()=>DynamicLibrary.open('libavs_whisper_vulkan530.so');
String get bundledWhisperGpu530Name=>'vulkan';

List<String> get desktopWhisperBackends531=>const [];

String get comfyWebViewErrorHint531=>'';

void terminateMediaChild532(Process process)=>process.kill(ProcessSignal.sigkill);

// Common ComfyUI capability contract, not OS branches in the GUI.
bool get comfyWebViewSupported533=>true;
bool get comfyMobileSession533=>true;
bool get comfyInProcessSession533=>false;
bool get comfyMobileManagerImport533=>true;

// Live recording capabilities; common dock stays OS-independent.
bool get nativeAndroidRecording534=>true;
bool get nativeIosRecording534=>false;

// Embedded workflow host capability (537).
bool get embeddedWorkflowAndroid537=>true;
bool get embeddedWorkflowIos537=>false;

// Common export and capture UI capabilities (538).
bool get photoPrivateExport538=>true;
bool get captureWindowPicker538=>false;
bool get captureMonitorAudio538=>false;
bool get captureSystemPicker538=>false;
bool get captureSelfOnly538=>false;
bool get captureNativeAppAudio538=>false;
bool get captureMobileWebAudio538=>true;

// Native preview capability; transport details remain in the adapter.
bool get nativeGpuPreviewSupported=>true;
bool get nativeGpuPreviewSharedHandle=>false;

// Platform path comparison for validated output assets.
bool sameNativePath542(String a,String b)=>Platform.isWindows?a.replaceAll('\\','/').toLowerCase()==b.replaceAll('\\','/').toLowerCase():a==b;

List<String> get comfyGpuChoices543=>const ['cpu','vulkan'];

Future<bool> environmentCudaDevicePresent543()async=>false;

bool get nativeGpuPreviewPermanentFailure544=>false;
