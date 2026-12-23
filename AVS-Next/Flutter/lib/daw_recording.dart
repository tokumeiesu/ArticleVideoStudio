import 'avs_language822.dart';
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'audio_jobs.dart';
import 'dock_services.dart';
import 'daw_mic_monitor.dart';
import 'project_transport.dart';
import 'daw_overdub.dart';
import 'platform/native_library.dart' show applicationDataRoot;

/// One modal recording session; no microphone access before an explicit button press.
Future<void> recordDaw(BuildContext context,DockServices s,{bool overdub=false}) async {
  if(!s.writable||s.transport.running)return;
  if(overdub&&(s.transport.repeat||s.transport.tick>=s.transport.timelineEnd))return;
  final revision=s.snapshot['revision'],start=s.transport.tick;
  Directory? dir;void Function()? release;var committed=false;
  try {
    if(!overdub)release=await s.transport.acquireInstrumentPreview();
    final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);dir=await root.createTemp('daw-record-');
    final wav='${dir.path}/take.wav',opus='${dir.path}/take.opus';
    if(!context.mounted)return;
    final placement=await showDialog<int>(context:context,barrierDismissible:false,builder:(_)=>_RecordingDialog(path:wav,transport:overdub?s.transport:null,origin:start));
    if(placement==null||!context.mounted)return;
    if(overdub){if(s.transport.running)throw StateError('録音後に別の再生が開始されました');release=await s.transport.acquireInstrumentPreview();}
    final stoppedAt=s.transport.tick;
    await runAudioJob({'op':'convert_opus','source':wav,'path':opus});
    release?.call();release=null;
    if(!context.mounted)return;
    final latest=DockServices.of(context);if(!identical(latest.transport,s.transport)||!identical(latest.jobs,s.jobs)||latest.focusGeneration!=s.focusGeneration||!latest.writable||latest.transport.running||latest.snapshot['revision']!=revision||latest.transport.tick!=(overdub?stoppedAt:start))throw StateError('録音先が変更されました');
    latest.execute({'op':'publish_daw_recording','name':'${overdub?'伴奏付き録音':'録音'} ${DateTime.now().toLocal().toString().substring(0,19)}','path':opus,'start':placement,'expected_revision':revision,if(overdub)'expected_tick':stoppedAt});committed=true;
    await File(wav).delete();
  }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.4158d697bc9e1482',{'v1': (e).toString()}))));}
  finally{release?.call();if(!committed&&dir!=null&&await dir.exists())await dir.delete(recursive:true);}
}
class _RecordingDialog extends StatefulWidget {
  const _RecordingDialog({required this.path,required this.origin,this.transport});final String path;final int origin;final ProjectTransport? transport;
  @override State<_RecordingDialog> createState()=>_RecordingDialogState();
}
class _RecordingDialogState extends State<_RecordingDialog> with WidgetsBindingObserver{
  final recorder=AudioRecorder();final watch=Stopwatch();Timer? timer;
  bool pending=false,active=false,hear=false,abort=false,closed=false;
  String? error,streamError,monitorError;
  bool playbackOwned=false;
  int? capturedAt;
  double correctionMs=0;
  bool get overdub=>widget.transport!=null;
  Future<void> _stopBacking() async {if(playbackOwned){playbackOwned=false;await widget.transport!.stopAndDrain();}}
  DawMicCapture? capture;DawMicMonitor? monitor;StreamSubscription<Uint8List>? subscription;Completer<void>? ended;
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);}
  @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.paused||state==AppLifecycleState.detached){abort=true;if(!pending&&mounted)unawaited(cancel());}}
  Future<void> start()async{
    if(pending||active||abort)return;watch.reset();setState((){pending=true;error=null;streamError=null;monitorError=null;});
    try{
      if(!await recorder.hasPermission())throw StateError('マイク権限がありません');
      if(!mounted||abort)throw StateError('録音取消');
      if(overdub){
        final t=widget.transport!;
        if(t.running||t.repeat||t.tick!=widget.origin||t.tick>=t.timelineEnd)throw StateError('伴奏の開始位置が変更されました');
        playbackOwned=true;await t.toggle(ignorePreviewRange848:true);
        if(!mounted||abort||!t.running||t.preparingAudio)throw StateError('伴奏再生を開始できません');
      }
      if(hear||overdub){
        final pcm=DawMicCapture();capture=pcm;final output=hear?DawMicMonitor():null;monitor=output;await output?.start();
        if(!mounted||abort)throw StateError('録音取消');
        final stream=await recorder.startStream(const RecordConfig(encoder:AudioEncoder.pcm16bits,sampleRate:48000,numChannels:1,autoGain:false,echoCancel:false,noiseSuppress:false));
        // Subscribe immediately: stream events may already be queued by the OS.
        final done=Completer<void>();ended=done;
        subscription=stream.listen((chunk){
          if(abort||streamError!=null)return;
          try{final accepted=pcm.append(chunk);if(output!=null&&monitorError==null){try{output.accept(accepted);}catch(e){monitorError='$e';unawaited(output.close().catchError((Object _){}));}}}
          catch(e){streamError='$e';}
        },onError:(Object e){streamError='$e';},onDone:(){if(!done.isCompleted)done.complete();});
        if(overdub)capturedAt=await widget.transport!.capturePosition(widget.origin);
      }else{
        await recorder.start(const RecordConfig(encoder:AudioEncoder.wav,sampleRate:48000,numChannels:1,autoGain:false,echoCancel:false,noiseSuppress:false),path:widget.path);
      }
      if(!mounted||abort)throw StateError('録音取消');
      watch.start();setState(()=>active=true);
      timer=Timer.periodic(const Duration(milliseconds:200),(_){
        if(!mounted||pending)return;
        if(abort){unawaited(cancel());}
        else if(streamError!=null||ended?.isCompleted==true){unawaited(_inputFailed());}
        else if(overdub&&!widget.transport!.running&&widget.transport!.tick<widget.transport!.timelineEnd){streamError='伴奏再生が途中で停止しました';unawaited(_inputFailed());}
        else if(watch.elapsed.inSeconds>=120||capture?.full==true){unawaited(stop());}
        else{setState((){});}
      });
    }catch(e){
      await _discard();if(mounted){if(abort){Navigator.pop(context);}else{setState(()=>error=e.toString());}}
    }finally{if(mounted)setState(()=>pending=false);}
  }
  Future<void> _inputFailed()async{
    if(pending||!active)return;setState(()=>pending=true);final detail=streamError??'入力ストリームが終了しました';await _discard();if(mounted)setState((){error=detail;active=false;pending=false;});
  }
  Future<void> stop()async{
    if(pending||!active)return;setState(()=>pending=true);timer?.cancel();
    try{
      if(overdub&&!widget.transport!.running&&widget.transport!.tick<widget.transport!.timelineEnd)throw StateError('伴奏再生が途中で停止しました');
      final path=await recorder.stop();watch.stop();
      if(capture!=null){
        await ended!.future.timeout(const Duration(seconds:3));
        await subscription?.cancel();subscription=null;
        if(streamError!=null||abort)throw StateError(streamError??'録音取消');
        await File(widget.path).writeAsBytes(capture!.finish(),flush:true);
      }else if(path==null||!await File(widget.path).exists()){throw StateError('録音ファイルがありません');}
      await monitor?.close();monitor=null;
      await _stopBacking();
      if(mounted)Navigator.pop(context,abort?null:overdub?dawOverdubPlacement(capturedAt!,widget.transport!.rate,correctionMs):widget.origin);
    }catch(e){await _discard();if(mounted){if(abort){Navigator.pop(context);}else{setState((){error=e.toString();active=false;pending=false;});}}}
  }
  Future<void> _discard()async{
    timer?.cancel();watch.stop();
    try{await recorder.cancel();}catch(_){}
    try{await subscription?.cancel();}catch(_){}subscription=null;
    try{await monitor?.close();}catch(_){}monitor=null;capture=null;ended=null;capturedAt=null;await _stopBacking();
    try{final f=File(widget.path);if(await f.exists())await f.delete();}catch(_){}
  }
  Future<void> cancel()async{
    if(pending)return;abort=true;setState(()=>pending=true);await _discard();if(mounted)Navigator.pop(context);
  }
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);timer?.cancel();watch.stop();if(!closed){closed=true;unawaited(subscription?.cancel()??Future<void>.value());unawaited(monitor?.close()??Future<void>.value());unawaited(recorder.dispose());if(playbackOwned)unawaited(_stopBacking());}super.dispose();}
  @override Widget build(BuildContext context)=>PopScope(canPop:!active&&!pending,child:AlertDialog(title:Text(overdub?avsMessage822(context,'gui.2955e0cb338428f0'):avsMessage822(context,'gui.a1f5aeee6f8aca53')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.mic,size:48,color:active?Theme.of(context).colorScheme.error:null),Text('${(watch.elapsedMilliseconds/1000).toStringAsFixed(1)} / 120 s'), Text(avsMessage822(context,'gui.d9573440df11965d')),if(overdub)...[ Text(avsMessage822(context,'gui.9c59250edf00b4a2')),Text(avsFormat822(context,'format.aea4c9a025e683a8',{'v1': (correctionMs.round()).toString()})),Slider(min:-500,max:500,divisions:200,value:correctionMs,onChanged:active||pending?null:(v)=>setState(()=>correctionMs=v)),if(capturedAt!=null)Text(avsFormat822(context,'format.168d0d17cc188af2',{'v1': ((capturedAt! / widget.transport!.rate).toStringAsFixed(3)).toString()})) ]else SwitchListTile(title: Text(avsMessage822(context,'gui.4ad9eafa4d1dc638')),subtitle: Text(avsMessage822(context,'gui.ab4e4d58cfe1089d')),value:hear,onChanged:active||pending?null:(v)=>setState(()=>hear=v)),if(active&&hear)Text(avsFormat822(context,'format.e76b4580ce3a74df',{'v1': (monitor?.dropped ?? 0).toString()})),if(monitorError!=null)Text(avsFormat822(context,'format.1f1a68263d09ae5c',{'v1': (monitorError).toString()})),if(error!=null)Text(error!)])),actions:[TextButton(onPressed:pending?null:cancel,child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton.icon(onPressed:pending?null:active?stop:start,icon:Icon(active?Icons.stop:Icons.fiber_manual_record),label:Text(active?avsMessage822(context,'gui.1cde6e52051f5522'):avsMessage822(context,'gui.cbedbbb15ce0633a')))]));
}
