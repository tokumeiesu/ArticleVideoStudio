import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'puppet_document.dart';

/// Fixed framing and inverse affine mapping for direct vertex editing.
class PuppetMeshFrame609 {
  PuppetMeshFrame609(this.part,this.size,{List<double>? sceneWorld}){final v=sceneWorld??part.worldVertices;if(v.isEmpty)throw const FormatException('empty mesh');var x0=v[0],x1=v[0],y0=v[1],y1=v[1];for(var i=0;i<v.length;i+=2){x0=math.min(x0,v[i]);x1=math.max(x1,v[i]);y0=math.min(y0,v[i+1]);y1=math.max(y1,v[i+1]);}center=Offset((x0+x1)/2,(y0+y1)/2);scale=math.min(math.max(1.0,size.width-(sceneWorld==null?32:20))/math.max(1e-9,x1-x0),math.max(1.0,size.height-(sceneWorld==null?32:20))/math.max(1e-9,y1-y0));}
  final PuppetPart part;final Size size;late final Offset center;late final double scale;
  Offset screen(double x,double y){final m=part.matrix;return (Offset(m[0]*x+m[2]*y+m[4],m[1]*x+m[3]*y+m[5])-center)*scale+size.center(Offset.zero);}
  Offset localDelta(Offset delta){final m=part.matrix,d=m[0]*m[3]-m[1]*m[2];if(d.abs()<1e-12)throw const FormatException('逆変換できないメッシュ');return Offset((m[3]*delta.dx-m[2]*delta.dy)/d/scale,(-m[1]*delta.dx+m[0]*delta.dy)/d/scale);}
  int? hit(List<double> xy,Offset point,{double radius=13}){int? best;var dist=radius*radius;for(var i=0;i<xy.length;i+=2){final d=(screen(xy[i],xy[i+1])-point).distanceSquared;if(d<=dist){best=i~/2;dist=d;}}return best;}
}
class PuppetMesh609 extends StatefulWidget {
  const PuppetMesh609({super.key,required this.part,required this.vertices,required this.editable,required this.onMove,required this.onError});
  final PuppetPart part;final List<double> vertices;final bool editable;final void Function(int,Offset) onMove;final ValueChanged<Object> onError;
  @override State<PuppetMesh609> createState()=>_PuppetMesh609State();
}
class _PuppetMesh609State extends State<PuppetMesh609>{
  int? selected,drag;Offset? down;Offset delta=Offset.zero;PuppetMeshFrame609? frozen;
  @override void didUpdateWidget(covariant PuppetMesh609 old){super.didUpdateWidget(old);if(old.part.raw['uuid']!=widget.part.raw['uuid']||old.part.vertices.length!=widget.part.vertices.length||!widget.editable){selected=null;drag=null;delta=Offset.zero;frozen=null;}}
  @override Widget build(BuildContext context){return LayoutBuilder(builder:(ctx,c){if(widget.vertices.isEmpty||c.maxWidth<1||c.maxHeight<1)return  Center(child:Text(avsMessage822(context,'gui.0a5fd5f52b6e8213')));final frame=frozen??PuppetMeshFrame609(widget.part,Size(c.maxWidth,c.maxHeight));final xy=List<double>.of(widget.vertices);if(drag!=null){xy[drag!*2]+=delta.dx;xy[drag!*2+1]+=delta.dy;}
    return GestureDetector(behavior:HitTestBehavior.opaque,onTapDown:(d)=>setState(()=>selected=frame.hit(xy,d.localPosition)),onPanDown:widget.editable?(d){down=d.localPosition;}:null,onPanStart:widget.editable?(d){final i=frame.hit(xy,down??d.localPosition);if(i==null)return;setState((){selected=i;drag=i;delta=Offset.zero;frozen=frame;});}:null,onPanUpdate:widget.editable?(d){if(drag==null)return;try{final local=frame.localDelta(d.delta);setState(()=>delta+=local);}catch(e){setState((){drag=null;delta=Offset.zero;frozen=null;});widget.onError(e);}}:null,onPanEnd:widget.editable?(_){final i=drag,v=delta;setState((){drag=null;delta=Offset.zero;frozen=null;});if(i!=null&&v!=Offset.zero)widget.onMove(i,v);}:null,onPanCancel:(){setState((){drag=null;delta=Offset.zero;frozen=null;});},child:CustomPaint(painter:_MeshPaint609(frame,xy,selected,Theme.of(context).colorScheme.primary),child:const SizedBox.expand()));});}
}
class _MeshPaint609 extends CustomPainter {
  _MeshPaint609(this.frame,this.xy,this.selected,this.color);final PuppetMeshFrame609 frame;final List<double> xy;final int? selected;final Color color;
  @override void paint(Canvas c,Size s){Offset p(int i)=>frame.screen(xy[i*2],xy[i*2+1]);final idx=frame.part.indices,line=Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=1;for(var i=0;i<idx.length;i+=3){final a=p(idx[i]),b=p(idx[i+1]),d=p(idx[i+2]);c.drawPath(Path()..moveTo(a.dx,a.dy)..lineTo(b.dx,b.dy)..lineTo(d.dx,d.dy)..close(),line);}for(var i=0;i<xy.length~/2;i++){c.drawCircle(p(i),i==selected?5:3,Paint()..color=i==selected?Colors.orange:color);}}
  @override bool shouldRepaint(covariant _MeshPaint609 old)=>true;
}
