import 'dart:typed_data';
import 'dart:convert';
import 'core.dart';
import 'daw_live_plugin.dart';

class DawBusPreviewInsert {
  const DawBusPreviewInsert(this.id,this.graph,this.config);
  final int id;final String graph;final DawLiveInsert config;
  String get label=>dawBusStageLabel(id);
  DawBusPreviewInsert exportSnapshot()=>DawBusPreviewInsert(id,graph,config.exportSnapshot());
}
String dawBusGraphIdentity(Json project)=>jsonEncode(project['daw_bus']);
String dawBusStageLabel(int id)=>id<=32?'RETURN $id':'BUS ${id-32}';
List<int> dawBusStageIds(Json project){
  final bus=project['daw_bus'] as Map? ?? const {};
  return [for(var i=1;i<=((bus['returns'] as List?)?.length??0);i++)i,for(var i=1;i<=((bus['groups'] as List?)?.length??0);i++)32+i];
}
/// Same order as native Graph: returns first, deepest group first, stable ID tie.
List<int> dawBusProcessingOrder(Json project){
  final graph=project['daw_bus'] as Map? ?? const {},groups=(graph['groups'] as List?)??const [],returns=(graph['returns'] as List?)??const [];
  int depth(int id){var n=0;final seen=<int>{};while(id!=0){if(id<1||id>groups.length||!seen.add(id))throw StateError('Invalid BUS graph');n++;id=groups[id-1]['output'] as int;}return n;}
  final depths={for(var i=1;i<=groups.length;i++)i:depth(i)};
  final ids=depths.keys.toList()..sort((a,b){final cmp=depths[b]!.compareTo(depths[a]!);return cmp==0?a.compareTo(b):cmp;});
  return [for(var i=1;i<=returns.length;i++)i,for(final id in ids)32+id];
}
void validateDawBusChain(Json project,List<DawBusPreviewInsert> entries){
  final ids=dawBusStageIds(project),counts=<int,int>{},identity=dawBusGraphIdentity(project),configs=<DawLiveInsert>{};
  for(final fx in entries){if(!ids.contains(fx.id)||fx.graph!=identity||!configs.add(fx.config))throw StateError('BUS FXの接続先が変更されました。解除して再接続してください');counts[fx.id]=(counts[fx.id]??0)+1;}
  if(entries.length>16||counts.length>8||counts.values.any((n)=>n>4))throw StateError('BUS FXは最大8バス・各4個・合計16個まで');
}
Future<Uint8List> processDawBusBytes(Uint8List bytes,List<DawLiveEffectSession> chain) async {
  final size=bytes.length;
  if(size==0||size%8!=0)throw StateError('Invalid bus PCM size');
  final view=ByteData.sublistView(bytes);
  for(var i=0;i<size;i+=4){final v=view.getFloat32(i,Endian.little);if(!v.isFinite||v.abs()>1.00001)throw StateError('Bus plugin input exceeds normalized PCM range');}
  for(final fx in chain){if(fx.latencyFrames!=0)throw StateError('Bus FX latency unsupported');bytes=await fx.process(bytes);if(bytes.length!=size)throw StateError('Bus plugin frame count changed');}
  return bytes;
}

/// Low-level worker-side bridge for the explicit bus transaction. The caller
/// owns already-approved, open, fixed zero-latency sessions and the PCM reader.
/// The production isolate bridge uses the same bounded plugin PCM contract.
Future<Float32List> processDawBusBlock(PcmReader reader,int capacity,Map<int,List<DawLiveEffectSession>> chains) async {
  if(chains.length>8||chains.keys.any((id)=>id<1||id>64)||chains.values.any((c)=>c.isEmpty||c.length>4||c.any((fx)=>fx.latencyFrames!=0))||chains.values.fold<int>(0,(n,c)=>n+c.length)>16){throw StateError('Unsupported bus FX chain');}
  final frames=reader.beginBusBlock(capacity);
  if(frames==0)return Float32List(0);
  final pcm=Float32List(frames*2),seen=<int>{};
  try {
    while(true){
      final id=reader.prepareBusStage(pcm);if(id==0)break;
      if(!seen.add(id))throw StateError('Duplicate bus stage');
      final chain=chains[id];
      if(chain!=null){
        // Legacy plugin IPC is normalized PCM; reject rather than silently clip
        // overloaded bus input. Identity stages retain full float headroom.
        if(pcm.any((v)=>!v.isFinite||v.abs()>1.00001))throw StateError('Bus plugin input exceeds normalized PCM range');
        var bytes=Uint8List(pcm.length*4);var view=ByteData.sublistView(bytes);
        for(var i=0;i<pcm.length;i++){view.setFloat32(i*4,pcm[i],Endian.little);}
        for(final fx in chain){bytes=await fx.process(bytes);if(bytes.length!=pcm.length*4)throw StateError('Bus plugin frame count changed');}
        view=ByteData.sublistView(bytes);for(var i=0;i<pcm.length;i++){pcm[i]=view.getFloat32(i*4,Endian.little);}
      }
      reader.commitBusStage(id,pcm);
    }
    if(!seen.containsAll(chains.keys))throw StateError('Bus plugin target missing');
    reader.finishBusBlock(pcm);return pcm;
  }catch(_){reader.close();rethrow;}
}

/// Saved connections are inert. Require their authorized counterparts before
/// playback/export, without forcing parameter edits to be recorded first.
List<Json> savedDawBusFx(Json project)=>((project['daw_saved_fx'] as List?)??[]).cast<Json>().where((e)=>e['bus']!=null).toList();
void requireSavedDawBusFx(Json project,List<DawBusPreviewInsert> active){
  final saved=savedDawBusFx(project);if(saved.isEmpty)return;
  validateDawBusChain(project,active);
  final identity=dawBusGraphIdentity(project);
  if(saved.length!=active.length)throw StateError('保存済みBUS FXを承認復元するか、現在の設定を記録してください');
  for(var i=0;i<saved.length;i++){
    final e=saved[i],fx=active[i];
    if(e['bus']!=fx.id||e['bus_graph']!=identity||e['plugin']!=fx.config.plugin||e['name']!=fx.config.name)throw StateError('保存済みBUS FXの接続が異なります。復元または再記録してください');
  }
}
