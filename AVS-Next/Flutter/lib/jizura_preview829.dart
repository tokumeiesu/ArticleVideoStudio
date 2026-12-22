import 'jizura_mv833.dart';
import 'jizura_manual831.dart';
import 'package:flutter/foundation.dart';
import 'core.dart';
import 'subtitles436.dart';

// View state only. Neither render jobs nor Core save this draft.
class JizuraDraft829 extends ChangeNotifier {
 final manual=JizuraManual831();
 final mv=JizuraMvState833();
 bool _closed=false, _enabled=true;
 Object? _project;
 int? _revision;
 String? _clip;
 List<Json> _cues=const [];
 Object? _planError;
 SubtitleStyle827 _style=SubtitleStyle827.white;
 SubtitleStyle827 get style=>_style;
 bool get enabled=>_enabled;
 void setEnabled(bool value){if(!_closed&&_enabled!=value){_enabled=value;notifyListeners();}}
 void setStyle(SubtitleStyle827 value){if(!_closed&&value!=_style){_style=value;notifyListeners();}}

 List<Json> cues(Object? project,int? revision,String clip,List<Json> Function(String) plan) {
  if(!identical(_project,project)||revision!=_revision||clip!=_clip){
   _project=project;_revision=revision;_clip=clip;_cues=const [];_planError=null;
   try{_cues=List.unmodifiable(plan(clip));}catch(e){_planError=e;}
  }
  if(_planError case final error?)throw error;
  return _cues;
 }
 @override void dispose(){_closed=true;manual.dispose();mv.dispose();_project=null;_cues=const [];super.dispose();}
}

int jizuraCue827(List<Json> cues,int tick){
 var lo=0,hi=cues.length;
 while(lo<hi){final mid=(lo+hi)~/2;
  if((cues[mid]['start'] as int)<=tick){lo=mid+1;}else{hi=mid;}
 }
 final at=lo-1;
 return at>=0&&tick<(cues[at]['start'] as int)+(cues[at]['duration'] as int)?at:-1;
}

String? jizuraDraftCaption829(
 JizuraDraft829 state,{
 required bool placed,required Object? project,required int? revision,required String clip,required int tick,
 required List<Json> Function(String) plan,required List<Json> nodes,
 required Iterable<Json> displayed,
}){
 if(!placed||!state.enabled)return null;
 final rendering=displayed.map((v)=>v['id']).toSet();
 for(final n in nodes){
  if(!rendering.contains(n['id']))continue;
  final l=n['legacy'];
  final link=l is Map?l['subtitle_link439']:null;
  if(link is Map&&link['source']==clip)return null;
 }
 try{
  final cues=state.cues(project,revision,clip,plan),active=jizuraCue827(cues,tick);
  return active<0?null:cues[active]['text'] as String;
 }catch(_){return null;}
}
