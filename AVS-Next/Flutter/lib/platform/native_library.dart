import 'dart:io';
import 'portable_data.dart';
import 'dart:ffi';
// Replaced in the isolated runner by exactly one OS adapter. Never guess a target.
DynamicLibrary openNativeLibrary() => throw UnsupportedError('Universal Managerで対象OSのランナーを生成してください');
Future<Directory> applicationDataRoot() => sandboxDataRoot();
bool get desktopEncoderProbeSupported=>false;
List<String> encoderCandidates()=>const [];

// Embedded runtime packaging is not connected yet. Never use a system Python or external AI server.
DynamicLibrary openEmbeddedPythonBridge()=>throw UnsupportedError('対象OSの内蔵Python ABIは未接続');

bool get studioAdjacentLaunchSupported=>false;

// DAW platform capabilities; reuse the existing legacy worker/native MIDI paths.
bool get dawLegacyWorkerSupported=>false;
bool get dawSoundFontSourcePathCopySupported=>false;
bool get nijiMobileLifecycle=>false;
bool get nijiTrackerMobileSupported703=>false;
bool get nijiTrackerDesktopSupported703=>false;
bool get nijiTrackerMacPermission702=>false;
bool get nijiTrackerMacPreviewRequired700=>false;
String get nijiTrackerLibraryName702=>'';
String get nijiSdlLibraryName702=>'';
String get nijiTrackerPlatform697=>'unsupported';
bool get nijiTrackerLinuxDeps697=>false;
bool get windowsShellFilePickerSupported=>false;
bool get nativePathCaseInsensitive=>false;

bool get dawLegacyMidiWorkerSupported=>false;
String get dawPythonRelativePath=>'bin/python';
String get dawNativeMidiTransport=>'none';
Future<List<String>> dawPluginRoots()async=>const [];

List<String> mediaFfmpegCandidates()=>const [];

String get mediaNativeAudioTransport=>'none';

String get mediaNativeVideoTransport=>'none';

String get mediaMp4Transport=>'none';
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
String? get environmentDiffusionGpuBackend=>null;

Future<int?> environmentHostAvailableBytes()async=>null;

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

List<String> get desktopWhisperBackends531=>const [];

String get comfyWebViewErrorHint531=>'';

void terminateMediaChild532(Process process)=>process.kill();

// Staging adapter replaces these conservative defaults.
bool get comfyWebViewSupported533=>false;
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
bool get captureSystemPicker538=>false;
bool get captureSelfOnly538=>false;
bool get captureNativeAppAudio538=>false;
bool get captureMobileWebAudio538=>false;

// Native preview capability; transport details remain in the adapter.
bool get nativeGpuPreviewSupported=>false;
bool get nativeGpuPreviewSharedHandle=>false;

// Platform path comparison for validated output assets.
bool sameNativePath542(String a,String b)=>a==b;

List<String> get comfyGpuChoices543=>const ['cpu'];

Future<bool> environmentCudaDevicePresent543()async=>false;

bool get nativeGpuPreviewPermanentFailure544=>false;
