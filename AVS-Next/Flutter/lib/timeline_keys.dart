import 'core.dart';
import 'dart:math' as math;

/// Native source-clock keys projected onto the original clip and ancestor
/// intersection. Folder rows summarize descendant keys without copying data.
Map<String,List<int>> timelineTransformKeys(List<Json> nodes){
  final byId={for(final n in nodes)n['id'] as String:n};
  final result=<String,Set<int>>{};
  for(final n in nodes){
    final keys=n['transform_keys'];if(keys is! List||keys.isEmpty)continue;
    final start=n['start'] as int;final source=n['source_in'] as int;
    var left=math.max(0,start);var right=start+(n['duration'] as int);
    final chain=<String>[n['id'] as String];var parent=n['parent'] as String?;
    while(parent!=null&&chain.length<32){
      final f=byId[parent];if(f==null||chain.contains(parent))break;
      chain.add(parent);left=math.max(left,f['start'] as int);right=math.min(right,(f['start'] as int)+(f['duration'] as int));parent=f['parent'] as String?;
    }
    if(parent!=null||left>=right)continue;
    for(final key in keys){
      final at=start+(key['tick'] as int)-source;
      if(at<left||at>=right)continue;
      for(final id in chain){result.putIfAbsent(id,()=> <int>{}).add(at);}
    }
  }
  return {for(final e in result.entries)e.key:e.value.toList()..sort()};
}
List<int> selectedTransformKeyTicks(Map<String,List<int>> keys,Iterable<String> ids)=>
  (<int>{for(final id in ids)...?keys[id]}).toList()..sort();
int? adjacentTransformKey(List<int> keys,int tick,bool forward){
  if(forward){for(final k in keys){if(k>tick)return k;}}
  else{for(final k in keys.reversed){if(k<tick)return k;}}
  return null;
}
/// Keep the full tick list for navigation, collapse only visual markers.
List<int> visibleTransformKeyMarkers(List<int> ticks,int origin,int span,double width){
  if(span<=0||!width.isFinite||width<=0)return [];
  final cell=math.max(16.0,width/512);final seen=<int>{};
  return [for(final t in ticks)if(t>=origin&&t<origin+span&&seen.add(((t-origin)*width/span/cell).floor()))t];
}

const transformChannels=<(String,String,double,double)>[
 ('x','位置 X',-4,4),('y','位置 Y',-4,4),('scale_x','拡大 X',0.05,16),('scale_y','拡大 Y',0.05,16),('rotation','回転',-360,360),('opacity','不透明度',0,1),
];
Map<String,List<int>> timelineChannelKeys(List<Json> nodes,Json n){
 final visible=timelineTransformKeys(nodes)[n['id']]??const <int>[];
 final allowed=visible.toSet();final result=<String,List<int>>{for(final c in transformChannels)c.$1:<int>[]};
 final start=n['start'] as int;final source=n['source_in'] as int;
 for(final k in (n['transform_keys'] as List? ?? const [])){
  final at=start+(k['tick'] as int)-source;if(!allowed.contains(at))continue;
  final channels=k['channels'] as List?;
  for(final c in transformChannels){if(channels==null||channels.contains(c.$1))result[c.$1]!.add(at);}
 }
 return result;
}
