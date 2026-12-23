import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'core.dart';
import 'deck_diagram564.dart';
import 'preview_geometry.dart';

/// A boundary drag only redistributes the two adjacent cells, preserving the
/// whole table extent and every other cell's weight. The Core accepts .01..10000.
List<double> deckDragBoundary576(List<double> original,int boundary,double fraction){
 if(boundary<1||boundary>=original.length||!fraction.isFinite)return List<double>.of(original);
 final total=original.fold<double>(0,(a,b)=>a+b),pair=original[boundary-1]+original[boundary];
 final low=math.max(.01,pair-10000),high=math.min(10000.0,pair-.01);
 final a=(original[boundary-1]+fraction*total).clamp(low,high).toDouble();
 final out=List<double>.of(original);out[boundary-1]=a;out[boundary]=(pair-a).clamp(.01,10000.0).toDouble();return out;
}

/// Shared preview geometry: top and left handles follow the table's rotation,
/// independent from the common transform handles. Only a release commits.
class DeckTableHandles576 extends StatefulWidget{
 const DeckTableHandles576({super.key,required this.recipe,required this.visual,required this.revision,required this.epoch,required this.onPatch});
 final Json recipe,visual;final int revision;final Object? epoch;final ValueChanged<Json> onPatch;
 @override State<DeckTableHandles576> createState()=>_DeckTableHandles576State();
}
class _DeckTableHandles576State extends State<DeckTableHandles576>{
 bool? horizontal;int? boundary;List<double>? initial,draft;double distance=0;int? startRevision;Object? startEpoch;
 void clear(){horizontal=null;boundary=null;initial=null;draft=null;distance=0;}
 @override void didUpdateWidget(covariant DeckTableHandles576 old){super.didUpdateWidget(old);if(old.revision!=widget.revision||old.epoch!=widget.epoch)clear();}
 @override Widget build(BuildContext context)=>LayoutBuilder(builder:(_,box){
  final rows=deckTable564(widget.recipe),columns=deckTableWeights575(widget.recipe,'columnWeights575',rows.first.length),heights=deckTableWeights575(widget.recipe,'rowWeights575',rows.length);
  final size=Size((widget.recipe['w'] as num).toDouble(),(widget.recipe['h'] as num).toDouble());
  final g=PreviewGeometry(Size(box.maxWidth,box.maxHeight),size,widget.visual['transform'] as Json),w=g.fitted.width*g.scaleX,h=g.fitted.height*g.scaleY;
  if(w<40||h<40)return const SizedBox.shrink();
  Offset at(double x,double y)=>g.center+g.rotate(Offset(x-w/2,y-h/2));
  final xe=deckTableEdges575(horizontal==true&&draft!=null?draft!:columns,w),ye=deckTableEdges575(horizontal==false&&draft!=null?draft!:heights,h);
  Widget handle(bool col,int i,Offset point)=>Positioned(key:ValueKey('table-boundary-$col-$i'),left:point.dx-9,top:point.dy-9,width:18,height:18,child:MouseRegion(cursor:col?SystemMouseCursors.resizeColumn:SystemMouseCursors.resizeRow,child:GestureDetector(behavior:HitTestBehavior.opaque,onPanStart:(_){setState((){horizontal=col;boundary=i;initial=List<double>.of(col?columns:heights);draft=List<double>.of(initial!);distance=0;startRevision=widget.revision;startEpoch=widget.epoch;});},onPanUpdate:(d){if(initial==null||horizontal!=col||boundary!=i)return;final local=Offset(d.delta.dx*math.cos(g.radians)+d.delta.dy*math.sin(g.radians),-d.delta.dx*math.sin(g.radians)+d.delta.dy*math.cos(g.radians));setState((){distance+=col?local.dx:local.dy;draft=deckDragBoundary576(initial!,i,distance/(col?w:h));});},onPanCancel:()=>setState(clear),onPanEnd:(_){final next=draft,old=initial,valid=startRevision==widget.revision&&startEpoch==widget.epoch;setState(clear);if(valid&&next!=null&&old!=null&&List.generate(next.length,(j)=>(next[j]-old[j]).abs()).any((d)=>d>1e-9))widget.onPatch({(col?'columnWeights575':'rowWeights575'):next});},child:Tooltip(message:col?avsMessage822(context,'gui.12214e98689246b5'):avsMessage822(context,'gui.e938525fd0df502e'),child:Center(child:Container(width:10,height:10,decoration:BoxDecoration(color:Colors.cyanAccent,border:Border.all(color:Colors.black54),shape:BoxShape.circle)))))));
  // Skip tightly spaced handles rather than intercepting unrelated transform gestures.
  List<int> visible(List<double> edges,bool col){final out=<int>[];for(var i=1;i<edges.length-1;i++){if(horizontal==col&&boundary==i){out.add(i);continue;}if(edges[i]<19||edges.last-edges[i]<19)continue;if(out.isEmpty||edges[i]-edges[out.last]>=19)out.add(i);}return out;}
  return Stack(clipBehavior:Clip.hardEdge,children:[
   if(draft!=null&&boundary!=null)Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_BoundaryGuide576(horizontal==true?at(xe[boundary!],0):at(0,ye[boundary!]),horizontal==true?at(xe[boundary!],h):at(w,ye[boundary!]))))),
   for(final i in visible(xe,true))handle(true,i,at(xe[i],0)),for(final i in visible(ye,false))handle(false,i,at(0,ye[i])),
  ]);
 });
}
class _BoundaryGuide576 extends CustomPainter{
 _BoundaryGuide576(this.a,this.b);final Offset a,b;
 @override void paint(Canvas canvas,Size size)=>canvas.drawLine(a,b,Paint()..color=Colors.cyanAccent..strokeWidth=2);
 @override bool shouldRepaint(covariant _BoundaryGuide576 old)=>old.a!=a||old.b!=b;
}
