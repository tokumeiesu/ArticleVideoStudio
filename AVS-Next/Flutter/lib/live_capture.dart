import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'platform/native_library.dart';
import 'live_capture_audio779.dart';
import 'platform/capture_adapter.dart';
import 'platform/web_capture_adapter.dart';

const liveCapturePrefix='avs-live://';
const captureFrameBytes=768*432*4;
int liveCaptureEpoch=0;
final _activeCaptureIds=<String>{};
final _activeAudioIds=<String>{};
bool capturePathAudioActive(Object? path)=>liveCapturePath(path)&&_activeAudioIds.contains((path as String).substring(liveCapturePrefix.length));
bool capturePathActive(Object? path)=>liveCapturePath(path)&&_activeCaptureIds.contains((path as String).substring(liveCapturePrefix.length));
bool liveCapturePath(Object? path)=>path is String&&path.startsWith(liveCapturePrefix);
String newCaptureId(){final random=Random.secure();return List.generate(16,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();}

/// Reassemble pipe chunks without ever retaining an unbounded queue.
/// The callback receives a borrowed buffer; it must copy or consume synchronously.
class CaptureFramer{
  CaptureFramer(this.size){if(size<=0)throw ArgumentError.value(size);}
  final int size;
  late final Uint8List _frame=Uint8List(size);
  int _used=0;
  void add(List<int> bytes,void Function(Uint8List) emit){
    var offset=0;
    while(offset<bytes.length){final count=min(size-_used,bytes.length-offset);_frame.setRange(_used,_used+count,bytes,offset);_used+=count;offset+=count;if(_used==size){_used=0;emit(_frame);}}
  }
}
class _CapturePipe{
  _CapturePipe(this.id){
    final lib=openNativeLibrary();
    final open=lib.lookupFunction<Uint64 Function(Pointer<Utf8>),int Function(Pointer<Utf8>)>('avs_next_capture_open');
    _push=lib.lookupFunction<Int32 Function(Pointer<Utf8>,Uint64,Uint64,Pointer<Uint8>,Uint32),int Function(Pointer<Utf8>,int,int,Pointer<Uint8>,int)>('avs_next_capture_push');
    _pushPcm=lib.lookupFunction<Int32 Function(Pointer<Utf8>,Uint64,Uint64,Pointer<Uint8>,Uint32),int Function(Pointer<Utf8>,int,int,Pointer<Uint8>,int)>('avs_next_capture_push_pcm');
    _close=lib.lookupFunction<Void Function(Pointer<Utf8>,Uint64),void Function(Pointer<Utf8>,int)>('avs_next_capture_close');
    _name=id.toNativeUtf8();
    try{token=open(_name);if(token==0)throw StateError('キャプチャーセッションを作成できません');_buffer=calloc<Uint8>(captureFrameBytes);}
    catch(_){if(token!=0)_close(_name,token);malloc.free(_name);rethrow;}
  }
  final String id;
  late final Pointer<Utf8> _name;
  late final Pointer<Uint8> _buffer;
  late final int Function(Pointer<Utf8>,int,int,Pointer<Uint8>,int) _push;
  late final int Function(Pointer<Utf8>,int,int,Pointer<Uint8>,int) _pushPcm;
  late final void Function(Pointer<Utf8>,int) _close;
  int token=0;bool closed=false;
  void publish(Uint8List frame,int pts){if(closed)return;_buffer.asTypedList(captureFrameBytes).setAll(0,frame);if(_push(_name,token,pts,_buffer,captureFrameBytes)!=0)throw StateError('キャプチャー入力が切断されました');}
  void publishPcm(Uint8List pcm,int pts){if(closed)return;if(pcm.isEmpty||pcm.length>16384||pcm.length%4!=0)throw StateError('PCMサイズが不正です');_buffer.asTypedList(pcm.length).setAll(0,pcm);if(_pushPcm(_name,token,pts,_buffer,pcm.length)!=0)throw StateError('ライブ音声入力が切断されました');}
  void close(){if(closed)return;closed=true;_close(_name,token);calloc.free(_buffer);malloc.free(_name);}
}
class _CaptureSession{
  _CaptureSession(this.pipe,this.audioRequested);
  final bool audioRequested;
  int audioDropped=0;
  String audioState='off';int lastAudio=-1,audioStartedAt=-1;bool audioPolling=false;
  final _CapturePipe pipe;
  final first=Completer<void>();
  final clock=Stopwatch();
  final framer=CaptureFramer(captureFrameBytes);
  Process? process,audioProcess;Timer? watchdog,nativePoll,audioPoll;
  String? nativeId;bool polling=false;WebCaptureAdapter? web;void Function()? generatedClose;
  bool closed=false;
  int last=-1;
  void close(){if(closed)return;closed=true;watchdog?.cancel();nativePoll?.cancel();audioPoll?.cancel();generatedClose?.call();pipe.close();final browser=web;if(browser!=null)unawaited(browser.close());process?.kill();audioProcess?.kill();final id=nativeId;if(id!=null)unawaited(stopNativeScreenCapture(id).catchError((Object _){}));if(!first.isCompleted)first.complete();}
}
/// Workspace-owned, not dock-owned: moving/switching docks does not start a second source.
/// Explicit start only. No project loading or undo action automatically requests capture.
class LiveCaptureController{
  LiveCaptureController(this.onChanged);
  final void Function() onChanged;
  final _sessions=<String,_CaptureSession>{};
  bool _disposed=false;
  String? failure;
  bool get anyActive=>_sessions.isNotEmpty;
  bool active(String id)=>_sessions.containsKey(id);
  String audioState(String id)=>_sessions[id]?.audioState??'off';
  int audioDropped(String id)=>_sessions[id]?.audioDropped??0;
  bool receiving(String id)=>_sessions[id]?.last!=null&&_sessions[id]!.last>=0;
  void _notify(){if(!_disposed)onChanged();}
  void _publish(_CaptureSession s,Uint8List frame){
    if(s.closed)return;
    if(frame.length!=captureFrameBytes)throw StateError('画面映像のサイズが不正です');
    final pts=max(s.last+1,s.clock.elapsedMicroseconds);s.pipe.publish(frame,pts);s.last=pts;
    if(!s.first.isCompleted){s.first.complete();_notify();}
  }
  void _watch(String id,_CaptureSession s){
    s.watchdog=Timer.periodic(const Duration(seconds:1),(_){if(s.last>=0&&s.clock.elapsedMicroseconds-s.last>2000000)_end(id,s,'画面映像が途切れたため停止しました');});
  }
  Future<void> _openNative(String id,_CaptureSession s,{required String scope})async{
    final nativeId=newCaptureId();s.nativeId=nativeId;
    await startNativeScreenCapture(nativeId,audio:s.audioRequested,scope:scope); // permission dialog is not subject to frame timeout
    if(s.closed)throw StateError('キャプチャー開始を取り消しました');
    s.clock.start();_watch(id,s);
    Future<void> poll()async{
      if(s.closed||s.polling)return;s.polling=true;
      try{final frame=await pollNativeScreenCapture(nativeId);if(!s.closed&&frame!=null)_publish(s,frame);}
      catch(_){if(!s.closed)_end(id,s,'画面共有が終了したか、映像受信に失敗しました');}
      finally{s.polling=false;}
    }
    s.nativePoll=Timer.periodic(const Duration(milliseconds:33),(_)=>unawaited(poll()));unawaited(poll());
    if(s.audioRequested){
      final pump=NativePlaybackPump779(
        read:()=>pollNativePlaybackAudio(nativeId),closed:()=>s.closed,
        publish:(block){
          final pts=max(s.lastAudio+1,s.clock.elapsedMicroseconds);
          s.pipe.publishPcm(block,pts);s.lastAudio=pts;
        },
        state:(status){
          if(status=='failed'){s.audioPoll?.cancel();_activeAudioIds.remove(id);}
          if(s.audioState!=status){s.audioState=status;_notify();}
        },
      );
      s.audioPoll=Timer.periodic(const Duration(milliseconds:20),(_)=>unawaited(pump.poll()));
      unawaited(pump.poll());
    }
  }
  void _failDesktopAudio(String id,_CaptureSession s){
    if(s.closed||_sessions[id]!=s||s.audioState=='failed')return;
    s.audioProcess?.kill();s.audioState='failed';_activeAudioIds.remove(id);_notify();
  }
  Future<void> _openDesktopAudio(String id,_CaptureSession s,CaptureAudioDevice device)async{
    s.audioStartedAt=s.clock.elapsedMicroseconds;
    try{
      final p=await openDesktopCaptureAudio(device);
      if(s.closed||s.audioState=='failed'){p.kill();return;}s.audioProcess=p;
      final framer=CaptureFramer(960*4); // 20ms stereo PCM16 @ 48 kHz
      if(device.processWindow!=null){
        p.stderr.transform(utf8.decoder).transform(const LineSplitter()).listen((line){
          final startsWaiting=line=='AVS_LOOPBACK_WAITING'&&s.audioState!='waiting'&&s.audioState!='failed';
          final readyWhileStarting=line=='AVS_LOOPBACK_READY'&&s.audioState=='starting';
          if(!s.closed&&(startsWaiting||readyWhileStarting)){s.audioState='waiting';_notify();}
        },onError:(Object _)=>_failDesktopAudio(id,s));
      }else{unawaited(p.stderr.drain<void>().catchError((Object _){}));}
      p.stdout.listen((bytes){if(s.closed||s.audioState=='failed')return;try{framer.add(bytes,(pcm){
        final pts=max(s.lastAudio+1,s.clock.elapsedMicroseconds);s.pipe.publishPcm(pcm,pts);s.lastAudio=pts;
        if(s.audioState!='receiving'){s.audioState='receiving';_notify();}
      });}catch(_){_failDesktopAudio(id,s);}},onError:(Object _)=>_failDesktopAudio(id,s));
      unawaited(p.exitCode.then((_)=>_failDesktopAudio(id,s)));
    }catch(_){_failDesktopAudio(id,s);}
  }
  Future<void> _openDesktop(String id,_CaptureSession s,CaptureWindow? window,CaptureAudioDevice? audioDevice,String portalMode,bool waylandCursor)async{
    final p=await openScreenCapture(window:window,portalMode:portalMode,waylandCursor:waylandCursor);
    if(s.closed){p.kill();throw StateError('キャプチャー開始を取り消しました');}
    s.process=p;s.clock.start();_watch(id,s);
    String? portalFailure;
    final portalDiagnostics=waylandCapture?p.stderr.transform(utf8.decoder).transform(const LineSplitter()).forEach((line){
      portalFailure=waylandCaptureError(line)??portalFailure;
    }).catchError((Object _){}):p.stderr.drain<void>().catchError((Object _){});
    p.stdout.listen((bytes){if(s.closed)return;try{s.framer.add(bytes,(frame)=>_publish(s,frame));}catch(_){_end(id,s,'画面映像の受信に失敗しました');}},onError:(Object _)=>_end(id,s,'画面映像の受信に失敗しました'));
    unawaited(p.exitCode.then((code)async{if(waylandCapture){try{await portalDiagnostics.timeout(const Duration(milliseconds:300));}catch(_){}}_end(id,s,portalFailure??'画面キャプチャーが終了しました ($code)');}));
    if(window!=null||audioDevice!=null){
      var validating=false;
      s.nativePoll=Timer.periodic(const Duration(seconds:1),(_)async{
        if(s.closed||validating)return;
        if(window!=null){
          validating=true;
          bool valid;
          try{valid=await desktopCaptureWindowValid(window);}catch(_){valid=false;}
          finally{validating=false;}
          if(s.closed)return;
          if(!valid){_end(id,s,'選択したウィンドウが終了しました');return;}
        }
        if(audioDevice!=null&&audioDevice.processWindow==null&&s.audioStartedAt>=0&&s.audioState!='failed'&&s.clock.elapsedMicroseconds-max(s.audioStartedAt,s.lastAudio)>3000000)_failDesktopAudio(id,s);
      });
    }
    if(audioDevice!=null){if(waylandCapture){unawaited(s.first.future.then((_)async{if(!s.closed)await _openDesktopAudio(id,s,audioDevice);}));}else{unawaited(_openDesktopAudio(id,s,audioDevice));}}
  }
  /// Internal RGBA producer; uses the same bounded latest-frame registry as Web input.
  Future<void> startGenerated607(String id,Future<Uint8List> Function() render,void Function() close)async{
    if(_disposed||active(id))throw StateError('実演ソースは開始済みです');
    failure=null;final s=_CaptureSession(_CapturePipe(id),false);s.generatedClose=close;_sessions[id]=s;_activeCaptureIds.add(id);liveCaptureEpoch++;_notify();s.clock.start();
    Future<void> poll()async{if(s.closed||s.polling)return;s.polling=true;try{final frame=await render();if(!s.closed)_publish(s,frame);}catch(e){if(!s.closed)_end(id,s,'2D実演: $e');}finally{s.polling=false;}}
    try{s.nativePoll=Timer.periodic(const Duration(milliseconds:33),(_)=>unawaited(poll()));unawaited(poll());await s.first.future.timeout(const Duration(seconds:15));if(s.closed||s.last<0)throw StateError(failure??'初回実演描画失敗');}
    catch(_){_end(id,s,'2D実演を開始できません');rethrow;}
  }
  Future<void> startWeb(String id,Uri url,{required bool transparent,bool audio=false})async{
    if(_disposed||active(id))throw StateError('キャプチャーは開始済みです');
    if(!webCapturePlatform)throw UnsupportedError('このOSのWebソースは未接続です');
    if(audio&&!webAudioCapturePlatform)throw UnsupportedError('このOSのWeb音声は未接続です');
    failure=null;final s=_CaptureSession(_CapturePipe(id),audio);if(audio){s.audioState='starting';_activeAudioIds.add(id);}final browser=WebCaptureAdapter();s.web=browser;_sessions[id]=s;_activeCaptureIds.add(id);liveCaptureEpoch++;_notify();
    try{await browser.start(url,transparent:transparent,audio:audio);if(s.closed)throw StateError('Webソースを停止しました');s.clock.start();
      Future<void> poll()async{if(s.closed||s.polling)return;s.polling=true;try{final frame=await browser.frame().timeout(const Duration(seconds:5));if(!s.closed&&frame!=null)_publish(s,frame);}catch(_){if(!s.closed)_end(id,s,'Webソースの描画が終了しました');}finally{s.polling=false;}}
      s.nativePoll=Timer.periodic(const Duration(milliseconds:100),(_)=>unawaited(poll()));unawaited(poll());await s.first.future.timeout(Duration(seconds:mobileWebCapturePlatform?20:8));if(s.closed||s.last<0)throw StateError('Webソースの初回描画に失敗');
      if(audio){
        Future<void> pollAudio()async{
          if(s.closed||s.audioPolling||s.audioState=='failed')return;s.audioPolling=true;
          try{final packet=await browser.audio();if(s.closed)return;
            for(final pcm in packet.blocks){final pts=max(s.lastAudio+1,s.clock.elapsedMicroseconds);s.pipe.publishPcm(pcm,pts);s.lastAudio=pts;}
            final status=packet.blocks.isNotEmpty?'receiving':packet.active==0||s.lastAudio<0||s.clock.elapsedMicroseconds-s.lastAudio>500000?'waiting':s.audioState;
            if(status!=s.audioState||packet.dropped!=s.audioDropped){s.audioState=status;s.audioDropped=packet.dropped;_notify();}
          }catch(_){if(!s.closed){s.audioPoll?.cancel();s.audioState='failed';_activeAudioIds.remove(id);_notify();}}
          finally{s.audioPolling=false;}
        }
        s.audioPoll=Timer.periodic(const Duration(milliseconds:40),(_)=>unawaited(pollAudio()));unawaited(pollAudio());
      }
      s.watchdog=Timer.periodic(const Duration(seconds:1),(_){if(s.clock.elapsedMicroseconds-s.last>5000000)_end(id,s,'Webソースの映像が途切れました');});
    }catch(_){_end(id,s,'Webソースを開始できません。ブラウザー・URL・接続を確認してください。');rethrow;}
  }
  Future<void> start(String id,{bool audio=false,CaptureWindow? window,CaptureAudioDevice? audioDevice,String portalMode='monitor',bool waylandCursor=false})async{
    if(_disposed||active(id))throw StateError('キャプチャーは開始済みです');
    if(nativeScreenCapture&&anyActive)throw StateError('画面共有は同時に1件です');
    if(!screenCaptureAvailable)throw UnsupportedError(screenCaptureUnavailableReason);
    failure=null;
    if(window!=null&&!desktopCaptureWindowSupported)throw UnsupportedError('この環境ではアプリ画面を取得できません。画面全体には切り替えません。');
    if(audioDevice!=null&&!desktopCaptureAudioSupported)throw UnsupportedError('このOSの音声デバイス入力は未接続です');
    if(audio&&!nativeScreenCapture&&audioDevice==null)throw UnsupportedError('このOSの再生音声キャプチャーは未接続です');
    final processWindow=audioDevice?.processWindow;
    if(processWindow!=null&&(window==null||window.handle!=processWindow.handle||window.processId!=processWindow.processId))throw StateError('音声と映像の対象アプリが一致しません');
    audio=audio||audioDevice!=null;
    final s=_CaptureSession(_CapturePipe(id),audio);if(audio){s.audioState='starting';_activeAudioIds.add(id);}_sessions[id]=s;_activeCaptureIds.add(id);liveCaptureEpoch++;_notify();
    try{
      if(nativeScreenCapture){await _openNative(id,s,scope:nativeScopedCapture761||nativeSystemDisplay762?portalMode:'system');}else{await _openDesktop(id,s,window,audioDevice,portalMode,waylandCursor);}
      await s.first.future.timeout(Duration(seconds:waylandCapture?145:8));
      if(s.closed||s.last<0)throw StateError(failure??'画面キャプチャーを開始できませんでした');
    }catch(_){_end(id,s,'画面キャプチャーを開始できませんでした。環境・画面共有権限を確認してください。');rethrow;}
  }
  void _end(String id,_CaptureSession s,String message){if(_sessions[id]!=s)return;failure=message;_sessions.remove(id);_activeCaptureIds.remove(id);_activeAudioIds.remove(id);liveCaptureEpoch++;s.close();_notify();}
  void stop(String id,{bool notify=true}){final s=_sessions.remove(id);if(s!=null){_activeCaptureIds.remove(id);_activeAudioIds.remove(id);liveCaptureEpoch++;s.close();}if(notify)_notify();}
  void retainOnly(Set<String> ids){for(final id in _sessions.keys.toList()){if(!ids.contains(id))stop(id,notify:false);}}
  void stopMobileWeb(){if(!mobileWebCapturePlatform)return;for(final id in _sessions.keys.toList()){if(_sessions[id]?.web!=null)stop(id,notify:false);}_notify();}
  void stopAll({bool notify=true}){for(final id in _sessions.keys.toList()){stop(id,notify:false);}if(notify)_notify();}
  void dispose(){_disposed=true;stopAll(notify:false);}
}
