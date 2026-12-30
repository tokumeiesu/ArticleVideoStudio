import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';

const curveGroups851=['location','rotation','scale'];
const curveLabels851=['位置','回転','拡大縮小'];
const curveAxes851=['x','y','z'];
const allSceneCurves851=['location_x','location_y','location_z','rotation_x','rotation_y','rotation_z','scale_x','scale_y','scale_z'];
const _levels851=[(-1000.0,1000.0),(-360.0,360.0),(.001,100.0)];
const _colors851=[Color(0xffed7b7d),Color(0xff9ad478),Color(0xff7caefd)];
const _modes851={'linear':'リニア','step':'一定','bezier':'ベジェ','ease-in':'緩やかに開始','ease-out':'緩やかに停止','ease-in-out':'緩やかに開始・停止'};

class SceneCurveKey851{
  const SceneCurveKey851(this.tick,this.value,{this.ease='linear',this.bezier,this.shortest=false});
  final int tick;
  final double value;
  final String ease;
  final List<double>? bezier;
  final bool shortest;
  String get mode=>bezier==null?ease:'bezier';
  Json toJson()=>{'tick':tick,'value':value,'ease':ease,if(bezier!=null)'bezier':bezier,'shortest':shortest};
  factory SceneCurveKey851.read(Map m)=>SceneCurveKey851(m['tick'] as int,(m['value'] as num).toDouble(),
    ease:m['ease'] as String? ?? 'linear',bezier:(m['bezier'] as List?)?.map((x)=>(x as num).toDouble()).toList(),shortest:m['shortest']==true);
  SceneCurveKey851 point(int tick,double value)=>SceneCurveKey851(tick,value,ease:ease,bezier:bezier);
  SceneCurveKey851 changeMode(String m)=>SceneCurveKey851(tick,value,ease:m=='bezier'?'linear':m,bezier:m=='bezier'?const [.33,.05,.67,.95]:null,shortest:shortest);
  SceneCurveKey851 handle(List<double> h)=>SceneCurveKey851(tick,value,ease:'linear',bezier:h,shortest:shortest);
}
Map<String,List<SceneCurveKey851>> sceneCurves851(Json node){
  final m=node['legacy'];final raw=m is Map?m['scene_curves851']:null;
  if(raw is! Map)return {};
  return {for(final e in raw.entries)if(allSceneCurves851.contains(e.key)&&e.value is List)
    e.key as String:[for(final k in e.value as List)if(k is Map)SceneCurveKey851.read(k)]};
}
List<SceneCurveKey851> defaultSceneCurve851(Json node,int ch){
  final legacy=node['legacy'];final raw=legacy is Map?legacy['scene_pose_keys_v1']:null;
  final field=curveGroups851[ch~/3],axis=ch%3;
  if(raw is! List)return [];
  return [for(final k in raw)if(k is Map&&k['pose'] is Map)
    SceneCurveKey851(k['tick'] as int,((k['pose'] as Map)[field][axis] as num).toDouble(),
       ease:k['ease'] as String? ?? 'linear',bezier:(k['bezier'] as List?)?.map((x)=>(x as num).toDouble()).toList(),shortest:ch~/3==1)];
}
double sampleSceneCurve851(List<SceneCurveKey851> keys,double at,double base){
  if(keys.isEmpty)return base;
  var l=0,r=keys.length;
  while(l<r){final m=(l+r)~/2;if(keys[m].tick<=at){l=m+1;}else{r=m;}}
  if(l==0)return keys[0].value;
  final a=keys[l-1];if(l==keys.length||at==a.tick)return a.value;
  final b=keys[l];var t=(at-a.tick)/(b.tick-a.tick);
  if(a.bezier case final h?){
    double cubic(double a,double b,double u)=>3*(1-u)*(1-u)*u*a+3*(1-u)*u*u*b+u*u*u;
    var l=0.0,r=1.0;for(var i=0;i<28;i++){final u=(l+r)*.5;if(cubic(h[0],h[2],u)<t){l=u;}else{r=u;}}t=cubic(h[1],h[3],(l+r)*.5);
  }else{t=switch(a.ease){'step'=>0,'ease-in'=>t*t,'ease-out'=>t*(2-t),'ease-in-out'=>t*t*(3-2*t),_=>t};}
  if(a.shortest){final d=(b.value-a.value+180)%360-180;return (a.value+d*t+180)%360-180;}
  return a.value+(b.value-a.value)*t;
}

class SceneCurveGraphEditor851 extends StatefulWidget{
  const SceneCurveGraphEditor851({super.key,required this.node,required this.base,required this.rate,required this.sourceStart,
    required this.duration,required this.initial,required this.onSeek});
  final Json node,base;
  final int rate,sourceStart,duration,initial;
  final ValueChanged<int> onSeek;
  @override State<SceneCurveGraphEditor851> createState()=>_SceneCurveGraphEditor851State();
}
class _SceneCurveGraphEditor851State extends State<SceneCurveGraphEditor851>{
  late final draft=sceneCurves851(widget.node);
  late int time=widget.initial;
  int channel=0,selection=-1;
  String error='';
  bool dirty=false;
  final interpolation=GlobalKey<PopupMenuButtonState<String>>();
  int? pointer,handle;
  Offset? start;
  _CurveFrame851? dragFrame;
  List<SceneCurveKey851>? dragOrigin;
  int dragIndex=-1;
  String get name=>allSceneCurves851[channel];
  int get sourceEnd=>widget.sourceStart+math.max(1,widget.duration);
  List<SceneCurveKey851> keys(int n)=>draft[allSceneCurves851[n]]??defaultSceneCurve851(widget.node,n);
  double base(int n)=>((widget.base[curveGroups851[n~/3]] as List? ?? (n>=6?const [1,1,1]:const [0,0,0]))[n%3] as num).toDouble();
  double get current=>sampleSceneCurve851(keys(channel),time.toDouble(),base(channel));
  void write(List<SceneCurveKey851> list){
    draft[name]=list;
    dirty=true;error='';
  }
  void seek(int tick){time=tick;widget.onSeek(tick);}
  void add(){
    final list=[...keys(channel)],i=list.indexWhere((k)=>k.tick==time);
    if(i>=0){setState(()=>selection=time);return;}
    if(list.length>=2048){setState(()=>error='キー上限に達しました');return;}
    setState((){list.add(SceneCurveKey851(time,current,ease:'linear',bezier:const [.333,0,.667,1]));
      list.sort((a,b)=>a.tick.compareTo(b.tick));write(list);selection=time;});
  }
  void remove(){
    final list=[...keys(channel)]..removeWhere((k)=>k.tick==selection);
    if(list.length==keys(channel).length)return;
    setState((){write(list);selection=-1;});
  }
  void replace(SceneCurveKey851 old,SceneCurveKey851 value,{bool jump=false}){
    final list=[...keys(channel)];
    if(value.tick!=old.tick&&list.any((k)=>k.tick==value.tick)){setState(()=>error='このチャンネルには同じ時刻のキーがあります');return;}
    final index=list.indexWhere((k)=>k.tick==old.tick);if(index<0)return;
    setState((){list[index]=value;list.sort((a,b)=>a.tick.compareTo(b.tick));write(list);selection=value.tick;if(jump)seek(value.tick);});
  }
  Future<void> numeric(SceneCurveKey851 k)async{
    final val=await showDialog<(int,double)>(context:context,builder:(_)=>_SceneCurveValue851(keyframe:k,limits:_levels851[channel~/3],rate:widget.rate));
    if(mounted&&val!=null)replace(k,k.point(val.$1,val.$2),jump:true);
  }
  _CurveFrame851 _frame(Size size,List<SceneCurveKey851> list){
    final lo=list.isEmpty?widget.sourceStart:math.min(list.first.tick,widget.sourceStart);
    final hi=list.isEmpty?sourceEnd:math.max(list.last.tick,sourceEnd);
    final values=[if(list.isEmpty)base(channel),...list.map((k)=>k.value)];
    if(channel~/3==1&&list.any((k)=>k.shortest)){values.addAll([-180,180]);}
    final min=values.reduce(math.min),max=values.reduce(math.max),pad=math.max(.5,(max-min)*.22);
    return _CurveFrame851(Rect.fromLTRB(46,18,math.max(47,size.width-16),math.max(19,size.height-34)),lo,hi,min-pad,max+pad);
  }
  void down(PointerDownEvent e,_CurveFrame851 f,List<SceneCurveKey851> list){
    if(pointer!=null||!f.rect.inflate(8).contains(e.localPosition))return;
    final idx=list.indexWhere((k)=>k.tick==selection);
    var h=-1;var key=-1;
    if(idx>=0&&idx+1<list.length&&list[idx].bezier!=null){
      final pts=f.handles(list[idx],list[idx+1]);
      h=pts.indexWhere((p)=>(e.localPosition-p).distance<13);
    }
    if(h<0){
      var dist=14.0;
      for(var i=0;i<list.length;i++){final k=list[i],d=(f.pos(k.tick.toDouble(),k.value)-e.localPosition).distance;if(d<dist){dist=d;key=i;}}
    }
    setState((){error='';pointer=e.pointer;start=e.localPosition;
      if(h>=0||key>=0){
        dragFrame=f;dragOrigin=list;dragIndex=h>=0?idx:key;handle=h;selection=list[dragIndex].tick;seek(selection);
      }else{selection=-1;seek(f.tick(e.localPosition.dx));}});
  }
  void finish(PointerUpEvent e){
    if(e.pointer!=pointer)return;
    final f=dragFrame,origin=dragOrigin,idx=dragIndex,h=handle,initial=start;
    setState(()=>clearDrag());
    if(f==null||origin==null||initial==null||(e.localPosition-initial).distance<3)return;
    final old=origin[idx];final p=e.localPosition;
    if(h!=null&&h>=0){
      final b=origin[idx+1],v=[...old.bezier!];
      final x=((f.tick(p.dx)-old.tick)/(b.tick-old.tick)).clamp(0.0,1.0).toDouble();
      final y=(b.value==old.value?v[h*2+1]:((f.value(p.dy)-old.value)/(b.value-old.value)).clamp(0.0,1.0).toDouble());
      v[h*2]=h==0?math.min(x,v[2]):math.max(x,v[0]);v[h*2+1]=y;
      replace(old,old.handle(v));
    }else{
      final (low,high)=_levels851[channel~/3];
      final pos=f.tick(p.dx);
      replace(old,old.point(pos,f.value(p.dy).clamp(low,high).toDouble()),jump:true);
    }
  }
  void clearDrag(){pointer=null;start=null;dragFrame=null;dragOrigin=null;dragIndex=-1;handle=null;ghost=null;}
  Offset? ghost;
  @override Widget build(BuildContext context){
    final list=keys(channel);
    final chosen=list.where((x)=>x.tick==selection).firstOrNull;
    return CallbackShortcuts(bindings:{
      const SingleActivator(LogicalKeyboardKey.keyI):add,
      const SingleActivator(LogicalKeyboardKey.delete):remove,
      const SingleActivator(LogicalKeyboardKey.keyX):remove,
      const SingleActivator(LogicalKeyboardKey.keyT):(){if(chosen!=null)interpolation.currentState?.showButtonMenu();},
    },child:Focus(autofocus:true,child:Dialog(insetPadding:const EdgeInsets.all(12),child:SizedBox(width:1060,height:680,child:Column(children:[
      Padding(padding:const EdgeInsets.all(8),child:Wrap(spacing:8,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[
         Text(avsMessage822(context,'gui.df7f44f281ddfef5'),style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
        IconButton(onPressed:add,tooltip:avsMessage822(context,'gui.43aed3f7b7f328af'),icon:const Icon(Icons.add_circle_outline)),
        IconButton(onPressed:chosen==null?null:remove,tooltip:avsMessage822(context,'gui.479d579b32aee45d'),icon:const Icon(Icons.delete_outline)),
        IconButton(onPressed:chosen==null?null:()=>numeric(chosen),tooltip:avsMessage822(context,'gui.897e7f995949f466'),icon:const Icon(Icons.edit)),
        PopupMenuButton<String>(key:interpolation,enabled:chosen!=null,tooltip:avsMessage822(context,'gui.d89475701a7e6271'),onSelected:(m){if(chosen!=null)replace(chosen,chosen.changeMode(m));},
          itemBuilder:(_)=>[for(final entry in _modes851.entries)CheckedPopupMenuItem(value:entry.key,checked:chosen?.mode==entry.key,child:Text(avsText822(context,entry.value)))],
          child:Padding(padding:const EdgeInsets.all(8),child:Text(_modes851[chosen?.mode]!=null?avsText822(context,_modes851[chosen?.mode]!):avsMessage822(context,'gui.311159483215a922')))),
        if(draft.containsKey(name))TextButton(onPressed:()=>setState((){draft.remove(name);selection=-1;dirty=true;}),child: Text(avsMessage822(context,'gui.f876af4d9f55c428'))),
        Text((time/widget.rate).toStringAsFixed(3)+' s / '+current.toStringAsFixed(3)),
      ])),
      if(error.isNotEmpty)Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      Expanded(child:LayoutBuilder(builder:(context,c){
        final plot=ColoredBox(color:const Color(0xff28282a),child:LayoutBuilder(builder:(context,p){
          final f=dragFrame??_frame(Size(p.maxWidth,p.maxHeight),list);
          return Listener(behavior:HitTestBehavior.opaque,
            onPointerDown:(e)=>down(e,f,list),onPointerMove:(e){if(e.pointer==pointer&&dragFrame!=null)setState(()=>ghost=e.localPosition);},
            onPointerUp:finish,onPointerCancel:(_)=>setState(clearDrag),
            child:CustomPaint(key:const ValueKey('scene-graph851'),painter:_SceneCurvePainter851(
              frame:f,keys:list,selection:selection,time:time,rate:widget.rate,base:base(channel),color:_colors851[channel%3],ghost:ghost),
              child:const SizedBox.expand()));
        }));
        if(c.maxWidth<540)return Column(children:[
          SizedBox(height:48,child:ListView(scrollDirection:Axis.horizontal,children:[for(var i=0;i<9;i++)_channel(i)])),
          Expanded(child:plot),
        ]);
        return Row(children:[SizedBox(width:182,child:ListView(children:[
          for(var g=0;g<3;g++)...[
            Padding(padding:const EdgeInsets.fromLTRB(10,8,0,3),child:Text(avsText822(context,curveLabels851[g]),style:const TextStyle(fontWeight:FontWeight.bold))),
            for(var a=0;a<3;a++)_channel(g*3+a),
          ],
        ])),Expanded(child:plot)]);
      })),
      Padding(padding:const EdgeInsets.all(8),child:Wrap(spacing:10,crossAxisAlignment:WrapCrossAlignment.center,children:[
         Text(avsMessage822(context,'gui.a270d58dfbf66fd2')),
        TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
        FilledButton(onPressed:!dirty?null:()=>Navigator.pop(context,draft),child: Text(avsMessage822(context,'gui.0745fd43174d5273'))),
      ])),
    ])))));
  }
  Widget _channel(int i)=>TextButton.icon(key:ValueKey('scene-curve-'+allSceneCurves851[i]),style:TextButton.styleFrom(backgroundColor:channel==i?const Color(0xffcadfd9):null),
    onPressed:()=>setState((){channel=i;selection=-1;clearDrag();error='';}),
    icon:Icon(Icons.circle,size:8,color:_colors851[i%3]),label:Text(avsText822(context,curveLabels851[i~/3])+' '+'XYZ'[i%3]+(draft.containsKey(allSceneCurves851[i])?'  ●':'')));
}
class _CurveFrame851{
  const _CurveFrame851(this.rect,this.start,this.end,this.min,this.max);
  final Rect rect;final int start,end;final double min,max;
  Offset pos(double tick,double value)=>Offset(rect.left+(tick-start)*rect.width/(end-start),rect.bottom-(value-min)*rect.height/(max-min));
  int tick(double x)=>(start+(x-rect.left)/rect.width*(end-start)).round().clamp(0,3600000000).toInt();
  double value(double y)=>min+(rect.bottom-y)/rect.height*(max-min);
  List<Offset> handles(SceneCurveKey851 a,SceneCurveKey851 b)=>[
    for(var i=0;i<4;i+=2)pos(a.tick+(b.tick-a.tick)*a.bezier![i],a.value+(b.value-a.value)*a.bezier![i+1])
  ];
}
class _SceneCurvePainter851 extends CustomPainter{
  const _SceneCurvePainter851({required this.frame,required this.keys,required this.selection,required this.time,
    required this.rate,required this.base,required this.color,required this.ghost});
  final _CurveFrame851 frame;final List<SceneCurveKey851> keys;final int selection,time,rate;final double base;final Color color;final Offset? ghost;
  @override void paint(Canvas c,Size s){
    final r=frame.rect,grid=Paint()..color=const Color(0xff424247);
    void label(String v,Offset at){final p=TextPainter(text:TextSpan(text:v,style:const TextStyle(color:Colors.white70,fontSize:9)),textDirection:TextDirection.ltr)..layout();p.paint(c,at);}
    for(var i=0;i<=6;i++){final x=r.left+r.width*i/6;c.drawLine(Offset(x,r.top),Offset(x,r.bottom),grid);
      label(((frame.start+(frame.end-frame.start)*i/6)/rate).toStringAsFixed(2),Offset(x-7,r.bottom+4));}
    for(var i=0;i<=5;i++){final y=r.top+r.height*i/5;c.drawLine(Offset(r.left,y),Offset(r.right,y),grid);
      label(frame.value(y).toStringAsFixed(2),Offset(3,y-5));}
    c.save();c.clipRect(r.inflate(4));
    final cursor=frame.pos(time.toDouble(),0).dx;c.drawLine(Offset(cursor,r.top),Offset(cursor,r.bottom),Paint()..color=const Color(0xff73bcf7));
    final line=Path();
    for(var i=0;i<=380;i++){final t=frame.start+(frame.end-frame.start)*i/380;
      final p=frame.pos(t,sampleSceneCurve851(keys,t,base));if(i==0){line.moveTo(p.dx,p.dy);}else{line.lineTo(p.dx,p.dy);}}
    c.drawPath(line,Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=2);
    for(var i=0;i<keys.length;i++){
      final k=keys[i],p=frame.pos(k.tick.toDouble(),k.value);
      if(k.tick==selection&&k.bezier!=null&&i+1<keys.length){
        final b=keys[i+1],h=frame.handles(k,b);
        c.drawLine(p,h[0],Paint()..color=Colors.amber);c.drawLine(frame.pos(b.tick.toDouble(),b.value),h[1],Paint()..color=Colors.amber);
        for(final e in h){c.drawCircle(e,4,Paint()..color=Colors.amber);}
      }
      c.drawPath(Path()..moveTo(p.dx,p.dy-5)..lineTo(p.dx+5,p.dy)..lineTo(p.dx,p.dy+5)..lineTo(p.dx-5,p.dy)..close(),
        Paint()..color=k.tick==selection?Colors.orangeAccent:Colors.white);
    }
    if(ghost case final g?){c.drawCircle(g,6,Paint()..color=Colors.orangeAccent..style=PaintingStyle.stroke..strokeWidth=2);}
    c.restore();
  }
  @override bool shouldRepaint(covariant _SceneCurvePainter851 old)=>true;
}
class _SceneCurveValue851 extends StatefulWidget{
  const _SceneCurveValue851({required this.keyframe,required this.limits,required this.rate});
  final SceneCurveKey851 keyframe;final (double,double) limits;final int rate;
  @override State<_SceneCurveValue851> createState()=>_SceneCurveValue851State();
}
class _SceneCurveValue851State extends State<_SceneCurveValue851>{
  late final time=TextEditingController(text:(widget.keyframe.tick/widget.rate).toString());
  late final val=TextEditingController(text:widget.keyframe.value.toString());
  String error='';
  @override void dispose(){time.dispose();val.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title: Text(avsMessage822(context,'gui.286b796bb42de966')),content:Column(mainAxisSize:MainAxisSize.min,children:[
    TextField(controller:time,decoration: InputDecoration(labelText:avsMessage822(context,'gui.0bbe85bc0f5cef6c')),keyboardType:const TextInputType.numberWithOptions(decimal:true)),
    TextField(controller:val,decoration: InputDecoration(labelText:avsMessage822(context,'gui.4d77965984d0365d')),keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true)),
    if(error.isNotEmpty)Text(error),
  ]),actions:[
    TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
    FilledButton(onPressed:(){
      final t=double.tryParse(time.text),v=double.tryParse(val.text);final (lo,hi)=widget.limits;
      if(t==null||!t.isFinite||t<0||t*widget.rate>3600000000||v==null||!v.isFinite||v<lo||v>hi){setState(()=>error='時刻または値が範囲外です');return;}
      Navigator.pop(context,((t*widget.rate).round(),v));
    },child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4'))),
  ]);
}
