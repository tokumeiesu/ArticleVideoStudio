import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'core.dart';

const keyEaseLabels={'linear':'線形','step':'ステップ','ease-in':'イーズイン','ease-out':'イーズアウト','ease-in-out':'イーズインアウト'};
String channelEaseAt(Json node,String channel,int tick){
 final source=tick-(node['start'] as int)+(node['source_in'] as int);
 for(final k in (node['transform_keys'] as List? ?? const [])){
  if(k['tick']!=source)continue;
  for(final e in (k['ease_out'] as List? ?? const [])){if(e['channel']==channel&&keyEaseLabels.containsKey(e['mode']))return e['mode'] as String;}
 }
 return 'linear';
}
double keyProgress(String mode,double t){t=t.clamp(0.0,1.0).toDouble();return switch(mode){'step'=>t>=1?1.0:0.0,'ease-in'=>t*t,'ease-out'=>1.0-(1.0-t)*(1.0-t),'ease-in-out'=>t*t*(3-2*t),_=>t};}
/// Same normalized segment-progress graph as Fix75 (not a second time axis).
class KeyCurvePainter extends CustomPainter{
 const KeyCurvePainter(this.ticks,this.modes,this.origin,this.span,this.color);
 final List<int> ticks;final Map<int,String> modes;final int origin,span;final Color color;
 @override void paint(Canvas canvas,Size size){
  if(span<=0)return;canvas.save();canvas.clipRect(Offset.zero&size);
  final paint=Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=1.2;
  double x(int at)=>(at-origin)*size.width/span;
  final h=size.height-12;if(h<=0){canvas.restore();return;}
  for(var i=0;i+1<ticks.length;i++){
   final a=ticks[i],b=ticks[i+1],mode=modes[a]??'linear';if(b<=origin||a>=origin+span||x(b)-x(a)<12)continue;
   final path=Path()..moveTo(x(a),h+5);
   for(var j=1;j<=16;j++){final t=j/16.0;final xx=x(a)+(x(b)-x(a))*t;if(j==16&&mode=='step')path.lineTo(xx,h+5);path.lineTo(xx,5+h*(1-keyProgress(mode,t)));}
   canvas.drawPath(path,paint);
  }canvas.restore();
 }
 @override bool shouldRepaint(covariant KeyCurvePainter old)=>true;
}
/// Drag commits once on release. Context menu also works with touch long press.
class TimelineChannelMarker extends StatefulWidget{
 const TimelineChannelMarker({super.key,required this.at,required this.rate,required this.width,required this.span,required this.mode,required this.editable,required this.hasNext,required this.onSeek,required this.onMove,required this.onEase});
 final int at,rate,span;final double width;final String mode;final bool editable,hasNext;
 final VoidCallback onSeek;final void Function(int,bool) onMove;final ValueChanged<String> onEase;
 @override State<TimelineChannelMarker> createState()=>_TimelineChannelMarkerState();
}
class _TimelineChannelMarkerState extends State<TimelineChannelMarker>{
 double delta=0;void Function(int,bool)? commit;double dragWidth=1;int dragSpan=1,dragAt=0;
 Future<void> menu()async{
  final box=context.findRenderObject() as RenderBox?;if(box==null)return;
  final overlay=Overlay.of(context).context.findRenderObject() as RenderBox;final pos=box.localToGlobal(Offset.zero,ancestor:overlay);
  final move=widget.onMove,ease=widget.onEase,at=widget.at,rate=widget.rate;
  final picked=await showMenu<String>(context:context,position:RelativeRect.fromSize(pos&box.size,overlay.size),items:[
   for(final e in keyEaseLabels.entries)CheckedPopupMenuItem(value:e.key,checked:widget.mode==e.key,enabled:widget.editable&&widget.hasNext,child:Text(avsText822(context,e.value))),
   const PopupMenuDivider(),PopupMenuItem(value:'move',enabled:widget.editable,child: Text(avsMessage822(context,'gui.cd69850e76df2bf6'))),PopupMenuItem(value:'copy',enabled:widget.editable,child: Text(avsMessage822(context,'gui.b4693198fc534667')))]);
  if(!mounted||picked==null)return;
  if(keyEaseLabels.containsKey(picked)){ease(picked);return;}
  final text=TextEditingController(text:(at/rate).toStringAsFixed(3));
  final result=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(title:Text(picked=='copy'?avsMessage822(context,'gui.5c16668814b53971'):avsMessage822(context,'gui.ff3643807f792950')),content:TextField(controller:text,autofocus:true,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration: InputDecoration(labelText:avsMessage822(context,'gui.052ef95b375f56e8')),onSubmitted:(_){final t=double.tryParse(text.text);if(t!=null&&t.isFinite&&t>=0&&t*rate<=3600000000)Navigator.pop(ctx,(t*rate).round());}),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:(){final t=double.tryParse(text.text);if(t!=null&&t.isFinite&&t>=0&&t*rate<=3600000000)Navigator.pop(ctx,(t*rate).round());},child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))]));
  text.dispose();if(mounted&&result!=null)move(result,picked=='copy');
 }
 @override Widget build(BuildContext context)=>GestureDetector(behavior:HitTestBehavior.opaque,onTap:widget.onSeek,onSecondaryTap:widget.editable?menu:null,onLongPress:widget.editable?menu:null,
  onHorizontalDragStart:widget.editable?(_){commit=widget.onMove;dragWidth=widget.width;dragSpan=widget.span;dragAt=widget.at;setState(()=>delta=0);}:null,
  onHorizontalDragUpdate:widget.editable?(d){setState(()=>delta+=d.delta.dx);}:null,
  onHorizontalDragCancel:(){commit=null;setState(()=>delta=0);},onHorizontalDragEnd:widget.editable?(_){final to=dragAt+(delta*dragSpan/dragWidth).round();final callback=commit;commit=null;setState(()=>delta=0);if(to!=dragAt)callback?.call(to,false);}:null,
  child:Transform.translate(offset:Offset(delta,0),child:Tooltip(message:avsFormat822(context,'format.67ff9ee318f30635',{'v1': ((widget.at/widget.rate).toStringAsFixed(3)).toString(), 'v2': (keyEaseLabels[widget.mode]).toString()}),child:Icon(Icons.diamond,size:13,color:Theme.of(context).colorScheme.primary))));
}
