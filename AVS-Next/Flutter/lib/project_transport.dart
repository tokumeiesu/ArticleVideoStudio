import 'dart:async';
import 'dart:math' as math;
import 'core.dart';
import 'transport.dart';
import 'preview_range_model848.dart';
import 'daw_live_plugin.dart';
import 'daw_bus_stages.dart';
import 'daw_timeline_instrument.dart';
import 'timeline_folder_rows.dart';
import 'live_capture.dart';
import 'vocal_live599.dart';

/// Device port: one transport owns one audio stream. No dock or layout identity.
abstract interface class TransportAudio {
  Stream<void> get completed;
  Future<void> start(Json project,int start,int duration,{bool repeat=false});
  Future<Duration?> position();
  int get consumedFrames;
  Json get meters;
  void updateMix(List<Json> lanes);
  Future<void> close();
}

abstract interface class RangeRepeatAudio848{
  Future<void> startRangeRepeat848(Json project,int start,int end,int floor);
}
abstract interface class PreparedBusAudio {bool get preparedBus;}

/// Shared project transport. Core owns the playhead; this controller owns clock,
/// device lifetime and repeat preference. Dock widgets only invoke its commands.
class ProjectTransport {
  ProjectTransport({required this.readState,required this.canPlay,required this.seekCore,required this.changed,required this.reportError,required this.createAudio,this.createMonitorAudio,this.isCaptureAudioActive=capturePathAudioActive});
  final Json Function() readState;
  final bool Function() canPlay;
  final void Function(int) seekCore;
  final void Function() changed;
  final void Function(String) reportError;
  final TransportAudio Function() createAudio;
  final TransportAudio Function()? createMonitorAudio;
  final bool Function(Object?) isCaptureAudioActive;
  VocalLive599? vocalLive599;
  int vocalRepairEpoch603=0;
  bool _monitoring=false;
  int _monitorCaptureEpoch=0;
  Set<String> _monitorPaths={};
  bool get monitoring=>_monitoring;
  final _clock=PreviewClock();
  Timer? _timer;
  TransportAudio? _audio;
  StreamSubscription<void>? _done;
  Future<void> _drain=Future.value();
  bool _preparing=false,_repeat=false,_closed=false,_instrumentPreview=false;
  int _epoch=0;
  Json get project=>(readState()['project'] as Json?)??{};
  int get tick=>(readState()['tick'] as int?)??0;
  int get rate=>(project['tick_rate'] as int?)??1000;
  List<Json> _list(String key)=>((project[key] as List?)??[]).cast<Json>();
  List<Json> get nodes=>_list('nodes');
  List<Json> get lanes=>_list('lanes');
  List<Json> get assets=>_list('assets');
  Json? node(String id){for(final n in nodes){if(n['id']==id)return n;}return null;}
  bool get preparingAudio=>_preparing;
  bool get hasAudio=>_audio!=null;
  bool get running=>_instrumentPreview||(!_monitoring&&(_timer!=null||_preparing||_audio!=null));
  // Exclusive device admission for a modal instrument preview. Drain a prior
  // transport before initializing the device; no timeline playback may race it.
  Future<void Function()> acquireInstrumentPreview() async {
    if(_closed||running)throw StateError('停止中に楽器試聴を開いてください');
    if(_monitoring)stop(notify:false);
    _instrumentPreview=true;_notify();
    try{await _drain;if(_closed)throw StateError('Transport closed');}
    catch(_){_instrumentPreview=false;_notify();rethrow;}
    var released=false;return (){if(released)return;released=true;_instrumentPreview=false;_notify();};
  }
  /// Read the active playback clock, not the UI's periodically refreshed tick.
  Future<int> capturePosition(int start) async {
    if(_closed||_monitoring||_preparing||_timer==null||_repeat)throw StateError('録音用再生が開始されていません');
    final epoch=_epoch,active=_audio,end=timelineEnd;
    final pos=active==null?null:await active.position();
    if(_closed||epoch!=_epoch||_timer==null)throw StateError('録音用再生が停止しました');
    if(active!=null&&pos==null)throw StateError('再生位置を取得できません');
    return (active==null?_clock.tick:start+pos!.inMicroseconds*rate~/1000000).clamp(start,end).toInt();
  }
  Future<void> stopAndDrain() async {stop();await _drain;}
  bool get preparedBus=>_audio is PreparedBusAudio&&(_audio as PreparedBusAudio).preparedBus;
  bool get canUpdateMix=>_audio!=null&&!_preparing&&!preparedBus;
  bool get repeat=>_repeat;
  Json get meters=>_audio?.meters??const {};
  void setRepeat(bool value){if(!_closed&&!running&&value!=_repeat){_repeat=value;changed();}}
  List<DawTimelineInstrument> timelineInstruments=const [];
  void setTimelineInstrument(DawTimelineInstrument value){
    if(_closed||running)throw StateError('停止中にライブ楽器を変更してください');
    final next=[...timelineInstruments.where((i)=>i.placement!=value.placement),value];validateDawTimelineInstruments(next,lanePreviewInserts.map((i)=>i.lane));timelineInstruments=List.unmodifiable(next);_notify();
  }
  void restoreTimelineInstruments(List<DawTimelineInstrument> entries){
    if(_closed||running)throw StateError('停止中に復元してください');
    validateDawTimelineInstruments(entries,lanePreviewInserts.map((i)=>i.lane));
    for(final i in entries){i.window(project,0,false);}
    timelineInstruments=List.unmodifiable(entries);_notify();
  }
  void removeTimelineInstrument(String placement){if(_closed||running)throw StateError('停止中にライブ楽器を変更してください');timelineInstruments=List.unmodifiable(timelineInstruments.where((i)=>i.placement!=placement));_notify();}
  DawLiveInsert? mainPreviewInsert;
  void setMainPreviewInsert(DawLiveInsert? value){if(_closed||running)throw StateError('停止中にMAIN試聴インサートを変更してください');mainPreviewInsert=value;_notify();}
  List<DawLanePreviewInsert> lanePreviewInserts=const [];
  void setLanePreviewInsert(DawLanePreviewInsert value){
    if(_closed||running)throw StateError('停止中にレーン試聴インサートを変更してください');
    if(!lanes.any((l)=>l['id']==value.lane&&l['locked']!=true))throw StateError('レーンが存在しないかロックされています');
    final next=[...lanePreviewInserts,value];validateDawLaneChain(next);validateDawTimelineInstruments(timelineInstruments,next.map((i)=>i.lane));lanePreviewInserts=List.unmodifiable(next);_notify();
  }
  void changeLanePreviewInsert(DawLanePreviewInsert old,DawLanePreviewInsert? replacement,{int direction=0}){
    if(_closed||running)throw StateError('停止中に変更してください');
    final next=[...lanePreviewInserts],i=next.indexOf(old);if(i<0)throw StateError('対象インサートがありません');
    if(direction!=0){final indices=[for(var j=0;j<next.length;j++)if(next[j].lane==old.lane)j];final to=indices.indexOf(i)+direction;if(to<0||to>=indices.length)return;final j=indices[to];next[i]=next[j];next[j]=old;}
    else if(replacement==null){next.removeAt(i);}else{if(old.lane!=replacement.lane)throw StateError('Lane identity changed');next[i]=replacement;}
    validateDawLaneChain(next);validateDawTimelineInstruments(timelineInstruments,next.map((i)=>i.lane));lanePreviewInserts=List.unmodifiable(next);_notify();
  }
  // Restore the whole authorized chain atomically, never from project load itself.
  void restorePreviewChain(DawLiveInsert? main,List<DawLanePreviewInsert> entries,{List<DawBusPreviewInsert> buses=const []}){
    if(_closed||running)throw StateError('停止中に復元してください');
    validateDawLaneChain(entries);validateDawTimelineInstruments(timelineInstruments,entries.map((i)=>i.lane));
    if(entries.any((fx)=>!lanes.any((l)=>l['id']==fx.lane)))throw StateError('対象レーンがありません');
    validateDawBusChain(project,buses);mainPreviewInsert=main;lanePreviewInserts=List.unmodifiable(entries);busPreviewInserts=List.unmodifiable(buses);_notify();
  }
  List<DawBusPreviewInsert> busPreviewInserts=const [];
  void setBusPreviewInsert(DawBusPreviewInsert value){if(_closed||running)throw StateError('停止中にBUS FXを変更してください');final next=[...busPreviewInserts,value];validateDawBusChain(project,next);busPreviewInserts=List.unmodifiable(next);_notify();}
  void changeBusPreviewInsert(DawBusPreviewInsert old,DawBusPreviewInsert replacement){
    if(_closed||running)throw StateError('停止中にBUS FXを変更してください');
    final next=[...busPreviewInserts],i=next.indexOf(old);if(i<0||old.id!=replacement.id||old.graph!=replacement.graph)throw StateError('BUS FXの接続が変更されました');
    next[i]=replacement;validateDawBusChain(project,next);busPreviewInserts=List.unmodifiable(next);_notify();
  }
  void removeBusPreviewInsert(DawBusPreviewInsert value){if(_closed||running)throw StateError('停止中にBUS FXを変更してください');busPreviewInserts=List.unmodifiable(busPreviewInserts.where((fx)=>!identical(fx,value)));_notify();}
  void resetRepeat(){vocalLive599?.retire();vocalLive599=null;busPreviewInserts=const [];_repeat=false;timelineInstruments=const [];mainPreviewInsert=null;lanePreviewInserts=const [];}
  void updateMix(List<Json> lanes)=>_audio?.updateMix(lanes);
  void _notify(){if(!_closed)changed();}
  void _fail(String message){stop();if(!_closed)reportError(message);}
  Future<void> _closeAudio(TransportAudio audio) async {try{await audio.close();}catch(e){if(!_closed)reportError('音声解放: $e');}}
  void stop({bool notify=true}){
    _epoch++;_monitoring=false;_monitorPaths={};_timer?.cancel();_timer=null;_clock.stop();_preparing=false;
    final sub=_done;_done=null;
    final audio=_audio;_audio=null;
    if(sub!=null||audio!=null){
      // Serialize cleanup before a later start; a close failure must not poison the chain.
      _drain=_drain.then((_)async{try{await sub?.cancel();}finally{if(audio!=null)await _closeAudio(audio);}}).catchError((Object e){if(!_closed)reportError('音声停止: $e');});
    }
    if(notify)_notify();
  }
  void close(){if(_closed)return;_closed=true;vocalLive599?.retire();vocalLive599=null;stop(notify:false);}
  void seek(int value){if(_closed)return;if(running||_monitoring)stop();seekCore(value);}
  // Pure image timelines retain the monotonic clock; audio timelines follow device position.
  bool needsAudio(int start,int end){
    final vocalWindow=vocalLive599?.window(project);if(!_repeat&&vocalWindow!=null&&vocalWindow.from<VocalLive599.frameAt(end,rate)&&vocalWindow.to>VocalLive599.frameAt(start,rate))return true;
    final kinds={for(final a in assets)a['id']:a['kind']};final silent={for(final a in assets.where((a)=>a['kind']=='video'&&a['legacy'] is Map&&a['legacy']['has_audio']==false))a['id']};final avi={for(final a in assets.where((a)=>a['kind']=='video'&&['avi','avv','avd'].contains((a['path'] as String).toLowerCase().split('.').last)))a['id']};
    final live={for(final a in assets)if(capturePathAudioActive(a['path']))a['id']};
    final hasSolo=lanes.any((l)=>l['solo']==true);
    final audible={for(final l in lanes.where((l)=>l['muted']!=true&&(!hasSolo||l['solo']==true)))l['id']};
    // Muted audio lanes must still prepare so they can be unmuted during playback.
    return nodes.any((n)=>!(n['legacy'] is Map&&n['legacy']['media430'] is Map&&n['legacy']['media430']['audio_disabled']==true)&&!silent.contains(n['asset'])&&(live.contains(n['asset'])||kinds[n['asset']]=='audio'||avi.contains(n['asset'])||audible.contains(n['lane'])&&['video','midi'].contains(kinds[n['asset']]))&&
      timelineEffectiveStart(nodes,n)<end&&audioPlacementEnd(n)>math.max(start,timelineEffectiveStart(nodes,n)));
  }
  int get timelineEnd=>nodes.where((n)=>n['parent']==null).fold<int>(0,(m,n)=>math.max(m,(n['start'] as int)+(n['duration'] as int)));
  int audioPlacementEnd(Json n){
    final natural=(n['start'] as int)+(n['duration'] as int);
    var end=n['asset']!=null&&lanes.any((l)=>l['id']==n['lane']&&l['loop_enabled']==true)?3600000000:natural;var parent=n['parent'] as String?;
    for(var depth=0;parent!=null&&depth<32;depth++){
      final p=node(parent);if(p==null)return n['start'] as int;
      end=math.min(end,(p['start'] as int)+(p['duration'] as int));parent=p['parent'] as String?;
    }
    return parent==null?end:n['start'] as int;
  }
  // Private playback snapshot: only live sources intersecting the frozen playhead.
  // Preserve all lane IDs, faders, solo, built-in FX and BUS routing. Never edit
  // the user's project or activate saved external plugins for this mode.
  List<Json> get _monitorNodes {
    final ids={for(final a in assets)if(isCaptureAudioActive(a['path']))a['id']};
    final at=tick,all=nodes;
    return all.where((n)=>ids.contains(n['asset'])&&timelineEffectiveStart(all,n)<=at&&at<audioPlacementEnd(n)).toList();
  }
  bool get monitorAvailable=>!_closed&&createMonitorAudio!=null&&!running&&canPlay()&&project['read_only']!=true&&_monitorNodes.isNotEmpty;
  Json liveMonitorSnapshot(){
    final selected=_monitorNodes,ids=selected.map((n)=>n['asset']).toSet();
    return {...project,'assets':[for(final a in assets)if(ids.contains(a['id']))a],
      'nodes':[for(final n in selected){...n,'start':0,'duration':rate,'source_in':0,'parent':null,'time_locked':false,'transform_keys':<Json>[],'legacy':<String,dynamic>{}}],
      'folder_assets':<Json>[],'daw_saved_fx':<Json>[],'daw_saved_instruments':<Json>[]};
  }
  // Session changes or permission loss retire the device. No automatic resume.
  void captureChanged(){
    if(_monitoring&&(_monitorCaptureEpoch!=liveCaptureEpoch||_monitorPaths.any((p)=>!isCaptureAudioActive(p))))stop();
  }
  Future<void> toggleMonitor() async {
    if(_monitoring){stop();return;}
    if(!monitorAvailable)return;
    final snapshot=liveMonitorSnapshot(),duration=rate;
    final epoch=++_epoch;
    _monitoring=true;_preparing=true;_monitorCaptureEpoch=liveCaptureEpoch;
    _monitorPaths={for(final a in (snapshot['assets'] as List))a['path'] as String};
    bool current()=>!_closed&&epoch==_epoch&&_monitoring;
    _notify();
    try{
      await _drain;if(!current())return;
      final active=createMonitorAudio!();_audio=active;
      _done=active.completed.listen((_){if(current())_fail('ライブ音声モニターが終了しました');},onError:(Object e){if(current())_fail('ライブ音声モニター: $e');});
      await active.start(snapshot,0,duration,repeat:true);if(!current())return;
      _preparing=false;
      _timer=Timer.periodic(const Duration(milliseconds:80),(_){if(current())_notify();});
      _notify();
    }catch(e){if(current())_fail('ライブ音声モニター: $e');}
  }
  Future<void> toggle({bool ignorePreviewRange848=false}) async {
    if(_closed||_instrumentPreview)return;
    if(running){stop();return;}if(!canPlay()||project['read_only']==true)return;
    if(_monitoring)stop();
    final last=timelineEnd;if(last==0)return;
    final stored=ignorePreviewRange848?null:readPreviewRange848(project);
    final ranged=stored?.enabled==true;
    final floor=ranged?stored!.start:0,end=ranged?math.min(stored!.end,last):last;
    if(end<=floor){reportError('プレビュー範囲に再生対象がありません');return;}
    final repeat=_repeat;
    if(repeat&&ranged&&floor>0&&(mainPreviewInsert!=null||timelineInstruments.isNotEmpty)){
      reportError('ライブ試聴インサート・楽器と範囲リピートは同時に使用できません');return;
    }
    if(lanePreviewInserts.isNotEmpty&&(repeat||lanePreviewInserts.any((fx)=>!lanes.any((l)=>l['id']==fx.lane)))){reportError('レーン試聴インサートの対象を確認し、リピートをOFFにしてください');return;}
    if(repeat&&(end-floor)*1000<rate*100){reportError('連続プレビューには100ms以上のタイムラインが必要です');return;}
    final epoch=++_epoch;
    bool current()=>!_closed&&epoch==_epoch;
    void continueWithoutAudio601(String reason){
      if(!current())return;
      final at=tick.clamp(floor,end).toInt(),hz=rate;
      stop(notify:false);final fallbackEpoch=_epoch;
      reportError('音声プレビュー停止・映像再生を継続: $reason');
      if(at>=end&&!repeat){_notify();return;}
      _clock.start(at>=end&&repeat?floor:at,hz,end,repeat:repeat,floor:floor);
      _timer=Timer.periodic(const Duration(milliseconds:16),(_){if(_closed||fallbackEpoch!=_epoch)return;try{final next=_clock.tick;if(next!=tick)seekCore(next);if(_clock.ended)stop();}catch(e){_fail('再生位置: $e');}});
      _notify();
    }
    try{
      if(tick<floor||tick>=end)seekCore(floor);final start=tick;final hz=rate;
      validateDawBusChain(project,busPreviewInserts);requireSavedDawBusFx(project,busPreviewInserts);if(repeat&&busPreviewInserts.isNotEmpty)throw StateError('BUS FXはリピート不可');
      requireSavedDawInstruments(project,timelineInstruments);
      for(final instrument in timelineInstruments){instrument.window(project,start,repeat);}
      if(busPreviewInserts.isEmpty&&timelineInstruments.isEmpty&&!needsAudio(repeat?floor:start,end)){
        _preparing=true;_notify();await _drain;if(!current())return;_preparing=false;
        _clock.start(start,hz,end,repeat:repeat,floor:floor);
        _timer=Timer.periodic(const Duration(milliseconds:16),(_){if(!current())return;try{final next=_clock.tick;if(next!=tick)seekCore(next);if(_clock.ended)stop();}catch(e){if(current())_fail('再生位置: $e');}});
        _notify();return;
      }
      final length=end-start;final snapshot=project;
      _preparing=true;_notify();
      await _drain;if(!current())return;
      final active=createAudio();_audio=active;
      _done=active.completed.listen((_){if(!current())return;try{if(repeat){continueWithoutAudio601('連続PCMが予期せず終了しました');}else{seekCore(start+length);stop();}}catch(e){if(current())_fail('再生終了: $e');}},onError:(Object e){if(current())continueWithoutAudio601('音声デバイス: $e');});
      if(repeat&&floor>0){
        if(active is! RangeRepeatAudio848)throw StateError('範囲リピート用PCMの接続がありません');
        await (active as RangeRepeatAudio848).startRangeRepeat848(snapshot,start,end,floor);
      }else{await active.start(snapshot,start,length,repeat:repeat);}
      if(!current())return;
      bool polling=false;var idlePolls=0;_preparing=false;
      _timer=Timer.periodic(const Duration(milliseconds:16),(_)async{
        if(!current()||polling)return;polling=true;
        try{final pos=await active.position();if(current()&&pos!=null){final next=repeat?pcmRepeatTick(start,active.consumedFrames,hz,end,floor:floor):(start+pos.inMicroseconds*hz~/1000000).clamp(start,end).toInt();if(next!=tick){idlePolls=0;seekCore(next);}else if(++idlePolls>=5){idlePolls=0;_notify();}}}
        catch(e){if(current())continueWithoutAudio601('音声位置取得: $e');}finally{polling=false;}
      });_notify();
    }catch(e){if(current()){if(_audio!=null)continueWithoutAudio601('$e');else _fail('プレビュー: $e');}}
  }
}
