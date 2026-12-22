import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Legacy StudioLivePlugin369 parameter protocol. Session-local audition settings,
/// never a project/external binary auto-load instruction. The UI must authorize it.
class DawLiveParameter {
  DawLiveParameter.fromJson(Map row):id=row['id'] as int,name=row['name'] as String,minimum=(row['minimum'] as num).toDouble(),maximum=(row['maximum'] as num).toDouble(),initial=(row['value'] as num).toDouble(),stepped=row['stepped']==true {
    if(id<0||id>=0xffffffff||![minimum,maximum,initial].every((x)=>x.isFinite)||minimum>maximum||initial<minimum||initial>maximum)throw const FormatException('Plugin parameter range');
  }
  final int id;final String name;final double minimum,maximum,initial;final bool stepped;
  double validate(double v){if(!v.isFinite||v<minimum||v>maximum)throw RangeError('Plugin parameter');return stepped?v.roundToDouble().clamp(minimum,maximum).toDouble():v;}
}
const dawStateLimit=1024*1024;
class DawFxPoint {
  const DawFxPoint(this.frame,this.value);
  final int frame;final double value;
}
/// Translation of StudioFxAutomation392: one curve, frame-zero key, bounded
/// sample-offset events; linear/smooth use the legacy 32-frame stride.
class DawFxCurve {
  DawFxCurve(this.parameter,this.mode,List<DawFxPoint> points):points=List.unmodifiable(points){
    if(!['step','linear','smooth'].contains(mode)||points.isEmpty||points.length>32||points.first.frame!=0||parameter.stepped&&mode!='step')throw const FormatException('FX automation curve');
    var previous=-1;for(final p in points){if(p.frame<=previous||p.frame>=(1<<48)||parameter.validate(p.value)!=p.value)throw const FormatException('FX automation key');previous=p.frame;}
  }
  final DawLiveParameter parameter;final String mode;final List<DawFxPoint> points;
  double at(int frame){var i=0;while(i+1<points.length&&points[i+1].frame<=frame){i++;}final a=points[i];if(i+1==points.length||frame<=a.frame||mode=='step')return a.value;final b=points[i+1];var t=(frame-a.frame)/(b.frame-a.frame);if(mode=='smooth')t=t*t*(3-2*t);return a.value*(1-t)+b.value*t;}
  List<DawFxEvent> events(int frame,int count,{int? cycle}){
    if(frame<0||count<0||count>256||cycle!=null&&cycle<4800)throw const FormatException('FX sample range');
    final result=<DawFxEvent>[];for(var offset=0;offset<count;offset++){
      final atFrame=cycle==null?frame+offset:(frame+offset)%cycle;
      if(offset==0||atFrame==0||points.any((p)=>p.frame==atFrame)||mode!='step'&&offset%32==0){result.add(DawFxEvent(offset,parameter.id,at(atFrame)));}
    }return result;
  }
}
class DawFxEvent {const DawFxEvent(this.offset,this.id,this.value);final int offset,id;final double value;}
class DawLiveInsert {
  DawLiveInsert({required this.python,required this.plugin,required this.name,required List<DawLiveParameter> parameters,Uint8List? savedState}):parameters=List.unmodifiable(parameters),_savedState=savedState==null?null:Uint8List.fromList(savedState){if(parameters.length>128||parameters.map((x)=>x.id).toSet().length!=parameters.length)throw const FormatException('Plugin parameter count/identity');if(savedState!=null&&(savedState.isEmpty||savedState.length>dawStateLimit))throw const FormatException('Plugin state size');}
  final String python,plugin,name;final List<DawLiveParameter> parameters;
  final Map<int,double> _values={};
  final Uint8List? _savedState;
  bool get hasSavedState=>_savedState!=null;
  Uint8List? get savedState{final state=_savedState;return state==null?null:Uint8List.fromList(state);}
  DawFxCurve? _curve;
  DawFxCurve? get curve=>_curve;
  void setCurve(DawFxCurve? value){if(value!=null&&!parameters.contains(value.parameter))throw StateError('Foreign automation parameter');_curve=value;}

  double value(DawLiveParameter p)=>_values[p.id]??p.initial;
  void setValue(DawLiveParameter p,double value){if(!parameters.contains(p))throw StateError('Foreign plugin parameter');_values[p.id]=p.validate(value);}
  Map<int,double> get values=>Map.of(_values);
  DawLiveInsert exportSnapshot(){final copy=DawLiveInsert(python:python,plugin:plugin,name:name,parameters:parameters,savedState:savedState);copy._values.addAll(_values);copy._curve=_curve;return copy;}
  String get label=>plugin.split(RegExp(r'[/\\]')).last;
}

/// Authorized active lane routing; never loaded automatically from a saved project.
class DawLanePreviewInsert {
  const DawLanePreviewInsert(this.lane,this.config);
  final String lane;final DawLiveInsert config;
}

/// Bounded routing plan; separate instances even if a plugin path repeats.
void validateDawLaneChain(List<DawLanePreviewInsert> inserts){
  final counts=<String,int>{};final identities=<DawLiveInsert>{};
  for(final fx in inserts){if(!identities.add(fx.config))throw StateError('同じインスタンスの重複');counts[fx.lane]=(counts[fx.lane]??0)+1;}
  if(inserts.length>16||counts.length>8||counts.values.any((n)=>n>4))throw StateError('最大8レーン・各4個・合計16個まで');
}

/// Exact old little endian wire layout (4-byte count, 256 stereo f32 frames,
/// count * {u32 offset,u32 id,f64 value}). Only the final partial block is padded.
Uint8List dawLiveEffectPacket(Uint8List pcm,Map<int,double> events)=>dawLiveEventPacket(pcm,[for(final e in events.entries)DawFxEvent(0,e.key,e.value)]);
Uint8List dawLiveEventPacket(Uint8List pcm,List<DawFxEvent> events){
  if(pcm.length>2048||pcm.length%8!=0||events.length>128)throw const FormatException('Live PCM/event size');
  final bytes=Uint8List(2052+16*events.length),data=ByteData.sublistView(bytes);
  data.setUint32(0,events.length,Endian.little);bytes.setRange(4,4+pcm.length,pcm);
  var pos=2052;
  for(final e in events){if(e.offset<0||e.offset>=256||e.id<0||e.id>=0xffffffff||!e.value.isFinite)throw const FormatException('Live parameter event');data.setUint32(pos,e.offset,Endian.little);data.setUint32(pos+4,e.id,Endian.little);data.setFloat64(pos+8,e.value,Endian.little);pos+=16;}
  return bytes;
}

/// One owned child and one request at a time. Never share a worker across play/seek.
class DawLiveEffectSession {
  DawLiveEffectSession(this.config,{int startFrame=0,this.cycleFrames,this.instrument=false,this.allowExportLatency=false,this.allowMainPreviewLatency=false,this.allowLanePreviewLatency=false,this.allowTimelineInstrumentLatency=false,this.allowInstrumentPreviewLatency=false}):_frame=startFrame,_curve=config.curve;
  final DawLiveInsert config;
  final bool instrument,allowExportLatency,allowMainPreviewLatency,allowLanePreviewLatency,allowTimelineInstrumentLatency,allowInstrumentPreviewLatency;
  int latencyFrames=0;
  final DawFxCurve? _curve;final int? cycleFrames;int _frame;bool supportsState=false;
  Process? _process;StreamIterator<List<int>>? _output;Future<void>? _stderr;
  List<int> _chunk=[];int _offset=0;final _diagnostic=<int>[];
  final Map<int,double> _applied={};bool _closed=false,_busy=false;
  Future<Uint8List> _read(int count) async {
    final result=Uint8List(count);var written=0;final output=_output!;
    while(written<count){if(_offset==_chunk.length){if(!await output.moveNext())throw StateError('Plugin pipe EOF');_chunk=output.current;_offset=0;continue;}
      final n=(count-written)<(_chunk.length-_offset)?count-written:_chunk.length-_offset;result.setRange(written,written+n,_chunk,_offset);written+=n;_offset+=n;}
    return result;
  }
  Future<T> _deadline<T>(Future<T> operation,Duration duration) async {
    try{return await operation.timeout(duration);}on TimeoutException{_process?.kill();throw StateError('プラグイン応答タイムアウト');}
  }
  Future<void> _send(Uint8List bytes) async {final p=_process!;p.stdin.add(bytes);await p.stdin.flush();}
  Future<void> open(String script,String cwd) async {
    if(_closed||_process!=null)throw StateError('Invalid plugin session');
    try{
      final p=await Process.start(config.python,['-I','-B',script,instrument?'--live-instrument399':'--live-params390',config.plugin,config.name],workingDirectory:cwd,runInShell:false,environment:{'PYTHONNOUSERSITE':'1','PYTHONDONTWRITEBYTECODE':'1'});
      _process=p;_output=StreamIterator(p.stdout);_stderr=p.stderr.forEach((b){final left=8192-_diagnostic.length;if(left>0)_diagnostic.addAll(b.take(left));});
      final header=await _deadline(()async{final state=config.savedState;final message=Uint8List(4+(state?.length??0));ByteData.sublistView(message).setUint32(0,state?.length??0,Endian.little);if(state!=null)message.setRange(4,message.length,state);await _send(message);return _read(16);}(),const Duration(seconds:20));
      if(ascii.decode(header.sublist(0,8))!=(instrument?'AVS399OK':'AVS389OK'))throw StateError('Plugin handshake mismatch');
      final latency=ByteData.sublistView(header).getInt32(8,Endian.little);
      final stateFlag=ByteData.sublistView(header).getUint32(12,Endian.little);if(stateFlag>1)throw const FormatException('Plugin state capability');supportsState=stateFlag==1;
      // Fixed timeline lookahead or offline compensation only; unknown/changing latency is unsupported.
      if(latency<0||latency>48000)throw UnsupportedError('遅延が不明または上限超過 ($latency samples)');
      if(latency!=0&&(cycleFrames!=null||(instrument?!(allowTimelineInstrumentLatency||allowInstrumentPreviewLatency):!(allowExportLatency||allowMainPreviewLatency||allowLanePreviewLatency))))throw UnsupportedError('この再生経路は非ゼロ遅延に未対応です ($latency samples)');
      latencyFrames=latency;
    }catch(e){await close();throw StateError('$e\n${utf8.decode(_diagnostic,allowMalformed:true)}');}
  }
  Future<Uint8List> process(Uint8List pcm) async {
    if(instrument||_closed||_process==null||_busy||pcm.length%8!=0)throw StateError('Invalid live plugin block');_busy=true;
    try{
      final result=Uint8List(pcm.length);
      for(var start=0;start<pcm.length;start+=2048){final end=(start+2048).clamp(0,pcm.length).toInt();final auto=_curve?.events(_frame,(end-start)~/8,cycle:cycleFrames)??<DawFxEvent>[];
        final changes=Map<int,double>.fromEntries(config.values.entries.where((e)=>e.key!=_curve?.parameter.id&&_applied[e.key]!=e.value).take(128-auto.length));
        final events=[for(final e in changes.entries)DawFxEvent(0,e.key,e.value),...auto]..sort((a,b){final offset=a.offset.compareTo(b.offset);return offset==0?a.id.compareTo(b.id):offset;});
        final packet=dawLiveEventPacket(Uint8List.sublistView(pcm,start,end),events);
        final output=await _deadline(()async{await _send(packet);return _read(2048);}(),const Duration(seconds:2));
        final view=ByteData.sublistView(output);for(var i=0;i<output.length;i+=4){final v=view.getFloat32(i,Endian.little);if(!v.isFinite||v.abs()>1.00001)throw StateError('Invalid plugin PCM');}
        result.setRange(start,end,output);_applied.addAll(changes);_frame+=(end-start)~/8;
      }
      return result;
    }catch(e){_process?.kill();throw StateError('プラグイン停止: $e');}finally{_busy=false;}
  }
  /// Legacy StudioLiveInstrument377/399: no audio input, note events only.
  Future<Uint8List> processNotes(List<DawMidiEvent> events) async {
    if(!instrument||_closed||_process==null||_busy)throw StateError('Invalid instrument session');
    _busy=true;
    try {
      final packet=dawLiveNotePacket(events);
      final output=await _deadline(()async{await _send(packet);return _read(2048);}(),const Duration(seconds:2));
      final view=ByteData.sublistView(output);
      for(var i=0;i<output.length;i+=4){final v=view.getFloat32(i,Endian.little);if(!v.isFinite||v.abs()>1.00001)throw StateError('Invalid instrument PCM');}
      return output;
    }catch(e){_process?.kill();throw StateError('楽器プラグイン停止: $e');}finally{_busy=false;}
  }
  /// Capture only from a stopped, dedicated instance; no pipe request can race PCM.
  Future<Uint8List> captureState() async {
    if(_closed||_busy||_process==null||!supportsState)throw UnsupportedError('プラグイン状態保存非対応');
    _busy=true;
    try{final command=Uint8List(4);ByteData.sublistView(command).setUint32(0,0xffffffff,Endian.little);
      return await _deadline(()async{await _send(command);final n=ByteData.sublistView(await _read(4)).getUint32(0,Endian.little);if(n==0||n>dawStateLimit)throw const FormatException('Plugin state size');return _read(n);}(),const Duration(seconds:5));
    }catch(e){_process?.kill();rethrow;}finally{_busy=false;}
  }
  Future<void> close() async {
    if(_closed)return;_closed=true;final p=_process;if(p==null)return;
    // Do not wait on a broken pipe indefinitely. The caller serializes close after processing.
    try{await p.stdin.close().timeout(const Duration(seconds:1));}catch(_){p.kill();}
    try{await p.exitCode.timeout(const Duration(seconds:2));}catch(_){p.kill();try{await p.exitCode.timeout(const Duration(seconds:2));}catch(_){/* bounded cleanup */}}
    try{await _output?.cancel();}finally{try{await _stderr?.timeout(const Duration(seconds:1));}catch(_){/* diagnostics only */}}
  }
}

/// Legacy StudioLiveInstrument377: little-endian event count, MIDI channel/key/velocity/offset.
class DawMidiEvent {
  const DawMidiEvent(this.channel,this.key,this.velocity,this.offset);
  final int channel,key,velocity,offset;
}
Uint8List dawLiveNotePacket(List<DawMidiEvent> events){
  if(events.length>4608)throw const FormatException('Live MIDI event limit');
  final bytes=Uint8List(4+4*events.length);ByteData.sublistView(bytes).setUint32(0,events.length,Endian.little);
  var i=4,previous=-1;
  for(final e in events){if(e.channel<0||e.channel>15||e.key<0||e.key>127||e.velocity<0||e.velocity>127||e.offset<0||e.offset>255||e.offset<previous)throw const FormatException('Live MIDI event');
    bytes.setRange(i,i+4,[e.channel,e.key,e.velocity,e.offset]);i+=4;previous=e.offset;}
  return bytes;
}
/// Score bridge already integrates the SMF tempo map into 48 kHz frame positions.
/// No overlapping note identities: the old MIDI/CLAP worker uses channel+key.
class DawInstrumentPlan {
  DawInstrumentPlan.fromJson(Map raw):frames=raw['frames'] as int {
    final notes=raw['notes'] as List;
    if(frames<1||frames>64*1024*1024~/8||notes.isEmpty||notes.length>12000)throw const FormatException('Instrument score bounds');
    final rows=notes.map((n)=>(n as List).cast<int>()).toList();
    for(final n in rows){if(n.length!=5||n[0]<0||n[1]<=n[0]||n[1]>=frames||n[2]<0||n[2]>15||n[3]<0||n[3]>127||n[4]<1||n[4]>127)throw const FormatException('Instrument note');}
    rows.sort((a,b)=>a[0].compareTo(b[0]));final ends=<int,int>{};
    for(final n in rows){final id=n[2]*128+n[3];if((ends[id]??-1)>n[0])throw const FormatException('同じCH・音程の重複音符は試聴できません');ends[id]=n[1];_events.add((n[0],n[2],n[3],n[4]));_events.add((n[1],n[2],n[3],0));}
    _events.sort((a,b){final t=a.$1.compareTo(b.$1);if(t!=0)return t;final off=(a.$4==0?0:1).compareTo(b.$4==0?0:1);if(off!=0)return off;final ch=a.$2.compareTo(b.$2);return ch!=0?ch:a.$3.compareTo(b.$3);});
    var lastBlock=-1,count=0;for(final e in _events){final block=e.$1~/256;if(block!=lastBlock){lastBlock=block;count=0;}if(++count>4608)throw const FormatException('Instrument event block limit');}
  }
  final int frames;
  final _events=<(int,int,int,int)>[];
  int _index=0,_next=0;
  List<DawMidiEvent> nextBlock(int start){
    if(start!=_next)throw StateError('Non-sequential instrument plan');_next+=256;
    final result=<DawMidiEvent>[];
    while(_index<_events.length&&_events[_index].$1<start+256){final e=_events[_index++];result.add(DawMidiEvent(e.$2,e.$3,e.$4,e.$1-start));}
    return result;
  }
}
