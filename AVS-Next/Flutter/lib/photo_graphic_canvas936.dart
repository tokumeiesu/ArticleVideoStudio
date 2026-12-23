import 'avs_language822.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'photo_graphic930.dart';
import 'color_circle.dart';

class PhotoGraphicCanvas936 extends ChangeNotifier {
 PhotoGraphicCanvas936(this.g,this.folder,this.target,this.revision,this.epoch,this.valid,this.commit,this.close);
 PhotoGraphic930 g;
 final String folder;final String? target;final int revision,epoch;
 final bool Function() valid;final Future<void> Function(PhotoGraphic930) commit;
 final void Function(PhotoGraphicCanvas936) close;
 bool live=true,busy=false,movePoint=false;
 String error='';
 void update(PhotoGraphic930 n){if(!live||busy)return;g=n;notifyListeners();}
 void end(){live=false;close(this);}
 Future<void> apply()async{
   if(!live||busy||!valid()||!g.valid)return;
   busy=true;error='';notifyListeners();
   try{await commit(g);if(live)end();}
   catch(e){if(live)error=e.toString();}
   finally{if(live){busy=false;notifyListeners();}}
 }
}
class PhotoGraphicBar936 extends StatefulWidget{
 const PhotoGraphicBar936(this.model,{super.key});
 final PhotoGraphicCanvas936 model;
 @override State<PhotoGraphicBar936> createState()=>_PhotoGraphicBar936State();
}
class _PhotoGraphicBar936State extends State<PhotoGraphicBar936>{
 late final text=TextEditingController(text:widget.model.g.text);
 @override void dispose(){text.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:widget.model,builder:(context,_){
  final s=widget.model;final g=s.g;final textTool=g.kind=='text';
  return Focus(onKeyEvent:(_,e){if(e is KeyDownEvent&&e.logicalKey==LogicalKeyboardKey.escape&&!s.busy){s.end();return KeyEventResult.handled;}return KeyEventResult.ignored;},child:Material(color:Theme.of(context).colorScheme.surfaceContainerHigh,child:Wrap(spacing:7,crossAxisAlignment:WrapCrossAlignment.center,children:[
   Text(photoGraphicLabels930[g.kind]??g.kind),
   if(textTool)SizedBox(width:200,child:TextField(controller:text,enabled:!s.busy,maxLength:512,decoration: InputDecoration(labelText:avsMessage822(context,'gui.a197a17b5eec3167'),counterText:''),onChanged:(v)=>s.update(g.change(text:v)))),
   IconButton(tooltip:avsMessage822(context,'gui.ffee4722a5be22c8'),icon:Icon(Icons.circle,color:Color(g.color)),onPressed:s.busy?null:()async{final c=await showColorCircle(context,Color(g.color));if(c!=null&&mounted)s.update(s.g.change(color:c.toARGB32()));}),
   SizedBox(width:145,child:Slider(min:textTool ? .01 : .001,max:textTool ? .5 : .1,value:textTool?g.size:g.stroke,label:textTool?'文字サイズ':'線幅',onChanged:s.busy?null:(v)=>s.update(textTool?g.change(size:v):g.change(stroke:v)))),
   if(!textTool)FilterChip(label: Text(avsMessage822(context,'gui.5a6e29c37f760bc3')),selected:g.fill,onSelected:s.busy?null:(v)=>s.update(g.change(fill:v))),
   if(g.kind=='path')...[
    FilterChip(label: Text(avsMessage822(context,'gui.603bc62f3f34e958')),selected:g.closed,onSelected:s.busy?null:(v)=>s.update(g.change(closed:v))),
    IconButton(tooltip:avsMessage822(context,'gui.136d6649e3d8d86b'),isSelected:s.movePoint,onPressed:s.busy?null:()=>setState(()=>s.movePoint=!s.movePoint),icon:const Icon(Icons.open_with)),
    IconButton(tooltip:avsMessage822(context,'gui.6a53ebced35c944e'),onPressed:s.busy||g.anchor.isEmpty?null:()=>s.update(g.change(anchor:g.anchor.take(g.anchor.length-1).toList())),icon:const Icon(Icons.backspace_outlined)),
   ],
   TextButton(onPressed:s.busy?null:s.end,child: Text(avsMessage822(context,'gui.deb260969b477951'))),
   FilledButton.tonal(onPressed:s.busy||!g.valid?null:()=>unawaited(s.apply()),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc'))),
   if(s.error.isNotEmpty)Text(s.error),
  ])));
 });
}

class PhotoGraphicOverlay936 extends StatefulWidget {
 const PhotoGraphicOverlay936(this.model,this.normal,this.display,{super.key});
 final PhotoGraphicCanvas936 model;
 final Offset Function(Offset) normal,display;
 @override State<PhotoGraphicOverlay936> createState()=>_PhotoGraphicOverlay936State();
}
class _PhotoGraphicOverlay936State extends State<PhotoGraphicOverlay936>{
 final focus=FocusNode(); int? drag;Offset? start;
 @override void dispose(){focus.dispose();super.dispose();}
 Offset clamp(Offset a,[double lo=0,double hi=1])=>Offset(a.dx.clamp(lo,hi),a.dy.clamp(lo,hi));
 bool inside(Offset a)=>a.dx>=0&&a.dx<=1&&a.dy>=0&&a.dy<=1;
 int? nearest(Offset p){
   final a=widget.model.g.anchor;
   for(int i=a.length-1;i>=0;i--){if((widget.display(a[i].p)-p).distance<=14)return i;}return null;
 }
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:widget.model,builder:(context,_){
  final s=widget.model;final g=s.g;
  return Focus(focusNode:focus,autofocus:true,onKeyEvent:(_,e){
   if(e is! KeyDownEvent)return KeyEventResult.ignored;
   if(e.logicalKey==LogicalKeyboardKey.escape&&!s.busy){s.end();return KeyEventResult.handled;}
   if(e.logicalKey==LogicalKeyboardKey.enter){unawaited(s.apply());return KeyEventResult.handled;}
   return KeyEventResult.ignored;
  },child:GestureDetector(behavior:HitTestBehavior.opaque,dragStartBehavior:DragStartBehavior.down,
   onTapUp:s.busy?null:(e){
     focus.requestFocus();final q=widget.normal(e.localPosition);if(!inside(q))return;
     if(g.kind=='text'){s.update(g.change(anchor:[photoAnchor930(q)]));}
     if(g.kind=='path'&&nearest(e.localPosition)==null&&g.anchor.length<48){s.update(g.change(anchor:[...g.anchor,photoAnchor930(q)]));}
   },
   onPanStart:s.busy?null:(e){
     focus.requestFocus();start=null;drag=null;
     final q=widget.normal(e.localPosition);if(!inside(q))return;start=q;
     if(g.kind=='path'){
        final i=nearest(e.localPosition);
        if(i!=null){drag=i;}else if(g.anchor.length<48){drag=g.anchor.length;s.update(g.change(anchor:[...g.anchor,photoAnchor930(q)]));}
     }else if(g.kind=='text'){s.update(g.change(anchor:[photoAnchor930(q)]));}
     else{s.update(g.change(anchor:[photoAnchor930(q),photoAnchor930(q)]));}
   },
   onPanUpdate:s.busy?null:(e){
     final origin=start;if(origin==null)return;
     final current=s.g,q=clamp(widget.normal(e.localPosition));
     if(current.kind=='path'){
       final i=drag;if(i==null)return;
       final a=current.anchor[i],h=clamp(widget.normal(e.localPosition),-1,2),v=List<PhotoAnchor930>.of(current.anchor);
       if(s.movePoint){final delta=q-a.p;v[i]=(p:q,incoming:clamp(a.incoming+delta,-1,2),outgoing:clamp(a.outgoing+delta,-1,2));}
       else{v[i]=(p:a.p,incoming:clamp(a.p*2-h,-1,2),outgoing:h);}
       s.update(current.change(anchor:v));
     }else if(current.kind=='text'){s.update(current.change(anchor:[photoAnchor930(q)]));}
     else{s.update(current.change(anchor:[photoAnchor930(origin),photoAnchor930(q)]));}
   },
   onPanEnd:(_){start=null;drag=null;},onPanCancel:(){start=null;drag=null;},
   child:CustomPaint(painter:_GraphicPainter936(g,widget.display),size:Size.infinite),
  ));
 });
}
class _GraphicPainter936 extends CustomPainter{
 _GraphicPainter936(this.g,this.display);
 final PhotoGraphic930 g;final Offset Function(Offset) display;
 @override void paint(Canvas c,Size size){
   final a=display(Offset.zero),x=display(const Offset(1,0))-a,y=display(const Offset(0,1))-a;
   final w=x.distance,h=y.distance;if(w<1||h<1)return;
   c.save();
   c.translate(a.dx,a.dy);c.rotate(x.direction);
   final reflection=x.dx*y.dy-x.dy*y.dx<0;c.scale(1,reflection?-1:1);
   paintPhotoGraphic930(c,Size(w,h),g);
   c.restore();
   final points=Paint()..color=Colors.lightBlueAccent..strokeWidth=1.3;
   for(final v in g.anchor){
     final p=display(v.p);
     if(g.kind=='path'){
       final i=display(v.incoming),o=display(v.outgoing);
       c.drawLine(i,o,points);c.drawCircle(i,2.5,points);c.drawCircle(o,2.5,points);
     }
     c.drawCircle(p,4,points);
   }
 }
 @override bool shouldRepaint(_GraphicPainter936 old)=>true;
}
