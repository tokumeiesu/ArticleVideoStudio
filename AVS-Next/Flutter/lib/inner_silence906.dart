import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'property_docks.dart';

class InnerSpan906{
 const InnerSpan906(this.start,this.duration);
 final int start,duration;
 int get end=>start+duration;
}
class InnerSelection907{
 const InnerSelection907(this.removed,this.kept,this.removedTicks);
 final List<InnerSpan906> removed,kept;
 final int removedTicks;
}
class InnerBlocked908{
 const InnerBlocked908(this.span,this.reason);
 final InnerSpan906 span;
 final String reason;
}
class InnerSilence906{
 const InnerSilence906(this.id,this.name,this.start,this.duration,this.revision,this.tick,this.epoch,this.ranges,{this.blocked=const []});
 final String id,name;
 final int start,duration,revision,tick;
 final Object? epoch;
 final List<InnerSpan906> ranges;
 final List<InnerBlocked908> blocked;
 List<InnerSpan906> get proof908 =>
     [...ranges,...blocked.map((v)=>v.span)]..sort((a,b)=>a.start.compareTo(b.start));
 static InnerSilence906 fromPlan(Json plan,Json node,int revision,int tick,Object? epoch){
   final id=node['id'],start=node['start'],duration=node['duration'],raw=plan['ranges'];
   final rejected=plan.containsKey('blocked')?plan['blocked']:const [];
   if(id is! String||start is! int||duration is! int||duration<=0||raw is! List||
      rejected is! List||raw.length+rejected.length>8){
     throw const FormatException('途中無音の解析結果が不正です');
   }
   List<InnerSpan906> read(List entries){
     final out=<InnerSpan906>[];
     var previous=start;
     for(final entry in entries){
       if(entry is! Map)throw const FormatException('途中無音の範囲が不正です');
       final at=entry['start'],length=entry['duration'];
       if(at is! int||length is! int||at<=previous||length<=0||at>=start+duration||length>=start+duration-at){
         throw const FormatException('クリップ内部の範囲を指定してください');
       }
       out.add(InnerSpan906(at,length));previous=at+length;
     }
     return out;
   }
   final ranges=read(raw),blockedSpans=read(rejected),blocked=<InnerBlocked908>[];
   for(var i=0;i<rejected.length;i++){
     final reason=(rejected[i] as Map)['reason'];
     if(reason!='linked_caption_overlap')throw const FormatException('除外された無音候補の理由が不正です');
     blocked.add(InnerBlocked908(blockedSpans[i],reason as String));
   }
   final result=InnerSilence906(id,node['name']?.toString()??id,start,duration,revision,tick,epoch,
     List.unmodifiable(ranges),blocked:List.unmodifiable(blocked));
   var previous=start;
   for(final span in result.proof908){
     if(span.start<=previous)throw const FormatException('重複する無音候補が含まれています');
     previous=span.end;
   }
   return result;
 }
 Json commit(int index){
  final v=ranges[index];
  return {'op':'apply_inner_silence906','id':id,'start':v.start,'duration':v.duration,
   'expected_revision':revision,'expected_tick':tick};
 }
 InnerSelection907 select907(Set<int> selected){
  if(selected.any((index)=>index<0||index>=ranges.length)){
    throw const FormatException('無音候補の選択が不正です');
  }
  final removed=<InnerSpan906>[for(var i=0;i<ranges.length;i++)if(selected.contains(i))ranges[i]];
  final kept=<InnerSpan906>[];
  var previous=start,removedTicks=0;
  for(final span in removed){
    kept.add(InnerSpan906(previous,span.start-previous));
    previous=span.end;
    removedTicks+=span.duration;
  }
  kept.add(InnerSpan906(previous,start+duration-previous));
  return InnerSelection907(List.unmodifiable(removed),List.unmodifiable(kept),removedTicks);
 }
 Json commit907(Set<int> selected){
   final selection=select907(selected);
   if(selection.removed.isEmpty)throw const FormatException('詰める無音区間を選んでください');
   List<Json> encode(List<InnerSpan906> list)=>[for(final v in list){'start':v.start,'duration':v.duration}];
   return {'op':'apply_inner_silence907','id':id,
     'ranges':encode(selection.removed),'expected_ranges':encode(ranges),
     'expected_revision':revision,'expected_tick':tick};
 }
 Json commit908(Set<int> selected){
   final selection=select907(selected);
   if(selection.removed.isEmpty)throw const FormatException('詰める無音区間を選んでください');
   List<Json> encode(List<InnerSpan906> list)=>[for(final v in list){'start':v.start,'duration':v.duration}];
   return {'op':'apply_inner_silence908','id':id,
     'ranges':encode(selection.removed),'expected_ranges':encode(proof908),
     'expected_revision':revision,'expected_tick':tick};
 }


}

class InnerSilenceCard906 extends StatefulWidget{
 const InnerSilenceCard906({super.key});
 @override State<InnerSilenceCard906> createState()=>_InnerSilenceCard906State();
}
class _InnerSilenceCard906State extends State<InnerSilenceCard906>{
 InnerSilence906? pending;
 final selected=<int>{};
 String? result;
 String describe(Object e){
  final m=e.toString();
  if(m.contains('no eligible')||m.contains('no interior')||m.contains('nonzero audio'))return '安全に詰められる途中の無音はありません。変更していません。';
  if(m.contains('linked')&&(m.contains('collision')||m.contains('collid')||m.contains('overlap')))return '連動テロップとの重なりを避けるため適用しませんでした。';
  if(m.contains('linked')||m.contains('separated'))return '字幕の連動や分離音声を保護するため、この素材は対象外です。';
  if(m.contains('unsupported')||m.contains('requires'))return '対象は通常速度で、リンクや効果のない、対応形式の動画・音声です。';
  return m;
 }
 void notice(Object e)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(describe(e))));
 @override Widget build(BuildContext context){
   final s=DockServices.of(context),rows=selectedPlacements(s);
   final n=rows.length==1?rows.single:null,id=n?['id'];
   final asset=n==null?null:placementAsset(s,n);
   final allowed=n!=null&&id is String&&['video','audio'].contains(asset?['kind'])&&s.planInnerSilence906!=null&&
      s.writable&&!s.playing&&s.ai?.busy!=true&&s.transfers.editable(id);
   final draft=pending,selection=draft?.select907(selected);
   final candidates=<(InnerSpan906,int?)>[
     if(draft!=null)...[
       for(var i=0;i<draft.ranges.length;i++)(draft.ranges[i],i),
       for(final blocked in draft.blocked)(blocked.span,null),
     ],
   ]..sort((a,b)=>a.$1.start.compareTo(b.$1.start));
   final valid=allowed&&draft!=null&&id==draft.id&&s.snapshot['revision']==draft.revision&&s.snapshot['tick']==draft.tick&&
       s.raster?.controls.projectEpoch==draft.epoch;
   final rate=(s.project['tick_rate'] as int?)??1000;
   String secs(int ticks)=>(ticks/rate).toStringAsFixed(3)+' 秒';
   return ExpansionTile(key:const ValueKey('inner-silence-906'),title: Text(avsMessage822(context,'gui.051d25266af4491f')),
    subtitle: Text(avsMessage822(context,'gui.9f9435d7b5db5578')),children:[
      Text(avsMessage822(context,'gui.4b08c49696f1fe74')),
      Text(avsMessage822(context,'gui.44cb9c8a84e8bc10')),
     TextButton(onPressed:allowed?(){
       setState((){pending=null;selected.clear();result=null;});
       try{
         final plan=s.planInnerSilence906!(id);
         final draft=InnerSilence906.fromPlan(plan,n,s.snapshot['revision'] as int,s.snapshot['tick'] as int,s.raster?.controls.projectEpoch);
         setState((){pending=draft;if(draft.ranges.isNotEmpty)selected.add(0);});
       }catch(e){notice(e);}
     }:null,child: Text(avsMessage822(context,'gui.a0a9d49852f37f34'))),
     if(draft!=null)...[
       Text(avsMessage822(context,'gui.d762362fc42c4490')+draft.name),
       if(!valid) Text(avsMessage822(context,'gui.8ff7e87209879c7e')),
       if(draft.ranges.isEmpty)
         Text(draft.blocked.isEmpty?avsMessage822(context,'gui.efade695dd14eee0'):
           avsMessage822(context,'gui.aa0d5381433d0858')),
       if(draft.ranges.isNotEmpty)
         Wrap(spacing:8,children:[
           TextButton(key:const ValueKey('inner-silence-907-all'),
             onPressed:valid&&selected.length<draft.ranges.length?()=>setState((){
               selected.addAll(Iterable<int>.generate(draft.ranges.length));
             }):null,child: Text(avsMessage822(context,'gui.5cef8f47996cee10'))),
           TextButton(key:const ValueKey('inner-silence-907-none'),
             onPressed:valid&&selected.isNotEmpty?()=>setState(selected.clear):null,
             child: Text(avsMessage822(context,'gui.6901d78fecf6f306'))),
         ]),
       for(final (span,i) in candidates)
         if(i!=null)
           CheckboxListTile(key:ValueKey('inner-silence-906-choice-'+i.toString()),value:selected.contains(i),
             selected:selected.contains(i), controlAffinity:ListTileControlAffinity.leading,
             title:Text(secs(span.start)+' 〜 '+secs(span.end)),
             subtitle:Text(avsMessage822(context,'gui.0551d120bf150d99')+secs(span.duration)),
             onChanged:valid?(enabled){setState((){
               if(enabled==true){selected.add(i);}else{selected.remove(i);}
             });}:null)
         else
           CheckboxListTile(key:ValueKey('inner-silence-908-blocked-'+span.start.toString()),
             value:false,controlAffinity:ListTileControlAffinity.leading,
             title:Text(secs(span.start)+' 〜 '+secs(span.end)),
             subtitle: Text(avsMessage822(context,'gui.5913d51655749351')),onChanged:null),
       if(draft.ranges.isNotEmpty&&selection!=null)...[
         Text(avsMessage822(context,'gui.10ba1a69feb32da3')+secs(selection.removedTicks)+' ／ '+selection.removed.length.toString()+avsMessage822(context,'gui.429bacd3ac646e95'),
           key:const ValueKey('inner-silence-907-removed')),
         Text(avsMessage822(context,'gui.4e94779f866e6409')+secs(draft.duration)+' → '+secs(draft.duration-selection.removedTicks),
           key:const ValueKey('inner-silence-907-duration')),
          Text(avsMessage822(context,'gui.27b3d48de9cda99c')),
         for(var i=0;i<selection.kept.length;i++)
           Text(secs(selection.kept[i].start)+' 〜 '+secs(selection.kept[i].end),
             key:ValueKey('inner-silence-907-kept-'+i.toString())),
         FilledButton(onPressed:valid&&selected.isNotEmpty?(){
           try{
             final now=DockServices.of(context),current=selectedPlacements(now);
             if(current.length!=1||current.single['id']!=draft.id||!now.writable||now.playing||now.ai?.busy==true||
               now.snapshot['revision']!=draft.revision||now.snapshot['tick']!=draft.tick||now.raster?.controls.projectEpoch!=draft.epoch||
               !now.transfers.editable(draft.id))throw StateError('編集対象が変わりました');
             final count=selected.length;
             now.execute(draft.commit908(Set<int>.unmodifiable(selected)));
             setState((){pending=null;selected.clear();result='選んだ${count}区間だけ詰めました。Undo 1回で元に戻せます。';});
           }catch(e){notice(e);}
         }:null,child: Text(avsMessage822(context,'gui.5e1e6acba66c8352'))),
       ],
       TextButton(onPressed:()=>setState((){pending=null;selected.clear();}),child: Text(avsMessage822(context,'gui.450601b9217ebfa9'))),
     ],
     if(result!=null)Text(result!),
   ]);
 }
}
