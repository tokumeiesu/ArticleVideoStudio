import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'daw_tempo.dart';
import 'daw_chord_track.dart';

const double timelineHeaderWidth=132;

/// Time ruler and clip rows use exactly the same viewport origin and span.
int rulerTick(double x,double width,int origin,int span,int total){
  if(width<=0||span<=0)return origin.clamp(0,total).toInt();
  final last=math.min(total,origin+span);
  return (origin+(x.clamp(0.0,width)*span/width).round()).clamp(origin,last).toInt();
}
List<int> rulerMarks(int origin,int span,int rate,double width){
  if(span<=0||rate<=0||width<=0)return [];
  final desired=span/math.max(1.0,width/64);
  var step=1;while(step<desired){step*=2;}
  // At wide scales use whole-second marks, as in the original pinned ruler.
  if(step>=rate)step=((step+rate-1)~/rate)*rate;
  final first=((origin+step-1)~/step)*step;
  return [for(var at=first;at<=origin+span;at+=step)at];
}
String rulerLabel(int tick,int rate){
  final seconds=tick/rate;return seconds==seconds.roundToDouble()?'${seconds.round()}s':'${seconds.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'),'').replaceFirst(RegExp(r'\.$'),'')}s';
}
class TimelineRuler extends StatefulWidget{
  const TimelineRuler({super.key,required this.origin,required this.span,required this.total,required this.rate,required this.tick,required this.onSeek,this.showTempo=false,this.showChord=false,this.chords=const [],this.tempo});
  final bool showTempo,showChord;final List<ChordRegion> chords;final TempoMap? tempo;
  final int origin,span,total,rate,tick;final ValueChanged<int> onSeek;
  @override State<TimelineRuler> createState()=>_TimelineRulerState();
}
class _TimelineRulerState extends State<TimelineRuler>{
  int? dragOrigin,dragSpan;
  @override Widget build(BuildContext context){
    final origin=widget.origin,span=widget.span,total=widget.total,rate=widget.rate,tick=widget.tick;
    final colors=Theme.of(context).colorScheme;
    final tempoHeight=widget.showTempo?48.0:28.0;final conductor=widget.showTempo?24.0:0.0;
    return SizedBox(height:tempoHeight+conductor+(widget.showChord?24:0),child:ColoredBox(color:colors.surfaceContainerHigh,child:Row(children:[
      SizedBox(width:timelineHeaderWidth,child:Padding(padding:const EdgeInsets.only(left:8),child:Text('TRACK / TIME${widget.showTempo?avsMessage822(context,'gui.b88a2f6611fcf81f'):''}${widget.showChord?avsMessage822(context,'gui.2009e7857bad5387'):''}',style:const TextStyle(fontSize:10)))),
      Expanded(child:LayoutBuilder(builder:(context,c){
        final width=c.maxWidth;if(width<=0||span<=0)return const SizedBox.shrink();
        void seek(double x)=>widget.onSeek(rulerTick(x,width,origin,span,total));
        void drag(double x){final o=dragOrigin??origin,sp=dragSpan??span;widget.onSeek((o+(x*sp/width).round()).clamp(0,total).toInt());}
        final head=((tick-origin)*width/span).clamp(0.0,math.max(0.0,width-2)).toDouble();
        return GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(d)=>seek(d.localPosition.dx),onHorizontalDragStart:(d){dragOrigin=origin;dragSpan=span;drag(d.localPosition.dx);},onHorizontalDragUpdate:(d)=>drag(d.localPosition.dx),onHorizontalDragEnd:(_){dragOrigin=null;dragSpan=null;},onHorizontalDragCancel:(){dragOrigin=null;dragSpan=null;},child:Stack(clipBehavior:Clip.hardEdge,children:[
          for(final t in rulerMarks(origin,span,rate,width))Positioned(left:(t-origin)*width/span,top:0,bottom:0,child:IgnorePointer(child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Container(width:1,height:15,color:colors.outline),const SizedBox(width:3),Text(rulerLabel(t,rate),style:const TextStyle(fontSize:10))]))),
          if(widget.showTempo&&widget.tempo!=null)for(final m in widget.tempo!.grid(origin/rate,(origin+span)/rate,width*rate/span))Positioned(left:(m.seconds*rate-origin)*width/span,top:27,height:21,child:IgnorePointer(child:Row(children:[Container(width:1,height:m.bar?17:9,color:colors.primary),const SizedBox(width:2),Text(m.label,style:TextStyle(fontSize:10,color:colors.primary))]))),
          if(widget.showTempo&&widget.tempo!=null)for(var i=0;i<widget.tempo!.points.length;i++)...[
            if(widget.tempo!.seconds(widget.tempo!.points[i].tick.toDouble())*rate<origin+span&&(i+1==widget.tempo!.points.length||widget.tempo!.seconds(widget.tempo!.points[i+1].tick.toDouble())*rate>origin))Positioned(left:math.max(0.0,(widget.tempo!.seconds(widget.tempo!.points[i].tick.toDouble())*rate-origin)*width/span),right:math.max(0.0,i+1==widget.tempo!.points.length?0.0:(origin+span-widget.tempo!.seconds(widget.tempo!.points[i+1].tick.toDouble())*rate)*width/span),top:48,height:24,child:IgnorePointer(child:Container(padding:const EdgeInsets.symmetric(horizontal:3),color:colors.primaryContainer,child:Text('${widget.tempo!.points[i].bpm.toStringAsFixed(1)} BPM • ${widget.tempo!.points[i].n}/${widget.tempo!.points[i].d}',overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11)))))],
          if(widget.showChord)for(final chord in widget.chords)if(chord.start*rate<origin+span&&chord.end*rate>origin)Positioned(left:math.max(0.0,(chord.start*rate-origin)*width/span),right:math.max(0.0,(origin+span-chord.end*rate)*width/span),top:tempoHeight+conductor,height:24,child:IgnorePointer(child:Container(color:colors.tertiaryContainer,padding:const EdgeInsets.symmetric(horizontal:3),child:Text(chord.label,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11))))),
          if(tick>=origin&&tick<=origin+span)Positioned(left:head,top:0,bottom:0,child:const IgnorePointer(child:ColoredBox(color:Color(0xffffc83d),child:SizedBox(width:2)))),
          if(tick>=origin&&tick<=origin+span)Positioned(left:(head-4).clamp(0.0,math.max(0.0,width-10)).toDouble(),top:0,child:const IgnorePointer(child:Icon(Icons.arrow_drop_down,size:14,color:Color(0xffffc83d)))),
        ]));
      })),
    ])));
  }
}

/// Legacy deletion is non-destructive to the pool and refuses folder roots.
/// The current Core also refuses nested placements because lane IDs are shared.
bool canRemoveTimelineLane(Json lane,List<Json> lanes,List<Json> nodes)=>lanes.length>1&&lane['locked']!=true&&!nodes.any((n)=>n['lane']==lane['id']&&(n['asset']==null||n['parent']!=null||n['locked']==true));
class TimelineLaneHeader extends StatelessWidget{
  const TimelineLaneHeader({super.key,required this.lane,this.compact=false});final Json lane;final bool compact;
  @override Widget build(BuildContext context){
    final s=DockServices.of(context);final id=lane['id'] as String;final lanes=s.items('lanes');final nodes=s.items('nodes');final revision=s.snapshot['revision'];final writable=s.writable;final locked=lane['locked']==true;
    void send(String op,Json data)=>s.command({'op':op,'id':id,...data,'expected_revision':revision});
    Widget action(String tooltip,IconData icon,VoidCallback? run,{bool active=false})=>SizedBox(width:26,height:24,child:IconButton(tooltip:avsText822(context,tooltip),padding:EdgeInsets.zero,visualDensity:VisualDensity.compact,constraints:const BoxConstraints.tightFor(width:26,height:24),iconSize:15,color:active?Theme.of(context).colorScheme.primary:null,onPressed:run,icon:Icon(icon)));
    Future<void> remove()async{
      final count=nodes.where((n)=>n['lane']==id).length;
      if(count>0){final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.de042714fdd53df5')),content:Text(avsFormat822(context,'format.bdbad3dc4b7a6826',{'v1': (count).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.439129420fa05c28')))]));if(yes!=true||!context.mounted)return;}
      // Old revision is intentional; Core rejects changed state after dialog.
      send('remove_lane_contents',{});
    }
    if(compact)return Row(children:[Expanded(child:Text(lane['name'] as String,style:const TextStyle(fontSize:10),overflow:TextOverflow.ellipsis)),action('ミュート',lane['muted']==true?Icons.volume_off:Icons.volume_up,writable?()=>send('set_mix',{'gain':lane['gain'],'muted':lane['muted']!=true}):null,active:lane['muted']==true),action('ロック',locked?Icons.lock:Icons.lock_open,writable?()=>send('set_lane_lock',{'locked':!locked}):null,active:locked)]);
    return Column(mainAxisAlignment:MainAxisAlignment.center,children:[
      SizedBox(height:24,child:Row(children:[Expanded(child:Padding(padding:const EdgeInsets.only(left:4),child:Text(lane['name'] as String,style:const TextStyle(fontSize:11),overflow:TextOverflow.ellipsis))),
        action('このレイヤーの上（前面）に追加',Icons.arrow_upward,writable?()=>s.command({'op':'insert_lane','anchor':id,'above':true,'expected_revision':revision}):null),
        action('このレイヤーの下（背面）に追加',Icons.arrow_downward,writable?()=>s.command({'op':'insert_lane','anchor':id,'above':false,'expected_revision':revision}):null),
        SizedBox(width:24,height:24,child:PopupMenuButton<int>(tooltip:avsMessage822(context,'gui.746f43dce19b8f90'),padding:EdgeInsets.zero,iconSize:15,enabled:writable&&!locked,icon:const Icon(Icons.more_vert),onSelected:(v)=>send('reorder_lane',{'delta':v}),itemBuilder:(_)=>[PopupMenuItem(value:-1,enabled:lanes.first['id']!=id,child: Text(avsMessage822(context,'gui.c792c8e5b2efdb1b'))),PopupMenuItem(value:1,enabled:lanes.last['id']!=id,child: Text(avsMessage822(context,'gui.ca4fe41e708e2110')))])),
      ])),
      Row(children:[
        action('ミュート',lane['muted']==true?Icons.volume_off:Icons.volume_up,writable?()=>send('set_mix',{'gain':lane['gain'],'muted':lane['muted']!=true}):null,active:lane['muted']==true),
        action('ソロ',Icons.headphones,writable?()=>send('set_lane_balance',{'pan':lane['pan']??0,'solo':lane['solo']!=true}):null,active:lane['solo']==true),
        action('レイヤーをロック／解除',locked?Icons.lock:Icons.lock_open,writable?()=>send('set_lane_lock',{'locked':!locked}):null,active:locked),
        action('ループ ON／OFF',Icons.repeat,writable&&!locked?()=>send('set_lane_loop',{'enabled':lane['loop_enabled']!=true}):null,active:lane['loop_enabled']==true),
        action('レイヤー削除（フォルダー等は先に移動）',Icons.close,writable&&canRemoveTimelineLane(lane,lanes,nodes)?remove:null),
      ]),
    ]);
  }
}
