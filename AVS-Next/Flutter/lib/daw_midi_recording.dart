import 'avs_language822.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';
import 'dock_services.dart';
import 'daw_runtime.dart' show dawPrivatePython;
import 'daw_tempo.dart';
import 'daw_native_midi.dart';
import 'daw_midi_monitor.dart';
import 'daw_overdub.dart';
import 'project_transport.dart';
import 'platform/native_library.dart' show applicationDataRoot,dawLegacyMidiWorkerSupported;

bool get dawMidiInputSupported=>dawLegacyMidiWorkerSupported||NativeMidiPort.supported;

/// Legacy DawMidi367 / StudioMidiStream375. OS device access stays in the worker;
/// the shared timeline receives a validated, ordinary MIDI asset in one command.
Future<void> recordDawMidi(BuildContext context,DockServices s,{bool overdub=false}) async {
  if(!dawMidiInputSupported||!s.writable||s.transport.running)return;
  if(overdub&&(s.transport.repeat||s.transport.tick>=s.transport.timelineEnd))return;
  final revision=s.snapshot['revision'],start=s.transport.tick;
  final map=TempoMap.fromProject(s.project),bpm=map.at(map.tickAt(start/s.transport.rate)).bpm;
  Directory? work,asset;DawMidiCapture? capture;DawMidiMonitor? monitor;void Function()? release;var committed=false,playbackOwned=false;
  int? capturedAt;double correctionMs=0;
  try{
    final root=await applicationDataRoot();final jobs=Directory('${root.path}/daw/jobs'),assets=Directory('${root.path}/assets');
    await assets.create(recursive:true);
    final native=NativeMidiPort.supported?NativeMidiPort():null;
    String? exe;File? script;final List<Json> devices;
    if(native!=null){final result=await native.call('list');devices=(result['devices'] as List).map((d)=>Map<String,dynamic>.from(d as Map)).toList();}
    else{
      exe=await dawPrivatePython();await jobs.create(recursive:true);
      final task=await jobs.createTemp('midi-input-');work=task;
      final bytes=await rootBundle.load('assets/daw_runtime/DawMidi/record.py');
      script=File('${task.path}/record.py');await script.writeAsBytes(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes),flush:true);
      final list=await Process.start(exe,['-I','-B',script.path,'list'],workingDirectory:task.path,runInShell:false);
      final stdout=list.stdout.transform(utf8.decoder).join(),stderr=list.stderr.transform(utf8.decoder).join();
      final code=await list.exitCode.timeout(const Duration(seconds:10),onTimeout:(){list.kill();throw TimeoutException('MIDI機器検出');});
      final raw=await stdout,err=await stderr;if(code!=0)throw StateError(err);
      devices=(jsonDecode(raw) as List).cast<Json>();
    }
    if(devices.isEmpty)throw StateError('MIDI入力機器がありません。接続・権限を確認してください。');
    if(!context.mounted)return;
    var hear=false;
    final device=await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>SimpleDialog(title:Text(overdub?avsMessage822(context,'gui.eebcb409a5db4c6a'):avsMessage822(context,'gui.0637b0d56d87f718')),children:[Padding(padding:const EdgeInsets.all(12),child:Text(overdub?avsMessage822(context,'gui.8a0507f8bf68115e'):avsMessage822(context,'gui.1ebf7a74b4ccc091'))),if(overdub)...[Padding(padding:const EdgeInsets.all(12),child:Text(avsFormat822(context,'format.aea4c9a025e683a8',{'v1': (correctionMs.round()).toString()}))),Slider(min:-500,max:500,divisions:200,value:correctionMs,onChanged:(v)=>refresh(()=>correctionMs=v))]else SwitchListTile(title: Text(avsMessage822(context,'gui.d2d8af91f948478d')),subtitle: Text(avsMessage822(context,'gui.ad649b8c380dede7')),value:hear,onChanged:(v)=>refresh(()=>hear=v)),for(final d in devices)SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,d['id'] as String),child:Text(d['name'] as String))])));
    if(device==null||!context.mounted)return;
    final admission=DockServices.of(context);
    if(!identical(admission.transport,s.transport)||!identical(admission.jobs,s.jobs)||admission.focusGeneration!=s.focusGeneration||!admission.writable||admission.snapshot['revision']!=revision||s.transport.running||s.transport.tick!=start)throw StateError('録音先が変更されました');
    if(!overdub){release=await s.transport.acquireInstrumentPreview();if(hear){monitor=DawMidiMonitor();await monitor.start();}}
    final dest=await assets.createTemp('midi-take-');asset=dest;final path='${dest.path}/take.mid';
    if(!context.mounted)return;
    if(overdub){
      if(s.transport.repeat||s.transport.tick!=start||s.transport.running||start>=s.transport.timelineEnd)throw StateError('伴奏の開始位置が変更されました');
      playbackOwned=true;await s.transport.toggle(ignorePreviewRange848:true);
      if(!context.mounted||!s.transport.running||s.transport.preparingAudio)throw StateError('伴奏再生を開始できません');
    }
    final DawMidiCapture take;
    if(native!=null){take=NativeMidiCapture(native,device,bpm,path,monitor:hear);}
    else{final proc=await Process.start(exe!,['-I','-B',script!.path,'record',device,bpm.toString(),path,if(hear)'--monitor'],workingDirectory:work!.path,runInShell:false);take=_ProcessMidiCapture(proc);}
    capture=take;
    if(!context.mounted)return;
    final ok=await showDialog<bool>(context:context,barrierDismissible:false,builder:(_)=>_MidiTakeDialog(capture:take,bpm:bpm,monitor:monitor,backing:overdub?s.transport:null,onReady:overdub?(int elapsedUs)async{final clock=await s.transport.capturePosition(start);capturedAt=dawMidiOverdubOrigin(clock,start,s.transport.rate,elapsedUs);}:null));
    if(playbackOwned){playbackOwned=false;await s.transport.stopAndDrain();}
    final stoppedAt=s.transport.tick;
    await monitor?.close();release?.call();release=null;
    if(ok!=true||!context.mounted)return;
    final latest=DockServices.of(context);
    if(!identical(latest.transport,s.transport)||!identical(latest.jobs,s.jobs)||latest.focusGeneration!=s.focusGeneration||!latest.writable||latest.transport.running||latest.snapshot['revision']!=revision||latest.transport.tick!=(overdub?stoppedAt:start))throw StateError('録音先が変更されました');
    final placement=overdub?dawOverdubPlacement(capturedAt!,s.transport.rate,correctionMs):start;
    latest.execute({'op':'publish_daw_midi_recording','name':'${overdub?'伴奏付きMIDI録音':'MIDI録音'} ${DateTime.now().toLocal().toString().substring(0,19)}','path':path,'start':placement,'expected_revision':revision,if(overdub)'expected_tick':stoppedAt});committed=true;
    latest.openDock?.call('ピアノロール・歌唱');
  }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.e561d41195135b92',{'v1': (e).toString()}))));}
  finally{
    try{try{if(capture!=null)await capture.cancelTake();}
    finally{if(playbackOwned){playbackOwned=false;await s.transport.stopAndDrain();}}}
    finally{try{await monitor?.close();}finally{release?.call();if(work!=null&&await work.exists())await work.delete(recursive:true);if(!committed&&asset!=null&&await asset.exists())await asset.delete(recursive:true);}}
  }
}

class _ProcessMidiCapture implements DawMidiCapture {
  _ProcessMidiCapture(this.process){_finished=_observe();}
  final Process process;
  final _status=StreamController<Json>();late final Future<void> _finished;
  bool _cancel=false;
  @override Stream<Json> get status=>_status.stream;
  Future<void> _observe()async{
    final err=process.stderr.transform(utf8.decoder).join();
    try{
      await for(final line in process.stdout.transform(utf8.decoder).transform(const LineSplitter())){if(!_cancel)_status.add(jsonDecode(line) as Json);}
      final code=await process.exitCode,detail=await err;
      if(code!=0&&!_cancel)throw StateError(detail.isEmpty?'MIDI input failed':detail);
    }catch(e,st){if(!_cancel)_status.addError(e,st);}
    finally{unawaited(_status.close());}
  }
  @override Future<void> stopTake()async{process.stdin.writeln('stop');await process.stdin.flush();await process.stdin.close();}
  @override Future<void> cancelTake()async{_cancel=true;process.kill();await _finished.timeout(const Duration(seconds:3),onTimeout:(){});}
}

class _MidiTakeDialog extends StatefulWidget{
  const _MidiTakeDialog({required this.capture,required this.bpm,this.monitor,this.backing,this.onReady});final DawMidiCapture capture;final double bpm;final DawMidiMonitor? monitor;final ProjectTransport? backing;final Future<void> Function(int)? onReady;
  @override State<_MidiTakeDialog> createState()=>_MidiTakeDialogState();
}
class _MidiTakeDialogState extends State<_MidiTakeDialog> with WidgetsBindingObserver{
  final watch=Stopwatch(),wall=Stopwatch();Timer? timer;bool ready=false,stopping=false,cancelled=false,finished=false;int notes=0;String? error;
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);wall.start();unawaited(observeTake());timer=Timer.periodic(const Duration(milliseconds:200),(_){if(!mounted)return;if(_backingFailed()){unawaited(widget.capture.cancelTake());error='伴奏再生が途中で停止しました';finished=true;}else if((!ready&&wall.elapsed.inSeconds>=10)||wall.elapsed.inSeconds>=135){unawaited(widget.capture.cancelTake());error='MIDI録音タイムアウト';finished=true;}setState((){});});}
  @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.paused||state==AppLifecycleState.detached){if(mounted&&!finished&&!cancelled)cancelTake();}}
  bool _backingFailed(){final b=widget.backing;return b!=null&&!b.running&&b.tick<b.timelineEnd;}
  Future<void> observeTake()async{
    try{
      await for(final data in widget.capture.status){
        if(data['ready']==true&&mounted&&!cancelled&&!finished&&!ready){if(widget.onReady!=null){final elapsed=data['elapsed_us'];if(elapsed is! int)throw StateError('MIDI開始時刻がありません');await widget.onReady!(elapsed);}if(!mounted||cancelled||finished)return;watch.start();setState(()=>ready=true);}
        if(!stopping&&!cancelled&&!finished&&data['monitor'] is List)widget.monitor?.accept(data['monitor'] as List);
        if(data['notes'] is int)notes=data['notes'] as int;
      }
      if(!mounted||cancelled)return;
      if(finished||!ready||_backingFailed()||notes<=0)throw StateError(error??'音符を記録できませんでした');
      finished=true;Navigator.pop(context,true);
    }catch(e){await widget.capture.cancelTake();if(mounted&&!cancelled)setState((){error=e.toString();finished=true;});}
    finally{widget.monitor?.silence();watch.stop();timer?.cancel();}
  }
  Future<void> stopTake()async{
    if(stopping||!ready||finished)return;setState(()=>stopping=true);widget.monitor?.silence();
    try{await widget.capture.stopTake();}catch(e){await widget.capture.cancelTake();if(mounted)setState((){error=e.toString();finished=true;});}
  }
  void cancelTake(){cancelled=true;widget.monitor?.silence();unawaited(widget.capture.cancelTake());Navigator.pop(context,false);}
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);timer?.cancel();watch.stop();wall.stop();widget.monitor?.silence();unawaited(widget.capture.cancelTake());super.dispose();}
  @override Widget build(BuildContext context)=>PopScope(canPop:false,child:AlertDialog(title:Text(widget.backing==null?avsMessage822(context,'gui.62946f3c2192b510'):avsMessage822(context,'gui.876b00992ba469f1')),content:Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.piano,size:48,color:ready?Theme.of(context).colorScheme.primary:null),Text(ready?'${(watch.elapsedMilliseconds/1000).toStringAsFixed(1)} / 120 s':avsMessage822(context,'gui.53249022a4a94c3f')),Text('${widget.bpm.toStringAsFixed(1)} BPM / PPQ 480'),Text(widget.monitor==null?avsMessage822(context,'gui.e0b0491887ba388b'):avsMessage822(context,'gui.1d0bd919f4ac7ce6')),if(widget.monitor?.error!=null)Text(avsFormat822(context,'format.22133d171559cb7e',{'v1': (widget.monitor!.error).toString()})),if(error!=null)SelectableText(error!)]),actions:[TextButton(onPressed:cancelTake,child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton.icon(onPressed:ready&&!stopping&&!finished?stopTake:null,icon:const Icon(Icons.stop),label: Text(avsMessage822(context,'gui.1cde6e52051f5522')))]));
}
