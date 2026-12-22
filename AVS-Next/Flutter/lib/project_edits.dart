import 'core.dart';
import 'project_session.dart';
import 'project_transport.dart';

/// Project command gateway, shared by every dock. A successful edit is never
/// retried if the UI or audio-device notification subsequently fails.
class ProjectEdits {
  ProjectEdits(this.session,this.transport);
  final ProjectSession session;
  final ProjectTransport transport;
  Json execute(Json cmd,{void Function()? onCommitted,void Function(Object)? onRefreshError}){
    final expected=cmd['expected_revision'];
    if(expected!=null&&expected!=session.revision)throw StateError('編集対象が変更されました');
    final at=cmd['expected_tick'];if(at!=null&&at!=session.state['tick'])throw StateError('再生位置が変更されました');
    final selected=cmd['expected_selected'];if(selected!=null&&(session.selection.length!=1||session.selection.single!=selected))throw StateError('選択素材が変更されました');
    final liveMix=transport.canUpdateMix&&const ['set_mix','set_lane_balance'].contains(cmd['op']);
    if((transport.running||transport.monitoring)&&!liveMix&&!const ['seek','select','state','copy_selection','register_dock','replace_external_docks'].contains(cmd['op']))transport.stop();
    if(transport.monitoring&&cmd['op']=='seek')transport.stop();
    final result=session.dispatch(cmd);
    try{onCommitted?.call();if(liveMix)transport.updateMix(session.list('lanes'));}
    catch(e){if(onRefreshError==null)rethrow;onRefreshError(e);}
    return result;
  }
  Json selectionCommand(String id,bool multi){
    final ids=multi?[...session.selection]:<String>[];
    if(multi&&ids.contains(id)){ids.remove(id);}else{ids.add(id);}
    return {'op':'select','ids':ids};
  }
  static Json transformCommand(String id,int revision,Json transform,{bool worldSpace=false})=>
    {'op':'set_transform','id':id,'transform':Map<String,dynamic>.of(transform),'expected_revision':revision,if(worldSpace)'world_space':true};
}
