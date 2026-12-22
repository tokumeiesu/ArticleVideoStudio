import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'puppet_anim_batch646.dart';

/// Shared frame mapping for all rows. Large animations remain bounded in width;
/// the exact frame input in the parent editor remains available at every zoom.
class PuppetAnimTracks644 extends StatefulWidget {
  const PuppetAnimTracks644({super.key,required this.lanes,required this.parameters,
    required this.length,required this.frame,required this.parameter,required this.axis,
    required this.selected,required this.onSelect,required this.onMove,required this.zoom,
    this.batch=const <PuppetKey646>{},this.batchMode=false});
  final List<Json> lanes,parameters;
  final int length,frame,parameter,axis;
  final int? selected;
  final double zoom;
  final Set<PuppetKey646> batch;final bool batchMode;
  final void Function(int parameter,int axis,int frame,bool key) onSelect;
  final void Function(int parameter,int axis,int from,int to) onMove;
  static int frameAt(double x,double width,int length){
    if(length<=1)return 0;
    return ((x-12)/(math.max(1.0,width-24))*(length-1)).round().clamp(0,length-1).toInt();
  }
  static double xAt(int frame,double width,int length)=>12+frame/math.max(1,length-1)*math.max(1.0,width-24);
  static int? nearest(List<int> frames,double x,double width,int length){
    if(frames.isEmpty)return null;
    final f=frameAt(x,width,length);var lo=0,hi=frames.length;
    while(lo<hi){final m=(lo+hi)~/2;if(frames[m]<f){lo=m+1;}else{hi=m;}}
    int? best;double distance=13;
    for(final i in [lo-1,lo]){if(i<0||i>=frames.length)continue;final d=(xAt(frames[i],width,length)-x).abs();if(d<distance){best=frames[i];distance=d;}}
    return best;
  }
  @override State<PuppetAnimTracks644> createState()=>_PuppetAnimTracks644State();
}
class _PuppetAnimTracks644State extends State<PuppetAnimTracks644>{
  final scroll=ScrollController();
  @override void dispose(){scroll.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    final w=widget,lanes=w.lanes,parameters=w.parameters,length=w.length,frame=w.frame,parameter=w.parameter,axis=w.axis,selected=w.selected;
    if(lanes.isEmpty)return const SizedBox(height:44,child:Center(child:Text('No lanes — add a key below')));
    final colors=Theme.of(context).colorScheme;
    final marks=<(int,int),Set<int>>{};
    if(w.batchMode){for(final k in w.batch){marks.putIfAbsent((k.$1,k.$2),()=> <int>{}).add(k.$3);}}
    return SizedBox(height:176,child:LayoutBuilder(builder:(context,c){
      const header=148.0;final width=(math.max(240.0,c.maxWidth-header-16)*w.zoom).clamp(240.0,12000.0).toDouble();
      return Scrollbar(controller:scroll,thumbVisibility:true,child:SingleChildScrollView(controller:scroll,scrollDirection:Axis.horizontal,child:SizedBox(width:header+width,height:168,child:Column(children:[
        Row(children:[const SizedBox(width:header,child:Text('Parameter / Axis')),SizedBox(width:width,height:24,child:GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(d)=>w.onSelect(parameter,axis,PuppetAnimTracks644.frameAt(d.localPosition.dx,width,length),false),child:CustomPaint(painter:_TrackPaint644(length,frame,const [],null,null,null,colors,ruler:true))))]),
        Expanded(child:ListView.builder(primary:false,itemExtent:34,itemCount:lanes.length,itemBuilder:(context,i){
          final l=lanes[i],p=parameters.indexWhere((p)=>p['uuid']==l['uuid']),a=l['target'] as int;
          final active=p==parameter&&a==axis;final marked=marks[(l['uuid'] as int,a)]??const <int>{};final fs=(l['keyframes'] as List).map((k)=>k['frame'] as int).toList();
          return Row(key:ValueKey((l['uuid'],a)),children:[SizedBox(width:header,child:InkWell(onTap:()=>w.onSelect(p,a,frame,false),child:Padding(padding:const EdgeInsets.symmetric(horizontal:6),child:Text('${parameters[p]['name']??p} / ${a==0?'X':'Y'}',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:active?colors.primary:colors.onSurface))))),
            SizedBox(width:width,height:34,child:_TrackRow644(key:ValueKey((l['uuid'],a)),frames:fs,length:length,frame:frame,selected:active&&!w.batchMode?selected:null,marked:marked,width:width,onSelect:(f,k)=>w.onSelect(p,a,f,k),onMove:(f,t)=>w.onMove(p,a,f,t))) ]);
        })),
      ]))));
    }));
  }
}
class _TrackRow644 extends StatefulWidget {
  const _TrackRow644({super.key,required this.frames,required this.length,required this.frame,required this.selected,required this.marked,required this.width,required this.onSelect,required this.onMove});
  final List<int> frames;final int length,frame;final int? selected;final Set<int> marked;final double width;
  final void Function(int,bool) onSelect;final void Function(int,int) onMove;
  @override State<_TrackRow644> createState()=>_TrackRow644State();
}
class _TrackRow644State extends State<_TrackRow644>{
  int? from,to;double dx=0;
  void clear(){setState((){from=null;to=null;dx=0;});}
  @override Widget build(BuildContext context){
    final w=widget;
    return GestureDetector(behavior:HitTestBehavior.opaque,
      onTapUp:(d){final f=PuppetAnimTracks644.nearest(w.frames,d.localPosition.dx,w.width,w.length);w.onSelect(f??PuppetAnimTracks644.frameAt(d.localPosition.dx,w.width,w.length),f!=null);},
      dragStartBehavior:DragStartBehavior.down,
      onHorizontalDragStart:(d){final f=PuppetAnimTracks644.nearest(w.frames,d.localPosition.dx,w.width,w.length);if(f!=null)setState((){from=f;to=f;dx=0;});},
      onHorizontalDragUpdate:(d){if(from==null)return;setState((){dx+=d.delta.dx;to=PuppetAnimTracks644.frameAt(PuppetAnimTracks644.xAt(from!,w.width,w.length)+dx,w.width,w.length);});},
      onHorizontalDragCancel:clear,
      onHorizontalDragEnd:(_){final f=from,t=to;clear();if(f!=null&&t!=null){if(f==t){w.onSelect(f,true);}else{w.onMove(f,t);}}},
      child:CustomPaint(painter:_TrackPaint644(w.length,w.frame,w.frames,w.selected,from,to,Theme.of(context).colorScheme,marked:w.marked)));
  }
}
class _TrackPaint644 extends CustomPainter {
  _TrackPaint644(this.length,this.frame,this.frames,this.selected,this.from,this.to,this.colors,{this.ruler=false,this.marked=const <int>{}});
  final int length,frame;final List<int> frames;final int? selected,from,to;final ColorScheme colors;final bool ruler;final Set<int> marked;
  @override void paint(Canvas canvas,Size size){
    double x(int f)=>PuppetAnimTracks644.xAt(f,size.width,length);
    final paint=Paint()..color=colors.outlineVariant..strokeWidth=1;
    final step=math.max(1,((length-1)/math.max(1,size.width/70)).ceil());
    for(var f=0;f<length;f+=step){canvas.drawLine(Offset(x(f),0),Offset(x(f),size.height),paint);if(ruler){final text=TextPainter(text:TextSpan(text:'$f',style:TextStyle(fontSize:10,color:colors.onSurface)),textDirection:TextDirection.ltr)..layout();text.paint(canvas,Offset(x(f),2));}}
    canvas.drawLine(Offset(0,size.height-1),Offset(size.width,size.height-1),paint);
    paint.color=colors.tertiary;canvas.drawLine(Offset(x(frame),0),Offset(x(frame),size.height),paint);
    void diamond(int f,Color color){final cx=x(f),cy=size.height/2;paint.color=color;canvas.drawPath(Path()..moveTo(cx,cy-6)..lineTo(cx+6,cy)..lineTo(cx,cy+6)..lineTo(cx-6,cy)..close(),paint);}
    int? pixel;for(final f in frames){if(f==selected||f==from||marked.contains(f))continue;final next=x(f).round();if(next==pixel)continue;pixel=next;diamond(f,colors.outline);}
    pixel=null;for(final f in frames){if(f==from||!marked.contains(f))continue;final next=x(f).round();if(next==pixel)continue;pixel=next;diamond(f,colors.primary);}
    if(selected!=null&&selected!=from)diamond(selected!,colors.primary);
    if(from!=null)diamond(from!,colors.outlineVariant);
    if(to!=null)diamond(to!,to!=from&&frames.contains(to)&&!(marked.contains(from)&&marked.contains(to))?colors.error:colors.primary);
  }
  @override bool shouldRepaint(covariant _TrackPaint644 old)=>true;
}
