import 'avs_language822.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'daw_live_plugin.dart';
import 'daw_timeline_instrument.dart';

/// A separate, exclusive audition voice. Reuses the existing 48 kHz device
/// format; never changes the project, its playhead, or the normal PCM producer.
class DawInstrumentPreview {
  DawInstrumentPreview(DawLiveInsert config,{this.plan}):worker=DawLiveEffectSession(config,instrument:true,allowInstrumentPreviewLatency:true);
  final DawLiveEffectSession worker;
  final DawInstrumentPlan? plan;
  final status=ValueNotifier<String>('接続準備中');
  final held=ValueNotifier<Set<int>>(<int>{});
  final _engine=SoLoud.instance;
  final _pointers=<int,int>{};
  final _notes=<DawMidiEvent>[];
  AudioSource? _source;SoundHandle? _voice;Timer? _timer;Future<void>? _pump,_closing;
  int _submitted=0,_consumed=0;
  DawTimelineInstrumentStream? _scoreStream;
  bool _closed=false,_ended=false,_failed=false;
  bool get interactive=>plan==null&&!_closed&&!_failed;
  void keyDown(int pointer,int note){
    if(!interactive||_pointers.containsKey(pointer)||note<0||note>127)return;
    if(_notes.length>=4096){releaseAll();return;}
    final existing=_pointers.containsValue(note);_pointers[pointer]=note;
    if(!existing)_notes.add(DawMidiEvent(0,note,100,0));
    held.value=Set.of(_pointers.values);
  }
  void keyUp(int pointer){final note=_pointers.remove(pointer);if(note==null)return;
    if(!_pointers.containsValue(note))_notes.add(DawMidiEvent(0,note,0,0));held.value=Set.of(_pointers.values);}
  void releaseAll(){
    for(final note in _pointers.values.toSet()){_notes.add(DawMidiEvent(0,note,0,0));}
    _pointers.clear();held.value=<int>{};
  }
  Future<void> start(String script,String cwd) async {
    await worker.open(script,cwd);
    final score=plan;if(score!=null)_scoreStream=DawTimelineInstrumentStream(0,score.frames,score,worker.processNotes,latencyFrames:worker.latencyFrames);
    if(!_engine.isInitialized)await _engine.init(sampleRate:48000,channels:Channels.stereo,bufferSize:1024);
    _source=_engine.setBufferStream(bufferingType:BufferingType.released,sampleRate:48000,channels:Channels.stereo,format:BufferType.f32le,bufferingTimeNeeds:0.05,maxBufferSizeBytes:48000*8*2);
    await _fill();
    _voice=_engine.play(_source!);
    status.value=plan==null?'鍵盤試奏中 · 楽器遅延 ${(worker.latencyFrames/48).toStringAsFixed(1)} ms（実入力は先読み不可）':'譜面試聴中 · 固定遅延補正 ${worker.latencyFrames} samples';
    _timer=Timer.periodic(const Duration(milliseconds:10),(_){if(_closed||_failed||_pump!=null)return;_pump=_poll().whenComplete(()=>_pump=null);});
  }
  Future<void> _fill() async {
    // Bounded 85 ms lookahead, one outstanding worker request, never enqueue
    // the entire song. Device consumption, not wall time, controls refill.
    while(!_closed&&!_ended&&_submitted-_consumed+256<=4096){
      final score=plan;
      final count=score==null?256:(score.frames-_submitted).clamp(0,256).toInt();
      Uint8List pcm;
      if(score==null){final events=List<DawMidiEvent>.of(_notes);_notes.clear();pcm=await worker.processNotes(events);}
      else{pcm=await _scoreStream!.pull(count);}
      if(_closed)return;
      if(count>0)_engine.addAudioDataStream(_source!,Uint8List.sublistView(pcm,0,count*8));
      _submitted+=count;
      if(score!=null&&_submitted>=score.frames){_ended=true;_engine.setDataIsEnded(_source!);}
    }
  }
  Future<void> _poll() async {
    try{
      final voice=_voice;if(voice==null||_closed)return;
      if(!_engine.getIsValidVoiceHandle(voice)){
        if(!_ended)throw StateError('楽器試聴が途中停止しました');
        _timer?.cancel();status.value='譜面試聴完了';return;
      }
      final consumed=(_engine.getStreamTimeConsumed(_source!).inMicroseconds*48000~/1000000).clamp(0,_submitted).toInt();
      if(consumed>_consumed)_consumed=consumed;
      await _fill();
    }catch(e){_failed=true;_timer?.cancel();status.value='試聴失敗: $e';final voice=_voice;if(voice!=null&&_engine.isInitialized&&_engine.getIsValidVoiceHandle(voice)){try{await _engine.stop(voice);}catch(_){/* original error remains visible */}}}
  }
  Future<void> close(){_closed=true;_timer?.cancel();return _closing??=_close();}
  Future<void> _close() async {
    try{await _pump;}finally{
      try{final voice=_voice,source=_source;try{if(voice!=null&&_engine.isInitialized&&_engine.getIsValidVoiceHandle(voice))await _engine.stop(voice);}finally{if(source!=null&&_engine.isInitialized)await _engine.disposeSource(source);}}
      finally{try{await worker.close();}finally{status.dispose();held.dispose();}}
    }
  }
}

Future<void> showDawInstrumentPreview(BuildContext context,DawInstrumentPreview preview,String label)async{
  final lifecycle=AppLifecycleListener(onInactive:preview.releaseAll,onPause:preview.releaseAll);
  try{await showDialog<void>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(
    title:Text(avsFormat822(context,'format.d45acce1496a5aff',{'v1': (label).toString()})),
    content:SizedBox(width:480,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
       Text(avsMessage822(context,'gui.40f418530af6206c')),
      ValueListenableBuilder<String>(valueListenable:preview.status,builder:(_,value,__)=>SelectableText(value)),
      if(preview.plan==null)...[
         Text(avsMessage822(context,'gui.1dcaee7a62b9315c')),
        ValueListenableBuilder<Set<int>>(valueListenable:preview.held,builder:(ctx,notes,_)=>Wrap(spacing:3,runSpacing:3,children:[for(var n=60;n<84;n++)Listener(
          behavior:HitTestBehavior.opaque,onPointerDown:(e)=>preview.keyDown(e.pointer,n),onPointerUp:(e)=>preview.keyUp(e.pointer),onPointerCancel:(e)=>preview.keyUp(e.pointer),
          child:Container(width:52,height:66,alignment:Alignment.center,decoration:BoxDecoration(color:notes.contains(n)?Theme.of(ctx).colorScheme.primaryContainer:Theme.of(ctx).colorScheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(5)),child:Text('${['C','C♯','D','D♯','E','F','F♯','G','G♯','A','A♯','B'][n%12]}${n~/12-1}')))])),
        TextButton(onPressed:preview.releaseAll,child: Text(avsMessage822(context,'gui.ed97b88078e0acd9'))),
      ]else  Text(avsMessage822(context,'gui.e9c531656a9ac1ca')),
    ]))),actions:[FilledButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.1e145d8ec09d4fc5')))]));}
  finally{lifecycle.dispose();}
}
