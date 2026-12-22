import 'core.dart';
import 'puppet_document.dart';
import 'puppet_pose606.dart';
import 'puppet_timeline642.dart';

/// Legacy animation editing: preserve all fields not explicitly edited.
/// Unsupported animations remain untouched, including session extensions.
class PuppetAnimEdit643 {
  static const modes=['Nearest','Stepped','Linear','Cubic','Bezier'];
  static Json _animation(Json root,String name)=>(root['animations'] as Map)[name] as Json;
  static Json read(PuppetDocument doc,String name){PuppetAnimation642.read(doc,name);return _animation(doc.root,name);}
  static PuppetDocument create(PuppetDocument doc,String name,int fps,int length){
    name=name.trim();final old=doc.root['animations'];
    if(name.isEmpty||name.length>128||old!=null&&old is! Map||old is Map&&old.containsKey(name)||fps<1||fps>120||length<1||length>1000000)throw const FormatException('Animation name / FPS / frames');
    final next=doc.editRoot((r){final a=Map<String,dynamic>.of((r['animations'] as Map?)?.cast<String,dynamic>()??{});a[name]={'timestep':1/fps,'length':length,'additive':false,'lanes':<Json>[]};r['animations']=a;});read(next,name);return next;
  }
  static List<Json> lanes(PuppetDocument doc,String name)=>(read(doc,name)['lanes'] as List).cast<Json>();
  static int laneIndex(PuppetDocument doc,String name,int uuid,int axis)=>lanes(doc,name).indexWhere((l)=>l['uuid']==uuid&&l['target']==axis);
  static List<Json> keys(PuppetDocument doc,String name,int uuid,int axis){final ls=lanes(doc,name),i=ls.indexWhere((l)=>l['uuid']==uuid&&l['target']==axis);return i<0?[]:(ls[i]['keyframes'] as List).cast<Json>();}
  static PuppetDocument setKey(PuppetDocument doc,String name,int uuid,int axis,int frame,double value,{double? tension,bool replace=false}){
    final a=read(doc,name),p=doc.parameters.where((p)=>p['uuid']==uuid).toList();
    if(p.length!=1||axis<0||axis>1||axis==1&&p.single['is_vec2']!=true||frame<0||frame>=a['length']||!value.isFinite||value.abs()>1e9||tension!=null&&(!tension.isFinite||tension<0||tension>1))throw const FormatException('Animation key');
    final range=PuppetAxis606.read(p.single,axis);if(value<range.min||value>range.max)throw const FormatException('Parameter range');
    return _edit(doc,name,(a){final ls=(a['lanes'] as List).cast<Json>();var i=ls.indexWhere((l)=>l['uuid']==uuid&&l['target']==axis);if(i<0){ls.add({'uuid':uuid,'target':axis,'merge_mode':'Forced','interpolation':'Linear','keyframes':<Json>[]});i=ls.length-1;}
      final ks=(ls[i]['keyframes'] as List).cast<Json>(),j=ks.indexWhere((k)=>k['frame']==frame);
      if(j>=0){if(!replace)throw const FormatException('既存キーを置換するには明示的な許可が必要');ks[j]['value']=value;if(tension!=null)ks[j]['tension']=tension;}else{ks.add({'frame':frame,'value':value,'tension':tension??.5});ks.sort((a,b)=>(a['frame'] as int).compareTo(b['frame'] as int));}
    });
  }
  /// Clipboard follows nijigenerate's selected-parameter/current-frame X/Y values.
  /// No partial paste: validate the complete result before returning a new draft.
  static List<({int axis,double value,double tension})> copyFrame644(PuppetDocument doc,String name,int uuid,int frame){
    final result=<({int axis,double value,double tension})>[];
    for(final axis in [0,1]){for(final k in keys(doc,name,uuid,axis)){if(k['frame']==frame){result.add((axis:axis,value:PuppetAnimation642.number(k['value']),tension:PuppetAnimation642.number(k['tension']??.5)));break;}}}
    if(result.isEmpty)throw const FormatException('No keyframe at current frame');return result;
  }
  static PuppetDocument pasteFrame644(PuppetDocument doc,String name,int uuid,int frame,List<({int axis,double value,double tension})> entries,{bool replace=false}){
    if(entries.isEmpty||entries.length>2||entries.map((e)=>e.axis).toSet().length!=entries.length)throw const FormatException('Clipboard');
    // setKey returns immutable drafts. No intermediate result escapes on failure.
    var next=doc;for(final e in entries){next=setKey(next,name,uuid,e.axis,frame,e.value,tension:e.tension,replace:replace);}return next;
  }
  static PuppetDocument move(PuppetDocument doc,String name,int uuid,int axis,int from,int to){
    if(from==to)return doc;return _edit(doc,name,(a){if(to<0||to>=a['length'])throw const FormatException('Frame range');final ks=_keys(a,uuid,axis);if(ks.any((k)=>k['frame']==to))throw const FormatException('移動先にキーがあります');final k=ks.firstWhere((k)=>k['frame']==from);k['frame']=to;ks.sort((a,b)=>(a['frame'] as int).compareTo(b['frame'] as int));});
  }
  static PuppetDocument remove(PuppetDocument doc,String name,int uuid,int axis,int frame)=>_edit(doc,name,(a){final ls=(a['lanes'] as List).cast<Json>(),ks=_keys(a,uuid,axis);if(!ks.any((k)=>k['frame']==frame))throw const FormatException('Key not found');ks.removeWhere((k)=>k['frame']==frame);if(ks.isEmpty)ls.removeWhere((l)=>l['uuid']==uuid&&l['target']==axis);});
  static PuppetDocument interpolation(PuppetDocument doc,String name,int uuid,int axis,String mode)=>_edit(doc,name,(a){if(!modes.contains(mode))throw const FormatException('Interpolation');(a['lanes'] as List).cast<Json>().firstWhere((l)=>l['uuid']==uuid&&l['target']==axis)['interpolation']=mode;});
  static List<Json> _keys(Json a,int uuid,int axis)=>((a['lanes'] as List).cast<Json>().firstWhere((l)=>l['uuid']==uuid&&l['target']==axis)['keyframes'] as List).cast<Json>();
  static PuppetDocument _edit(PuppetDocument doc,String name,void Function(Json) edit){read(doc,name);final next=doc.editRoot((r)=>edit(_animation(r,name)));read(next,name);return next;}
}
