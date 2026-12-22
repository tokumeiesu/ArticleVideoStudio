import 'dart:io';
import 'dart:ffi';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'portable_data.dart';
DynamicLibrary openNativeLibrary() => DynamicLibrary.process();
Future<Directory> applicationDataRoot() => sandboxDataRoot();

bool get desktopEncoderProbeSupported=>false;
List<String> encoderCandidates()=>const [];

// Only the app-bundled library; target build integration is pending.
String get _appBundle=>File(Platform.resolvedExecutable).parent.path;
DynamicLibrary openEmbeddedPythonBridge()=>DynamicLibrary.open('$_appBundle/Frameworks/AvsPythonBridge.framework/AvsPythonBridge');

bool get studioAdjacentLaunchSupported=>false;

// DAW platform capabilities; reuse the existing legacy worker/native MIDI paths.
bool get dawLegacyWorkerSupported=>false;
bool get dawSoundFontSourcePathCopySupported=>false;
const _nijiIosTracker705=bool.fromEnvironment('AVS_NIJI_IOS705');
bool get nijiMobileLifecycle=>true;
bool get nijiTrackerMobileSupported703=>_nijiIosTracker705&&Abi.current()==Abi.iosArm64;
bool get nijiTrackerDesktopSupported703=>false;
bool get nijiTrackerMacPermission702=>false;
bool get nijiTrackerMacPreviewRequired700=>false;
String get nijiTrackerLibraryName702=>'libnijiexpose_embedded_tracker.dylib';
String get nijiSdlLibraryName702=>'libSDL3.0.dylib';
String get nijiTrackerPlatform697=>'ios';
bool get nijiTrackerLinuxDeps697=>false;
bool get windowsShellFilePickerSupported=>false;
bool get nativePathCaseInsensitive=>false;
bool get dawLegacyMidiWorkerSupported=>false;
String get dawPythonRelativePath=>'bin/python';
String get dawNativeMidiTransport=>'ffi';
Future<List<String>> dawPluginRoots()async=>const [];

// Media normalization capability (not live capture or encoder capability).
List<String> mediaFfmpegCandidates()=>const [];

String get mediaNativeAudioTransport=>'ffi';

String get mediaNativeVideoTransport=>'ffi';

String get mediaMp4Transport=>'ffi';
List<String> mediaMp4Encoders(bool hevc)=>const [];

// Native indexed video backend (no decoded image cache).
bool get mediaAppleDirectSupported=>true;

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
bool get bundledFixedWheelExecutionSupported=>false;
String get bundledWorkflowDescription=>'アプリ同梱CPython 3.15.2（iOS ARM64・iOS 16+）';
Future<String> prepareBundledWorkflowHome()async{
 final home=Directory('$_appBundle/python');
 final manifest=File('${home.path}/avs-python-resources.json');
 if(await FileSystemEntity.type(manifest.path,followLinks:false)!=FileSystemEntityType.file||await manifest.length()>4*1024*1024)throw StateError('iOS同梱CPython導入記録不足');
 final data=jsonDecode(await manifest.readAsString()) as Map<String,dynamic>,files=data['files'];
 if(data['version']!='3.15.2'||files is! Map||files.isEmpty||files.length>50000)throw StateError('iOS同梱CPython導入記録不一致');
 final seen=<String>{};
 await for(final p in home.list(recursive:true,followLinks:false)){
  if(p is Link)throw StateError('同梱Pythonに不正なリンク');if(p is Directory)continue;if(p is! File)throw StateError('同梱Pythonに不正ファイル');
  final name=p.path.substring(home.path.length+1);if(name=='avs-python-resources.json')continue;
  if(!files.containsKey(name)||(await sha256.bind(p.openRead()).first).toString()!=files[name])throw StateError('同梱Python資産の不一致: $name');seen.add(name);
  if(name.endsWith('.fwork')){final rel=await p.readAsString();final match=RegExp(r'^Frameworks/([A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*)\.framework/([A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*)$').firstMatch(rel);if(match==null||match.group(1)!=match.group(2)||!await File('$_appBundle/$rel').exists())throw StateError('署名済み拡張Framework不足');final origin=File('$_appBundle/Frameworks/${match.group(1)}.framework/${match.group(1)}.origin');if(await FileSystemEntity.type(origin.path,followLinks:false)!=FileSystemEntityType.file||await origin.length()>4096||await origin.readAsString()!='python/$name')throw StateError('署名済み拡張Frameworkのorigin不一致');}
 }
 if(seen.length!=files.length)throw StateError('同梱Python資産不足');
 return home.path;
}

// App-bundled Whisper native job ABI. Only supported adapter opens it.
DynamicLibrary openBundledWhisper()=>DynamicLibrary.open('$_appBundle/Frameworks/AvsWhisper.framework/AvsWhisper');

DynamicLibrary openBundledLlama()=>Abi.current()==Abi.iosArm64?DynamicLibrary.open('$_appBundle/Frameworks/AvsLlama.framework/AvsLlama'):(throw UnsupportedError('ARM64のみ'));

DynamicLibrary openBundledVoice()=>Abi.current()==Abi.iosArm64?DynamicLibrary.open('$_appBundle/Frameworks/AvsVoice.framework/AvsVoice'):(throw UnsupportedError('ARM64のみ'));
Future<String> prepareBundledVoiceDictionary()async{
 final root=Directory('$_appBundle/AvsVoice342Resources'),manifest=File('$_appBundle/AvsVoice342Resources/avs-voice-resources.json');
 if(await FileSystemEntity.type(manifest.path,followLinks:false)!=FileSystemEntityType.file||await manifest.length()>1024*1024)throw StateError('同梱VOICEVOX資産記録不足');
 final data=jsonDecode(await manifest.readAsString()),files=data is Map?data['files']:null;
 if(data is! Map||data['abi']!=275||files is! Map||files.isEmpty||files.length>2000)throw StateError('同梱VOICEVOX資産記録不正');
 final seen=<String>{};
 await for(final p in root.list(recursive:true,followLinks:false)){
  if(p is Link)throw StateError('同梱VOICEVOX資産リンク不正');if(p is Directory)continue;if(p is! File)throw StateError('同梱VOICEVOX資産不正');
  final name=p.path.substring(root.path.length+1);if(name=='avs-voice-resources.json')continue;
  if(!files.containsKey(name)||(await sha256.bind(p.openRead()).first).toString()!=files[name])throw StateError('同梱VOICEVOX資産不一致: $name');seen.add(name);
 }
 if(seen.length!=files.length||!seen.contains('dictionary/sys.dic'))throw StateError('同梱VOICEVOX資産不足');
 return '${root.path}/dictionary';
}
String bundledAivisOrtPath()=> '$_appBundle/Frameworks/voicevox_onnxruntime.framework/voicevox_onnxruntime';

// Explicit accelerator profile offered by the selected platform adapter.
bool get environmentDiffusionCudaSupported=>false;
String? get environmentDiffusionGpuBackend=>bundledDiffusionRuntimeSupported?'metal':null;

// Apple process allocation headroom, not total RAM or a separate VRAM pool.
Future<int?> environmentHostAvailableBytes()async{
 try{return DynamicLibrary.process().lookupFunction<UintPtr Function(),int Function()>('os_proc_available_memory')();}catch(_){return null;}
}

// Signed, app-bundled native image generation runtime. No downloaded executable.
bool get bundledDiffusionRuntimeSupported=>Abi.current()==Abi.iosArm64;
DynamicLibrary openBundledDiffusion([String backend='cpu'])=>bundledDiffusionRuntimeSupported?DynamicLibrary.open('$_appBundle/Frameworks/AvsDiffusion.framework/AvsDiffusion'):(throw UnsupportedError('ARM64のみ')); 

int bundledDiffusionJobAbi(String backend)=>290;

Future<int?> environmentCudaAvailableBytes()async=>null;

// ABI 311, only an app-bundled native host is permitted.
DynamicLibrary openBundledOpenUtau()=>Abi.current()==Abi.iosArm64?DynamicLibrary.open('$_appBundle/Frameworks/AvsOpenUtau.framework/AvsOpenUtau'):(throw UnsupportedError('ARM64のみ'));

DynamicLibrary openBundledLlamaGpu529()=>openBundledLlama();

DynamicLibrary openBundledWhisperGpu530()=>openBundledWhisper();
String get bundledWhisperGpu530Name=>'metal';

List<String> get desktopWhisperBackends531=>const [];

String get comfyWebViewErrorHint531=>'';

void terminateMediaChild532(Process process)=>process.kill(ProcessSignal.sigkill);

// Common ComfyUI capability contract, not OS branches in the GUI.
bool get comfyWebViewSupported533=>true;
bool get comfyMobileSession533=>true;
bool get comfyInProcessSession533=>true;
bool get comfyMobileManagerImport533=>false;

// Live recording capabilities; common dock stays OS-independent.
bool get nativeAndroidRecording534=>false;
bool get nativeIosRecording534=>true;

// Embedded workflow host capability (537).
bool get embeddedWorkflowAndroid537=>false;
bool get embeddedWorkflowIos537=>true;

// Common export and capture UI capabilities (538).
bool get photoPrivateExport538=>true;
bool get captureWindowPicker538=>false;
bool get captureMonitorAudio538=>false;
bool get captureSystemPicker538=>false;
bool get captureSelfOnly538=>true;
bool get captureNativeAppAudio538=>false;
bool get captureMobileWebAudio538=>false;

// Native preview capability; transport details remain in the adapter.
bool get nativeGpuPreviewSupported=>true;
bool get nativeGpuPreviewSharedHandle=>false;

// Platform path comparison for validated output assets.
bool sameNativePath542(String a,String b)=>a==b;

List<String> get comfyGpuChoices543=>const ['cpu','mps'];

Future<bool> environmentCudaDevicePresent543()async=>false;

bool get nativeGpuPreviewPermanentFailure544=>false;
