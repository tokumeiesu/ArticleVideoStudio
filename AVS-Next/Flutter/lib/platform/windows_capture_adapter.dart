// OS adapter only. Port of Foundation05.39 WindowsInputDiscovery and WGC graph.
import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';
import '../media_import.dart' show findMediaFfmpeg;

class CaptureWindow {
  const CaptureWindow(this.handle,this.processId,this.title);
  final int handle,processId;
  final String title;
}
class CaptureAudioDevice {
  const CaptureAudioDevice(this.name,this.endpoint,{this.processWindow});
  final CaptureWindow? processWindow;
  final String name,endpoint;
}
class WindowsCaptureOptions {
  const WindowsCaptureOptions(this.windows,this.audioDevices,this.wgc);
  final List<CaptureWindow> windows;
  final List<CaptureAudioDevice> audioDevices;
  final bool wgc;
}
class _Win32 {
  final user=DynamicLibrary.open('user32.dll');
  late final enumWindows=user.lookupFunction<Int32 Function(Pointer<NativeFunction<Int32 Function(IntPtr,IntPtr)>>,IntPtr),int Function(Pointer<NativeFunction<Int32 Function(IntPtr,IntPtr)>>,int)>('EnumWindows');
  late final visible=user.lookupFunction<Int32 Function(IntPtr),int Function(int)>('IsWindowVisible');
  late final pidFor=user.lookupFunction<Uint32 Function(IntPtr,Pointer<Uint32>),int Function(int,Pointer<Uint32>)>('GetWindowThreadProcessId');
  late final dwmCloaked=DynamicLibrary.open('dwmapi.dll').lookupFunction<Int32 Function(IntPtr,Uint32,Pointer<Uint32>,Uint32),int Function(int,int,Pointer<Uint32>,int)>('DwmGetWindowAttribute');
  late final text=user.lookupFunction<Int32 Function(IntPtr,Pointer<Utf16>,Int32),int Function(int,Pointer<Utf16>,int)>('GetWindowTextW');
  int process(int hwnd){final out=calloc<Uint32>();try{return pidFor(hwnd,out)==0?0:out.value;}finally{calloc.free(out);}}
  String title(int hwnd){final out=calloc<Uint16>(1024);try{final n=text(hwnd,out.cast<Utf16>(),1024);return n<=0?'':out.cast<Utf16>().toDartString(length:n).trim();}finally{calloc.free(out);}}
  bool cloaked(int hwnd){final out=calloc<Uint32>();try{return dwmCloaked(hwnd,14,out,4)==0&&out.value!=0;}catch(_){return false;}finally{calloc.free(out);}}
}
_Win32? _enumerator;
List<CaptureWindow>? _windows;
int _seen=0;
int _visit(int hwnd,int unused){
  // Synchronous EnumWindows callback on the invoking isolate only.
  try{final api=_enumerator!,rows=_windows!;if(++_seen>4096||rows.length>=256)return 0;
    if(hwnd<=0||api.visible(hwnd)==0||api.cloaked(hwnd))return 1;
    final process=api.process(hwnd);if(process==0||process==pid)return 1;
    final title=api.title(hwnd);if(title.isNotEmpty)rows.add(CaptureWindow(hwnd,process,title));
  }catch(_){return 0;}return 1;
}
List<CaptureWindow> listWindowsCaptureTargets(){
  if(!Platform.isWindows)return const [];
  final rows=<CaptureWindow>[];_enumerator=_Win32();_windows=rows;_seen=0;
  try{_enumerator!.enumWindows(Pointer.fromFunction<Int32 Function(IntPtr,IntPtr)>(_visit,0),0);}
  finally{_enumerator=null;_windows=null;}
  rows.sort((a,b)=>a.title.toLowerCase().compareTo(b.title.toLowerCase()));return rows;
}
bool captureWindowValid(CaptureWindow window){
  if(!Platform.isWindows||window.handle<=0||window.processId<=0||window.processId==pid)return false;
  final api=_Win32();return api.visible(window.handle)!=0&&api.process(window.handle)==window.processId;
}
bool hasWindowsGraphicsCapture(String help)=>const ['hwnd','dup_frames','capture_cursor','display_border','max_framerate','resize_mode','scale_aspect'].every((s)=>RegExp('^\\s*$s\\s+',multiLine:true).hasMatch(help));
String windowsCaptureGraph(int hwnd){if(hwnd<=0)throw ArgumentError.value(hwnd);return 'gfxcapture=hwnd=0x${hwnd.toRadixString(16)}:capture_cursor=0:display_border=1:dup_frames=1:max_framerate=30:resize_mode=scale_aspect,hwdownload,format=bgra';}
/// Use unique alternative device names, not ambiguous friendly labels. Never accept a user-typed FFmpeg input string.
List<CaptureAudioDevice> parseDirectShowAudio(String output){
  final result=<CaptureAudioDevice>[];String? pending;final seen=<String>{};
  for(final line in const LineSplitter().convert(output)){
    final device=RegExp(r'"([^"\r\n]+)"\s+\((audio|video)(?:, video|, audio)?\)\s*$').firstMatch(line);
    if(device!=null){pending=device.group(2)=='audio'?device.group(1):null;continue;}
    final alt=RegExp(r'Alternative name "([^"\r\n]+)"\s*$').firstMatch(line);
    if(alt!=null){final value=alt.group(1)!;if(pending!=null&&value.startsWith('@device_')&&!value.contains(':')&&value.length<=4096&&seen.add(value))result.add(CaptureAudioDevice(pending,value));pending=null;}
  }return result.take(128).toList();
}
Future<String> _probe(String exe,List<String> args)async{
  final process=await Process.start(exe,args,runInShell:false);final out=<int>[],err=<int>[];
  void append(List<int> target,List<int> bytes){final room=262144-target.length;if(room>0)target.addAll(bytes.take(room));}
  final drain=Future.wait([process.stdout.forEach((b)=>append(out,b)),process.stderr.forEach((b)=>append(err,b))]);
  try{await process.exitCode.timeout(const Duration(seconds:5));await drain.timeout(const Duration(seconds:2));return '${utf8.decode(out,allowMalformed:true)}\n${utf8.decode(err,allowMalformed:true)}';}
  finally{process.kill();}
}
Future<WindowsCaptureOptions> discoverWindowsCaptureOptions()async{
  if(!Platform.isWindows)return const WindowsCaptureOptions([],[],false);
  final windows=listWindowsCaptureTargets();var wgc=false;var audio=<CaptureAudioDevice>[];
  String? exe;try{exe=await findMediaFfmpeg();}catch(_){}
  if(exe!=null){
  try{wgc=hasWindowsGraphicsCapture(await _probe(exe,['-hide_banner','-h','filter=gfxcapture']));}catch(_){}
  try{audio=parseDirectShowAudio(await _probe(exe,['-nostdin','-hide_banner','-f','dshow','-list_devices','true','-i','dummy']));}catch(_){}
  }
  return WindowsCaptureOptions(windows,audio,wgc);
}
List<String> windowsAudioArgs(CaptureAudioDevice device){
  if(!device.endpoint.startsWith('@device_')||device.endpoint.contains(':')||device.endpoint.contains('"')||device.endpoint.contains('\n')||device.endpoint.contains('\r'))throw ArgumentError('invalid DirectShow endpoint');
  return ['-hide_banner','-loglevel','error','-nostdin','-f','dshow','-audio_buffer_size','40','-i','audio=${device.endpoint}','-vn','-sn','-dn','-ar','48000','-ac','2','-c:a','pcm_s16le','-flush_packets','1','-f','s16le','pipe:1'];
}
File _processLoopbackHelper()=>File('${File(Platform.resolvedExecutable).parent.path}/avs_process_loopback.exe');
bool get windowsProcessAudioAvailable=>Platform.isWindows&&_processLoopbackHelper().existsSync();
CaptureAudioDevice processAudioDevice(CaptureWindow window)=>CaptureAudioDevice('選択アプリの再生音声','process-loopback',processWindow:window);
Future<Process> openWindowsCaptureAudio(CaptureAudioDevice device)async{
  if(!Platform.isWindows)throw UnsupportedError('Windows audio only');
  final window=device.processWindow;
  if(window!=null){
    if(!windowsProcessAudioAvailable)throw UnsupportedError('WASAPIヘルパーがありません');
    if(!captureWindowValid(window))throw StateError('選択したアプリが変更されました');
    return Process.start(_processLoopbackHelper().path,[window.processId.toString(),pid.toString()],runInShell:false);
  }
  final exe=await findMediaFfmpeg();return Process.start(exe,windowsAudioArgs(device),runInShell:false);
}
File _screenCaptureHelper941()=>File('${File(Platform.resolvedExecutable).parent.path}/avs_screen_capture.exe');
Future<Process> openWindowsNativeCapture941(CaptureWindow? window)async{
  if(!Platform.isWindows||!_screenCaptureHelper941().existsSync())throw UnsupportedError('Windows画面キャプチャーヘルパーがありません');
  if(window!=null&&!captureWindowValid(window))throw StateError('選択したウィンドウが変更されました');
  return Process.start(_screenCaptureHelper941().path,[ (window?.handle??0).toString(), (window?.processId??0).toString() ],runInShell:false);
}
Future<Process> openWindowsCaptureWindow(CaptureWindow window,List<String> outputArgs)async{
  if(!captureWindowValid(window))throw StateError('選択したウィンドウが閉じられたか変更されました');
  String? exe;
  try{
    final candidate=await findMediaFfmpeg();
    if(hasWindowsGraphicsCapture(await _probe(candidate,['-hide_banner','-h','filter=gfxcapture'])))exe=candidate;
  }catch(_){}
  if(exe==null)return openWindowsNativeCapture941(window);
  if(!captureWindowValid(window))throw StateError('選択したウィンドウが変更されました');
  return Process.start(exe,['-hide_banner','-loglevel','error','-nostdin','-f','lavfi','-i',windowsCaptureGraph(window.handle),...outputArgs],runInShell:false);
}
