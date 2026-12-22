import 'core.dart';
import 'puppet_document.dart';
import 'puppet_anim_edit643.dart';

/// Stable selection uses the original parameter UUID, axis and frame, not row indexes.
typedef PuppetKey646 = (int uuid, int axis, int frame);

class PuppetAnimBatch646 {
  static Set<PuppetKey646> range(PuppetDocument doc,String name,int first,int last,{int? uuid,int? axis}) {
    final a=PuppetAnimEdit643.read(doc,name);
    if(first<0||last<first||last>=a['length'])throw const FormatException('Selection frame range');
    return {for(final lane in (a['lanes'] as List).cast<Json>())
      if((uuid==null||lane['uuid']==uuid)&&(axis==null||lane['target']==axis))
        for(final k in (lane['keyframes'] as List).cast<Json>())
          if(k['frame']>=first&&k['frame']<=last)(lane['uuid'] as int,lane['target'] as int,k['frame'] as int)};
  }
  static Set<PuppetKey646> shifted(Set<PuppetKey646> selection,int delta)=>
    {for(final k in selection)(k.$1,k.$2,k.$3+delta)};

  static PuppetDocument move(PuppetDocument doc,String name,Set<PuppetKey646> selection,int delta)=>
    _apply(doc,name,selection,delta:delta);
  static PuppetDocument remove(PuppetDocument doc,String name,Set<PuppetKey646> selection)=>
    _apply(doc,name,selection,delete:true);

  static PuppetDocument _apply(PuppetDocument doc,String name,Set<PuppetKey646> selection,{int delta=0,bool delete=false}) {
    final a=PuppetAnimEdit643.read(doc,name),length=a['length'] as int;
    if(selection.isEmpty)throw const FormatException('No selected keys');
    final existing=range(doc,name,0,length-1);
    if(!existing.containsAll(selection))throw const FormatException('Selection contains missing keys');
    if(!delete){
      for(final target in shifted(selection,delta)){
        if(target.$3<0||target.$3>=length)throw const FormatException('Group move exceeds animation range');
        if(existing.contains(target)&&!selection.contains(target))throw const FormatException('Group move collides with an unselected key');
      }
      if(delta==0)return doc;
    }
    final next=doc.editRoot((root){
      final animation=(root['animations'] as Map)[name] as Json;
      final lanes=(animation['lanes'] as List).cast<Json>();
      for(final lane in lanes){
        final uuid=lane['uuid'] as int,axis=lane['target'] as int;
        final keys=(lane['keyframes'] as List).cast<Json>();
        bool chosen(Json k)=>selection.contains((uuid,axis,k['frame'] as int));
        if(delete){keys.removeWhere(chosen);}
        else{
          // Test membership before changing this original key's frame; each key visits once.
          for(final key in keys){if(chosen(key))key['frame']=(key['frame'] as int)+delta;}
          keys.sort((a,b)=>(a['frame'] as int).compareTo(b['frame'] as int));
        }
      }
      // The INP1 reader rejects empty lanes; remove only lanes emptied by deletion.
      if(delete)lanes.removeWhere((l)=>(l['keyframes'] as List).isEmpty);
    });
    PuppetAnimEdit643.read(next,name);
    return next;
  }
}
