import 'core.dart';
import 'dock_transfer.dart';
import 'project_session.dart';

/// Built-in transfer command preparation. Rust remains authoritative for all
/// transaction/range/lock checks. No independent selection or asset copies.
class ProjectTransfer {
  ProjectTransfer(this._session);
  final ProjectSession _session;
  Json previewVideoAgent437(Json command)=>_session.previewVideoAgent437(command);
  Json reviewVideoAgent446(Json command)=>_session.reviewVideoAgent446(command);
  Json sceneViewFit(String folder,int revision,int tick)=>_session.sceneViewFit(folder,revision,tick);
  Json sceneGroupPreview(Json command,int tick)=>_session.sceneGroupPreview(command,tick);
  List<Json> get nodes=>_session.list('nodes');
  List<Json> get lanes=>_session.list('lanes');
  List<Json> get assets=>_session.list('assets');
  Json? node(String? id)=>_session.node(id);
  bool editable(String id){
    final seen=<String>{};Json? n=node(id);
    while(n!=null){final current=n;if(!seen.add(current['id'] as String)||current['locked']==true||lanes.any((l)=>l['id']==current['lane']&&l['locked']==true))return false;
      final parent=current['parent'] as String?;if(parent==null)return true;n=node(parent);}
    return false;
  }
  bool canReparent(HierarchyDrag drag,String? parent,{bool expand=false,bool relocate=false}){
    if(!_session.writable||!drag.validIn(_session.state)||!editable(drag.id))return false;
    final n=node(drag.id);if(n==null||(!relocate&&n['parent']==parent)||drag.id==parent)return false;
    final children=<String,List<Json>>{};for(final v in nodes){final p=v['parent'] as String?;if(p!=null)children.putIfAbsent(p,()=>[]).add(v);}
    final lockedLanes={for(final l in lanes)if(l['locked']==true)l['id']};final pending=<String>[drag.id];final subtree=<String>{};
    while(pending.isNotEmpty){final id=pending.removeLast();if(!subtree.add(id))return false;for(final child in children[id]??const <Json>[]){if(child['locked']==true||lockedLanes.contains(child['lane']))return false;pending.add(child['id'] as String);}}
    if(parent==null)return relocate||(n['start'] as int)>=0;
    final f=node(parent);if(f==null||f['asset']!=null||!editable(parent)||subtree.contains(parent))return false;
    if(relocate)return true;
    return (n['start'] as int)>=(f['start'] as int)&&(n['start'] as int)+(n['duration'] as int)<=(f['start'] as int)+(f['duration'] as int)||expand&&f['time_locked']!=true;
  }
  bool canCapture(HierarchyDrag drag)=>_session.writable&&drag.validIn(_session.state)&&node(drag.id)!=null&&node(drag.id)?['asset']==null&&editable(drag.id);
  bool inside(String id,String ancestor){final seen=<String>{};String? current=id;while(current!=null&&seen.add(current)){if(current==ancestor)return true;current=node(current)?['parent'] as String?;}return false;}
  bool canDrop(Object data,String laneId,String? scope){
    if(!_session.writable||!lanes.any((l)=>l['id']==laneId&&l['locked']!=true)||(scope!=null&&(!editable(scope)||node(scope)?['asset']!=null)))return false;
    if(data is FolderAssetDrag||data is PoolAssetDrag)return (data as DockTransferReference).validIn(_session.state);
    if(data is HierarchyDrag)return canReparent(data,scope,expand:true,relocate:true);
    return false;
  }
  Json? dropCommand(Object data,String laneId,String? scope,int at){
    if(!canDrop(data,laneId,scope))return null;
    if(data is FolderAssetDrag)return {'op':'place_folder_asset','id':data.id,'parent':scope,'lane':laneId,'tick':at,'expected_revision':data.revision,'overwrite':true};
    if(data is PoolAssetDrag){final length=assetDuration(data.id);if(at<0||at>=3600000000||length>3600000000-at)return null;return {'op':'place','asset':data.id,'parent':scope,'lane':laneId,'start':at,'duration':length,'expected_revision':data.revision,'overwrite':true};}
    if(data is HierarchyDrag)return {'op':'reparent','id':data.id,'parent':scope,'lane':laneId,'tick':at,'expand':true,'expected_revision':data.revision,'overwrite':true};
    return null;
  }
  int assetDuration(String id){
    final item=assets.firstWhere((a)=>a['id']==id),meta=item['legacy'];final rate=(_session.project['tick_rate'] as int?)??1000;
    final durationUs=meta is Map?(item['kind']=='model3d'?meta['bone_duration_us864']:meta['vfr_profile']==true?meta['duration_us']:null):null;
    final shapeTimes=meta is Map&&item['kind']=='model3d'?meta['shape_key_times853']:null;
    final shapeEnd=shapeTimes is List&&shapeTimes.isNotEmpty&&shapeTimes.last is int?shapeTimes.last as int:0;
    final duration=shapeEnd>(durationUs is int?durationUs:0)?shapeEnd:durationUs;
    if(duration is int&&duration>0)return ((duration*rate+999999)~/1000000).clamp(1,3600000000).toInt();
    final count=meta is Map&&meta['avi_profile']==true?meta['frame_count']:null;final fps=meta is Map?meta['fps']:null;
    final numerator=meta is Map?meta['fps_numerator']:null,den=meta is Map?meta['fps_denominator']:null;
    if(count is int&&numerator is int&&den is int&&numerator>0&&den>0){return ((count*rate*den+numerator-1)~/numerator).clamp(1,3600000000).toInt();}
    final seconds=meta is Map?(item['kind']=='midi'&&meta['midi_score'] is Map?meta['midi_score']['seconds']:item['kind']=='audio'?meta['audio_seconds']:null):null;
    return seconds is num&&seconds.isFinite&&seconds>0?(seconds*rate).ceil().clamp(1,3600000000).toInt():count is int&&fps is num&&fps.isFinite&&fps>0?(count*rate/fps).ceil().clamp(1,3600000000).toInt():rate*5;
  }
  Json? autoPlaceCommand(Object data,String? scope,int head){
    if(data is! DockTransferReference||!data.validIn(_session.state)||!_session.writable)return null;
    final folder=node(scope);if(scope!=null&&(folder==null||!editable(scope)||folder['asset']!=null))return null;
    var at=head;if(folder!=null){final lo=(folder['start'] as int).clamp(0,3600000000).toInt(),hi=(folder['start'] as int)+(folder['duration'] as int)-1;if(hi<lo)return null;at=head.clamp(lo,hi).toInt();}
    if(data is FolderAssetDrag)return {'op':'place_folder_asset','id':data.id,'parent':scope,'tick':at,'auto_lane':true,'expected_revision':data.revision};
    if(data is HierarchyDrag)return reparentCommand(data,scope,expand:true);
    if(data is! PoolAssetDrag)return null;
    final duration=assetDuration(data.id);if(at<0||at+duration>3600000000)return null;
    return {'op':'place_auto','asset':data.id,'parent':scope,'start':at,'duration':duration,'expected_revision':data.revision};
  }
  /// Tree drops preserve existing clip time/lane; new assets use the focused folder and current playhead.
  Json? hierarchyDropCommand(Object data,String parent,int at){
    final folder=node(parent);if(folder==null||folder['asset']!=null||!editable(parent))return null;
    if(data is HierarchyDrag)return reparentCommand(data,parent,expand:true);
    final start=folder['start'] as int;final end=start+(folder['duration'] as int);
    final low=start.clamp(0,3600000000).toInt();if(end<=low)return null;
    final command=dropCommand(data,folder['lane'] as String,parent,at.clamp(low,end-1).toInt());if(command!=null)command['overwrite']=false;return command;
  }
  Json? captureCommand(HierarchyDrag drag)=>canCapture(drag)?{'op':'capture_folder_asset','id':drag.id,'name':node(drag.id)!['name'],'expected_revision':drag.revision}:null;
  Json? reparentCommand(HierarchyDrag drag,String? parent,{bool expand=false})=>canReparent(drag,parent,expand:expand)?{'op':'reparent','id':drag.id,'parent':parent,if(expand)'expand':true,'expected_revision':drag.revision}:null;
}
