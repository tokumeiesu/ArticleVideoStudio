import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';
import 'package:crypto/crypto.dart' show sha256;
import 'core.dart';
import 'daw_live_plugin.dart';

int dawTimelineFrame(int tick,int rate)=>(tick*48000+rate-1)~/rate;

/// Session approval is separate from inert saved project metadata.
/// A fresh note cursor is made per start.
class DawTimelineInstrument {
  DawTimelineInstrument(Json project,this.placement,this.config,Map plan,this.sourceHash)
    :_plan=jsonEncode(plan) {
    final (node,asset)=target(project,placement);
    lane=node['lane'] as String;
    _identity=jsonEncode([node,asset,project['tick_rate']]);
    final checked=DawInstrumentPlan.fromJson(plan);
    final rate=project['tick_rate'] as int? ?? 1000;
    final frames=dawTimelineFrame((node['start'] as int)+(node['duration'] as int),rate)-dawTimelineFrame(node['start'] as int,rate);
    if(frames<=0||checked.frames-24000>frames)throw StateError('MIDI全音符が配置長に収まる必要があります');
  }
  final String placement,sourceHash;
  final DawLiveInsert config;
  final String _plan;
  late final String lane,_identity;
  static (Json,Json) target(Json project,String placement){
    final nodes=(project['nodes'] as List).cast<Json>(),assets=(project['assets'] as List).cast<Json>();
    final n=nodes.firstWhere((v)=>v['id']==placement,orElse:()=>throw StateError('ライブ楽器の配置がありません'));
    final a=assets.firstWhere((v)=>v['id']==n['asset']&&v['kind']=='midi',orElse:()=>throw StateError('MIDI素材がありません'));
    final l=(project['lanes'] as List).cast<Json>().firstWhere((v)=>v['id']==n['lane']);
    final meta=a['legacy'] as Map?,nm=n['legacy'] as Map?,lm=l['legacy'] as Map?;
    if(n['parent']!=null||n['source_in']!=0||n['locked']==true||l['locked']==true||l['loop_enabled']==true||nm?['daw_chord_follow_v1']==true||meta?['midi_plugin_render_v1']!=null||meta?['midi_voice_provider']!=null||['コード','歌声','ドラム'].contains(meta?['Usage'])||meta?['midi_daw_settings']?['chord_track']==true)throw StateError('未トリム・非ループの通常楽器MIDIを選択してください');
    if(nodes.any((v)=>v['parent']==placement))throw StateError('子配置のあるMIDIはライブ楽器にできません');
    final fx=lm?['daw_lane_fx_v1'];
    if(fx is Map&&fx['bypass']!=true&&((fx['eq'] as List?)?.any((v)=>v!=0)==true||(fx['compressor'] as num? ?? 0)!=0||(fx['reverb'] as num? ?? 0)!=0))throw StateError('ライブ楽器のレーン内蔵FXをバイパスしてください');
    if(meta?['midi_score'] is! Map)throw StateError('MIDI譜面情報がありません');
    return (n,a);
  }
  (int,int) window(Json project,int start,bool repeat){
    final (n,a)=target(project,placement);
    if(jsonEncode([n,a,project['tick_rate']])!=_identity)throw StateError('ライブ楽器の譜面・配置が変更されました。再接続してください');
    final at=n['start'] as int,end=at+(n['duration'] as int),rate=project['tick_rate'] as int? ?? 1000;
    if(repeat)throw StateError('ライブ楽器のリピートは未対応です');
    final origin=dawTimelineFrame(start,rate);
    return (dawTimelineFrame(at,rate)-origin,dawTimelineFrame(end,rate)-origin);
  }
  Future<void> verifySource(Json project)async{
    final (_,asset)=target(project,placement);final f=File(asset['path'] as String);
    final size=await f.length();if(size<=0||size>16*1024*1024)throw StateError('MIDIファイルサイズ');
    if(sha256.convert(await f.readAsBytes()).toString()!=sourceHash)throw StateError('MIDIファイルが変更されました。ライブ楽器を再接続してください');
  }
  DawTimelineInstrument exportSnapshot(Json project){
    window(project,0,false);
    return DawTimelineInstrument(project,placement,config.exportSnapshot(),jsonDecode(_plan) as Map,sourceHash);
  }
  Json savedEntry(Json project){
    window(project,0,false);final (_,asset)=target(project,placement);
    final state=config.savedState;
    return {'placement':placement,'plugin':config.plugin,'name':config.name,'source_hash':sourceHash,'score_hash':dawInstrumentScoreHash(asset),if(state!=null)'state':base64Encode(state)};
  }
  DawTimelineInstrument withState(Json project,Uint8List state){
    window(project,0,false);
    return DawTimelineInstrument(project,placement,DawLiveInsert(python:config.python,plugin:config.plugin,name:config.name,parameters:[],savedState:state),jsonDecode(_plan) as Map,sourceHash);
  }
  DawInstrumentPlan freshPlan()=>DawInstrumentPlan.fromJson(jsonDecode(_plan) as Map);
  /// Remove only this root placement from a disposable audio snapshot. Core
  /// never decodes the replaced built-in instrument, and the project is untouched.
  Json audioSnapshot(Json project)=>{...project,'nodes':[for(final n in (project['nodes'] as List).cast<Json>())if(n['id']!=placement)n]};
}

/// Pull arbitrary mixer blocks while the legacy instrument protocol stays at
/// exactly 256 frames. Clip boundaries can fall anywhere inside a mixer block.
class DawTimelineInstrumentStream {
  DawTimelineInstrumentStream(this.begin,this.end,this.plan,this.render,{int latencyFrames=0}):_discard=latencyFrames+(begin<0?-begin:0),_local=begin<0?-begin:0{
    if(end<=begin||latencyFrames<0||latencyFrames>48000)throw RangeError('Instrument PDC range');
  }
  final int begin,end;
  final DawInstrumentPlan plan;
  final Future<Uint8List> Function(List<DawMidiEvent>) render;
  int _cursor=0,_offset=256,_rendered=0;
  int _local;
  int _discard;
  Uint8List _block=Uint8List(0);
  Future<Uint8List> pull(int frames)async{
    if(frames<=0||frames>1024)throw StateError('Instrument mixer block range');
    final output=Uint8List(frames*8),lo=_cursor>begin?_cursor:begin,hi=_cursor+frames<end?_cursor+frames:end;
    if(hi>lo){
      if(lo-begin!=_local)throw StateError('Instrument clip continuity');
      var at=lo;
      while(at<hi){
        if(_offset==256){
          // Foundation StudioTimelineInstrument397 / StudioDawRouting375:
          // align instrument PCM before lane inserts. In the pull mixer, trim
          // reported latency instead of delaying all unrelated dry voices.
          _block=await render(plan.nextBlock(_rendered));
          if(_block.length!=2048)throw StateError('Instrument PCM block size');
          _rendered+=256;_offset=0;
        }
        if(_discard>0){final skip=_discard.clamp(0,256-_offset).toInt();_discard-=skip;_offset+=skip;continue;}
        final n=(hi-at).clamp(0,256-_offset).toInt();
        output.setRange((at-_cursor)*8,(at-_cursor+n)*8,_block,_offset*8);
        _offset+=n;_local+=n;at+=n;
      }
    }
    _cursor+=frames;return output;
  }
}

/// Multiple independent placements may share an ordinary lane. Preserve every
/// other placement; the mixer receives exactly one summed block per lane.
void validateDawTimelineInstruments(List<DawTimelineInstrument> instruments,Iterable<String> fxLanes){
  if(instruments.length>8||instruments.map((i)=>i.placement).toSet().length!=instruments.length||{...fxLanes,...instruments.map((i)=>i.lane)}.length>8)throw StateError('ライブ楽器は最大8配置・外部処理は合計8レーンまで');
}
Json dawInstrumentAudioSnapshot(Json project,List<DawTimelineInstrument> instruments){
  if(instruments.isEmpty)return project;
  final ids=instruments.map((i)=>i.placement).toSet();
  return {...project,'daw_saved_instruments':<Json>[],'nodes':[for(final n in (project['nodes'] as List).cast<Json>())if(!ids.contains(n['id']))n]};
}
/// Sum in double precision before the external mixer boundary. The existing
/// bounded external PCM contract requires [-1,1]; saturate once, not per voice.
Future<Uint8List> mixDawInstrumentLane(Uint8List dry,List<DawTimelineInstrumentStream> streams)async{
  if(dry.isEmpty||dry.length%8!=0||dry.length>8192)throw StateError('Instrument lane PCM size');
  final view=ByteData.sublistView(dry),sum=Float64List(dry.length~/4);
  for(var i=0;i<sum.length;i++){final v=view.getFloat32(i*4,Endian.little);if(!v.isFinite)throw StateError('Invalid dry lane PCM');sum[i]=v;}
  for(final stream in streams){final wet=await stream.pull(dry.length~/8),data=ByteData.sublistView(wet);for(var i=0;i<sum.length;i++){final v=data.getFloat32(i*4,Endian.little);if(!v.isFinite||v.abs()>1.00001)throw StateError('Invalid instrument PCM');sum[i]+=v;}}
  final output=Uint8List(dry.length),out=ByteData.sublistView(output);
  for(var i=0;i<sum.length;i++){out.setFloat32(i*4,sum[i].clamp(-1.0,1.0).toDouble(),Endian.little);}return output;
}

String dawInstrumentScoreHash(Json asset)=>sha256.convert(utf8.encode(jsonEncode(asset['legacy']['midi_score']))).toString();
List<Json> savedDawInstruments(Json project)=>((project['daw_saved_instruments'] as List?)??[]).cast<Json>();
/// Never silently replace a saved instrument with the built-in synth.
void requireSavedDawInstruments(Json project,List<DawTimelineInstrument> active){
  for(final entry in savedDawInstruments(project)){
    final matches=active.where((i)=>i.placement==entry['placement']);
    if(matches.length!=1)throw StateError('保存済みライブ楽器を承認して復元するか、保存設定を削除してください');
    final actual=matches.single.savedEntry(project);
    if(entry.length!=actual.length||actual.entries.any((e)=>entry[e.key]!=e.value))throw StateError('保存済みライブ楽器の設定が現在の接続と異なります。復元または再記録してください');
  }
}

/// Inert legacy bindings omit state; stateful bindings must round-trip exactly.
Uint8List? decodeDawInstrumentState(Json entry){
  final raw=entry['state'];if(raw==null)return null;
  if(raw is! String||raw.isEmpty||raw.length>1398104)throw const FormatException('Instrument state size');
  final state=base64Decode(raw);
  if(state.isEmpty||state.length>dawStateLimit||base64Encode(state)!=raw)throw const FormatException('Instrument state encoding');
  return state;
}
