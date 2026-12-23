import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'color_circle.dart';
import 'photocraft_live_gradient.dart';

/// Split stop rows, as in PhotoCraft's Gradient Editor: opacity above,
/// color below. The surrounding effect editor owns the draft and Apply.
class PhotoGradientStopsEditor extends StatefulWidget {
  const PhotoGradientStopsEditor({super.key,required this.ramp,required this.enabled,required this.onChanged,this.colorOnly=false});
  final PhotoGradientRamp ramp;
  final bool enabled;
  final bool colorOnly;
  final void Function(List<List<double>>,List<List<double>>) onChanged;
  @override State<PhotoGradientStopsEditor> createState()=>_PhotoGradientStopsEditorState();
}
class _PhotoGradientStopsEditorState extends State<PhotoGradientStopsEditor>{
  bool opacity=false;
  int selected=0;
  List<List<double>>? dragBeforeColors,dragBeforeOpacity;
  List<List<double>> row(bool alpha)=>alpha?widget.ramp.opacities:widget.ramp.colors;
  void select(bool alpha,int i)=>setState((){opacity=alpha;selected=i;});
  void publish(bool alpha,List<List<double>> values){
    widget.onChanged(alpha?widget.ramp.colors:values,alpha?values:widget.ramp.opacities);
  }
  List<List<double>> copy(List<List<double>> values)=>[for(final s in values)List<double>.of(s)];
  void insert(bool alpha,double x){
    if(!widget.enabled)return;
    final values=copy(row(alpha));
    final t=widget.colorOnly?(x.clamp(0.0,1.0)*255).round()/255:x.clamp(0.0,1.0).toDouble();
    final found=values.indexWhere((s)=>(s[0]-t).abs()<.000001);
    if(found>=0){select(alpha,found);return;}
    if(values.length>=16||widget.colorOnly&&values.length>=5)return;
    final value=alpha?widget.ramp.opacity(t):widget.ramp.rgb(t).toDouble();
    var at=values.indexWhere((s)=>s[0]>t);if(at<0)at=values.length;
    values.insert(at,[t,value]);select(alpha,at);publish(alpha,values);
  }
  void move(bool alpha,int i,double t){
    if(!widget.enabled)return;
    final values=copy(row(alpha));if(i<0||i>=values.length)return;
    if(widget.colorOnly){if(i==0||i==values.length-1)return;final lo=(values[i-1][0]*255).round()+1,hi=(values[i+1][0]*255).round()-1;values[i][0]=(t*255).round().clamp(lo,hi)/255;publish(alpha,values);return;}
    final old=values[i][0];
    final lo=i==0?0.0:values[i-1][0]+math.min(.00001,(old-values[i-1][0])/2);
    final hi=i==values.length-1?1.0:values[i+1][0]-math.min(.00001,(values[i+1][0]-old)/2);
    values[i][0]=t.clamp(lo,hi).toDouble();publish(alpha,values);
  }
  void setValue(bool alpha,int i,double value){if(!widget.enabled)return;final values=copy(row(alpha));if(i<0||i>=values.length)return;values[i][1]=value;publish(alpha,values);}
  void setMidpoint(bool alpha,int i,double value){
    if(!widget.enabled||widget.colorOnly)return;
    final values=copy(row(alpha));if(i<0||i>=values.length-1)return;
    final v=value.clamp(.01,.99).toDouble();
    values[i]=[values[i][0],values[i][1],v];publish(alpha,values);
  }
  void remove(bool alpha,int i){if(!widget.enabled)return;final values=copy(row(alpha));if(values.length<=2||i<0||i>=values.length||widget.colorOnly&&(i==0||i==values.length-1))return;values.removeAt(i);select(alpha,i.clamp(0,values.length-1).toInt());publish(alpha,values);}
  Future<void> editColor(int i)async{
    if(!widget.enabled||i>=row(false).length)return;
    select(false,i);final before=row(false)[i];
    final color=await showColorCircle(context,Color(0xff000000|before[1].toInt()));
    if(mounted&&widget.enabled&&color!=null&&i<row(false).length&&row(false)[i][0]==before[0])setValue(false,i,(color.toARGB32()&0xffffff).toDouble());
  }
  Future<void> menu(bool alpha,int i,Offset p)async{
    if(!widget.enabled)return;select(alpha,i);
    final overlay=Overlay.of(context).context.findRenderObject() as RenderBox;
    final point=overlay.globalToLocal(p);
    final action=await showMenu<String>(context:context,position:RelativeRect.fromSize(Rect.fromLTWH(point.dx,point.dy,1,1),overlay.size),items:[if(!alpha) PopupMenuItem(value:'color',child:Text(avsMessage822(context,'gui.cd93ba1d29d8ba70'))),PopupMenuItem(value:'delete',enabled:row(alpha).length>2&&(!widget.colorOnly||i>0&&i<row(alpha).length-1),child: Text(avsMessage822(context,'gui.8deafb711f09a3a2')))]);
    if(!mounted)return;if(action=='color'){await editColor(i);}else if(action=='delete'){remove(alpha,i);}
  }
  void cancelDrag(){final c=dragBeforeColors,a=dragBeforeOpacity;dragBeforeColors=null;dragBeforeOpacity=null;if(c!=null&&a!=null&&widget.enabled)widget.onChanged(c,a);}
  @override Widget build(BuildContext context){
    final values=row(opacity),i=selected.clamp(0,values.length-1).toInt(),v=values[i];
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(avsMessage822(context,'gui.98a55a28bee43683')),
      LayoutBuilder(builder:(context,b){final width=math.max(1.0,b.maxWidth-24);return SizedBox(height:82,child:Stack(clipBehavior:Clip.none,children:[
        Positioned(left:12,right:12,top:26,height:30,child:CustomPaint(painter:_RampPainter(widget.ramp))),
        for(final alpha in (widget.colorOnly?[false]:[true,false]))...[
          Positioned(left:12,right:12,top:alpha?0:56,height:26,child:GestureDetector(key:ValueKey(alpha?'opacity-track':'color-track'),behavior:HitTestBehavior.opaque,onTapUp:widget.enabled?(d)=>insert(alpha,d.localPosition.dx/width):null,child:const SizedBox.expand())),
          for(var j=0;j<row(alpha).length;j++)Positioned(left:width*row(alpha)[j][0],top:alpha?0:56,width:24,height:26,child:GestureDetector(
            key:ValueKey('stop-$alpha-$j'),behavior:HitTestBehavior.opaque,
            onTap:widget.enabled?()=>select(alpha,j):null,
            onDoubleTap:widget.enabled&&!alpha?()=>editColor(j):null,
            onSecondaryTapUp:widget.enabled?(d)=>menu(alpha,j,d.globalPosition):null,
            onLongPressStart:widget.enabled?(d)=>menu(alpha,j,d.globalPosition):null,
            onHorizontalDragStart:widget.enabled?(_){dragBeforeColors=copy(widget.ramp.colors);dragBeforeOpacity=copy(widget.ramp.opacities);select(alpha,j);}:null,
            onHorizontalDragUpdate:widget.enabled?(d)=>move(alpha,j,((context.findRenderObject() as RenderBox).globalToLocal(d.globalPosition).dx-12)/width):null,
            onHorizontalDragEnd:(_){dragBeforeColors=null;dragBeforeOpacity=null;},onHorizontalDragCancel:cancelDrag,
            child:CustomPaint(painter:_StopPainter(alpha,alpha?Color.fromARGB(255,(255*row(alpha)[j][1]).round(),(255*row(alpha)[j][1]).round(),(255*row(alpha)[j][1]).round()):Color(0xff000000|row(alpha)[j][1].toInt()),opacity==alpha&&i==j,Theme.of(context).colorScheme.primary)))),
        ],
      ]));}),
      Row(children:[Expanded(child:Text(opacity?avsMessage822(context,'gui.69018d5c1e86206e'):avsMessage822(context,'gui.6cb0c052619cc3d0'))),IconButton(tooltip:avsMessage822(context,'gui.850bc88102b8b34d'),onPressed:widget.enabled&&values.length>2&&(!widget.colorOnly||i>0&&i<values.length-1)?()=>remove(opacity,i):null,icon:const Icon(Icons.delete_outline))]),
      Text(avsFormat822(context,'format.4508f5f7e3a05f5d',{'v1': ((v[0] * 100).toStringAsFixed(1)).toString()})),Slider(value:v[0],onChanged:widget.enabled&&(!widget.colorOnly||i>0&&i<values.length-1)?(x)=>move(opacity,i,x):null),
      if(!widget.colorOnly&&i<values.length-1)...[Row(children:[Expanded(child:Text(avsFormat822(context,'format.cf6d6790808a74b5',{'v1': ((PhotoGradientRamp.midpoint(v) * 100).round()).toString()}))),TextButton(onPressed:widget.enabled?()=>setMidpoint(opacity,i,.5):null,child:const Text('50%'))]),Slider(key:const ValueKey('gradient-midpoint'),min:.01,max:.99,value:PhotoGradientRamp.midpoint(v),onChanged:widget.enabled?(x)=>setMidpoint(opacity,i,x):null)],
      if(opacity)...[Text(avsFormat822(context,'format.bc82e2b0f3f6ed18',{'v1': ((v[1] * 100).round()).toString()})),Slider(value:v[1],onChanged:widget.enabled?(x)=>setValue(true,i,x):null)]else OutlinedButton.icon(onPressed:widget.enabled?()=>editColor(i):null,icon:Container(width:20,height:18,color:Color(0xff000000|v[1].toInt())),label:Text('#${v[1].toInt().toRadixString(16).padLeft(6,'0').toUpperCase()}')),
      Text(widget.colorOnly?avsMessage822(context,'gui.1507f7ef81f0c183'):avsMessage822(context,'gui.acfd996afc2a602f'),style:const TextStyle(fontSize:11)),
    ]);
  }
}
class _RampPainter extends CustomPainter{
  _RampPainter(this.ramp);final PhotoGradientRamp ramp;
  @override void paint(Canvas canvas,Size size){
    const tile=6.0;final bounds=Offset.zero&size;canvas.save();canvas.clipRect(bounds);
    for(double y=0;y<size.height;y+=tile){for(double x=0;x<size.width;x+=tile){canvas.drawRect(Rect.fromLTWH(x,y,tile,tile),Paint()..color=(((x/tile).floor()+(y/tile).floor()).isEven?const Color(0xffdddddd):const Color(0xff999999)));}}
    final count=math.max(2,size.width.ceil());for(var j=0;j<count;j++){final t=j/(count-1);canvas.drawRect(Rect.fromLTWH(j*size.width/count,0,size.width/count+.3,size.height),Paint()..color=Color((255*ramp.opacity(t)).round()<<24|ramp.rgb(t)));}
    canvas.restore();canvas.drawRect(bounds,Paint()..style=PaintingStyle.stroke..color=Colors.grey);
  }
  @override bool shouldRepaint(covariant _RampPainter oldDelegate)=>true;
}
class _StopPainter extends CustomPainter{
  _StopPainter(this.alpha,this.color,this.selected,this.accent);final bool alpha,selected;final Color color,accent;
  @override void paint(Canvas c,Size s){final p=Path();if(alpha){p.moveTo(5,4);p.lineTo(19,4);p.lineTo(19,17);p.lineTo(12,24);p.lineTo(5,17);}else{p.moveTo(12,2);p.lineTo(19,9);p.lineTo(19,22);p.lineTo(5,22);p.lineTo(5,9);}p.close();c.drawPath(p,Paint()..color=color);c.drawPath(p,Paint()..color=(selected?accent:Colors.grey)..style=PaintingStyle.stroke..strokeWidth=(selected?2.5:1));}
  @override bool shouldRepaint(covariant _StopPainter oldDelegate)=>true;
}
