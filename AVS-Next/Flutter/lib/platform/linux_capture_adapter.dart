import 'dart:io';
import 'dart:convert';
import '../media_import.dart' show findMediaFfmpeg;
import 'windows_capture_adapter.dart' show CaptureAudioDevice,CaptureWindow;

bool get waylandCapture=>Platform.isLinux&&(Platform.environment['XDG_SESSION_TYPE']?.toLowerCase()=='wayland'||(Platform.environment['WAYLAND_DISPLAY']??'').isNotEmpty);
File get _portalHelper=>File('${File(Platform.resolvedExecutable).parent.path}/lib/avs_wayland_capture344.py');
bool get waylandHelperAvailable=>waylandCapture&&_portalHelper.existsSync();
class WaylandScope792 {
  const WaylandScope792(this.bits,{this.error,this.embeddedCursor=false});
  final int bits;
  final String? error;
  final bool embeddedCursor;
  bool get monitor=>bits&1!=0;
  bool get window=>bits&2!=0;
}
WaylandScope792 parseWaylandScope792(String output){
  final m=RegExp(r'^AVS_WAYLAND_SCOPES ([0-3])(?: CURSOR ([02]))?$').firstMatch(output.trim());
  final bits=m==null?0:int.parse(m[1]!);
  return WaylandScope792(bits,embeddedCursor:bits!=0&&m?.group(2)=='2',error:bits==0?'共有できる映像ソースがありません。':null);
}
Future<WaylandScope792> discoverWaylandScope792()async{
  const unavailable=WaylandScope792(0,error:'Wayland共有の対応状況を確認できません。');
  if(!waylandHelperAvailable)return unavailable;
  Process? p;
  try{
    p=await Process.start('/usr/bin/python3',[_portalHelper.path,'--capabilities'],runInShell:false);
    final output=StringBuffer(),diagnostic=StringBuffer();
    Future<void> read(Stream<List<int>> stream,StringBuffer sink)=>stream.forEach((bytes){
      final remaining=1024-sink.length;
      if(remaining>0)sink.write(String.fromCharCodes(bytes.take(remaining)));
    });
    final reads=Future.wait([read(p.stdout,output),read(p.stderr,diagnostic)]);
    final code=await p.exitCode.timeout(const Duration(seconds:7));
    await reads.timeout(const Duration(seconds:1));
    if(code==0)return parseWaylandScope792(output.toString());
    return WaylandScope792(0,error:waylandCaptureError(diagnostic.toString())??unavailable.error);
  }catch(_){return unavailable;}
  finally{p?.kill();}
}

Future<Process> openWaylandCapture(String mode,{bool includeCursor=false})async{
  if(!waylandHelperAvailable)throw UnsupportedError('Waylandキャプチャーヘルパーがありません');
  if(mode!='monitor'&&mode!='window')throw ArgumentError.value(mode);
  // Use the system Python, which owns the distro-provided GI/GStreamer bindings.
  return Process.start('/usr/bin/python3',[_portalHelper.path,mode,'768','432','30',if(includeCursor)'embedded'],runInShell:false);
}
String? waylandCaptureError(String line)=>switch(line.trim()){
  'AVS_PORTAL_DEPS'=>'Wayland入力にはPython 3・PyGObject・GStreamer・PipeWireプラグインが必要です。',
  'AVS_PORTAL_UNAVAILABLE'=>'画面共有ポータルを開けません。OSのポータル設定を確認してください。',
  'AVS_PORTAL_WINDOW_UNAVAILABLE'=>'このポータルはアプリ共有に対応していません。画面全体へは切り替えません。',
  'AVS_PORTAL_REQUEST_TIMEOUT'=>'画面共有の許可応答が時間内に届きませんでした。',
  'AVS_PORTAL_FRAME_TIMEOUT'=>'画面共有を許可しましたが、PipeWireから映像が届きませんでした。',
  'AVS_PORTAL_CANCELLED'=>'画面共有がキャンセルされました。',
  'AVS_PORTAL_SESSION_CLOSED'=>'OSまたは共有元が画面共有を終了しました。別の画面には切り替えません。',
  'AVS_PORTAL_TARGET_UNSUPPORTED'=>'選択した共有元をこのPipeWireプラグインで固定できません。画面共有は開始しません。',
  'AVS_PORTAL_CURSOR_UNAVAILABLE'=>'このWayland環境ではカーソルを含められません。共有を開始せずに終了しました。',
  'AVS_PORTAL_STREAM_ERROR'=>'PipeWireの映像取得が終了しました。',_=>null};
File get _pulseHelper780=>File('${File(Platform.resolvedExecutable).parent.path}/lib/avs_pulse_capture780.py');
bool validPulseSource(String name)=>name.length<=512&&RegExp(r'^[A-Za-z0-9_.-]+$').hasMatch(name)&&name!='default'&&name!='@DEFAULT_SOURCE@';
List<CaptureAudioDevice> parsePulseSources(String output){
  final result=<CaptureAudioDevice>[];final seen=<String>{};
  for(final line in output.split('\n')){final columns=line.trim().split(RegExp(r'\s+'));if(columns.length<2||int.tryParse(columns[0])==null)continue;final name=columns[1];if(validPulseSource(name)&&seen.add(name))result.add(CaptureAudioDevice(name.endsWith('.monitor')?'再生音声: $name':'音声入力: $name',name));if(result.length>=128)break;}return result;
}
Future<List<CaptureAudioDevice>> discoverLinuxCaptureAudio()async{
  if(!Platform.isLinux)return const [];
  try{final helper=_pulseHelper780;final p=helper.existsSync()?await Process.start('/usr/bin/python3',[helper.path,'--list'],runInShell:false):await Process.start('pactl',['list','short','sources'],runInShell:false);try{final out=p.stdout.fold<List<int>>(<int>[],(a,b){if(a.length<262144)a.addAll(b.take(262144-a.length));return a;});final err=p.stderr.drain<void>();final code=await p.exitCode.timeout(const Duration(seconds:4));await err.timeout(const Duration(seconds:2));final bytes=await out.timeout(const Duration(seconds:2));return code==0?parsePulseSources(String.fromCharCodes(bytes)):const [];}finally{p.kill();}}catch(_){return const [];}
}
Future<bool> linuxProcessCaptureAudioAvailable812()async{
  if(!x11WindowCapture||!_pulseHelper780.existsSync())return false;
  try{return (await _x11Probe('/usr/bin/python3',[_pulseHelper780.path,'--process-support'])).trim()=='AVS_PULSE_PROCESS_812';}
  catch(_){return false;}
}
List<String> linuxProcessAudioArgs812(String helper,CaptureWindow window){
  if(window.handle<=0||window.processId<=0||window.processId>0x7fffffff||window.processId==pid)throw ArgumentError('Invalid Linux application');
  return [helper,'--record-process',window.processId.toString()];
}

List<String> linuxAudioArgs(CaptureAudioDevice device){
  if(device.processWindow!=null||!validPulseSource(device.endpoint))throw ArgumentError('invalid PulseAudio source');
  return ['-hide_banner','-loglevel','error','-nostdin','-f','pulse','-i',device.endpoint,'-vn','-sn','-dn','-ar','48000','-ac','2','-c:a','pcm_s16le','-flush_packets','1','-f','s16le','pipe:1'];
}
Future<Process> openLinuxCaptureAudio(CaptureAudioDevice device)async{
  if(!Platform.isLinux)throw UnsupportedError('Linux audio only');
  final window=device.processWindow;
  if(window!=null){
    if(device.endpoint!='process-loopback'||!_pulseHelper780.existsSync()||!await x11CaptureWindowValid(window)){
      throw StateError('Selected Linux application is no longer available');
    }
    return Process.start('/usr/bin/python3',linuxProcessAudioArgs812(_pulseHelper780.path,window),runInShell:false);
  }
  final devices=await discoverLinuxCaptureAudio();if(!devices.any((d)=>d.endpoint==device.endpoint))throw StateError('選択した音声ソースがありません');
  final helper=_pulseHelper780;
  if(helper.existsSync())return Process.start('/usr/bin/python3',[helper.path,'--record',device.endpoint],runInShell:false);
  return Process.start(await findMediaFfmpeg(),linuxAudioArgs(device),runInShell:false);
}

// X11 only: EWMH window list, then an exact drawable ID for FFmpeg.
// As in the Foundation adapter, never accept host names, offsets or root ID.
bool localX11Display(String value)=>RegExp(r'^:[0-9]{1,5}(?:\.[0-9]{1,3})?$').hasMatch(value);
String get localX11DisplayName=>Platform.environment['DISPLAY']??'';
bool get x11WindowCapture=>Platform.isLinux&&!waylandCapture&&localX11Display(localX11DisplayName);

List<CaptureWindow> parseX11CaptureWindows(String output,{required int ownPid}){
  final windows=<CaptureWindow>[],seen=<int>{};
  for(final line in const LineSplitter().convert(output)){
    // wmctrl -lp: XID, workspace, PID, client host, title.
    final match=RegExp(r'^\s*0[xX]([0-9a-fA-F]{1,8})[ \t]+(-?[0-9]+)[ \t]+([0-9]+)[ \t]+\S+[ \t]+(.+)$').firstMatch(line);
    if(match==null)continue;
    final xid=int.parse(match[1]!,radix:16),owner=int.tryParse(match[3]!);
    final title=match[4]!.trim();
    if(xid<=0||owner==null||owner<=0||owner>0x7fffffff||owner==ownPid||title.isEmpty||title.length>512||!seen.add(xid))continue;
    windows.add(CaptureWindow(xid,owner,title));
    if(windows.length>=256)break;
  }
  windows.sort((a,b)=>a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  return windows;
}

bool hasX11WindowCapture(String help)=>RegExp(r'^\s*-window_id\s+',multiLine:true).hasMatch(help);

List<String> x11WindowInputArgs(String display,int xid){
  if(!localX11Display(display)||xid<=0||xid>0xffffffff)throw ArgumentError('Invalid local X11 window');
  return ['-hide_banner','-loglevel','error','-nostdin','-f','x11grab','-framerate','30','-draw_mouse','0','-window_id',xid.toString(),'-i',display];
}

Future<String> _x11Probe(String exe,List<String> args)async{
  final p=await Process.start(exe,args,runInShell:false,environment:{'LC_ALL':'C.UTF-8'});
  final bytes=<int>[];
  final drains=Future.wait<void>([
    p.stdout.forEach((chunk){final room=262144-bytes.length;if(room>0)bytes.addAll(chunk.take(room));}),
    p.stderr.drain<void>(),
  ]);
  try{
    final code=await p.exitCode.timeout(const Duration(seconds:4));
    await drains.timeout(const Duration(seconds:2));
    if(code!=0)throw StateError('X11 capture probe failed ($code)');
    return utf8.decode(bytes,allowMalformed:true);
  }finally{p.kill();}
}

class X11CaptureOptions {
  const X11CaptureOptions(this.windows,{this.unavailable});
  final List<CaptureWindow> windows;
  final String? unavailable;
}

Future<X11CaptureOptions> discoverX11CaptureOptions()async{
  if(!x11WindowCapture)return const X11CaptureOptions([]);
  try{
    final ffmpeg=await findMediaFfmpeg();
    if(!hasX11WindowCapture(await _x11Probe(ffmpeg,['-nostdin','-hide_banner','-h','demuxer=x11grab']))){
      return const X11CaptureOptions([],unavailable:'アプリ取得には window_id 対応の FFmpeg が必要です。');
    }
  }catch(_){return const X11CaptureOptions([],unavailable:'アプリ取得には X11 対応の FFmpeg が必要です。');}
  try{
    return X11CaptureOptions(parseX11CaptureWindows(await _x11Probe('wmctrl',['-lp']),ownPid:pid));
  }catch(_){return const X11CaptureOptions([],unavailable:'アプリの一覧を取得できません。wmctrl と X11 ウィンドウマネージャーを確認してください。');}
}

Future<bool> x11CaptureWindowValid(CaptureWindow window)async{
  if(!x11WindowCapture)return false;
  try{
    final current=parseX11CaptureWindows(await _x11Probe('wmctrl',['-lp']),ownPid:pid);
    return current.any((w)=>w.handle==window.handle&&w.processId==window.processId);
  }catch(_){return false;}
}

Future<Process> openX11CaptureWindow(CaptureWindow window,List<String> outputArgs)async{
  if(!x11WindowCapture)throw UnsupportedError('ローカル X11 ではありません。画面全体には切り替えません。');
  final args=x11WindowInputArgs(localX11DisplayName,window.handle);
  final options=await discoverX11CaptureOptions();
  if(options.unavailable!=null)throw UnsupportedError(options.unavailable!);
  if(!options.windows.any((w)=>w.handle==window.handle&&w.processId==window.processId&&w.title==window.title)){
    throw StateError('選択したアプリが閉じられたか変更されました。画面全体には切り替えません。');
  }
  return Process.start(await findMediaFfmpeg(),[...args,...outputArgs],runInShell:false);
}

