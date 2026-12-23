import 'avs_language822.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'mesh_texture.dart';
import 'color_circle.dart';

/// One dialog commit is a single outer mesh history entry; strokes have local undo/redo.
class MeshTexturePaintDialog extends StatefulWidget {
  const MeshTexturePaintDialog({super.key,required this.initial});
  final MeshTexture initial;
  @override State<MeshTexturePaintDialog> createState()=>_MeshTexturePaintDialogState();
}
class _MeshTexturePaintDialogState extends State<MeshTexturePaintDialog>{
  late MeshTexture image=widget.initial;
  final undo=<MeshTexture>[],redo=<MeshTexture>[];
  Color color=Colors.black;int diameter=16;bool white=false;
  int? pointer;final points=<Offset>[];
  void push(List<MeshTexture> list,MeshTexture t){list.add(t);if(list.length>8)list.removeAt(0);}
  Offset normalized(Offset p,Size size)=>Offset((p.dx/size.width).clamp(0.0,1.0).toDouble(),(p.dy/size.height).clamp(0.0,1.0).toDouble());
  void start(PointerDownEvent e,Size size){if(pointer!=null)return;setState((){pointer=e.pointer;points..clear()..add(normalized(e.localPosition,size));});}
  void move(PointerMoveEvent e,Size size){if(pointer!=e.pointer||points.length>=2048)return;final p=normalized(e.localPosition,size);if((p-points.last).distanceSquared<1.0/(image.width*image.width+image.height*image.height))return;setState(()=>points.add(p));}
  void finish(int id,{bool cancel=false}){if(pointer!=id)return;setState((){if(!cancel){final next=image.paintStroke(points,diameter,white?Colors.white:color);if(!next.same(image)){push(undo,image);redo.clear();image=next;}}pointer=null;points.clear();});}
  void step(List<MeshTexture> from,List<MeshTexture> to){if(pointer!=null||from.isEmpty)return;setState((){push(to,image);image=from.removeLast();});}
  @override Widget build(BuildContext context)=>Dialog(child: SizedBox(width:420,height:math.min(560.0,MediaQuery.sizeOf(context).height*.85),child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[
       Text(avsMessage822(context,'gui.be8c13b03e0585de')),
      Wrap(spacing:4,children:[IconButton(tooltip:avsMessage822(context,'gui.ffee4722a5be22c8'),onPressed:pointer!=null?null:()async{final next=await showColorCircle(context,color);if(mounted&&next!=null)setState(()=>color=next);},icon:Icon(Icons.circle,color:color)),FilterChip(label: Text(avsMessage822(context,'gui.e3a8e29ab1a7ea18')),selected:white,onSelected:pointer!=null?null:(v)=>setState(()=>white=v)),IconButton(tooltip:'Undo',onPressed:undo.isEmpty||pointer!=null?null:()=>step(undo,redo),icon:const Icon(Icons.undo)),IconButton(tooltip:'Redo',onPressed:redo.isEmpty||pointer!=null?null:()=>step(redo,undo),icon:const Icon(Icons.redo))]),
      Row(children:[ Text(avsMessage822(context,'gui.fbb83a209932e6ac')),Expanded(child:Slider(min:1,max:128,divisions:127,value:diameter.toDouble(),onChanged:pointer!=null?null:(v)=>setState(()=>diameter=v.round()))),Text('$diameter px')]),
      Expanded(child:LayoutBuilder(builder:(context,c){
        final scale=math.min(c.maxWidth/image.width,c.maxHeight/image.height);
        final size=Size(image.width*scale,image.height*scale);
        return Center(child:SizedBox(width:size.width,height:size.height,child:Listener(
          behavior:HitTestBehavior.opaque,onPointerDown:(e)=>start(e,size),onPointerMove:(e)=>move(e,size),onPointerUp:(e)=>finish(e.pointer),onPointerCancel:(e)=>finish(e.pointer,cancel:true),
          child:MeshTextureImage(texture:image,builder:(im)=>CustomPaint(painter:_PaintPreview(im,points.toList(),diameter,white?Colors.white:color,image.width))),
        )));
      })),
      Text(avsFormat822(context,'format.e80282176260ae3d',{'v1': (image.width).toString(), 'v2': (image.height).toString()})),
      Row(mainAxisAlignment:MainAxisAlignment.end,children:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:pointer!=null?null:()=>Navigator.pop(context,image),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]),
    ]))));
}
class _PaintPreview extends CustomPainter{
  _PaintPreview(this.image,this.points,this.diameter,this.color,this.width);
  final ui.Image? image;final List<Offset> points;final int diameter,width;final Color color;
  @override void paint(Canvas canvas,Size size){
    canvas.save();canvas.clipRect(Offset.zero&size);canvas.drawColor(Colors.white,BlendMode.src);
    final im=image;if(im!=null)canvas.drawImageRect(im,Rect.fromLTWH(0,0,im.width.toDouble(),im.height.toDouble()),Offset.zero&size,Paint()..filterQuality=FilterQuality.none);
    final brush=Paint()..color=color..strokeCap=StrokeCap.round..strokeWidth=math.max(1,diameter)*size.width/width;
    Offset at(Offset p)=>Offset(p.dx*size.width,p.dy*size.height);
    if(points.isNotEmpty){canvas.drawCircle(at(points.first),brush.strokeWidth/2,brush);for(var i=1;i<points.length;i++){canvas.drawLine(at(points[i-1]),at(points[i]),brush);}}
    canvas.restore();
  }
  @override bool shouldRepaint(covariant _PaintPreview old)=>true;
}
