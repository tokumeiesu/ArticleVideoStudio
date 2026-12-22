import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'core.dart';
import 'puppet_pose606.dart';

/// Uses the same sampled parameter values as the animation evaluator. Editing
/// is a vertical key-value gesture; time edits remain in the existing timeline.
class PuppetAnimCurve645 extends StatefulWidget {
  const PuppetAnimCurve645({super.key,required this.keys,required this.length,required this.range,required this.frame,required this.selected,required this.sample,required this.onSelect,required this.onCommit});
  final List<Json> keys;
  final int length,frame;
  final int? selected;
  final PuppetAxis606 range;
  final double Function(double) sample;
  final ValueChanged<int> onSelect;
  final void Function(int,double) onCommit;
  static const pad=18.0;
  static double xAt(double frame,double width,int length)=>pad+frame/(length>1?length-1:1)*(width-2*pad).clamp(1.0,double.infinity);
  static double yAt(double value,double height,PuppetAxis606 range)=>pad+(1-range.normalized(value))*(height-2*pad).clamp(1.0,double.infinity);
  static double valueAt(double y,double height,PuppetAxis606 range)=>range.value((1-(y-pad)/(height-2*pad).clamp(1.0,double.infinity)).clamp(0.0,1.0).toDouble());
  @override State<PuppetAnimCurve645> createState()=>_PuppetAnimCurve645State();
}
class _PuppetAnimCurve645State extends State<PuppetAnimCurve645>{
  int? dragging; double? pending;
  int? hit(Offset p,Size size){int? best;double distance=100;
    for(final k in widget.keys){final f=k['frame'] as int,v=(k['value'] as num).toDouble();final d=(p-Offset(PuppetAnimCurve645.xAt(f.toDouble(),size.width,widget.length),PuppetAnimCurve645.yAt(v,size.height,widget.range))).distanceSquared;if(d<distance){distance=d;best=f;}}return best;
  }
  @override Widget build(BuildContext context)=>SizedBox(height:170,child:LayoutBuilder(builder:(context,c){final size=Size(c.maxWidth,c.maxHeight),colors=Theme.of(context).colorScheme;
    return GestureDetector(behavior:HitTestBehavior.opaque,dragStartBehavior:DragStartBehavior.down,
      onTapUp:(e){final f=hit(e.localPosition,size);if(f!=null)widget.onSelect(f);},
      onVerticalDragStart:(e){final f=hit(e.localPosition,size);if(f==null)return;widget.onSelect(f);setState((){dragging=f;pending=(widget.keys.firstWhere((k)=>k['frame']==f)['value'] as num).toDouble();});},
      onVerticalDragUpdate:(e){if(dragging!=null)setState(()=>pending=PuppetAnimCurve645.valueAt(e.localPosition.dy,size.height,widget.range));},
      onVerticalDragCancel:()=>setState((){dragging=null;pending=null;}),
      onVerticalDragEnd:(_){final f=dragging,v=pending;setState((){dragging=null;pending=null;});if(f!=null&&v!=null&&v!=(widget.keys.firstWhere((k)=>k['frame']==f)['value'] as num).toDouble())widget.onCommit(f,v);},
      child:CustomPaint(painter:_CurvePainter645(widget,colors,dragging,pending),size:size));
  }));
}
class _CurvePainter645 extends CustomPainter{
  _CurvePainter645(this.w,this.colors,this.dragging,this.pending);
  final PuppetAnimCurve645 w;final ColorScheme colors;final int? dragging;final double? pending;
  @override void paint(Canvas canvas,Size size){
    double x(double f)=>PuppetAnimCurve645.xAt(f,size.width,w.length);
    double y(double v)=>PuppetAnimCurve645.yAt(v,size.height,w.range);
    canvas.save();canvas.clipRect(Offset.zero&size);
    final grid=Paint()..color=colors.outlineVariant..strokeWidth=1;
    for(var i=0;i<=4;i++){final yy=y(w.range.value(i/4));canvas.drawLine(Offset(x(0),yy),Offset(x((w.length-1).toDouble()),yy),grid);}
    for(var i=0;i<=8;i++){final xx=x((w.length-1)*i/8);canvas.drawLine(Offset(xx,y(w.range.min)),Offset(xx,y(w.range.max)),grid);}
    // Fixed display sample budget. Include actual key times and left limits so
    // short segments and discontinuities are not hidden by uniform sampling.
    final fs=<double>{for(var i=0;i<=320;i++)(w.length-1)*i/320};
    for(final k in w.keys){final f=(k['frame'] as int).toDouble();fs.add(f);if(f>0)fs.add(f-1e-6);if(f<w.length-1)fs.add(f+1e-6);}
    final sorted=fs.toList()..sort();final path=Path();var first=true;
    for(final f in sorted){final yy=y(w.sample(f));if(first){path.moveTo(x(f),yy);first=false;}else{path.lineTo(x(f),yy);}}
    canvas.drawPath(path,Paint()..color=colors.primary..strokeWidth=2..style=PaintingStyle.stroke);
    canvas.drawLine(Offset(x(w.frame.toDouble()),y(w.range.min)),Offset(x(w.frame.toDouble()),y(w.range.max)),Paint()..color=colors.tertiary..strokeWidth=1.5);
    for(final k in w.keys){final f=k['frame'] as int;final selected=f==w.selected;final v=(k['value'] as num).toDouble();canvas.drawCircle(Offset(x(f.toDouble()),y(v)),selected?5:3,Paint()..color=selected?colors.tertiary:colors.primary);}
    if(dragging!=null&&pending!=null){canvas.drawCircle(Offset(x(dragging!.toDouble()),y(pending!)),6,Paint()..color=colors.tertiary..style=PaintingStyle.stroke..strokeWidth=2);}
    canvas.restore();
  }
  @override bool shouldRepaint(covariant _CurvePainter645 oldDelegate)=>true;
}
/// Monotonic elapsed-time playback, independent of GUI timer jitter.
class PuppetAnimClock645 {
  static int frameAt(int start,double elapsed,double timestep,int length,{required bool loop}){
    if(length<1||start<0||start>=length||!elapsed.isFinite||elapsed<0||!timestep.isFinite||timestep<=0)throw const FormatException('Animation clock');
    final f=start+(elapsed/timestep).floor();return loop?f%length:f.clamp(0,length-1).toInt();
  }
}
