import 'avs_language822.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'color_circle.dart';

const photoGraphicKey930='photo_graphic930';
const photoGraphicLabels930={'text':'横書き文字','path':'ペン（ベジェパス）','rectangle':'長方形','ellipse':'楕円'};
typedef PhotoAnchor930=({Offset p,Offset incoming,Offset outgoing});
PhotoAnchor930 photoAnchor930(Offset p)=> (p:p,incoming:p,outgoing:p);
class PhotoGraphic930 {
 const PhotoGraphic930({required this.kind,this.text='',this.color=0xffec8255,this.size=.12,this.stroke=.012,this.fill=true,this.closed=false,this.anchor=const []});
 final String kind,text;
 final int color;
 final double size,stroke;
 final bool fill,closed;
 final List<PhotoAnchor930> anchor;
 PhotoGraphic930 change({String? text,int? color,double? size,double? stroke,bool? fill,bool? closed,List<PhotoAnchor930>? anchor})=>
   PhotoGraphic930(kind:kind,text:text??this.text,color:color??this.color,size:size??this.size,stroke:stroke??this.stroke,fill:fill??this.fill,closed:closed??this.closed,anchor:anchor??this.anchor);
 factory PhotoGraphic930.fromMap(Map m){
   Offset xy(List row,int i)=>Offset((row[i] as num).toDouble(),(row[i+1] as num).toDouble());
   return PhotoGraphic930(kind:m['kind'],text:m['text'],color:m['color'],size:(m['size'] as num).toDouble(),stroke:(m['stroke'] as num).toDouble(),fill:m['fill'],closed:m['closed'],
    anchor:[for(final row in m['anchor'] as List)(p:xy(row,0),incoming:xy(row,2),outgoing:xy(row,4))]);
 }
 Map<String,dynamic> toMap()=>{'kind':kind,'text':text,'color':color,'size':size,'stroke':stroke,'fill':fill,'closed':closed,
   'anchor':[for(final a in anchor)[a.p.dx,a.p.dy,a.incoming.dx,a.incoming.dy,a.outgoing.dx,a.outgoing.dy]]};
 bool get valid=>switch(kind){
   'text'=>anchor.length==1&&text.trim().isNotEmpty&&text.runes.length<=512&&!text.contains(String.fromCharCode(0)),
   'path'=>anchor.length>=(closed?3:2)&&anchor.length<=48,
   'rectangle'||'ellipse'=>anchor.length==2&&anchor.first.p.dx!=anchor.last.p.dx&&anchor.first.p.dy!=anchor.last.p.dy,
   _=>false,
 };
}
Path photoGraphicPath930(PhotoGraphic930 g,Size size){
 final path=Path();
 Offset at(Offset o)=>Offset(o.dx*size.width,o.dy*size.height);
 if(g.anchor.isEmpty)return path;
 final start=at(g.anchor.first.p);
 if(g.kind=='path'){
   path.moveTo(start.dx,start.dy);
   void segment(PhotoAnchor930 a,PhotoAnchor930 b){
     final c1=at(a.outgoing),c2=at(b.incoming),p=at(b.p);
     path.cubicTo(c1.dx,c1.dy,c2.dx,c2.dy,p.dx,p.dy);
   }
   for(var i=1;i<g.anchor.length;i++){segment(g.anchor[i-1],g.anchor[i]);}
   if(g.closed&&g.anchor.length>=3){segment(g.anchor.last,g.anchor.first);path.close();}
 }else if(g.anchor.length==2){
   final r=Rect.fromPoints(start,at(g.anchor.last.p));
   if(g.kind=='ellipse'){path.addOval(r);}else{path.addRect(r);}
 }
 return path;
}
void paintPhotoGraphic930(Canvas canvas,Size size,PhotoGraphic930 g){
 final ink=Color(g.color);
 canvas.save();canvas.clipRect(Offset.zero&size);
 if(g.kind=='text'){
   if(g.anchor.isEmpty||g.text.trim().isEmpty){canvas.restore();return;}
   final anchor=g.anchor.first.p, p=Offset(anchor.dx*size.width,anchor.dy*size.height);
   final text=TextPainter(text:TextSpan(text:g.text,style:TextStyle(color:ink,fontSize:g.size*size.shortestSide)),textDirection:TextDirection.ltr);
   try{text.layout(maxWidth:math.max(1,size.width-p.dx));text.paint(canvas,p);}finally{text.dispose();}
 }else if(g.anchor.length>=2){
   final path=photoGraphicPath930(g,size);
   final solid=g.fill&&(g.kind!='path'||g.closed&&g.anchor.length>=3);
   canvas.drawPath(path,Paint()..color=ink..style=(solid?PaintingStyle.fill:PaintingStyle.stroke)
     ..strokeWidth=math.max(1,g.stroke*size.shortestSide)..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round);
 }
 canvas.restore();
}
Future<Uint8List> renderPhotoGraphic930(PhotoGraphic930 graphic,int w,int h)async{
 if(!graphic.valid||w<1||h<1||w>8192||h>8192||w*h>32*1024*1024)throw const FormatException('文字・パスまたは画像サイズが不正です');
 final rec=ui.PictureRecorder();paintPhotoGraphic930(Canvas(rec),Size(w.toDouble(),h.toDouble()),graphic);
 final pic=rec.endRecording();final ui.Image image;try{image=await pic.toImage(w,h);}finally{pic.dispose();}
 try{final data=await image.toByteData(format:ui.ImageByteFormat.png);if(data==null)throw StateError('PNGを生成できませんでした');
 return data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes);}finally{image.dispose();}
}

Future<PhotoGraphic930?> editPhotoGraphic930(BuildContext context,PhotoGraphic930 initial,Size document)=>
 showDialog<PhotoGraphic930>(context:context,builder:(_)=>_PhotoGraphicDialog930(initial,document));

class _PhotoGraphicDialog930 extends StatefulWidget{
 const _PhotoGraphicDialog930(this.initial,this.document);
 final PhotoGraphic930 initial;
 final Size document;
 @override State<_PhotoGraphicDialog930> createState()=>_PhotoGraphicDialogState930();
}
class _PhotoGraphicDialogState930 extends State<_PhotoGraphicDialog930>{
 late PhotoGraphic930 g=widget.initial;
 late final text=TextEditingController(text:g.text);
 bool moveAnchor=false;
 int? dragIndex;
 Offset? dragOrigin;
 @override void dispose(){text.dispose();super.dispose();}
 Offset normalize(Offset p,Size s,{bool handle=false}){
   final lo=handle?-1.0:0.0,hi=handle?2.0:1.0;
   return Offset((p.dx/s.width).clamp(lo,hi),(p.dy/s.height).clamp(lo,hi));
 }
 int near(Offset p,Size size){
   for(var i=g.anchor.length-1;i>=0;i--){
     final d=g.anchor[i].p-p;
     if(Offset(d.dx*size.width,d.dy*size.height).distance<=13)return i;
   }
   return -1;
 }
 void replace(int i,PhotoAnchor930 a){final values=List<PhotoAnchor930>.of(g.anchor);values[i]=a;g=g.change(anchor:values);}
 void tapAt(Offset q,Size size){
   setState((){
    if(g.kind=='text'){g=g.change(anchor:[photoAnchor930(q)]);}
    else if(g.kind=='path'&&near(q,size)<0&&g.anchor.length<48){g=g.change(anchor:[...g.anchor,photoAnchor930(q)]);}
   });
 }
 @override Widget build(BuildContext context)=>AlertDialog(
  title:Text(photoGraphicLabels930[g.kind]!),
  content:SizedBox(width:590,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text(g.kind=='text'?avsMessage822(context,'gui.a394dd25be377b7a'):g.kind=='path'?avsMessage822(context,'gui.0bc2d1f33e9b5a13'):avsMessage822(context,'gui.8c7ff4c408220fe6')),
   const SizedBox(height:6),
   SizedBox(height:math.min(330,MediaQuery.sizeOf(context).height*.42),child:Center(child:AspectRatio(aspectRatio:widget.document.aspectRatio,child:LayoutBuilder(builder:(_,box){
    final size=Size(box.maxWidth,box.maxHeight);
    return GestureDetector(
     behavior:HitTestBehavior.opaque,onTapUp:(e)=>tapAt(normalize(e.localPosition,size),size),
     onPanStart:(e){
      final q=normalize(e.localPosition,size);dragOrigin=q;dragIndex=null;
      setState((){
       if(g.kind=='path'){
        final i=near(q,size);if(i>=0){dragIndex=i;}else if(g.anchor.length<48){dragIndex=g.anchor.length;g=g.change(anchor:[...g.anchor,photoAnchor930(q)]);}
       }else if(g.kind=='text'){g=g.change(anchor:[photoAnchor930(q)]);}
       else{g=g.change(anchor:[photoAnchor930(q),photoAnchor930(q)]);}
      });
     },
     onPanUpdate:(e){
      final q=normalize(e.localPosition,size),start=dragOrigin;if(start==null)return;
      setState((){
       if(g.kind=='path'){
        final i=dragIndex;if(i==null)return;final a=g.anchor[i],h=normalize(e.localPosition,size,handle:true);
        if(moveAnchor){final delta=q-a.p;Offset clamp(Offset p)=>Offset(p.dx.clamp(-1,2),p.dy.clamp(-1,2));replace(i,(p:q,incoming:clamp(a.incoming+delta),outgoing:clamp(a.outgoing+delta)));}
        else{replace(i,(p:a.p,incoming:Offset((2*a.p.dx-h.dx).clamp(-1,2),(2*a.p.dy-h.dy).clamp(-1,2)),outgoing:h));}
       }else if(g.kind=='text'){g=g.change(anchor:[photoAnchor930(q)]);}
       else{g=g.change(anchor:[photoAnchor930(start),photoAnchor930(q)]);}
      });
     },onPanEnd:(_){dragOrigin=null;dragIndex=null;},
     child:CustomPaint(painter:_GraphicPreview930(g),size:Size.infinite),
    );
   })))),
   if(g.kind=='text')...[
    TextField(controller:text,maxLength:512,maxLines:3,decoration: InputDecoration(labelText:avsMessage822(context,'gui.f377d2a72d597109')),onChanged:(s)=>setState(()=>g=g.change(text:s))),
    Row(children:[ Text(avsMessage822(context,'gui.f9900f8dc7c98bbc')),Expanded(child:Slider(min:.01,max:.5,value:g.size,onChanged:(v)=>setState(()=>g=g.change(size:v))))]),
   ]else...[
    Row(children:[ Text(avsMessage822(context,'gui.3409fd4fea30632b')),Expanded(child:Slider(min:.001,max:.1,value:g.stroke,onChanged:(v)=>setState(()=>g=g.change(stroke:v))))]),
    Wrap(spacing:6,children:[
     FilterChip(label: Text(avsMessage822(context,'gui.7603e5dca6ed2b59')),selected:g.fill,onSelected:(v)=>setState(()=>g=g.change(fill:v))),
     if(g.kind=='path')...[
      FilterChip(label: Text(avsMessage822(context,'gui.6e8024c96c4d3cbe')),selected:g.closed,onSelected:(v)=>setState(()=>g=g.change(closed:v))),
      FilterChip(label: Text(avsMessage822(context,'gui.136d6649e3d8d86b')),selected:moveAnchor,onSelected:(v)=>setState(()=>moveAnchor=v)),
      TextButton(onPressed:g.anchor.isEmpty?null:()=>setState(()=>g=g.change(anchor:g.anchor.sublist(0,g.anchor.length-1))),child: Text(avsMessage822(context,'gui.4ecde93c06a43396'))),
     ],
    ]),
   ],
   TextButton.icon(icon:Icon(Icons.square,color:Color(g.color)),label: Text(avsMessage822(context,'gui.ffee4722a5be22c8')),onPressed:()async{
     final col=await showColorCircle(context,Color(g.color));if(mounted&&col!=null)setState(()=>g=g.change(color:col.toARGB32()));
   }),
  ]))),
  actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
   FilledButton(onPressed:g.valid?()=>Navigator.pop(context,g):null,child: Text(avsMessage822(context,'gui.2cdcf91cec664c01')))],
 );
}
class _GraphicPreview930 extends CustomPainter{
 const _GraphicPreview930(this.graphic);final PhotoGraphic930 graphic;
 @override void paint(Canvas c,Size s){
   c.drawRect(Offset.zero&s,Paint()..color=const Color(0xffdedede));
   final k=Paint()..color=const Color(0xfff3f3f3);
   for(var y=0;y<s.height/12;y++){for(var x=y%2;x<s.width/12;x+=2){c.drawRect(Rect.fromLTWH(12.0*x,12.0*y,12,12).intersect(Offset.zero&s),k);}}
   paintPhotoGraphic930(c,s,graphic);
   if(graphic.kind=='path'){
    Offset at(Offset p)=>Offset(p.dx*s.width,p.dy*s.height);
    c.save();c.clipRect(Offset.zero&s);
    final blue=Paint()..color=const Color(0xff3366ff)..strokeWidth=1;
    for(final a in graphic.anchor){final p=at(a.p);c.drawLine(at(a.incoming),at(a.outgoing),blue);c.drawCircle(at(a.incoming),2,blue);c.drawCircle(at(a.outgoing),2,blue);c.drawRect(Rect.fromCenter(center:p,width:7,height:7),blue);}
    c.restore();
   }
 }
 @override bool shouldRepaint(covariant _GraphicPreview930 old)=>old.graphic!=graphic;
}
