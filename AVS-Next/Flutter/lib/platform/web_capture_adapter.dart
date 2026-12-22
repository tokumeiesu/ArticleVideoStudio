import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'mobile_web_capture.dart';
import 'web_audio374.dart';
export 'mobile_web_capture.dart' show mobileWebCapturePlatform;

bool get webAudioCapturePlatform=>Platform.isWindows||Platform.isLinux||Platform.isMacOS||Platform.isAndroid;
bool get webCapturePlatform=>Platform.isWindows||Platform.isLinux||Platform.isMacOS||mobileWebCapturePlatform;
Uri? webSourceUri(String text){
  final v=text.trim();if(v.length>8192)return null;
  final u=Uri.tryParse(v);return u!=null&&(u.scheme=='https'||u.scheme=='http')&&u.host.isNotEmpty&&u.userInfo.isEmpty?u:null;
}
String? findWebCaptureBrowser(){
  final e=Platform.environment;
  final paths=<String>[
    if(Platform.isWindows)for(final root in [e['ProgramFiles'],e['ProgramFiles(x86)'],e['LOCALAPPDATA']])if(root!=null)...['$root/Google/Chrome/Application/chrome.exe','$root/Microsoft/Edge/Application/msedge.exe'],
    if(Platform.isLinux)...['/usr/bin/chromium','/usr/bin/chromium-browser','/usr/bin/google-chrome-stable','/usr/bin/google-chrome','/usr/bin/microsoft-edge-stable'],
    if(Platform.isMacOS)...['/Applications/Google Chrome.app/Contents/MacOS/Google Chrome','/Applications/Chromium.app/Contents/MacOS/Chromium','/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge'],
  ];
  for(final p in paths){if(File(p).existsSync())return p;}return null;
}
/// One explicitly started, isolated browser. No saved profile or shell. OS playback remains muted.
/// The only debug endpoint we connect to is our own ephemeral loopback port.
class WebCaptureAdapter{
  MobileWebCapture? _mobile;
  Directory? _profile;Process? _process;WebSocket? _socket;bool _closed=false;
  int? _audioContext;
  int _serial=0;final _pending=<int,Completer<Map<String,dynamic>>>{};
  void _failPending(){for(final c in _pending.values){if(!c.isCompleted)c.completeError(StateError('Web描画接続が終了しました'));}_pending.clear();}
  void _check(){if(_closed)throw StateError('Webソースは停止済みです');}
  Future<Map<String,dynamic>> _call(String method,[Map<String,dynamic> params=const {}])async{
    _check();final ws=_socket;if(ws==null)throw StateError('Web描画接続がありません');
    final id=++_serial;final c=Completer<Map<String,dynamic>>();_pending[id]=c;
    try{ws.add(jsonEncode({'id':id,'method':method,'params':params}));return await c.future.timeout(const Duration(seconds:5));}finally{_pending.remove(id);}
  }
  Future<void> start(Uri url,{required bool transparent,bool audio=false})async{
    if(!webCapturePlatform||webSourceUri(url.toString())==null)throw UnsupportedError('HTTP(S) Webソースのみ対応');
    if(audio&&!webAudioCapturePlatform)throw UnsupportedError('このOSのWeb音声は未接続です');
    if(mobileWebCapturePlatform){final mobile=MobileWebCapture();_mobile=mobile;await mobile.start(url,transparent:transparent,audio:audio);_check();return;}
    final browser=findWebCaptureBrowser();if(browser==null)throw StateError('Chrome、Chromium、Edge のいずれかが必要です');
    final profile=await Directory.systemTemp.createTemp('avs-web-');if(_closed){await profile.delete(recursive:true);_check();} _profile=profile;
    final p=await Process.start(browser,['--headless','--remote-debugging-address=127.0.0.1','--remote-debugging-port=0','--user-data-dir=${profile.path}','--no-first-run','--no-default-browser-check','--disable-extensions','--disable-sync','--mute-audio',if(audio)'--autoplay-policy=no-user-gesture-required','--disable-background-networking','--disable-notifications','--window-size=768,432','about:blank'],runInShell:false);
    if(_closed){p.kill();await p.exitCode.timeout(const Duration(seconds:3)).catchError((Object _)=>-1);try{await profile.delete(recursive:true);}catch(_){} _check();} _process=p;
    unawaited(p.stdout.drain<void>().catchError((Object _){}));unawaited(p.stderr.drain<void>().catchError((Object _){}));
    unawaited(p.exitCode.then((_) {_failPending();}));
    final portFile=File('${profile.path}/DevToolsActivePort');int? port;
    final timer=Stopwatch()..start();while(timer.elapsedMilliseconds<8000){_check();try{final lines=await portFile.readAsLines();port=int.tryParse(lines.first);if(port!=null&&port>0&&port<=65535)break;}catch(_){}await Future<void>.delayed(const Duration(milliseconds:80));}
    if(port==null||port<1||port>65535)throw StateError('Web描画エンジンを開始できません');
    _check();final http=HttpClient()..findProxy=((_)=>'DIRECT')..connectionTimeout=const Duration(seconds:3);
    Uri? endpoint;
    try{final req=await http.getUrl(Uri.parse('http://127.0.0.1:$port/json/list'));req.followRedirects=false;final response=await req.close().timeout(const Duration(seconds:3));if(response.statusCode!=200)throw StateError('Web描画接続の初期化に失敗');final bytes=await response.fold<List<int>>(<int>[],(a,b){if(a.length+b.length>262144)throw StateError('Web描画応答が大きすぎます');return a..addAll(b);}).timeout(const Duration(seconds:3));final rows=jsonDecode(utf8.decode(bytes)) as List;for(final row in rows){if(row is Map&&row['type']=='page'&&row['url']=='about:blank'){final u=Uri.tryParse('${row['webSocketDebuggerUrl']}');if(u!=null&&u.scheme=='ws'&&u.host=='127.0.0.1'&&u.port==port&&u.path.startsWith('/devtools/page/')){endpoint=u;break;}}}}finally{http.close(force:true);}
    if(endpoint==null)throw StateError('Web描画ページがありません');_check();
    final socket=await WebSocket.connect(endpoint.toString()).timeout(const Duration(seconds:4));if(_closed){await socket.close();_check();}_socket=socket;
    socket.listen((data){try{final m=jsonDecode(data as String) as Map<String,dynamic>;final c=_pending.remove(m['id']);if(c!=null&&!c.isCompleted){if(m['error']!=null){c.completeError(StateError('Web描画コマンドに失敗しました'));}else{c.complete((m['result'] as Map<String,dynamic>?)??{});}}else if(m['method']=='Page.javascriptDialogOpening'){unawaited(_call('Page.handleJavaScriptDialog',{'accept':false}).then<void>((_){}).catchError((Object _){}));}}catch(_){_failPending();}},onError:(Object _)=>_failPending(),onDone:_failPending);
    await _call('Page.enable');
    await _call('Browser.setDownloadBehavior',{'behavior':'deny'});
    await _call('Emulation.setDeviceMetricsOverride',{'width':768,'height':432,'deviceScaleFactor':1,'mobile':false});
    await _call('Emulation.setDefaultBackgroundColorOverride',{'color':{'r':0,'g':0,'b':0,'a':transparent?0:1}});
    final nav=await _call('Page.navigate',{'url':url.toString()});if(nav['errorText']!=null||nav['isDownload']==true)throw StateError('Webページを読み込めません');
    final ready=Stopwatch()..start();while(ready.elapsedMilliseconds<12000){_check();final r=await _call('Runtime.evaluate',{'expression':'({ready:document.readyState,url:location.href})','returnByValue':true});final v=(r['result'] as Map?)?['value'];if(v is Map&&v['ready']!='loading'&&webSourceUri('${v['url']}')!=null){await _call('Emulation.setDefaultBackgroundColorOverride',{'color':{'r':0,'g':0,'b':0,'a':transparent?0:1}});if(audio){try{await _startAudio();}catch(_){_audioContext=null;}}return;}await Future<void>.delayed(const Duration(milliseconds:100));}throw StateError('Webページの読み込みがタイムアウトしました');
  }
  Future<void> _startAudio()async{
    final tree=await _call('Page.getFrameTree');final frame=(tree['frameTree'] as Map)['frame'] as Map;
    final world=await _call('Page.createIsolatedWorld',{'frameId':frame['id'],'worldName':'avs-media-audio374'});
    final context=world['executionContextId'];if(context is! int)throw StateError('Web音声の初期化に失敗');
    final result=await _call('Runtime.evaluate',{'expression':webAudio374Install,'contextId':context,'returnByValue':true});
    if((result['result'] as Map?)?['value']!=true)throw StateError('Web音声の初期化に失敗');_audioContext=context;
  }
  Future<({List<Uint8List> blocks,int dropped,int active})> audio()async{
    final mobile=_mobile;
    if(mobile!=null){final value=await mobile.audio();_check();return _decodeAudio(value);}
    final context=_audioContext;if(context==null)throw StateError('Web音声未開始');
    final result=await _call('Runtime.evaluate',{'expression':webAudio374Poll,'contextId':context,'returnByValue':true});
    return _decodeAudio((result['result'] as Map?)?['value']);
  }
  ({List<Uint8List> blocks,int dropped,int active}) _decodeAudio(Object? value){
    if(value is! Map)throw StateError('Web音声の接続終了');
    final rows=value['blocks'],dropped=value['dropped'],active=value['active'];
    if(rows is! List||rows.length>6||dropped is! int||dropped<0||active is! int||active<0||active>8)throw StateError('Web音声応答が不正');
    final blocks=<Uint8List>[];for(final row in rows){if(row is! String||row.length!=5120)throw StateError('Web PCMサイズが不正');final pcm=base64Decode(row);if(pcm.length!=3840)throw StateError('Web PCMサイズが不正');blocks.add(pcm);}
    return (blocks:blocks,dropped:dropped,active:active);
  }
  Future<Uint8List?> frame()async{
    final mobile=_mobile;if(mobile!=null){final png=await mobile.frame();_check();return png==null?null:await _decode(png);}
    final result=await _call('Page.captureScreenshot',{'format':'png','fromSurface':true,'captureBeyondViewport':false});_check();final data=result['data'];if(data is! String||data.length>4*1024*1024)throw StateError('Web画像が不正です');
    return _decode(base64Decode(data));
  }
  Future<Uint8List> _decode(Uint8List png)async{
    final codec=await ui.instantiateImageCodec(png);try{final f=await codec.getNextFrame();try{if(f.image.width!=768||f.image.height!=432)throw StateError('Web画像サイズが不正です');final rgba=await f.image.toByteData(format:ui.ImageByteFormat.rawStraightRgba);_check();if(rgba==null)throw StateError('Web画像変換に失敗');return rgba.buffer.asUint8List(rgba.offsetInBytes,rgba.lengthInBytes);}finally{f.image.dispose();}}finally{codec.dispose();}
  }
  Future<void> close()async{
    if(_closed)return;_closed=true;final mobile=_mobile;_mobile=null;if(mobile!=null){await mobile.close();return;}_failPending();final ws=_socket;_socket=null;
    // Browser.close requests graceful shutdown; process kill is a bounded fallback.
    if(ws!=null){try{ws.add(jsonEncode({'id':++_serial,'method':'Browser.close'}));await ws.close().timeout(const Duration(seconds:1));}catch(_){}}
    final p=_process;_process=null;if(p!=null){try{await p.exitCode.timeout(const Duration(seconds:2));}catch(_){p.kill();try{await p.exitCode.timeout(const Duration(seconds:2));}catch(_){}}}
    final dir=_profile;_profile=null;if(dir!=null){try{await dir.delete(recursive:true);}catch(_){}}
  }
}
