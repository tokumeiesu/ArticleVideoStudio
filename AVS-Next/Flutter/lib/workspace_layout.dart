import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'floating_docks.dart';
/// Grid compatibility layout: same row geometry for rendering and reveal.
int workspaceColumnCount(int columns,double width)=>columns.clamp(1,(width/300).floor().clamp(1,4)).toInt();
double? workspaceDockRowOffset(List<String> names,String name,int columns,double width,double height,Map<String,double> heights){
  final index=names.indexOf(name);if(index<0||width<=0||!width.isFinite)return null;
  final count=workspaceColumnCount(columns,width),row=index~/workspaceColumnCount(columns,width);
  var offset=0.0;
  for(var i=0;i<row*count;i+=count){
    offset+=names.skip(i).take(count).fold<double>(0,(a,n)=>math.max(a,heights[n]??height));
  }
  return offset;
}
/// Presentation only. Each dock has its own height, independent of editing state.
class WorkspaceLayout extends StatelessWidget {
  const WorkspaceLayout({super.key,required this.names,required this.columns,required this.height,required this.heights,required this.widths,required this.onDockWidth,this.onDockWidths,required this.onDockHeight,required this.onResetHeights,required this.onColumns,required this.onHeight,required this.onReorder,required this.buildDock,this.onDetach,this.onDrop,this.controller});
  final ScrollController? controller;
  final ValueChanged<String>? onDetach;
  final void Function(String,String,String)? onDrop;
  final List<String> names;final int columns;final double height;final Map<String,double> heights;
  final Map<String,double> widths;final void Function(String,double) onDockWidth;final ValueChanged<Map<String,double>>? onDockWidths;
  final ValueChanged<int> onColumns;final ValueChanged<double> onHeight;
  final void Function(String,double) onDockHeight;final VoidCallback onResetHeights;
  final void Function(int,int) onReorder;final Widget Function(String) buildDock;
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(ctx,c){
    final count=workspaceColumnCount(columns,c.maxWidth);

    return ListView.builder(controller:controller,itemCount:(names.length/count).ceil(),itemBuilder:(ctx,row){
      final end=math.min(names.length,(row+1)*count);
      final start=row*count;final n=end-start;
      // Distribute leftover width by relative weights, preserving a minimum usable width.
      final minWidth=math.min(240.0,c.maxWidth/n);
      final spare=math.max(0.0,c.maxWidth-minWidth*n);
      final sum=names.sublist(start,end).fold<double>(0,(a,name)=>a+(widths[name]??1));
      final rowNames=names.sublist(start,end);
      final rowWeights=[for(final name in rowNames)widths[name]??1.0];
      final rowWidths=[for(final weight in rowWeights)minWidth+spare*weight/sum];
      final rowHeight=rowNames.fold<double>(0,(a,name)=>math.max(a,heights[name]??height));
      double boundary(int j)=>rowWidths.take(j+1).fold<double>(0,(a,b)=>a+b);
      return SizedBox(height:rowHeight,child:Stack(children:[
        Row(crossAxisAlignment:CrossAxisAlignment.start,children:[for(var i=start;i<end;i++) SizedBox(key:ValueKey(names[i]),width:rowWidths[i-start],height:heights[names[i]]??height,child:_dock(ctx,i,n>1))]),
        if(spare>0&&onDockWidths!=null)for(var j=0;j<n-1;j++) Positioned(key:ValueKey('boundary-${rowNames[j]}-${rowNames[j+1]}'),left:boundary(j)-8,top:40,height:math.max(0.0,math.min(heights[rowNames[j]]??height,heights[rowNames[j+1]]??height)-40),width:16,
          child:_WidthGrip(left:rowNames[j],right:rowNames[j+1],leftWeight:rowWeights[j],rightWeight:rowWeights[j+1],unitsPerPixel:sum/spare,onResize:onDockWidths!)),
      ]));
    });
  });
  Widget _dock(BuildContext ctx,int i,bool adjustable){final name=names[i];return Stack(fit:StackFit.expand,children:[
    Builder(builder:(targetContext)=>DragTarget<String>(
      onWillAcceptWithDetails:(d)=>d.data!=name&&names.contains(d.data),
      onAcceptWithDetails:(d){
        final box=targetContext.findRenderObject();
        if(onDrop!=null&&box is RenderBox&&box.hasSize){
          final q=box.globalToLocal(d.offset);final x=q.dx/math.max(1.0,box.size.width),y=q.dy/math.max(1.0,box.size.height);
          final distances={'left':x,'right':1-x,'top':y,'bottom':1-y};
          final edge=distances.entries.reduce((a,b)=>a.value<=b.value?a:b);
          onDrop!(d.data,name,edge.value>.25?'tab':edge.key);return;
        }
        final from=names.indexOf(d.data);if(from>=0&&from!=i)onReorder(from,i);
      },
      builder:(ctx,candidates,rejected)=>ExpressiveDockCard(name:name,onDetach:onDetach==null?null:()=>onDetach!(name),child:buildDock(name)))),
    Positioned(left:10,right:10,bottom:0,height:16,child:_ResizeGrip(key:ValueKey('size-$name'),height:heights[name]??height,onResize:(value)=>onDockHeight(name,value))),
  ]);}
}
class _ResizeGrip extends StatefulWidget{
  const _ResizeGrip({super.key,required this.height,required this.onResize});final double height;final ValueChanged<double> onResize;
  @override State<_ResizeGrip> createState()=>_ResizeGripState();
}
class _ResizeGripState extends State<_ResizeGrip>{double? pending;
  @override Widget build(BuildContext context)=>MouseRegion(cursor:SystemMouseCursors.resizeUpDown,child:GestureDetector(behavior:HitTestBehavior.opaque,onVerticalDragStart:(_){pending=widget.height;},onVerticalDragUpdate:(d){pending=((pending??widget.height)+d.delta.dy).clamp(360.0,1200.0).toDouble();widget.onResize(pending!);},onVerticalDragEnd:(_){pending=null;},onVerticalDragCancel:(){pending=null;},child:const SizedBox.expand()));
}

/// Convert logical pixels into a pair of relative weights with constant pair sum.
(double,double) resizeDockPair(double left,double right,double units){
 final sum=left+right;
 final next=(left+units).clamp(math.max(.25,sum-4),math.min(4.0,sum-.25)).toDouble();
 return (next,sum-next);
}
class _WidthGrip extends StatefulWidget{
 const _WidthGrip({required this.left,required this.right,required this.leftWeight,required this.rightWeight,required this.unitsPerPixel,required this.onResize});
 final String left,right;final double leftWeight,rightWeight,unitsPerPixel;final ValueChanged<Map<String,double>> onResize;
 @override State<_WidthGrip> createState()=>_WidthGripState();
}
class _WidthGripState extends State<_WidthGrip>{
 double? left,right;double delta=0,units=0;Offset? origin;
 void clear(){left=null;right=null;origin=null;}
 @override Widget build(BuildContext context)=>MouseRegion(cursor:SystemMouseCursors.resizeLeftRight,child:GestureDetector(behavior:HitTestBehavior.opaque,
  onHorizontalDragStart:(d){left=widget.leftWeight;right=widget.rightWeight;units=widget.unitsPerPixel;origin=d.globalPosition;delta=0;},
  onHorizontalDragUpdate:(d){if(left==null||right==null||origin==null)return;delta=d.globalPosition.dx-origin!.dx;final pair=resizeDockPair(left!,right!,delta*units);widget.onResize({widget.left:pair.$1,widget.right:pair.$2});},
  onHorizontalDragEnd:(_)=>clear(),onHorizontalDragCancel:(){if(left!=null&&right!=null)widget.onResize({widget.left:left!,widget.right:right!});clear();},
  child:const SizedBox.expand()));
}
