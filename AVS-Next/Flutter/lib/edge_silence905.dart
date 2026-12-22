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
   return ExpansionTile(key:const ValueKey('edge-silence-905'),title:const Text('前後の無音トリム'),
     subtitle:const Text('各チャンネルの信号が0の前後だけ。中央の間・小さい音・元ファイルは変更しません。'),
     children:[
       const Text('0信号が250ms以上続く場合のみ、境目に60ms以上残します。通常速度の対応素材を対象に、各端を最大10秒調べます。'),
       TextButton(onPressed:available?(){
         setState((){pending=null;result=null;});
         try{
           final revision=s.snapshot['revision'] as int,tick=s.snapshot['tick'] as int;
           final data=s.planEdgeSilence905!(id);
           final draft=EdgeSilence905.fromPlan(data,n,revision,tick,s.raster?.controls.projectEpoch);
           setState(()=>pending=draft);
         }catch(e){notice(describe(e));}
       }:null,child:const Text('前後の無音を調べる')),
       if(plan!=null)...[
         Text('対象：'+plan.name),
         if(!valid)const Text('選択・再生位置・履歴が変わりました。調べ直してください。'),
         if(!plan.editable)Text(plan.status=='all_zero'?'全区間が無音のため変更しません。':'十分に長い前後の無音がないため変更しません。'),
         if(plan.editable)...[
           Text('先頭で削る：'+secs(plan.head)+' ／ 末尾で削る：'+secs(plan.tail)),
           Text('残る範囲：'+secs(plan.keepStart)+' 〜 '+secs(plan.keepEnd)),
           FilledButton(onPressed:valid?(){
             try{
               final now=DockServices.of(context),selected=selectedPlacements(now);
               if(selected.length!=1||selected.single['id']!=plan.id||now.snapshot['revision']!=plan.revision||
                 now.snapshot['tick']!=plan.tick||now.raster?.controls.projectEpoch!=plan.epoch||
                 !now.writable||now.playing||now.ai?.busy==true||!now.transfers.editable(plan.id))throw StateError('編集対象が変わりました');
               now.execute(plan.commit());
               setState((){pending=null;result='無音だけをトリムしました。Undo で元に戻せます。';});
             }catch(e){notice(describe(e));}
           }:null,child:const Text('無音トリムを適用')),
         ],
         TextButton(onPressed:()=>setState(()=>pending=null),child:const Text('無音トリム案を破棄')),
       ],
       if(result!=null)Text(result!),
     ]);
 }
}
