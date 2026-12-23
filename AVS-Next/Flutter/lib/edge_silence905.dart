import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'property_docks.dart';

class EdgeSilence905 {
 const EdgeSilence905({required this.id,required this.start,required this.duration,required this.head,required this.tail,
    required this.revision,required this.tick,required this.epoch,required this.name,required this.status});
 final String id,name,status;
 final int start,duration,head,tail,revision,tick;
 final Object? epoch;
 int get keepStart=>start+head;
 int get keepEnd=>start+duration-tail;
 bool get editable=>head>0||tail>0;
 static EdgeSilence905 fromPlan(Json plan,Json node,int revision,int tick,Object? epoch){
   final id=node['id'],start=node['start'],duration=node['duration'],head=plan['head'],tail=plan['tail'];
   if(id is! String||start is! int||duration is! int||head is! int||tail is! int||
      duration<=0||head<0||tail<0||head>=duration||tail>=duration-head){
     throw const FormatException('無音の解析結果が範囲外です');
   }
   return EdgeSilence905(id:id,start:start,duration:duration,head:head,tail:tail,
     revision:revision,tick:tick,epoch:epoch,name:node['name']?.toString()??id,status:plan['status']?.toString()??'');
 }
 Json commit()=>{'op':'apply_edge_silence905','id':id,'head':head,'tail':tail,
    'expected_revision':revision,'expected_tick':tick};
}

class EdgeSilenceCard905 extends StatefulWidget {
 const EdgeSilenceCard905({super.key});
 @override State<EdgeSilenceCard905> createState()=>_EdgeSilenceCard905State();
}
class _EdgeSilenceCard905State extends State<EdgeSilenceCard905> {
 EdgeSilence905? pending;
 String? result;
 void notice(Object e)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));
 String describe(Object e){
   final message=e.toString();
   if(message.contains('no eligible digital silence'))return '削れる長さの無音が前後にありません。変更していません。';
   if(message.contains('no nonzero audio found'))return '調べた範囲では音の境目を確定できなかったため、変更していません。';
   if(message.contains('edge silence requires'))return '通常速度・フェードなし・ループなしで、フォルダー外のロックされていない素材を選んでください。';
   if(message.contains('clip range is not covered by decoded audio'))return '選択範囲全体の音声を確認できなかったため、変更していません。';
   if(message.contains('edge silence supports'))return '対象はPCM付きの対応動画、WAV/RF64、Opus音声です。';
   if(message.contains('separated'))return '分離済みの音声がある素材は同期を保つため対象外です。';
   return message;
 }
 @override Widget build(BuildContext context){
   final s=DockServices.of(context),rows=selectedPlacements(s);
   final n=rows.length==1?rows.single:null;
   final a=n==null?null:placementAsset(s,n);
   final id=n?['id'];
   final available=n!=null&&id is String&&['video','audio'].contains(a?['kind'])&&
     s.planEdgeSilence905!=null&&s.writable&&!s.playing&&s.ai?.busy!=true&&s.transfers.editable(id);
   final plan=pending;
   final valid=available&&plan!=null&&id==plan.id&&s.snapshot['revision']==plan.revision&&s.snapshot['tick']==plan.tick&&
     s.raster?.controls.projectEpoch==plan.epoch;
   final rate=(s.project['tick_rate'] as int?)??1000;
   String secs(int ticks)=>(ticks/rate).toStringAsFixed(3)+' 秒';
   return ExpansionTile(key:const ValueKey('edge-silence-905'),title: Text(avsMessage822(context,'gui.cf23d38e7bd2eb3f')),
     subtitle: Text(avsMessage822(context,'gui.fa1fd23c90685830')),
     children:[
        Text(avsMessage822(context,'gui.e16639474b323724')),
       TextButton(onPressed:available?(){
         setState((){pending=null;result=null;});
         try{
           final revision=s.snapshot['revision'] as int,tick=s.snapshot['tick'] as int;
           final data=s.planEdgeSilence905!(id);
           final draft=EdgeSilence905.fromPlan(data,n,revision,tick,s.raster?.controls.projectEpoch);
           setState(()=>pending=draft);
         }catch(e){notice(describe(e));}
       }:null,child: Text(avsMessage822(context,'gui.e3169546da61662f'))),
       if(plan!=null)...[
         Text(avsMessage822(context,'gui.d762362fc42c4490')+plan.name),
         if(!valid) Text(avsMessage822(context,'gui.8ff7e87209879c7e')),
         if(!plan.editable)Text(plan.status=='all_zero'?avsMessage822(context,'gui.30403d67f9b5dab3'):avsMessage822(context,'gui.2106cc90874999f6')),
         if(plan.editable)...[
           Text(avsMessage822(context,'gui.572062af7cccfacf')+secs(plan.head)+avsMessage822(context,'gui.ed0ab3f456bb8bcf')+secs(plan.tail)),
           Text(avsMessage822(context,'gui.0d54ca7737e53639')+secs(plan.keepStart)+' 〜 '+secs(plan.keepEnd)),
           FilledButton(onPressed:valid?(){
             try{
               final now=DockServices.of(context),selected=selectedPlacements(now);
               if(selected.length!=1||selected.single['id']!=plan.id||now.snapshot['revision']!=plan.revision||
                 now.snapshot['tick']!=plan.tick||now.raster?.controls.projectEpoch!=plan.epoch||
                 !now.writable||now.playing||now.ai?.busy==true||!now.transfers.editable(plan.id))throw StateError('編集対象が変わりました');
               now.execute(plan.commit());
               setState((){pending=null;result='無音だけをトリムしました。Undo で元に戻せます。';});
             }catch(e){notice(describe(e));}
           }:null,child: Text(avsMessage822(context,'gui.f38b3a614041191b'))),
         ],
         TextButton(onPressed:()=>setState(()=>pending=null),child: Text(avsMessage822(context,'gui.f0ee40f10a0ca95e'))),
       ],
       if(result!=null)Text(result!),
     ]);
 }
}
