import 'memory_probe.dart';
import 'dart:io';
import 'dart:ffi';
import 'portable_data.dart';
DynamicLibrary openNativeLibrary() => DynamicLibrary.process();
Future<Directory> applicationDataRoot() => portableDataRoot();

bool get desktopEncoderProbeSupported=>false;
List<String> encoderCandidates()=>const [];

// Only the app-bundled library; target build integration is pending.
DynamicLibrary openEmbeddedPythonBridge()=>DynamicLibrary.process();

bool get studioAdjacentLaunchSupported=>false;

// DAW platform capabilities; reuse the existing legacy worker/native MIDI paths.
bool get dawLegacyWorkerSupported=>true;
bool get dawSoundFontSourcePathCopySupported=>true;
bool get nijiMobileLifecycle=>false;
bool get nijiTrackerMobileSupported703=>false;
bool get nijiTrackerDesktopSupported703=>Abi.current()==Abi.macosArm64;
bool get nijiTrackerMacPermission702=>true;
bool get nijiTrackerMacPreviewRequired700=>true;
String get nijiTrackerLibraryName702=>'libnijiexpose_embedded_tracker.dylib';
String get nijiSdlLibraryName702=>'libSDL3.0.dylib';
String get nijiTrackerPlatform697=>'macos';
bool get nijiTrackerLinuxDeps697=>false;
bool get windowsShellFilePickerSupported=>false;
bool get nativePathCaseInsensitive=>false;
bool get dawLegacyMidiWorkerSupported=>false;
String get dawPythonRelativePath=>'bin/python';
String get dawNativeMidiTransport=>'ffi';
Future<List<String>> dawPluginRoots()async{final env=Platform.environment,roots=<String>[];void add(String? base,String suffix){if(base!=null&&base.isNotEmpty)roots.add('$base/$suffix');}final home=env['HOME']??env['USERPROFILE'];roots.addAll(['/Library/Audio/Plug-Ins/VST3','/Library/Audio/Plug-Ins/CLAP']);add(home,'Library/Audio/Plug-Ins/VST3');add(home,'Library/Audio/Plug-Ins/CLAP');roots.add('${(await applicationDataRoot()).path}/plugins');return roots;}

// Media normalization capability (not live capture or encoder capability).
List<String> mediaFfmpegCandidates()=>[if(Platform.environment['AVS_FFMPEG']?.isNotEmpty==true)Platform.environment['AVS_FFMPEG']!, '${File(Platform.resolvedExecutable).parent.path}/ffmpeg','/opt/homebrew/bin/ffmpeg','/usr/local/bin/ffmpeg','ffmpeg'];

String get mediaNativeAudioTransport=>'ffi';

String get mediaNativeVideoTransport=>'ffi';

String get mediaMp4Transport=>'ffi_ffmpeg';
List<String> mediaMp4Encoders(bool hevc)=>[hevc?'hevc_videotoolbox':'h264_videotoolbox',hevc?'libx265':'libx264'];

// Native indexed video backend (no decoded image cache).
bool get mediaAppleDirectSupported=>true;

// Runtime setup capability: fixed OS-specific discovery and package-manager plans.

List<String> environmentPythonCandidates()=>[for(final dir in ['/opt/homebrew/bin','/usr/local/bin','/usr/bin']) for(final v in ['3.12','3.11','3.10','3.13','3']) '$dir/python$v'];
List<String>? environmentMediaInstallCommand(){for(final exe in ['/opt/homebrew/bin/brew','/usr/local/bin/brew']){if(File(exe).existsSync())return [exe,'install','ffmpeg'];}return null;}

List<String>? environmentPythonInstallCommand(){for(final exe in ['/opt/homebrew/bin/brew','/usr/local/bin/brew']){if(File(exe).existsSync())return [exe,'install','python@3.12'];}return null;}

String? get environmentLlamaRid=>switch(Abi.current()){Abi.macosX64=>'osx-x64',Abi.macosArm64=>'osx-arm64',_=>null};

List<String> environmentToolCandidates(String name)=>[for(final d in ['/usr/bin','/opt/homebrew/bin','/usr/local/bin','/opt/local/bin']) '$d/${name=='bsdtar'?'tar':name}',if(name=='dotnet')...['/usr/local/share/dotnet/dotnet','/opt/homebrew/opt/dotnet@10/bin/dotnet','/usr/local/opt/dotnet@10/bin/dotnet']];
Future<List<String>?> environmentCudaToolkitInstallCommand() async=>null;
List<List<String>> environmentBuildInstallCommands(Set<String> missing){final compiler=missing.contains('cc')||missing.contains('c++');if(compiler||missing.contains('zlib'))return [['/usr/bin/xcode-select','--install']];for(final exe in ['/opt/homebrew/bin/brew','/usr/local/bin/brew']){if(File(exe).existsSync()){final args=[if(missing.contains('git'))'git',if(missing.contains('cmake'))'cmake',if(missing.contains('dotnet'))'dotnet@10'];if(args.isNotEmpty)return [[exe,'install',...args]];}}return [];}

// App-private embedded CPython host, distinct from the DAW Python.
bool get environmentEmbeddedPythonSupported=>environmentLlamaRid!=null;
List<String>? environmentEmbeddedPythonSdkInstallCommand(String python)=>null;

String get environmentEmbeddedPythonPlatform=>'darwin';
Map<String,String> environmentEmbeddedPythonProcessEnvironment(String? scratch)=>{'LANG':'C.UTF-8','LC_ALL':'C.UTF-8',if(scratch!=null)'TMPDIR':scratch};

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
bool get environmentDiffusionCudaSupported=>false;
String? get environmentDiffusionGpuBackend=>'metal';

Future<int?> environmentHostAvailableBytes()=>macAvailableBytes();

// Signed, app-bundled native image generation runtime. No downloaded executable.
bool get bundledDiffusionRuntimeSupported=>false;
DynamicLibrary openBundledDiffusion([String backend='cpu'])=>throw UnsupportedError('同梱画像生成未接続');

int bundledDiffusionJobAbi(String backend)=>throw UnsupportedError('同梱画像生成未接続');

Future<int?> environmentCudaAvailableBytes()async=>null;

// ABI 311, only an app-bundled native host is permitted.
DynamicLibrary openBundledOpenUtau()=>throw UnsupportedError('モバイルOpenUtau ABIは未接続');

DynamicLibrary openBundledLlamaGpu529()=>throw UnsupportedError('同梱LLM GPU未接続');

DynamicLibrary openBundledWhisperGpu530()=>throw UnsupportedError('Whisper GPU未接続');
String get bundledWhisperGpu530Name=>'unsupported';

List<String> get desktopWhisperBackends531=>const ['metal'];

String get comfyWebViewErrorHint531=>'';

void terminateMediaChild532(Process process)=>process.kill(ProcessSignal.sigkill);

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
bool get captureWindowPicker538=>false;
bool get captureMonitorAudio538=>false;
bool get captureSystemPicker538=>true;
bool get captureSelfOnly538=>false;
bool get captureNativeAppAudio538=>true;
bool get captureMobileWebAudio538=>false;

// Native preview capability; transport details remain in the adapter.
bool get nativeGpuPreviewSupported=>true;
bool get nativeGpuPreviewSharedHandle=>false;

// Platform path comparison for validated output assets.
bool sameNativePath542(String a,String b)=>a==b;

List<String> get comfyGpuChoices543=>const ['cpu','mps'];

Future<bool> environmentCudaDevicePresent543()async=>false;

bool get nativeGpuPreviewPermanentFailure544=>false;
