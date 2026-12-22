import 'memory_probe.dart';
import 'dart:ffi';
import 'portable_data.dart';
import 'dart:io';
DynamicLibrary openNativeLibrary() => DynamicLibrary.open('${File(Platform.resolvedExecutable).parent.path}/lib/libavs_ffi.so');
Future<Directory> applicationDataRoot() => portableDataRoot();

bool get desktopEncoderProbeSupported=>false;
List<String> encoderCandidates()=>const [];

// Only the app-bundled library; target build integration is pending.
DynamicLibrary openEmbeddedPythonBridge()=>DynamicLibrary.open('${File(Platform.resolvedExecutable).parent.path}/lib/libavs_python_validation.so');

bool get studioAdjacentLaunchSupported=>false;

// DAW platform capabilities; reuse the existing legacy worker/native MIDI paths.
bool get dawLegacyWorkerSupported=>true;
bool get dawSoundFontSourcePathCopySupported=>true;
bool get nijiMobileLifecycle=>false;
bool get nijiTrackerMobileSupported703=>false;
bool get nijiTrackerDesktopSupported703=>Abi.current()==Abi.linuxX64;
bool get nijiTrackerMacPermission702=>false;
bool get nijiTrackerMacPreviewRequired700=>false;
String get nijiTrackerLibraryName702=>'libnijiexpose_embedded_tracker.so';
String get nijiSdlLibraryName702=>'libSDL3.so.0';
String get nijiTrackerPlatform697=>'linux';
bool get nijiTrackerLinuxDeps697=>true;
bool get windowsShellFilePickerSupported=>false;
bool get nativePathCaseInsensitive=>false;
bool get dawLegacyMidiWorkerSupported=>true;
String get dawPythonRelativePath=>'bin/python';
String get dawNativeMidiTransport=>'none';
Future<List<String>> dawPluginRoots()async{final env=Platform.environment,roots=<String>[];void add(String? base,String suffix){if(base!=null&&base.isNotEmpty)roots.add('$base/$suffix');}final home=env['HOME']??env['USERPROFILE'];roots.addAll(['/usr/lib/vst3','/usr/local/lib/vst3','/usr/lib/clap','/usr/local/lib/clap']);for(final d in ['.vst3','.clap','.local/lib/vst3','.local/lib/clap']){add(home,d);}roots.add('${(await applicationDataRoot()).path}/plugins');return roots;}

// Media normalization capability (not live capture or encoder capability).
List<String> mediaFfmpegCandidates()=>[if(Platform.environment['AVS_FFMPEG']?.isNotEmpty==true)Platform.environment['AVS_FFMPEG']!, '${File(Platform.resolvedExecutable).parent.path}/ffmpeg','/usr/bin/ffmpeg','/usr/local/bin/ffmpeg','ffmpeg'];

String get mediaNativeAudioTransport=>'none';

String get mediaNativeVideoTransport=>'none';

String get mediaMp4Transport=>'ffmpeg';
List<String> mediaMp4Encoders(bool hevc)=>[for(final suffix in ['vaapi','nvenc','qsv','amf']) '${hevc?'hevc':'h264'}_$suffix',hevc?'libx265':'libx264'];

// Native indexed video backend (no decoded image cache).
bool get mediaAppleDirectSupported=>false;

// Runtime setup capability: fixed OS-specific discovery and package-manager plans.

List<String> environmentPythonCandidates()=>['/usr/bin/python3','/usr/local/bin/python3'];
List<String>? environmentMediaInstallCommand(){const pk='/usr/bin/pkexec';if(!File(pk).existsSync())return null;for(final args in [['/usr/bin/apt-get','install','-y','ffmpeg'],['/usr/bin/dnf','install','-y','ffmpeg'],['/usr/bin/pacman','-S','--needed','--noconfirm','ffmpeg']]){if(File(args.first).existsSync())return [pk,...args];}return null;}

List<String>? environmentPythonInstallCommand(){const pk='/usr/bin/pkexec';if(!File(pk).existsSync())return null;for(final args in [['/usr/bin/apt-get','install','-y','python3','python3-venv'],['/usr/bin/dnf','install','-y','python3','python3-pip'],['/usr/bin/pacman','-S','--needed','--noconfirm','python','python-pip']]){if(File(args.first).existsSync())return [pk,...args];}return null;}

String? get environmentLlamaRid=>switch(Abi.current()){Abi.linuxX64=>'linux-x64',Abi.linuxArm64=>'linux-arm64',_=>null};

List<String> environmentToolCandidates(String name)=>[for(final d in ['/usr/bin','/usr/local/bin','/opt/local/bin']) '$d/$name',if(name=='dotnet') '/usr/share/dotnet/dotnet',if(name=='nvcc')...['/usr/local/cuda-12.8/bin/nvcc','/usr/local/cuda-12.9/bin/nvcc','/usr/local/cuda/bin/nvcc']];
// Only use already configured, authenticated APT repositories; never install a driver meta-package.
Future<List<String>?> environmentCudaToolkitInstallCommand() async {
 if(environmentLlamaRid!='linux-x64'||!File('/usr/bin/pkexec').existsSync()||!File('/usr/bin/apt-get').existsSync()||!File('/usr/bin/apt-cache').existsSync())return null;
 for(final package in ['cuda-toolkit-12-8','cuda-toolkit-12-9']){
  try{
   final policy=await Process.run('/usr/bin/apt-cache',['policy',package],environment:{'LC_ALL':'C'},runInShell:false).timeout(const Duration(seconds:15));
   final candidate=RegExp(r'^\s*Candidate:\s*(\S+)\s*$',multiLine:true).firstMatch(policy.stdout.toString())?.group(1);
   if(policy.exitCode!=0||candidate==null||!RegExp(r'^[0-9][0-9A-Za-z.+:~\-]*$').hasMatch(candidate))continue;
   final args=['--no-install-recommends','--no-remove','-o','APT::Get::AllowUnauthenticated=false','-o','Acquire::AllowInsecureRepositories=false','install','$package=$candidate'];
   final plan=await Process.run('/usr/bin/apt-get',['-s',...args],environment:{'LC_ALL':'C'},runInShell:false).timeout(const Duration(seconds:45));
   if(plan.exitCode!=0)continue;
   // Refuse driver/kernel transactions and removals even if the configured package graph is unexpected.
   final changes=plan.stdout.toString().split('\n').where((line)=>line.startsWith('Inst ')||line.startsWith('Remv ')||line.startsWith('Purg '));
   if(!changes.any((line)=>line.startsWith('Inst ')))continue;
   if(changes.any((line)=>line.startsWith('Remv ')||line.startsWith('Purg ')||RegExp(r'^Inst (?:cuda-drivers|cuda-compat|nvidia-(?:driver|dkms|kernel|open|headless|utils|compute-utils)|libnvidia-|linux-(?:image|modules|headers)|xserver-xorg-video-nvidia)',caseSensitive:false).hasMatch(line)))continue;
   return ['/usr/bin/pkexec','/usr/bin/apt-get','-y',...args];
  }catch(_){/* no trusted candidate or unsatisfied transaction */}
 }
 return null;
}
List<List<String>> environmentBuildInstallCommands(Set<String> missing){const pk='/usr/bin/pkexec';if(!File(pk).existsSync())return [];final compiler=missing.contains('cc')||missing.contains('c++');for(final plan in [ ['/usr/bin/apt-get','install','-y',if(missing.contains('git'))'git',if(missing.contains('cmake'))'cmake',if(compiler)'build-essential',if(missing.contains('vulkan'))...['libvulkan-dev','glslc'],if(missing.contains('zlib'))'zlib1g-dev',if(missing.contains('dotnet'))'dotnet-sdk-10.0',if(missing.contains('bsdtar'))'libarchive-tools'], ['/usr/bin/dnf','install','-y',if(missing.contains('git'))'git',if(missing.contains('cmake'))'cmake',if(compiler)...['gcc','gcc-c++','make'],if(missing.contains('vulkan'))...['vulkan-loader-devel','shaderc'],if(missing.contains('zlib'))'zlib-devel',if(missing.contains('dotnet'))'dotnet-sdk-10.0',if(missing.contains('bsdtar'))'bsdtar'], ['/usr/bin/pacman','-S','--needed','--noconfirm',if(missing.contains('git'))'git',if(missing.contains('cmake'))'cmake',if(compiler)...['gcc','make'],if(missing.contains('vulkan'))...['vulkan-headers','vulkan-icd-loader','shaderc'],if(missing.contains('zlib'))'zlib',if(missing.contains('dotnet'))'dotnet-sdk',if(missing.contains('bsdtar'))'libarchive'] ]){if(File(plan.first).existsSync())return [[pk,...plan]];}return [];}

// App-private embedded CPython host, distinct from the DAW Python.
bool get environmentEmbeddedPythonSupported=>environmentLlamaRid!=null;
List<String>? environmentEmbeddedPythonSdkInstallCommand(String python){if(python!='/usr/bin/python3'||!File('/usr/bin/pkexec').existsSync())return null;for(final args in [['/usr/bin/apt-get','install','-y','python3-dev'],['/usr/bin/dnf','install','-y','python3-devel']]){if(File(args.first).existsSync())return ['/usr/bin/pkexec',...args];}return null;}

String get environmentEmbeddedPythonPlatform=>'linux';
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
bool get environmentDiffusionCudaSupported=>environmentLlamaRid=='linux-x64';
String? get environmentDiffusionGpuBackend=>'vulkan';

Future<int?> environmentHostAvailableBytes()=>procAvailableBytes();

// Signed, app-bundled native image generation runtime. No downloaded executable.
bool get bundledDiffusionRuntimeSupported=>false;
DynamicLibrary openBundledDiffusion([String backend='cpu'])=>throw UnsupportedError('同梱画像生成未接続');

int bundledDiffusionJobAbi(String backend)=>throw UnsupportedError('同梱画像生成未接続');

Future<int?> environmentCudaAvailableBytes()=>_cudaProbe543(anyDevice:false);
Future<int?> _cudaProbe543({required bool anyDevice})async{
  try{for(final path in ['/usr/bin/nvidia-smi','/usr/local/bin/nvidia-smi','/usr/lib/wsl/lib/nvidia-smi']){
    if(!await File(path).exists())continue;
    final result=await Process.run(path,['--query-gpu=memory.free','--format=csv,noheader,nounits'],runInShell:false).timeout(const Duration(seconds:5));
    if(result.exitCode!=0)continue;final rows=result.stdout.toString().trim().split('\n');if(anyDevice)return rows.any((row){final mib=int.tryParse(row.trim());return mib!=null&&mib>=0;})?0:null;if(rows.length!=1)return null;
    final mib=int.tryParse(rows.single.trim());return mib!=null&&mib>=0?mib*1024*1024:null;
  }}catch(_){}return null;
}

// ABI 311, only an app-bundled native host is permitted.
DynamicLibrary openBundledOpenUtau()=>throw UnsupportedError('モバイルOpenUtau ABIは未接続');

DynamicLibrary openBundledLlamaGpu529()=>throw UnsupportedError('同梱LLM GPU未接続');

DynamicLibrary openBundledWhisperGpu530()=>throw UnsupportedError('Whisper GPU未接続');
String get bundledWhisperGpu530Name=>'unsupported';

List<String> get desktopWhisperBackends531=>environmentLlamaRid=='linux-x64'?const ['cuda','vulkan']:const ['vulkan'];

String get comfyWebViewErrorHint531=>' WebKitGTK 4.1を確認してください。';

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
bool get captureMonitorAudio538=>true;
bool get captureSystemPicker538=>false;
bool get captureSelfOnly538=>false;
bool get captureNativeAppAudio538=>false;
bool get captureMobileWebAudio538=>false;

// Native preview capability; transport details remain in the adapter.
bool get nativeGpuPreviewSupported=>false;
bool get nativeGpuPreviewSharedHandle=>false;

// Platform path comparison for validated output assets.
bool sameNativePath542(String a,String b)=>a==b;

List<String> get comfyGpuChoices543=>['cpu',if(environmentDiffusionCudaSupported)'cuda','vulkan'];

Future<bool> environmentCudaDevicePresent543()async=>await _cudaProbe543(anyDevice:true)!=null;

bool get nativeGpuPreviewPermanentFailure544=>false;
