import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'puppet_document.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_keys609.dart';

/// Grid control geometry in the same fixed world frame as the model painter.
class PuppetGridFrame613 {
  PuppetGridFrame613(this.node,this.size,List<double> world){
    if(world.isEmpty||size.isEmpty)throw const FormatException('Grid表示範囲なし');
    var x0=world[0],x1=x0,y0=world[1],y1=y0;
    for(var i=0;i<world.length;i+=2){x0=math.min(x0,world[i]);x1=math.max(x1,world[i]);y0=math.min(y0,world[i+1]);y1=math.max(y1,world[i+1]);}
    center=Offset((x0+x1)/2,(y0+y1)/2);
    scale=math.min(math.max(1.0,size.width-20)/math.max(1e-9,x1-x0),math.max(1.0,size.height-20)/math.max(1e-9,y1-y0));
  }
  final PuppetPart node;final Size size;late final Offset center;late final double scale;
  Offset screen(double x,double y){final m=node.matrix;return (Offset(m[0]*x+m[2]*y+m[4],m[1]*x+m[3]*y+m[5])-center)*scale+size.center(Offset.zero);}
  Offset localDelta(Offset delta){final (x,y)=PuppetGridDeformer612.inverse(node.matrix,delta.dx/scale,delta.dy/scale,vector:true);return Offset(x,y);}
  int? hit(List<double> xy,Offset point){int? found;var best=144.0;for(var i=0;i<xy.length;i+=2){final d=(screen(xy[i],xy[i+1])-point).distanceSquared;if(d<best){best=d;found=i~/2;}}return found;}
  static List<double> world(PuppetDocument doc)=>[for(final p in doc.parts.where((p)=>p.mesh!=null))...p.worldVertices];
}
class PuppetGridEdit613 {
  static List<double> points(PuppetGridDeformer612 grid,List<double> offsets){if(offsets.length!=grid.coordinateCount)throw const FormatException('Grid変形サイズ不正');var i=0;return [for(final y in grid.y)for(final x in grid.x)...[x+offsets[i++],y+offsets[i++]]];}
  static PuppetDocument move(PuppetDocument doc,PuppetKey609 key,int part,int vertex,Offset delta){final values=key.resolvedOffsets685(doc,part);if(vertex<0||vertex>=values.length~/2)throw const FormatException('Grid頂点不正');values[vertex*2]+=delta.dx;values[vertex*2+1]+=delta.dy;return key.write(doc,part,values);}
}
/// The temporary drag only draws a control lattice. Authored offsets and the
/// rendered child pose are committed once, after pointer release.
class PuppetGridOverlay613 extends StatefulWidget {
  const PuppetGridOverlay613({super.key,required this.node,required this.framing,required this.grid,required this.offsets,required this.editable,required this.onMove,required this.onError});
  final PuppetPart node;final PuppetDocument framing;final PuppetGridDeformer612 grid;final List<double> offsets;final bool editable;final void Function(int,Offset) onMove;final ValueChanged<Object> onError;
  @override State<PuppetGridOverlay613> createState()=>_PuppetGridOverlay613State();
}
class _PuppetGridOverlay613State extends State<PuppetGridOverlay613>{
  int? selected,drag;Offset? down;Offset delta=Offset.zero;PuppetGridFrame613? frozen;
  void reset(){drag=null;down=null;delta=Offset.zero;frozen=null;}
  @override void didUpdateWidget(covariant PuppetGridOverlay613 old){super.didUpdateWidget(old);if(!widget.editable||old.node.raw['uuid']!=widget.node.raw['uuid']||old.offsets.length!=widget.offsets.length){selected=null;reset();}}
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(ctx,c){final world=PuppetGridFrame613.world(widget.framing);if(world.isEmpty||c.maxWidth<1||c.maxHeight<1)return const SizedBox.shrink();final frame=frozen??PuppetGridFrame613(widget.node,Size(c.maxWidth,c.maxHeight),world);final points=PuppetGridEdit613.points(widget.grid,widget.offsets);final i=drag;if(i!=null){points[i*2]+=delta.dx;points[i*2+1]+=delta.dy;}
    return GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:widget.editable?(d)=>setState(()=>selected=frame.hit(points,d.localPosition)):null,onPanDown:widget.editable?(d)=>down=d.localPosition:null,onPanStart:widget.editable?(d){final start=down??d.localPosition;final hit=frame.hit(points,start);if(hit==null)return;try{final v=frame.localDelta(d.localPosition-start);setState((){selected=hit;drag=hit;frozen=frame;delta=v;});}catch(e){widget.onError(e);}}:null,onPanUpdate:widget.editable?(d){if(drag==null)return;try{final v=frame.localDelta(d.delta);setState(()=>delta+=v);}catch(e){setState(reset);widget.onError(e);}}:null,onPanEnd:widget.editable?(_){final n=drag,v=delta;setState(reset);if(n!=null&&v!=Offset.zero)widget.onMove(n,v);}:null,onPanCancel:()=>setState(reset),child:CustomPaint(painter:_GridPaint613(frame,points,widget.grid.x.length,widget.grid.y.length,selected,Theme.of(context).colorScheme.primary),child:const SizedBox.expand()));});
}
class _GridPaint613 extends CustomPainter {
  _GridPaint613(this.frame,this.points,this.cols,this.rows,this.selected,this.color);
  final PuppetGridFrame613 frame;final List<double> points;final int cols,rows;final int? selected;final Color color;
  @override void paint(Canvas c,Size size){final line=Paint()..color=color..strokeWidth=1.2;Offset p(int i)=>frame.screen(points[i*2],points[i*2+1]);for(var y=0;y<rows;y++){for(var x=0;x<cols;x++){final i=y*cols+x;if(x+1<cols)c.drawLine(p(i),p(i+1),line);if(y+1<rows)c.drawLine(p(i),p(i+cols),line);c.drawCircle(p(i),i==selected?5:3,Paint()..color=i==selected?Colors.orange:color);}}}
  @override bool shouldRepaint(covariant _GridPaint613 old)=>true;
}
