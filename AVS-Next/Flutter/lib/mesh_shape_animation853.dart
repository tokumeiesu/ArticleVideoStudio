part of 'mesh_editor.dart';

enum ShapeEase853 {constant,linear,smooth}
class ShapeFrame853 {
  const ShapeFrame853(this.us,this.value,this.ease);
  final int us;
  final double value;
  final ShapeEase853 ease;
  Json toJson()=>{'us':us,'value':value,'ease':ease.name};
  static List<ShapeFrame853> parseAll(Object? raw){
    const bad=FormatException('シェイプキーのアニメーションが不正です');
    if(raw is! List||raw.length>256)throw bad;
    final out=<ShapeFrame853>[];
    for(final x in raw){
      if(x is! Map||x.length!=3)throw bad;
      final us=x['us'],value=x['value'],mode=x['ease'];
      if(us is! int||us<0||us>86400000000||(out.isNotEmpty&&us<=out.last.us)||
        value is! num||!value.isFinite||value<0||value>1||!ShapeEase853.values.any((e)=>e.name==mode))throw bad;
      out.add(ShapeFrame853(us,value.toDouble(),ShapeEase853.values.byName(mode as String)));
    }
    return out;
  }
}
extension ShapeAnimation853 on MeshShapeKey852 {
  double valueAt853(int us){
    if(animation.isEmpty)return value;
    final i=animation.indexWhere((x)=>x.us>us);
    if(i==0)return animation.first.value;
    if(i<0)return animation.last.value;
    final a=animation[i-1],b=animation[i],t=(us-a.us)/(b.us-a.us);
    final f=switch(a.ease){ShapeEase853.constant=>0.0,ShapeEase853.linear=>t,ShapeEase853.smooth=>t*t*(3-2*t)};
    return a.value+(b.value-a.value)*f;
  }
  MeshShapeKey852 putFrame853(int us,double value){
    final old=animation.where((f)=>f.us==us).firstOrNull;
    final next=[...animation.where((f)=>f.us!=us),ShapeFrame853(us,value,old?.ease??ShapeEase853.smooth)]..sort((a,b)=>a.us.compareTo(b.us));
    return edit(animation:next);
  }
}
extension ShapePreview853 on MeshDocument {
  MeshDocument atShapeTime853(int? us){
    if(us==null||(shapeKeys852.every((k)=>k.animation.isEmpty)&&((skin?.animation857.isEmpty??true)&&(skin?.layers860.isEmpty??true))))return evaluated;
    try{return evaluate855(us);}
    on FormatException{return evaluated;}
  }
}
class ShapeClock853{
  const ShapeClock853(this.us,this.start,this.duration,this.sourceIn,this.rate,this.seek);
  final int? us;
  final int start,duration,sourceIn,rate;
  final ValueChanged<int> seek;
  factory ShapeClock853.from(Json snap,Json node,{required ValueChanged<int> seek}){
    final project=snap['project'],rt=project is Map?project['tick_rate']:null;
    final rate=rt is int&&rt>0?rt:1000;
    final start=(node['start'] as int?)??0,duration=(node['duration'] as int?)??0,src=(node['source_in'] as int?)??0,tick=(snap['tick'] as int?)??0;
    final item=(snap['preview'] as List? ?? const []).whereType<Map>().where((v)=>v['kind']=='model3d'&&v['id']==node['id']).firstOrNull;
    final time=item?['source_time'];
    final us=time is List&&time.length==2&&time[0] is int&&time[1] is int&&(time[1] as int)>0
      ? (((time[0] as int)*1000000+(time[1] as int)~/2)~/(time[1] as int))
      :item!=null&&tick>=start&&tick<start+duration?((tick-start+src)*1000000+rate~/2)~/rate:null;
    return ShapeClock853(us,start,duration,src,rate,seek);
  }
  int tickAt(int time)=>start-sourceIn+(time*rate+500000)~/1000000;
  bool canJump(int time)=>tickAt(time)>=start&&tickAt(time)<start+duration;
  void jump(int time){if(canJump(time))seek(tickAt(time));}
}
class ShapeControls853 extends StatelessWidget{
  const ShapeControls853({super.key,required this.keyData,required this.value,required this.clock,required this.enabled,required this.onChange});
  final MeshShapeKey852 keyData;
  final double value;
  final ShapeClock853 clock;
  final bool enabled;
  final ValueChanged<MeshShapeKey852> onChange;
  @override Widget build(BuildContext context){
    final time=clock.us,there=keyData.animation.any((f)=>f.us==time),can=enabled&&time!=null;
    void insert(){if(can&&(there||keyData.animation.length<256))onChange(keyData.putFrame853(time,value));}
    void remove(){if(can&&there)onChange(keyData.edit(animation:keyData.animation.where((x)=>x.us!=time).toList()));}
    Future<void> graph()async{
      final result=await showDialog<List<ShapeFrame853>>(context:context,builder:(_)=>ShapeGraph853(keyData,clock));
      if(result!=null&&context.mounted)onChange(keyData.edit(animation:result));
    }
    return Focus(onKeyEvent:(_,e){
      if(e is KeyDownEvent&&e.logicalKey==LogicalKeyboardKey.keyI&&can){
        if(HardwareKeyboard.instance.isAltPressed){remove();}else{insert();}
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },child:Wrap(children:[
      IconButton(tooltip:there?avsMessage822(context,'gui.eba4a3b90106571d'):avsMessage822(context,'gui.2cfdbe2f6b4328b0'),icon:Icon(there?Icons.diamond:Icons.diamond_outlined),onPressed:can&&(there||keyData.animation.length<256)?insert:null),
      IconButton(tooltip:avsMessage822(context,'gui.de14d1aa4b47a717'),icon:const Icon(Icons.remove_circle_outline),onPressed:can&&there?remove:null),
      IconButton(tooltip:avsMessage822(context,'gui.5e1121bb6598cfb5'),icon:const Icon(Icons.show_chart),onPressed:enabled&&keyData.animation.isNotEmpty?graph:null),
      if(time!=null)Text(avsMessage822(context,'gui.ced5566c4007c336')+(time/1000000).toStringAsFixed(3)+' s',style:Theme.of(context).textTheme.labelSmall),
    ]));
  }
}
class ShapeGraph853 extends StatefulWidget{
  const ShapeGraph853(this.shape,this.clock,{super.key});
  final MeshShapeKey852 shape;
  final ShapeClock853 clock;
  @override State<ShapeGraph853> createState()=>_ShapeGraphState853();
}
class _ShapeGraphState853 extends State<ShapeGraph853>{
  late List<ShapeFrame853> keys=widget.shape.animation.toList();
  int selected=0,formVersion=0;
  String? error;
  double get range=>math.max(1000000.0,math.max((widget.clock.sourceIn+widget.clock.duration)*1000000/widget.clock.rate,keys.isEmpty?0.0:keys.last.us.toDouble()));
  void edit(ShapeFrame853 v){
    if(keys.any((k)=>k.us==v.us&&k.us!=keys[selected].us)||v.us<0||v.us>86400000000||!v.value.isFinite||v.value<0||v.value>1){
      setState(()=>error='既存キーと重ならない時刻と 0〜1 の値を入力してください');return;
    }
    setState((){keys[selected]=v;keys.sort((a,b)=>a.us.compareTo(b.us));selected=keys.indexOf(v);error=null;formVersion++;});
  }
  @override Widget build(BuildContext context){
    final cur=keys.isEmpty?null:keys[selected];
    return AlertDialog(title:Text(avsMessage822(context,'gui.683fd815d7fe64c6')+widget.shape.name),scrollable:true,content:SizedBox(width:620,child:Column(mainAxisSize:MainAxisSize.min,children:[
      SizedBox(height:170,child:LayoutBuilder(builder:(context,c)=>GestureDetector(onTapUp:(e){
        if(keys.isEmpty)return;
        final target=(e.localPosition.dx-16)/(c.maxWidth-32)*range;
        var n=0;for(var i=1;i<keys.length;i++){if((keys[i].us-target).abs()<(keys[n].us-target).abs())n=i;}
        setState((){selected=n;formVersion++;error=null;});
      },child:CustomPaint(size:Size(c.maxWidth,170),painter:_ShapeGraphPainter853(keys,widget.shape,widget.clock.us,range,selected))))),
      if(cur!=null)...[
        Wrap(spacing:8,runSpacing:4,children:[
          SizedBox(width:140,child:TextFormField(key:ValueKey(('t',formVersion)),initialValue:(cur.us/1000000).toStringAsFixed(6),decoration: InputDecoration(labelText:avsMessage822(context,'gui.3d536c16e6e9fcc1')),keyboardType:const TextInputType.numberWithOptions(decimal:true),onFieldSubmitted:(s){final v=double.tryParse(s);edit(ShapeFrame853(v==null||!v.isFinite||v<0||v>86400?-1:(v*1000000).round(),cur.value,cur.ease));})),
          SizedBox(width:100,child:TextFormField(key:ValueKey(('v',formVersion)),initialValue:cur.value.toStringAsFixed(4),decoration: InputDecoration(labelText:avsMessage822(context,'gui.4d77965984d0365d')),keyboardType:const TextInputType.numberWithOptions(decimal:true),onFieldSubmitted:(s)=>edit(ShapeFrame853(cur.us,double.tryParse(s)??double.nan,cur.ease)))),
          DropdownButton<ShapeEase853>(value:cur.ease,items:[for(final e in ShapeEase853.values)DropdownMenuItem(value:e,child:Text(switch(e){ShapeEase853.constant=>avsMessage822(context,'gui.677ed7e2c32f919d'),ShapeEase853.linear=>avsMessage822(context,'gui.85ec2e18cd50658a'),ShapeEase853.smooth=>avsMessage822(context,'gui.b515a7e060686b31')}))],onChanged:(v){if(v!=null)edit(ShapeFrame853(cur.us,cur.value,v));}),
        ]),
        Wrap(children:[TextButton(onPressed:widget.clock.canJump(cur.us)?(){Navigator.pop(context);widget.clock.jump(cur.us);}:null,child: Text(avsMessage822(context,'gui.a18f52c9bc0d3815'))),
          TextButton(onPressed:()=>setState((){keys.removeAt(selected);selected=math.max(0,math.min(selected,keys.length-1));formVersion++;}),child: Text(avsMessage822(context,'gui.408676da728f4486')))]),
      ],
      if(error!=null)Text(error!),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
      FilledButton(onPressed:()=>Navigator.pop(context,keys),child: Text(avsMessage822(context,'gui.0745fd43174d5273')))]);
  }
}
class _ShapeGraphPainter853 extends CustomPainter{
  const _ShapeGraphPainter853(this.keys,this.shape,this.playhead,this.range,this.selected);
  final List<ShapeFrame853> keys;final MeshShapeKey852 shape;final int? playhead;final double range;final int selected;
  @override void paint(Canvas c,Size size){
    c.drawRect(Offset.zero&size,Paint()..color=const Color(0xff24262b));
    Offset pos(double us,double value)=>Offset(16+us/range*(size.width-32),16+(1-value)*(size.height-32));
    for(var i=0;i<=4;i++){c.drawLine(pos(0,i/4),pos(range,i/4),Paint()..color=const Color(0xff444750));}
    final series=shape.edit(animation:keys),path=Path();
    for(var i=0;i<=180;i++){final at=i*range/180,p=pos(at,series.valueAt853(at.round()));if(i==0){path.moveTo(p.dx,p.dy);}else{path.lineTo(p.dx,p.dy);}}
    c.drawPath(path,Paint()..color=Colors.lightGreenAccent..style=PaintingStyle.stroke..strokeWidth=2);
    if(playhead!=null){c.drawLine(pos(playhead!.toDouble(),0),pos(playhead!.toDouble(),1),Paint()..color=Colors.cyanAccent);}
    for(var i=0;i<keys.length;i++){final p=pos(keys[i].us.toDouble(),keys[i].value);c.drawCircle(p,5,Paint()..color=(i==selected?Colors.orange:Colors.white));}
  }
  @override bool shouldRepaint(covariant _ShapeGraphPainter853 old)=>true;
}
