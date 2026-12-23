import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';

const photoZoomMin937=.25,photoZoomMax937=8.0;
double photoZoomClip937(double value)=>value.isFinite?value.clamp(photoZoomMin937,photoZoomMax937).toDouble():1;
Offset photoViewClamp937(double z,Offset p){
  final edge=.5/z,lo=math.min(edge,1-edge),hi=math.max(edge,1-edge);
  return Offset(p.dx.clamp(lo,hi).toDouble(),p.dy.clamp(lo,hi).toDouble());
}
/// Coordinates in the fixed viewport (before zoom), preserving the artwork under the pointer.
Offset photoZoomAnchor937(Offset center,double oldZoom,double newZoom,Offset at,{Offset translated=Offset.zero}){
  const half=Offset(.5,.5);
  return center+(at-half)/oldZoom-(at+translated-half)/newZoom;
}
double photoWheelScale937(double dy)=>math.exp((-dy*.004).clamp(-.6,.6));

class PhotoZoomBar937 extends StatelessWidget{
 const PhotoZoomBar937({required this.zoom,required this.change,this.document,this.layers,super.key});
 final double zoom;final ValueChanged<double> change;final Size? document;final int? layers;
 @override Widget build(BuildContext context){
  final c=Theme.of(context).colorScheme;
  return Material(color:c.surfaceContainerHigh,child:LayoutBuilder(builder:(context,box){
    final minimal=box.maxWidth<202,showMeta=box.maxWidth>=515;
    final h=minimal?36.0:40.0,button=minimal?((box.maxWidth-48)/3).clamp(20.0,34.0).toDouble():42.0;
    Widget step(String tip,IconData i,double? value)=>SizedBox(width:button,height:h,child:IconButton(
      tooltip:tip,onPressed:value==null?null:()=>change(value),icon:Icon(i,size:20),
      padding:EdgeInsets.zero,visualDensity:VisualDensity.compact,constraints:BoxConstraints.tightFor(width:button,height:h)));
    return SizedBox(height:h,child:Row(children:[
     if(showMeta)Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:10),child:Text(
       'RGB / 8 bit'+(document==null?'':'   •   '+document!.width.round().toString()+' × '+document!.height.round().toString()+' px')+(layers==null?'':'   •   '+layers.toString()+avsMessage822(context,'gui.42a383a865cd7a5e')),
       maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:12,color:c.onSurfaceVariant)))),
     if(!showMeta)const Spacer(),
     step('縮小',Icons.remove,zoom>photoZoomMin937?zoom/1.25:null),
     PopupMenuButton<double>(
       tooltip:avsMessage822(context,'gui.6e4ee714eb66c078'),initialValue:zoom,onSelected:change,
       itemBuilder:(_)=> [PopupMenuItem(value:.25,child:Text('25%')),PopupMenuItem(value:.5,child:Text('50%')),
         PopupMenuItem(value:1,child:Text(avsMessage822(context,'gui.e849951d6fe8eb7b'))),PopupMenuItem(value:2,child:Text('200%')),
         PopupMenuItem(value:4,child:Text('400%')),PopupMenuItem(value:8,child:Text('800%'))],
       child:SizedBox(width:minimal?44:64,height:h,child:Center(child:Text((zoom*100).round().toString()+'%',style:TextStyle(fontWeight:FontWeight.w700,fontSize:13,color:c.onSurface))))),
     step('拡大',Icons.add,zoom<photoZoomMax937?zoom*1.25:null),
     if(minimal)step('全体に合わせる',Icons.fit_screen,1)
     else Tooltip(message:avsMessage822(context,'gui.8f1ddcaa712ceb0a'),child:TextButton.icon(onPressed:()=>change(1),icon:const Icon(Icons.fit_screen,size:18),label: Text(avsMessage822(context,'gui.a22444073812ea75')))),
     const SizedBox(width:4),
    ]));
  }));
 }
}
