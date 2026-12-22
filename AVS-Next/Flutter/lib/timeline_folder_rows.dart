import 'core.dart';

/// View-only projection. A folder remains a normal clip in its parent lane;
/// expanded branches use independent overlay panels, not extra root rows.
class TimelineFolderRow {
  final Json lane;
  final String? scope;
  final int depth;
  const TimelineFolderRow(this.lane,this.scope,this.depth);
  Object get key => (scope,lane['id']);
}

/// Convert visible row offsets to actual Core lane deltas. Never reparent by
/// dragging across an expanded branch. Every selected root must have a visible,
/// unlocked destination in its own scope for the same atomic lane delta.
Map<int,int> timelineLaneTargets(List<TimelineFolderRow> rows,List<Json> lanes,Json anchor,List<Json> roots,{Map<Object,int> afterRowUnits=const {}}){
  final indices=<Object?,int>{for(var i=0;i<lanes.length;i++)lanes[i]['id']:i};
  final visible=<Object,TimelineFolderRow>{for(final r in rows)r.key:r};
  final from=indices[anchor['lane']];
  final sourceRow=rows.indexWhere((r)=>r.scope==anchor['parent']&&r.lane['id']==anchor['lane']);
  final offsets=<int>[];var offset=0;
  for(final row in rows){offsets.add(offset);offset+=1+(afterRowUnits[row.key]??0);}
  final targets=<int,int>{0:0};
  if(from==null||sourceRow<0||!roots.any((r)=>r['id']==anchor['id']))return targets;
  for(var i=0;i<rows.length;i++){
    final row=rows[i];final to=indices[row.lane['id']];
    if(row.scope!=anchor['parent']||to==null||row.lane['locked']==true)continue;
    final delta=to-from;
    if(delta==0)continue;
    if(roots.every((n){
      final index=indices[n['lane']];if(index==null)return false;
      final next=index+delta;if(next<0||next>=lanes.length)return false;
      final target=visible[(n['parent'],lanes[next]['id'])];
      return target!=null&&target.lane['locked']!=true;
    }))targets[offsets[i]-offsets[sourceRow]]=delta;
  }
  return targets;
}

/// Unplayed right tail of the original clip; retain its editable geometry.
int timelineClippedTail(List<Json> nodes,Json n){
  final start=n['start'] as int;final duration=n['duration'] as int;
  var end=start+duration;var parent=n['parent'] as String?;
  final byId={for(final item in nodes)item['id']:item};
  for(var depth=0;parent!=null&&depth<32;depth++){
    final p=byId[parent];if(p==null)return duration;
    final boundary=(p['start'] as int)+(p['duration'] as int);
    if(boundary<end)end=boundary;
    parent=p['parent'] as String?;
  }
  if(parent!=null)return duration;
  return (start+duration-end).clamp(0,duration).toInt();
}

/// Start of the intersection of the clip and all ancestor ranges.
int timelineEffectiveStart(List<Json> nodes,Json n){
  var start=n['start'] as int;var parent=n['parent'] as String?;
  final byId={for(final item in nodes)item['id']:item};
  for(var depth=0;parent!=null&&depth<32;depth++){
    final p=byId[parent];if(p==null)return 3600000000;
    final boundary=p['start'] as int;if(boundary>start)start=boundary;
    parent=p['parent'] as String?;
  }
  return parent==null?start:3600000000;
}
int timelineClippedHead(List<Json> nodes,Json n)=>
  (timelineEffectiveStart(nodes,n)-(n['start'] as int)).clamp(0,n['duration'] as int).toInt();

/// Same lexicographic back-to-front path as Rust preview::plan.
List<(int,int)> timelineStackPath(Json n,Map<Object?,Json> byId,Map<Object?,int> laneOrder,Map<Object?,int> nodeOrder){
  final path=<(int,int)>[];Json? current=n;
  final seen=<Object?>{};
  while(current!=null&&seen.add(current['id'])&&path.length<32){
    path.add((laneOrder[current['lane']]??999999,nodeOrder[current['id']]??0));
    current=byId[current['parent']];
  }
  return path.reversed.toList();
}
int compareTimelineStackPaths(List<(int,int)> a,List<(int,int)> b){
  for(var i=0;i<a.length&&i<b.length;i++){
    final lane=b[i].$1.compareTo(a[i].$1);if(lane!=0)return lane;
    final index=a[i].$2.compareTo(b[i].$2);if(index!=0)return index;
  }
  return a.length.compareTo(b.length);
}

/// Independent overlay projection: only root rows consume vertical layout.
/// All times are absolute project ticks; nested panels are horizontally clipped
/// to the intersection of their ancestors and the visible timeline.
class TimelineFolderOverlay {
  final Json folder;
  final List<TimelineFolderRow> rows;
  final int start,end;
  final double top;
  const TimelineFolderOverlay(this.folder,this.rows,this.start,this.end,this.top);
}
List<TimelineFolderRow> timelineScopeRows(List<Json> nodes,List<Json> lanes,String? scope,{bool occupiedOnly=false}){
  final occupied=nodes.where((n)=>n['parent']==scope).map((n)=>n['lane']).toSet();
  // Show existing occupied rows plus one spare unlocked row when possible.
  final spare=occupiedOnly?lanes.where((l)=>!occupied.contains(l['id'])&&l['locked']!=true).take(1).toList():const <Json>[];
  final shown=occupiedOnly?lanes.where((l)=>occupied.contains(l['id'])||(spare.isNotEmpty&&l['id']==spare.first['id'])).toList():lanes;
  final actual=shown.isEmpty&&lanes.isNotEmpty?[lanes.first]:shown;
  return [for(final lane in actual)TimelineFolderRow(lane,scope,occupiedOnly?1:0)];
}
List<TimelineFolderOverlay> timelineFolderOverlays(List<Json> nodes,List<Json> lanes,String? scope,Set<String> expanded,Map<Object,double> rootTops,int origin,int span,double rowHeight,{List<Json>? rowNodes}){
  final result=<TimelineFolderOverlay>[],seen=<String>{};
  final children=<String?,List<Json>>{};
  for(final n in nodes)children.putIfAbsent(n['parent'] as String?,()=>[]).add(n);
  void visit(String? parent,Map<Object,double> tops,int low,int high,int depth){
    if(depth>=32)return;
    for(final n in children[parent]??const <Json>[]){
      final id=n['id'] as String;
      final y=tops[n['lane']];
      if(n['asset']!=null||y==null||!expanded.contains(id)||!seen.add(id))continue;
      final a=(n['start'] as int).clamp(low,high).toInt();
      final b=((n['start'] as int)+(n['duration'] as int)).clamp(low,high).toInt();
      if(b<=a)continue;
      final rows=timelineScopeRows(rowNodes==null?nodes:[...rowNodes,...nodes],lanes,id,occupiedOnly:true);
      final top=y+rowHeight-5; // touches the parent clip's bottom, not the whole lane
      result.add(TimelineFolderOverlay(n,rows,a,b,top));
      visit(id,{for(var i=0;i<rows.length;i++)rows[i].lane['id']:top+i*rowHeight},a,b,depth+1);
    }
  }
  visit(scope,rootTops,origin,origin+span,0);
  return result;
}

/// Floor division matches Rust div_euclid for signed descendant offsets.
int timelineScaleTick(int at,int start,int oldDuration,int newDuration,{int? newStart}){
  final numerator=BigInt.from(at-start)*BigInt.from(newDuration);
  final denominator=BigInt.from(oldDuration);
  final quotient=numerator~/denominator;
  return (newStart??start)+(numerator.isNegative&&numerator.remainder(denominator)!=BigInt.zero?quotient-BigInt.one:quotient).toInt();
}
