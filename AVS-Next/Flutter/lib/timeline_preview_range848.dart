import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';

import 'package:flutter/services.dart';
import 'preview_range_model848.dart';
import 'timeline_dock_controls.dart' show timelineHeaderWidth,rulerTick;
import 'workspace_shortcuts.dart';
class PreviewRangeKeys848 extends StatefulWidget{
 const PreviewRangeKeys848({super.key,required this.enabled,required this.onArm,required this.onClear,required this.onCancel,required this.armed,required this.child});
 final bool enabled,armed;
 final VoidCallback onArm,onClear,onCancel;
 final Widget child;
 @override State<PreviewRangeKeys848> createState()=>_PreviewRangeKeys848State();
}
class _PreviewRangeKeys848State extends State<PreviewRangeKeys848>{
 final focus=FocusNode(debugLabel:'Shared timeline preview range');
 @override void dispose(){focus.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Focus(focusNode:focus,onKeyEvent:(_,event){
   if(!widget.enabled||shortcutEventReservedForInput(event))return KeyEventResult.ignored;
   final k=HardwareKeyboard.instance;
   final cancel=widget.armed&&event.logicalKey==LogicalKeyboardKey.escape;
   if(!cancel&&(event.logicalKey!=LogicalKeyboardKey.keyP||k.isControlPressed||k.isShiftPressed||k.isMetaPressed))return KeyEventResult.ignored;
   if(event is KeyDownEvent){if(cancel){widget.onCancel();}else if(k.isAltPressed){widget.onClear();}else{widget.onArm();}}
   return KeyEventResult.handled;
 },child:Listener(onPointerDown:(_)=>focus.requestFocus(),child:widget.child));
}
class PreviewRangeRuler848 extends StatefulWidget{
 const PreviewRangeRuler848({super.key,required this.range,required this.armed,required this.origin,required this.span,
  required this.total,required this.revision,required this.onSet,required this.onCancel,required this.child});
 final PreviewRange848? range;
 final bool armed;
 final int origin,span,total,revision;
 final void Function(int,int,int) onSet;
 final VoidCallback onCancel;
 final Widget child;
 @override State<PreviewRangeRuler848> createState()=>_PreviewRangeRuler848State();
}
class _PreviewRangeRuler848State extends State<PreviewRangeRuler848>{
 int? a,b,revision,pointer;
 void clear(){a=null;b=null;revision=null;pointer=null;}
 @override void didUpdateWidget(covariant PreviewRangeRuler848 old){
   super.didUpdateWidget(old);
   if(!widget.armed||old.origin!=widget.origin||old.span!=widget.span||old.revision!=widget.revision)clear();
 }
 @override Widget build(BuildContext context)=>LayoutBuilder(builder:(context,c){
  final w=math.max(0.0,c.maxWidth-timelineHeaderWidth);
  if(w<=0||widget.span<1)return widget.child;
  final palette=Theme.of(context).colorScheme;
  final stored=widget.range,drag=a!=null&&b!=null;
  final valid=drag?PreviewRange848(math.min(a!,b!),math.max(a!,b!),true):stored;
  final show=valid!=null&&valid.enabled&&valid.end>widget.origin&&valid.start<widget.origin+widget.span;
  double x(int t)=>((t-widget.origin)*w/widget.span).clamp(0,w).toDouble();
  int at(double local)=>rulerTick(local,w,widget.origin,widget.span,widget.total);
  return Stack(clipBehavior:Clip.hardEdge,children:[
    widget.child,
    if(show)Positioned(top:0,bottom:0,left:timelineHeaderWidth+x(valid.start),width:math.max(1,x(valid.end)-x(valid.start)),
      child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:palette.primary.withValues(alpha:.13),
        border:Border(left:BorderSide(color:palette.primary,width:2),right:BorderSide(color:palette.primary,width:2)))))),
    if(widget.armed)Positioned(top:0,bottom:0,left:timelineHeaderWidth,right:0,child:Listener(
      key:const ValueKey('preview-range-drag848'),behavior:HitTestBehavior.opaque,
      onPointerDown:(v){if(v.buttons==2){widget.onCancel();return;}if(pointer==null)setState((){pointer=v.pointer;a=at(v.localPosition.dx);b=a;revision=widget.revision;});},
      onPointerMove:(v){if(pointer==v.pointer&&revision==widget.revision)setState(()=>b=at(v.localPosition.dx));},
      onPointerUp:(v){if(pointer!=v.pointer)return;final l=a,r=at(v.localPosition.dx),rev=revision;setState(clear);
        if(l!=null&&rev==widget.revision&&l!=r){widget.onSet(math.min(l,r),math.max(l,r),rev!);}else{widget.onCancel();}},
      onPointerCancel:(v){if(pointer==v.pointer){setState(clear);widget.onCancel();}},
      child:drag?const SizedBox.expand():Align(alignment:Alignment.center,
        child:ColoredBox(color:palette.surface,child: Padding(padding:EdgeInsets.symmetric(horizontal:8),child:Text(avsMessage822(context,'gui.701a9c5965110bdf'),style:TextStyle(fontSize:11))))),
    )),
  ]);
 });
}

