import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:io';
import 'package:flutter/services.dart';
import 'daw_live_plugin.dart';
import 'daw_export_pdc.dart';
import 'daw_bus_stages.dart';
import 'daw_stream_pdc.dart';
import 'daw_lane_stream_pdc.dart';
import 'daw_timeline_instrument.dart';
import 'platform/native_library.dart' show applicationDataRoot;
import 'dart:typed_data';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'core.dart';
import 'project_transport.dart';
import 'pcm_buffer_budget.dart';
import 'live_capture.dart';
import 'vocal_live599.dart';

Future<void> _logStartup602(String message) async {
  try{final file=File('${(await applicationDataRoot()).path}/daw/diagnostics/pcm-startup602-last.txt');await file.parent.create(recursive:true);await file.writeAsString('${DateTime.now().toIso8601String()}\n$message');}catch(_){/* Diagnostic only. */}
}
Future<void> logPcmFailure601(String message) async {
  try{final file=File('${(await applicationDataRoot()).path}/daw/diagnostics/pcm-failure-last.txt');await file.parent.create(recursive:true);await file.writeAsString('${DateTime.now().toIso8601String()}\n$message\n',flush:true);}catch(_){/* The transport status still reports the error. */}
}

// This isolate owns all native handles, including preparation and cleanup.
// No UI Engine pointer is shared across isolates.
Future<void> _pcmWorker(List<Object?> args) async {
  final output=args[0] as SendPort;
  final input=ReceivePort();
  Core? core;
  PcmReader? reader;
  try {
    final engine=Core();core=engine;
    final loaded=engine.call({'op':'load','project':args[1]});
    // Report a lost binding, but do not terminate healthy clips or the transport.
    final loadedAssets={for(final a in (loaded['project']['assets'] as List).cast<Json>())a['id']:a};
    final inputProject=args[1] as Json;
    final warnings=<String>[];
    final activeIds={for(final n in (inputProject['nodes'] as List).cast<Json>())n['asset']};
    for(final a in (inputProject['assets'] as List).cast<Json>()){
      final binding=a['legacy']?['midi_plugin_render_v1'];
      if(activeIds.contains(a['id'])&&binding!=null&&loadedAssets[a['id']]?['legacy']?['midi_plugin_render_v1']==null){warnings.add('${a["name"]}: 歌唱音声の参照が失われました: ${loadedAssets[a["id"]]?["legacy"]?["midi_render_recovery601"]??"原因未特定"}');}
    }
    final expectedSources=args[5] as List<Json>;
    for(final expected in expectedSources){
      final assets=(loaded['project']['assets'] as List).cast<Json>();
      final actual=assets.firstWhere((a)=>a['id']==expected['id']);
      if(jsonEncode(actual['legacy']?['midi_score'])!=jsonEncode(expected['score']))throw StateError('ライブ楽器のMIDIファイルと譜面情報が一致しません');
    }
    final pcm=engine.openPcm(args[2] as int,args[3] as int,repeat:args[4] as bool,repeatFloor848:args[8] as int);reader=pcm;
    final nativeWarnings=pcm.meters()['warnings'];
    if(nativeWarnings is List)warnings.addAll(nativeWarnings.map((v)=>v.toString()));
    if(warnings.isNotEmpty){
      final detail=warnings.join('\n');
      if(args[6]!=true)throw StateError(detail);
      // Diagnostics are best-effort and may never block preview.
      try{final file=File(args[7] as String);await file.parent.create(recursive:true);await file.writeAsString('${DateTime.now().toIso8601String()}\n$detail\n',flush:true);}catch(e){try{stderr.writeln('PCM diagnostics: $e');}catch(_){}}
      try{stderr.writeln('PCM preview skipped sources: $detail');}catch(_){}
    }
    core.close();core=null;
    final samples=Float32List(PcmBufferBudget.blockFrames*2);
    var busFrames=0;
    output.send([input.sendPort,warnings]);
    await for(final request in input){
      if(request=='close')break;
      if(request is! List)throw StateError('Unknown PCM request');
      if(request[0]=='beginBus'){
        final settings=request[1];if(settings!=null)pcm.updateMix((settings as List).cast<Json>());
        busFrames=pcm.beginBusBlock(PcmBufferBudget.blockFrames);output.send([busFrames,busFrames==0?pcm.meters():null]);continue;
      }
      if(request[0]=='prepareBus'){
        final stage=Float32List(busFrames*2),id=pcm.prepareBusStage(stage);
        final bytes=Uint8List(stage.length*4),view=ByteData.sublistView(bytes);for(var i=0;i<stage.length;i++){view.setFloat32(i*4,stage[i],Endian.little);}
        output.send([id,TransferableTypedData.fromList([bytes])]);continue;
      }
      if(request[0]=='commitBus'){
        final bytes=(request[2] as TransferableTypedData).materialize().asUint8List();if(bytes.length!=busFrames*8)throw StateError('Bus PCM commit size');
        final wet=Float32List(busFrames*2),view=ByteData.sublistView(bytes);for(var i=0;i<wet.length;i++){wet[i]=view.getFloat32(i*4,Endian.little);}
        pcm.commitBusStage(request[1] as int,wet);output.send(busFrames);continue;
      }
      if(request[0]=='finishBus'){
        final stage=Float32List(busFrames*2);pcm.finishBusBlock(stage);
        final bytes=Uint8List(stage.length*4),view=ByteData.sublistView(bytes);for(var i=0;i<stage.length;i++){view.setFloat32(i*4,stage[i],Endian.little);}
        output.send([busFrames,TransferableTypedData.fromList([bytes]),pcm.meters()]);busFrames=0;continue;
      }
      int count;bool prepared=false;
      if(request.length==2&&(request[0]=='finishLane'||request[0]=='stageLane')){
        final bytes=(request[1] as TransferableTypedData).materialize().asUint8List();
        if(bytes.isEmpty||bytes.length%8!=0||bytes.length>samples.length*4)throw StateError('Lane PCM result size');
        final wet=Float32List(bytes.length~/4),view=ByteData.sublistView(bytes);
        for(var i=0;i<wet.length;i++){wet[i]=view.getFloat32(i*4,Endian.little);}
        prepared=request[0]=='stageLane';count=prepared?pcm.stageLane(wet):pcm.finishLane(wet);samples.setRange(0,wet.length,wet);
      }else if(request.length==3&&request[0]=='pull'){
        final settings=request[1];if(settings!=null)pcm.updateMix((settings as List).cast<Json>());
        final lane=request[2] as String?;
        count=lane==null?pcm.readInto(samples):pcm.prepareLane(lane,samples);prepared=lane!=null&&count>0;
      }else{throw StateError('Unknown PCM request');}
      // All supported targets are little-endian; explicitly encode if that changes.
      final Uint8List bytes;
      if(Endian.host==Endian.little){bytes=Uint8List.view(samples.buffer,samples.offsetInBytes,count*8);}
      else{bytes=Uint8List(count*8);final view=ByteData.sublistView(bytes);for(var i=0;i<count*2;i++){view.setFloat32(i*4,samples[i],Endian.little);}}
      // TransferableTypedData copies the view before the reusable buffer is overwritten.
      output.send([count,TransferableTypedData.fromList([bytes]),prepared?null:pcm.meters()]);
    }
  }catch(e){output.send('PCM worker: $e');}
  finally{reader?.close();core?.close();input.close();}
}

class _PcmProducer {
  final _port=ReceivePort();
  late final _events=StreamIterator<dynamic>(_port);
  SendPort? _commands;
  bool _exited=false,_closed=false;
  Future<dynamic> _next() async {
    if(!await _events.moveNext())throw StateError('PCM worker stream closed');
    final value=_events.current;
    if(value==null){_exited=true;throw StateError('PCM worker exited');}
    if(value is String||value is List&&value.length==2&&value.first is String)throw StateError('$value');
    return value;
  }
  List<String> warnings=const [];
  Future<void> open(Json project,int start,int duration,bool repeat,{List<Json> instrumentSources=const [],bool allowMissing601=false,int repeatFloor848=0}) async {
    String logPath='';try{if(allowMissing601)logPath='${(await applicationDataRoot()).path}/daw/diagnostics/pcm-preview-last.txt';}catch(_){}
    await Isolate.spawn(_pcmWorker,[_port.sendPort,project,start,duration,repeat,instrumentSources,allowMissing601,logPath,repeatFloor848],onExit:_port.sendPort,onError:_port.sendPort,errorsAreFatal:true);
    final reply=await _next() as List;_commands=reply[0] as SendPort;warnings=(reply[1] as List).cast<String>();
  }
  Future<(int,Uint8List,Json)> pull(List<Json>? mix,{required Map<String,List<DawLiveEffectSession>> effects,Future<Uint8List> Function(String,Uint8List)? transform,Map<int,List<DawLiveEffectSession>> buses=const {},Future<Uint8List> Function(int,Uint8List)? busTransform}) async {
    if(effects.isEmpty&&buses.isEmpty){_commands!.send(['pull',mix,null]);final packet=await _next() as List;return (packet[0] as int,(packet[1] as TransferableTypedData).materialize().asUint8List(),packet[2] as Json);}
    var count=-1,index=0;
    for(final lane in effects.entries){
      _commands!.send(['pull',index==0?mix:null,lane.key]);
      final packet=await _next() as List,n=packet[0] as int;var bytes=(packet[1] as TransferableTypedData).materialize().asUint8List();
      if(n==0&&index==0)return (0,bytes,packet[2] as Json);
      if(n<=0||bytes.length!=n*8||packet[2]!=null||count>=0&&count!=n)throw StateError('Lane PCM prepare reply');count=n;
      if(transform!=null){bytes=await transform(lane.key,bytes);}else{for(final fx in lane.value){bytes=await fx.process(bytes);}}
      final last=++index==effects.length&&buses.isEmpty;
      _commands!.send([last?'finishLane':'stageLane',TransferableTypedData.fromList([bytes])]);
      final reply=await _next() as List;if(reply[0]!=count)throw StateError('Lane PCM frame count changed');
      if(last)return (count,(reply[1] as TransferableTypedData).materialize().asUint8List(),reply[2] as Json);
      if(reply[2]!=null)throw StateError('Unexpected staged PCM meters');
    }
    if(buses.isEmpty)throw StateError('Empty lane chain');
    _commands!.send(['beginBus',effects.isEmpty?mix:null]);final begin=await _next() as List,n=begin[0] as int;
    if(n==0&&effects.isEmpty)return (0,Uint8List(0),begin[1] as Json);
    if(n<=0||count>=0&&n!=count)throw StateError('Bus block frame count changed');
    final seen=<int>{};
    while(true){
      _commands!.send(['prepareBus']);final packet=await _next() as List,id=packet[0] as int;
      if(id==0)break;
      if(id<1||id>64||!seen.add(id))throw StateError('Invalid bus stage');
      var bytes=(packet[1] as TransferableTypedData).materialize().asUint8List();if(bytes.length!=n*8)throw StateError('Bus stage PCM size');
      final chain=buses[id];if(chain!=null){bytes=busTransform==null?await processDawBusBytes(bytes,chain):await busTransform(id,bytes);if(bytes.length!=n*8)throw StateError('Bus transformed PCM size');}
      _commands!.send(['commitBus',id,TransferableTypedData.fromList([bytes])]);if(await _next()!=n)throw StateError('Bus commit frame count changed');
    }
    if(!seen.containsAll(buses.keys))throw StateError('Bus FX target missing');
    _commands!.send(['finishBus']);final reply=await _next() as List;
    if(reply[0]!=n)throw StateError('Bus finish frame count changed');
    return (n,(reply[1] as TransferableTypedData).materialize().asUint8List(),reply[2] as Json);
  }
  Future<void> close() async {
    if(_closed)return;_closed=true;
    // Only called after outstanding open/pull operations have settled.
    try {
      if(!_exited&&_commands!=null){
        _commands!.send('close');
        while(await _events.moveNext()){if(_events.current==null)break;}
      }
    }finally{await _events.cancel();_port.close();}
  }
}

/// Shared device bridge. The plugin supplies the platform-specific native output.
/// One voice and one in-flight pull. Delayed BUS graphs use a bounded prepared WAV; ordinary playback streams directly.
class AudioPreviewSession implements TransportAudio,RangeRepeatAudio848,PreparedBusAudio {
  AudioPreviewSession({this.insert,this.vocalLive599,this.readVocalLive605,this.onWarning601,List<DawTimelineInstrument> instruments=const [],List<DawLanePreviewInsert> laneInserts=const [],List<DawBusPreviewInsert> busInserts=const []}):busInserts=List.unmodifiable(busInserts),instruments=List.unmodifiable(instruments),laneInserts=List.unmodifiable(laneInserts);
  final DawLiveInsert? insert;
  final void Function(String)? onWarning601;
  final VocalLive599? vocalLive599;
  final VocalLive599? Function()? readVocalLive605;
  VocalLiveWindow599? _vocalWindow599;int _vocalStart599=0;
  Json? _vocalProject605;VocalLive599? _observedVocal605;
  VocalLiveWindow599? _liveWindow605(){
    final project=_vocalProject605;if(project==null)return null;
    final live=readVocalLive605==null?vocalLive599:readVocalLive605!();
    if(!identical(live,_observedVocal605)){_observedVocal605=live;_vocalWindow599=live?.window(project);}
    return live?.retired==true?null:_vocalWindow599;
  }
  final List<DawTimelineInstrument> instruments;
  final _instrumentWorkers=<DawLiveEffectSession>[];
  final _instrumentStreams=<String,List<DawTimelineInstrumentStream>>{};
  final List<DawLanePreviewInsert> laneInserts;
  final List<DawBusPreviewInsert> busInserts;
  final _busEffects=<int,List<DawLiveEffectSession>>{};
  DawLiveEffectSession? _effect;
  DawMainStreamPdc? _mainPdc;
  RandomAccessFile? _preparedBusPcm;int _preparedBusFrames=0;
  bool get preparedBus=>_preparedBusPcm!=null;
  DawLaneStreamPdc? _lanePdc;
  _PcmProducer? _captureProducer;
  final _laneEffects=<String,List<DawLiveEffectSession>>{};
  Directory? _effectWork;
  final _engine=SoLoud.instance;
  final _producer=_PcmProducer();
  final _budget=PcmBufferBudget();
  final _done=StreamController<void>.broadcast();
  AudioSource? _source;
  SoundHandle? _voice;
  Timer? _timer;
  Future<void>? _starting,_pumping,_closing;
  bool _cancelled=false,_eof=false,_finished=false;
  List<Json>? _pendingMix;
  Json _meters={};
  // Latest control snapshot replaces older unsent edits. Single owner applies it before the next pull.
  void updateMix(List<Json> lanes){if(!_cancelled&&!_finished){_pendingMix=lanes.map((l)=><String,dynamic>{'id':l['id'],'gain':l['gain'],'pan':l['pan']??0.0,'muted':l['muted'],'solo':l['solo']??false}).toList();}}
  Json get meters=>_meters;
  Stream<void> get completed=>_done.stream;
  Future<void> start(Json project,int start,int duration,{bool repeat=false}){
    if(_cancelled||_starting!=null)return Future.error(StateError('Invalid PCM session start'));
    return _starting=_start(project,start,duration,repeat);
  }
  @override
  Future<void> startRangeRepeat848(Json project,int start,int end,int floor){
    if(_cancelled||_starting!=null)return Future.error(StateError('Invalid PCM session start'));
    return _starting=_start(project,start,end-start,true,repeatFloor848:floor);
  }
  Future<void> _start(Json project,int start,int duration,bool repeat,{int repeatFloor848=0}) async {
    final startup=Stopwatch()..start();
    final liveIds={for(final a in (project['assets'] as List).cast<Json>())if(capturePathAudioActive(a['path']))a['id']};
    final liveInput=(project['nodes'] as List).any((n)=>liveIds.contains(n['asset']));
    if(liveInput)_budget.limitFrames=4096;
    validateDawLaneChain(laneInserts);
    validateDawBusChain(project,busInserts);if(busInserts.isNotEmpty&&repeat)throw StateError('BUS FXはリピート不可');
    if(laneInserts.isNotEmpty&&(repeat||laneInserts.any((fx)=>!((project['lanes'] as List?)??[]).any((l)=>l['id']==fx.lane))))throw StateError('レーン試聴インサートは対象レーンのある非リピート再生のみ対応');
    validateDawTimelineInstruments(instruments,laneInserts.map((i)=>i.lane));
    final windows=<String,(int,int)>{},expectedSources=<Json>[];
    for(final instrument in instruments){
      windows[instrument.placement]=instrument.window(project,start,repeat);
      await instrument.verifySource(project);
      final (_,asset)=DawTimelineInstrument.target(project,instrument.placement);
      expectedSources.add({'id':asset['id'],'score':asset['legacy']['midi_score']});
    }
    if(_cancelled)return;
    // The streaming overlay uses the existing pre-fader lane transaction only
    // for a plain non-repeat preview. Export and external FX paths are unchanged.
    if(!repeat&&insert==null&&laneInserts.isEmpty&&busInserts.isEmpty&&instruments.isEmpty){_vocalProject605=project;_liveWindow605();_vocalStart599=VocalLive599.frameAt(start,(project['tick_rate'] as int?)??1000);}
    final audioProject=dawInstrumentAudioSnapshot(project,instruments);
    await _producer.open(audioProject,start,duration,repeat,instrumentSources:expectedSources,allowMissing601:true,repeatFloor848:repeatFloor848);
    final coreReadyMs=startup.elapsedMilliseconds;
    final reason603=_producer.warnings.firstOrNull;
    onWarning601?.call(reason603==null?'':'音声再生: ${reason603.length>180?reason603.substring(0,180):reason603}（詳細: daw/diagnostics/pcm-preview-last.txt）');
    if(_cancelled)return;
    final selected=insert;
    if(selected!=null||laneInserts.isNotEmpty||instruments.isNotEmpty||busInserts.isNotEmpty){
      final jobs=Directory('${(await applicationDataRoot()).path}/daw/jobs');await jobs.create(recursive:true);
      final work=await jobs.createTemp('live-fx-');_effectWork=work;
      final asset=await rootBundle.load('assets/daw_runtime/Daw367/plugin.py');
      final script=File('${work.path}/plugin.py');await script.writeAsBytes(asset.buffer.asUint8List(asset.offsetInBytes,asset.lengthInBytes),flush:true);
      final rate=(project['tick_rate'] as int?)??1000;
      int frameAt(int tick)=>(tick*48000+rate-1)~/rate;
      for(final lane in laneInserts){if(_cancelled)return;final fx=DawLiveEffectSession(lane.config,startFrame:frameAt(start),allowLanePreviewLatency:true);(_laneEffects[lane.lane]??=[]).add(fx);await fx.open(script.path,work.path);}
      for(final entry in busInserts){if(_cancelled)return;final fx=DawLiveEffectSession(entry.config,startFrame:frameAt(start),allowLanePreviewLatency:true);(_busEffects[entry.id]??=[]).add(fx);await fx.open(script.path,work.path);}
      if(_cancelled)return;
      if(_busEffects.values.expand((x)=>x).any((fx)=>fx.latencyFrames>0)){
        // Delayed bus graphs require chronological stage preparation. Freeze
        // the approved settings; the ordinary zero-delay path stays live.
        await Future.wait([for(final chain in [..._laneEffects.values,..._busEffects.values])for(final fx in chain)fx.close()]);_laneEffects.clear();_busEffects.clear();
        await _producer.close();
        final file=File('${work.path}/bus-preview.wav');
        await renderDawFxWave(project,start,duration,file.path,main:selected?.exportSnapshot(),inserts:[for(final fx in laneInserts)DawLanePreviewInsert(fx.lane,fx.config.exportSnapshot())],instruments:[for(final instrument in instruments)instrument.exportSnapshot(project)],busInserts:[for(final fx in busInserts)fx.exportSnapshot()],progress:(_){},check:(){if(_cancelled)throw StateError('BUS PDC cancelled');});
        if(_cancelled)return;
        final pcm=await file.open();_preparedBusPcm=pcm;await pcm.setPosition(dawFxWaveHeaderLength(frameAt(start+duration)-frameAt(start)));
        _preparedBusFrames=frameAt(start+duration)-frameAt(start);
      }else{
      if(instruments.isNotEmpty){
        for(final instrument in instruments){
          if(_cancelled)return;
          final worker=DawLiveEffectSession(instrument.config,instrument:true,allowTimelineInstrumentLatency:true);_instrumentWorkers.add(worker);
          await worker.open(script.path,work.path);
          final bounds=windows[instrument.placement]!;
          (_instrumentStreams[instrument.lane]??=[]).add(DawTimelineInstrumentStream(bounds.$1,bounds.$2,instrument.freshPlan(),(events)async{if(_cancelled)throw StateError('Instrument PDC cancelled');return worker.processNotes(events);},latencyFrames:worker.latencyFrames));
          _laneEffects.putIfAbsent(instrument.lane,()=>[]);
        }
      }
      if(_cancelled)return;
      if(_laneEffects.values.expand((x)=>x).any((fx)=>fx.latencyFrames>0)){
        // Capture pre-fader lanes independent of live mute/solo/gain. The aligned
        // mixer alone applies the current control snapshot and bus routing.
        final captureProject=<String,dynamic>{...audioProject,'lanes':[
          for(final l in (project['lanes'] as List).cast<Json>())
            <String,dynamic>{...l,'gain':1.0,'pan':0.0,'solo':false,'muted':!_laneEffects.containsKey(l['id'])}
        ]};
        final capture=_PcmProducer();_captureProducer=capture;
        await capture.open(captureProject,start,duration,false,instrumentSources:expectedSources,allowMissing601:true);
        _lanePdc=DawLaneStreamPdc(frameAt(start+duration)-frameAt(start),_laneEffects,(emit)async{
          if(_cancelled)throw StateError('Lane PDC cancelled');
          final packet=await capture.pull(null,effects:_laneEffects,transform:(lane,pcm)async{
            final streams=_instrumentStreams[lane];
            emit(lane,streams==null?pcm:await mixDawInstrumentLane(pcm,streams));
            return Uint8List(pcm.length);
          });
          return packet.$1;
        });
      }
      if(_cancelled)return;
      if(selected!=null){final fx=DawLiveEffectSession(selected,startFrame:frameAt(start),cycleFrames:repeat?frameAt(start+duration):null,allowMainPreviewLatency:!repeat);_effect=fx;await fx.open(script.path,work.path);if(fx.latencyFrames>0)_mainPdc=DawMainStreamPdc(frameAt(start+duration)-frameAt(start),fx);}
      }
    }
    if(_cancelled)return;
    if(!_engine.isInitialized)await _engine.init(sampleRate:48000,channels:Channels.stereo,bufferSize:1024);
    if(_cancelled)return;
    _source=_engine.setBufferStream(bufferingType:BufferingType.released,sampleRate:48000,channels:Channels.stereo,format:BufferType.f32le,bufferingTimeNeeds:0.05,maxBufferSizeBytes:48000*8*2);
    // Plain playback starts after 64 ms of source PCM instead of waiting for
    // the entire 170.7 ms steady-state queue. Keep the old pre-roll for FX/PDC.
    final plain=selected==null&&laneInserts.isEmpty&&busInserts.isEmpty&&instruments.isEmpty;
    await _fill(targetFrames:plain?PcmBufferBudget.startupFrames:null);
    if(_cancelled)return;
    if(_budget.submitted==0)throw StateError('PCM stream empty');
    _voice=_engine.play(_source!);
    final startupLog='core_ready_ms=$coreReadyMs\nplay_requested_ms=${startup.elapsedMilliseconds}\nprebuffer_frames=${_budget.submitted}\nsteady_limit_frames=${_budget.limitFrames}\n';
    unawaited(_logStartup602(startupLog));
    _timer=Timer.periodic(const Duration(milliseconds:15),(_){
      if(_cancelled||_finished||_pumping!=null)return;
      _pumping=_pump().whenComplete(()=>_pumping=null);
    });
  }
  Future<(int,Uint8List,Json)> _pullAligned(List<Json>? mix)async{
    final prepared=_preparedBusPcm;
    if(prepared!=null){
      final n=_preparedBusFrames.clamp(0,PcmBufferBudget.blockFrames).toInt(),bytes=await prepared.read(n*8);
      if(bytes.length!=n*8)throw StateError('BUS prepared PCM size');_preparedBusFrames-=n;
      final peaks=[0.0,0.0],view=ByteData.sublistView(bytes);for(var i=0;i<n*2;i++){final v=view.getFloat32(i*4,Endian.little).abs();if(v>peaks[i%2])peaks[i%2]=v;}
      return (n,bytes,{'master':peaks});
    }
    final pdc=_lanePdc;
    if(pdc!=null)return _producer.pull(mix,effects:_laneEffects,buses:_busEffects,transform:(lane,pcm)=>pdc.read(lane,pcm.length~/8));
    if(_instrumentStreams.isNotEmpty)return _producer.pull(mix,effects:_laneEffects,buses:_busEffects,transform:(lane,pcm)async{
      final streams=_instrumentStreams[lane];
      var wet=streams==null?pcm:await mixDawInstrumentLane(pcm,streams);
      for(final fx in _laneEffects[lane]!){wet=await fx.process(wet);}return wet;
    });
    final vocal=_liveWindow605();
    if(vocal!=null)return _producer.pull(mix,effects:<String,List<DawLiveEffectSession>>{vocal.lane:[]},transform:(_,pcm)async=>vocal.mix(_vocalStart599+_budget.submitted,pcm));
    return _producer.pull(mix,effects:_laneEffects,buses:_busEffects);
  }
  Future<void> _fillPdc(DawMainStreamPdc pdc) async {
    while(!_cancelled&&!_eof&&_budget.canPull){
      Uint8List output;Json meters=_meters;
      if(!pdc.inputEnded){
        final mix=_pendingMix;_pendingMix=null;
        final (n,bytes,nextMeters)=await _pullAligned(mix);
        if(_cancelled)return;
        if(n!=pdc.nextInputFrames||bytes.length!=n*8)throw StateError('MAIN PDC source length');
        meters=nextMeters;output=await pdc.push(bytes);
      }else{output=await pdc.drain();}
      if(_cancelled)return;
      final n=output.length~/8;
      if(output.length%8!=0||n>PcmBufferBudget.blockFrames)throw StateError('MAIN PDC output length');
      if(n>0){
        final peaks=[0.0,0.0],view=ByteData.sublistView(output);
        for(var i=0;i<n*2;i++){final v=view.getFloat32(i*4,Endian.little).abs();if(v>peaks[i%2])peaks[i%2]=v;}
        // Lane meters are upstream/lead by the fixed lookahead; master is aligned.
        _meters={...meters,'master':peaks};
        _budget.submit(n);_engine.addAudioDataStream(_source!,output);
      }
      if(pdc.ended){_eof=true;_engine.setDataIsEnded(_source!);}
    }
  }
  Future<void> _fill({int? targetFrames}) async {
    final pdc=_mainPdc;if(pdc!=null){await _fillPdc(pdc);return;}
    while(!_cancelled&&!_eof&&_budget.canPullTo(targetFrames??_budget.limitFrames)){
      final mix=_pendingMix;_pendingMix=null;
      final (n,bytes,meters)=await _pullAligned(mix);
      if(_cancelled)return;
      if(bytes.length!=n*8)throw StateError('PCM block byte count');
      final fx=_effect;
      final output=fx==null||n==0?bytes:await fx.process(bytes);
      if(_cancelled)return;
      if(fx==null){_meters=meters;}else{
        final peaks=[0.0,0.0],view=ByteData.sublistView(output);
        for(var i=0;i<n*2;i++){final level=view.getFloat32(i*4,Endian.little).abs();if(level>peaks[i%2])peaks[i%2]=level;}
        _meters={...meters,'master':peaks};
      }
      _budget.submit(n);
      if(n>0)_engine.addAudioDataStream(_source!,output);
      if(n<PcmBufferBudget.blockFrames){_eof=true;_engine.setDataIsEnded(_source!);}
    }
  }
  Future<void> _pump() async {
    try {
      final voice=_voice;
      if(voice==null||_cancelled)return;
      if(!_engine.getIsValidVoiceHandle(voice)){
        if(!_eof)throw StateError('Audio device stopped before EOF');
        _finished=true;_timer?.cancel();_done.add(null);return;
      }
      _budget.observe(_engine.getStreamTimeConsumed(_source!));
      await _fill();
    }catch(e,st){if(!_cancelled){_finished=true;_timer?.cancel();_done.addError(e,st);}}
  }
  // Sample device consumption on demand, not the last producer pump timestamp.
  // No extrapolation across an underrun; the budget clamps to submitted frames.
  Future<Duration?> position() async {
    final voice=_voice,source=_source;
    if(!_cancelled&&!_finished&&voice!=null&&source!=null&&_engine.getIsValidVoiceHandle(voice)){
      _budget.observe(_engine.getStreamTimeConsumed(source));
    }
    return _budget.position;
  }
  int get consumedFrames=>_budget.consumed;
  Future<void> close(){_cancelled=true;_timer?.cancel();return _closing??=_close();}
  Future<void> _close() async {
    try{await _starting;}catch(_){/* start failure reported by caller */}
    try{await _pumping;}catch(_){/* pump failure reported by caller */}
    try {
      final voice=_voice;final source=_source;
      try{if(voice!=null&&_engine.getIsValidVoiceHandle(voice))await _engine.stop(voice);}
      finally{if(source!=null)await _engine.disposeSource(source);}
    }finally{
      try{try{try{await _effect?.close();}finally{await Future.wait([for(final worker in _instrumentWorkers)worker.close()]);}}finally{await Future.wait([for(final chain in [..._laneEffects.values,..._busEffects.values])for(final fx in chain)fx.close()]);}}finally{try{await _preparedBusPcm?.close();_preparedBusPcm=null;final work=_effectWork;if(work!=null&&await work.exists())await work.delete(recursive:true);}finally{try{try{await _captureProducer?.close();}finally{await _producer.close();}}finally{try{if(_engine.isInitialized)_engine.deinit();}finally{await _done.close();}}}}
    }
  }
}

/// Offline equivalent of the admitted preview chain. No device is opened.
/// A complete Float32 WAV is published only after every block succeeds.
int dawFxWaveHeaderLength(int frames)=>frames*8+48>0xffffffff?92:56;
Uint8List dawFxWaveHeader(int frames){
  if(frames<=0||frames>dawFxExportMaxFrames)throw RangeError('WAV frame count');
  final length=dawFxWaveHeaderLength(frames),rf64=length==92,shift=rf64?36:0;
  final b=Uint8List(length),d=ByteData.sublistView(b);void tag(int at,String text)=>b.setRange(at,at+text.length,text.codeUnits);
  tag(0,rf64?'RF64':'RIFF');d.setUint32(4,rf64?0xffffffff:48+frames*8,Endian.little);tag(8,'WAVE');
  if(rf64){tag(12,'ds64');d.setUint32(16,28,Endian.little);d.setUint64(20,frames*8+84,Endian.little);d.setUint64(28,frames*8,Endian.little);d.setUint64(36,frames,Endian.little);d.setUint32(44,0,Endian.little);}
  tag(12+shift,'fmt ');d.setUint32(16+shift,16,Endian.little);d.setUint16(20+shift,3,Endian.little);d.setUint16(22+shift,2,Endian.little);d.setUint32(24+shift,48000,Endian.little);d.setUint32(28+shift,384000,Endian.little);d.setUint16(32+shift,8,Endian.little);d.setUint16(34+shift,32,Endian.little);tag(36+shift,'fact');d.setUint32(40+shift,4,Endian.little);d.setUint32(44+shift,frames>0xffffffff?0xffffffff:frames,Endian.little);tag(48+shift,'data');d.setUint32(52+shift,rf64?0xffffffff:frames*8,Endian.little);return b;
}
/// Bounded disk-backed native graph pass. No graph/DSP rewrite or unbounded RAM.
Future<void> _captureBusPass(_PcmProducer producer,int frames,Map<String,List<DawLiveEffectSession>> chains,Map<int,List<DawLiveEffectSession>> buses,Map<String,RandomAccessFile> lanes,Map<int,File> completed,File output,{int? target,void Function()? check,void Function(int)? progress})async{
  final wet=<int,RandomAccessFile>{};RandomAccessFile? sink;
  try{
    for(final reader in lanes.values){await reader.setPosition(0);}
    for(final entry in completed.entries){wet[entry.key]=await entry.value.open();}
    final dest=await output.open(mode:FileMode.write);sink=dest;var written=0;
    while(written<frames){
      check?.call();var captured=false;
      final (n,bytes,_)=await producer.pull(null,effects:chains,buses:buses,transform:(lane,pcm)async{
        final data=await lanes[lane]!.read(pcm.length);if(data.length!=pcm.length)throw StateError('BUS lane replay size');return data;
      },busTransform:(id,pcm)async{
        if(id==target){
          if(captured)throw StateError('BUS duplicate capture');captured=true;
          final view=ByteData.sublistView(pcm);for(var i=0;i<pcm.length;i+=4){final v=view.getFloat32(i,Endian.little);if(!v.isFinite||v.abs()>1.00001)throw StateError('Bus plugin input exceeds normalized PCM range');}
          await dest.writeFrom(pcm);return Uint8List(pcm.length);
        }
        final reader=wet[id];if(reader==null){if(target==null)throw StateError('BUS compensated stage missing');return pcm;}
        final data=await reader.read(pcm.length);if(data.length!=pcm.length)throw StateError('BUS replay size');return data;
      });
      if(n<=0||n>frames-written||bytes.length!=n*8||target!=null&&!captured)throw StateError('BUS PDC frame count');
      if(target==null)await dest.writeFrom(bytes);written+=n;progress?.call(written);
    }
    if(await dest.length()!=frames*8)throw StateError('BUS PDC output size');await dest.flush();
  }finally{try{await sink?.close();}finally{for(final reader in wet.values){await reader.close();}}}
}
Future<void> renderDawFxWave(Json project,int start,int duration,String path,{required DawLiveInsert? main,required List<DawLanePreviewInsert> inserts,List<DawTimelineInstrument> instruments=const [],List<DawBusPreviewInsert> busInserts=const [],required void Function(int) progress,void Function()? check}) async {
  validateDawLaneChain(inserts);
  validateDawBusChain(project,busInserts);
  validateDawTimelineInstruments(instruments,inserts.map((i)=>i.lane));
  if(main==null&&inserts.isEmpty&&instruments.isEmpty&&busInserts.isEmpty)throw StateError('No approved FX or instruments');
  final rate=project['tick_rate'] as int;
  final liveIds={for(final a in (project['assets'] as List))if((a['path'] as String).startsWith('avs-live://'))a['id']};
  if((project['nodes'] as List).any((n)=>liveIds.contains(n['asset'])))throw StateError('ライブ音声付きプロジェクトのオフラインFX出力は未対応です');
  if(start<0||duration<=0||start+duration>3600000000||project['read_only']==true||inserts.any((fx)=>!(project['lanes'] as List).any((l)=>l['id']==fx.lane)))throw StateError('FX WAV export range/route');
  int frameAt(int tick)=>(tick*48000+rate-1)~/rate;
  final frames=frameAt(start+duration)-frameAt(start),header=dawFxWaveHeader(frames);
  final windows=<String,(int,int)>{},expectedSources=<Json>[];
  for(final instrument in instruments){
    check?.call();windows[instrument.placement]=instrument.window(project,start,false);
    await instrument.verifySource(project);
    final (_,asset)=DawTimelineInstrument.target(project,instrument.placement);
    expectedSources.add({'id':asset['id'],'score':asset['legacy']['midi_score']});
  }
  final audioProject=dawInstrumentAudioSnapshot(project,instruments);
  final dest=File(path);if(await dest.exists())throw StateError('Output already exists');
  final work=await dest.parent.createTemp('.fx-wave-');final temp=File('${work.path}/mix.wav');
  var producer=_PcmProducer();final chains=<String,List<DawLiveEffectSession>>{},busChains=<int,List<DawLiveEffectSession>>{};DawLiveEffectSession? master;RandomAccessFile? file;
  final instrumentWorkers=<DawLiveEffectSession>[],streams=<String,List<DawTimelineInstrumentStream>>{};
  Future<Uint8List> instrumentPcm(String lane,Uint8List dry) async {
    final sources=streams[lane];return sources==null?dry:await mixDawInstrumentLane(dry,sources);
  }
  Future<Uint8List> instrumentAndFx(String lane,Uint8List dry) async {
    var wet=await instrumentPcm(lane,dry);
    for(final fx in chains[lane]!){wet=await fx.process(wet);}return wet;
  }
  try{
    check?.call();await producer.open(audioProject,start,duration,false,instrumentSources:expectedSources);check?.call();
    final asset=await rootBundle.load('assets/daw_runtime/Daw367/plugin.py');final script=File('${work.path}/plugin.py');await script.writeAsBytes(asset.buffer.asUint8List(asset.offsetInBytes,asset.lengthInBytes),flush:true);
    for(final entry in inserts){check?.call();final fx=DawLiveEffectSession(entry.config,startFrame:frameAt(start),allowExportLatency:true);(chains[entry.lane]??=[]).add(fx);await fx.open(script.path,work.path);}
    for(final entry in busInserts){check?.call();final fx=DawLiveEffectSession(entry.config,startFrame:frameAt(start),allowExportLatency:true);(busChains[entry.id]??=[]).add(fx);await fx.open(script.path,work.path);}
    check?.call();if(main!=null){final fx=DawLiveEffectSession(main,startFrame:frameAt(start),allowExportLatency:true);master=fx;await fx.open(script.path,work.path);}
    for(final instrument in instruments){
      check?.call();final worker=DawLiveEffectSession(instrument.config,instrument:true,allowTimelineInstrumentLatency:true);instrumentWorkers.add(worker);
      await worker.open(script.path,work.path);
      final bounds=windows[instrument.placement]!;
      (streams[instrument.lane]??=[]).add(DawTimelineInstrumentStream(bounds.$1,bounds.$2,instrument.freshPlan(),(events)async{check?.call();return worker.processNotes(events);},latencyFrames:worker.latencyFrames));
      chains.putIfAbsent(instrument.lane,()=>[]);
    }
    // Nonzero-latency stages need future input before their current sample is available.
    // Spool pre-fader lanes, compensate each stage, then mix once with aligned lanes.
    final busDelayed=busChains.values.expand((x)=>x).any((fx)=>fx.latencyFrames!=0);
    final delayed=busDelayed||chains.values.expand((x)=>x).any((fx)=>fx.latencyFrames!=0)||(master?.latencyFrames??0)!=0;
    if(delayed){
      final rawLanes=<String,File>{};final wetLanes=<String,File>{};
      final writers=<String,RandomAccessFile>{};final readers=<String,RandomAccessFile>{};
      final dryMix=File('${work.path}/pdc-mix.raw');
      try{
        var laneIndex=0;
        for(final lane in chains.keys){final raw=File('${work.path}/pdc-lane-${laneIndex++}.raw');rawLanes[lane]=raw;writers[lane]=await raw.open(mode:FileMode.write);}
        if(chains.isNotEmpty){
          var captured=0;
          while(captured<frames){check?.call();final (n,bytes,_)=await producer.pull(null,effects:chains,transform:(lane,pcm)async{await writers[lane]!.writeFrom(await instrumentPcm(lane,pcm));return Uint8List(pcm.length);});if(n<=0||n>frames-captured||bytes.length!=n*8)throw StateError('PDC lane capture length');captured+=n;}
          for(final handle in writers.values){await handle.close();}writers.clear();
          await producer.close();
          laneIndex=0;
          for(final entry in chains.entries){var input=rawLanes[entry.key]!;var stage=0;for(final fx in entry.value){final output=File('${work.path}/pdc-lane-$laneIndex-stage-${stage++}.raw');await renderDawCompensatedStage(input,output,frames,fx,check:check);await input.delete();input=output;}wetLanes[entry.key]=input;laneIndex++;}
          producer=_PcmProducer();await producer.open(audioProject,start,duration,false,instrumentSources:expectedSources);
          for(final entry in wetLanes.entries){readers[entry.key]=await entry.value.open();}
        }
        if(busDelayed){
          // Each pass reuses the native graph and the SAME aligned lane files.
          // Completed upstream stages are replayed, never processed twice.
          // Unprocessed downstream stages are identity; only the current stage is captured.
          final busFiles=<int,File>{};
          for(final id in dawBusProcessingOrder(project).where(busChains.containsKey)){
            check?.call();
            final raw=File('${work.path}/pdc-bus-$id.raw');
            await _captureBusPass(producer,frames,chains,busChains,readers,busFiles,raw,target:id,check:check);
            var input=raw;var stage=0;
            for(final fx in busChains[id]!){
              final output=File('${work.path}/pdc-bus-$id-stage-${stage++}.raw');
              await renderDawCompensatedStage(input,output,frames,fx,check:check);
              await input.delete();input=output;
            }
            busFiles[id]=input;
            await producer.close();producer=_PcmProducer();
            await producer.open(audioProject,start,duration,false,instrumentSources:expectedSources);
          }
          await _captureBusPass(producer,frames,chains,busChains,readers,busFiles,dryMix,check:check,progress:(n)=>progress(n*49~/frames));
        }else{
        final mixFile=await dryMix.open(mode:FileMode.write);
        try{var mixed=0;while(mixed<frames){check?.call();final (n,bytes,_)=await producer.pull(null,effects:chains,buses:busChains,transform:(lane,pcm)async{final wet=await readers[lane]!.read(pcm.length);if(wet.length!=pcm.length)throw StateError('PDC wet lane length');return wet;});if(n<=0||n>frames-mixed||bytes.length!=n*8)throw StateError('PDC mix length');await mixFile.writeFrom(bytes);mixed+=n;progress(mixed*49~/frames);}}finally{await mixFile.close();}
        }
        final aligned=master==null?dryMix:File('${work.path}/pdc-master.raw');
        if(master!=null)await renderDawCompensatedStage(dryMix,aligned,frames,master,check:check);
        final sink=await temp.open(mode:FileMode.write);file=sink;await sink.writeFrom(header);
        final source=await aligned.open();try{var written=0;while(written<frames*8){check?.call();final bytes=await source.read(8192);if(bytes.isEmpty||bytes.length%8!=0||written+bytes.length>frames*8)throw StateError('PDC publication length');await sink.writeFrom(bytes);written+=bytes.length;progress(50+written*49~/(frames*8));}}finally{await source.close();}
      }finally{for(final handle in writers.values){try{await handle.close();}catch(_){}}for(final handle in readers.values){try{await handle.close();}catch(_){}}}
    }else{
    final sink=await temp.open(mode:FileMode.write);file=sink;await sink.writeFrom(header);
    var written=0;
    while(written<frames){check?.call();final (count,bytes,_)=await producer.pull(null,effects:chains,buses:busChains,transform:streams.isEmpty?null:instrumentAndFx);if(count<=0||count>frames-written||bytes.length!=count*8)throw StateError('FX WAV PCM length');final output=master==null?bytes:await master.process(bytes);await sink.writeFrom(output);written+=count;progress(written*99~/frames);}
    }
    final completed=file;await completed.flush();await completed.close();file=null;
    if(await temp.length()!=header.length+frames*8||await dest.exists())throw StateError('FX WAV publication check');
    // Close all workers before committing the complete result.
    await master?.close();master=null;await Future.wait([for(final chain in [...chains.values,...busChains.values])for(final fx in chain)fx.close()]);chains.clear();busChains.clear();await Future.wait([for(final worker in instrumentWorkers)worker.close()]);instrumentWorkers.clear();await producer.close();
    check?.call();await temp.rename(dest.path);
  }finally{
    try{await file?.close();}finally{try{await master?.close();}finally{try{try{await Future.wait([for(final worker in instrumentWorkers)worker.close()]);}finally{await Future.wait([for(final chain in [...chains.values,...busChains.values])for(final fx in chain)fx.close()]);}}finally{try{await producer.close();}finally{if(await work.exists())await work.delete(recursive:true);}}}}
  }
}

/// Pull the existing built-in mixer without opening a playback device.
/// This output reader owns a detached worker and must not share a live
/// PCM cursor with the monitor; the caller drains the monitor before opening.
class LiveOutputPcmReader {
  final _PcmProducer _producer=_PcmProducer();
  bool _opened=false,_closed=false,_reading=false,_repeat=false;
  int? _timelineRemaining;
  Future<void> open(Json project,int duration,{bool repeat=false})async{
    if(_opened||_closed||_reading)throw StateError('Output PCM already used');
    _reading=true;
    try{if(repeat){await _producer.open(project,0,duration,true,allowMissing601:true);}else{await _producer.open(project,0,duration,false,allowMissing601:true);}_repeat=repeat;_opened=true;}
    finally{_reading=false;}
  }
  Future<void> openTimeline(Json project,int start,int end,int rate)async{
    if(_opened||_closed||_reading||rate<1||end<=start)throw StateError('Invalid timeline PCM range');
    final total=(end*48000+rate-1)~/rate-(start*48000+rate-1)~/rate;
    if(total<=0)throw StateError('Empty timeline PCM range');
    _reading=true;
    try{await _producer.open(project,start,end-start,false,allowMissing601:true);_timelineRemaining=total;_opened=true;}
    finally{_reading=false;}
  }
  Future<Uint8List> pull(int expectedFrames)async{
    if(!_opened||_closed||_reading||expectedFrames<1||expectedFrames>PcmBufferBudget.blockFrames)throw StateError('Invalid output PCM pull');
    _reading=true;
    try{
      final remaining=_timelineRemaining;
      if(remaining==0)return Uint8List(expectedFrames*8);
      final (n,bytes,_)=await _producer.pull(null,effects:const {});
      if(remaining!=null){
        final required=remaining<PcmBufferBudget.blockFrames?remaining:PcmBufferBudget.blockFrames;
        if(n!=required||bytes.length!=n*8)throw StateError('Timeline PCM frame count mismatch');
        _timelineRemaining=remaining-n;
        if(n>=expectedFrames)return Uint8List.sublistView(bytes,0,expectedFrames*8);
        // Only the known end of the finite timeline may be padded with silence.
        return Uint8List(expectedFrames*8)..setRange(0,bytes.length,bytes);
      }
      if(bytes.length!=n*8||(_repeat?n<expectedFrames:n!=expectedFrames))throw StateError('Output PCM frame count mismatch');
      return n==expectedFrames?bytes:Uint8List.sublistView(bytes,0,expectedFrames*8);
    }finally{_reading=false;}
  }
  Future<void> close()async{
    if(_reading)throw StateError('PCM output still reading');
    if(!_closed){_closed=true;await _producer.close();}
  }
}
