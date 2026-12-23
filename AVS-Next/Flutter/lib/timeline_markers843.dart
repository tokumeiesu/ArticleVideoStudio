import 'avs_language822.dart';

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';
import 'timeline_dock_controls.dart' show rulerLabel,rulerTick,timelineHeaderWidth;
import 'workspace_shortcuts.dart';

class TimelineMarker843 {
  const TimelineMarker843(this.id,this.name,this.tick);
  final String id,name;
  final int tick;
}
const markerVisibilityKey843='showTimelineMarkers843';
bool readMarkerVisibility843(Map raw)=>raw[markerVisibilityKey843]==true;
List<TimelineMarker843> readTimelineMarkers843(Json project){
  final legacy=project['legacy'],raw=legacy is Map?legacy['timeline_markers843']:null;
  return raw is List?[for(final item in raw.take(512))if(item is Map&&item['id'] is String&&item['name'] is String&&item['tick'] is int)
    TimelineMarker843(item['id'] as String,item['name'] as String,item['tick'] as int)]:const [];
}
TimelineMarker843? adjacentMarker843(List<TimelineMarker843> rows,int tick,bool next){
  return next?rows.where((m)=>m.tick>tick).firstOrNull:rows.reversed.where((m)=>m.tick<tick).firstOrNull;
}
String? markerShortcut843(LogicalKeyboardKey key,{bool control=false,bool shift=false,bool alt=false,bool meta=false,bool selected=false}){
  if(control||alt||meta)return null;
  if(!shift&&key==LogicalKeyboardKey.keyM)return 'add';
  if(!selected)return null;
  if(shift)return key==LogicalKeyboardKey.keyD?'duplicate':null;
  return {LogicalKeyboardKey.f2:'rename',LogicalKeyboardKey.delete:'delete',LogicalKeyboardKey.keyX:'delete',LogicalKeyboardKey.keyG:'move'}[key];
}

class TimelineMarkerKeyScope843 extends StatefulWidget {
  const TimelineMarkerKeyScope843({super.key,required this.child,required this.visible,required this.canChange,required this.onAdd});
  final Widget child;final bool visible,canChange;final VoidCallback onAdd;
  @override State<TimelineMarkerKeyScope843> createState()=>_TimelineMarkerKeyScope843State();
}
class _TimelineMarkerKeyScope843State extends State<TimelineMarkerKeyScope843> {
  final focus=FocusNode(debugLabel:'Shared timeline');
  @override void dispose(){focus.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Focus(focusNode:focus,onKeyEvent:(_,e){
    if(!widget.visible||!widget.canChange||shortcutEventReservedForInput(e))return KeyEventResult.ignored;
    final k=HardwareKeyboard.instance;
    if(markerShortcut843(e.logicalKey,control:k.isControlPressed,shift:k.isShiftPressed,alt:k.isAltPressed,meta:k.isMetaPressed)!='add')return KeyEventResult.ignored;
    if(e is KeyDownEvent)widget.onAdd();
    return KeyEventResult.handled;
  },child:Listener(onPointerDown:(_)=>focus.requestFocus(),child:widget.child));
}

class TimelineMarkerStrip843 extends StatefulWidget {
  const TimelineMarkerStrip843({super.key,required this.markers,required this.selected,required this.origin,
    required this.span,required this.total,required this.tick,required this.rate,required this.revision,
    required this.writable,required this.onSelect,required this.onSeek,required this.onAction,required this.onMove});
  final List<TimelineMarker843> markers;
  final String? selected;
  final int origin,span,total,tick,rate,revision;
  final bool writable;
  final ValueChanged<TimelineMarker843> onSelect;
  final ValueChanged<int> onSeek;
  final void Function(String,TimelineMarker843?) onAction;
  final void Function(TimelineMarker843,int,int) onMove;
  @override State<TimelineMarkerStrip843> createState()=>_TimelineMarkerStrip843State();
}
class _TimelineMarkerStrip843State extends State<TimelineMarkerStrip843> {
  final focus=FocusNode(debugLabel:'Timeline markers');
  TimelineMarker843? drag;int? preview,rev;double delta=0,dragScale=0;
  void clear(){drag=null;preview=null;rev=null;delta=0;dragScale=0;}
  @override void didUpdateWidget(covariant TimelineMarkerStrip843 old){super.didUpdateWidget(old);
    if(!widget.writable||old.revision!=widget.revision||old.span!=widget.span||old.origin!=widget.origin)clear();
  }
  @override void dispose(){focus.dispose();super.dispose();}
  TimelineMarker843? get selected=>widget.markers.where((m)=>m.id==widget.selected).firstOrNull;
  Future<void> menu(TimelineMarker843 marker,Offset at) async {
    final root=Overlay.of(context).context.findRenderObject()! as RenderBox;
    final action=await showMenu<String>(context:context,position:RelativeRect.fromSize(at&Size.zero,root.size),items:[
       PopupMenuItem(value:'seek',child:Text(avsMessage822(context,'gui.23911508b53abdd5'))),
      if(widget.writable)... [
        PopupMenuItem(value:'rename',child:Text(avsMessage822(context,'gui.5fcda50c4b1aa89d'))),
        PopupMenuItem(value:'move',child:Text(avsMessage822(context,'gui.2747ff3b107a1564'))),
        PopupMenuItem(value:'move_head',child:Text(avsMessage822(context,'gui.74ba22d633ea9ba3'))),
        PopupMenuItem(value:'duplicate',child:Text(avsMessage822(context,'gui.92cee9da6a2f48a6'))),
        PopupMenuItem(value:'delete',child:Text(avsMessage822(context,'gui.aebe99dc9ef5be96'))),
      ],
    ]);
    if(mounted&&action!=null){if(action=='seek'){widget.onSelect(marker);widget.onSeek(marker.tick);}else{widget.onAction(action,marker);}}
  }
  Future<void> list() async {
    final item=await showDialog<TimelineMarker843>(context:context,builder:(context)=>AlertDialog(title: Text(avsMessage822(context,'gui.2f0e7c9a68818344')),
      content:SizedBox(width:360,height:300,child:ListView.builder(itemCount:widget.markers.length,itemBuilder:(ctx,i){
        final m=widget.markers[i];return ListTile(title:Text(m.name),subtitle:Text(rulerLabel(m.tick,widget.rate)),onTap:()=>Navigator.pop(ctx,m));
      }))));
    if(mounted&&item!=null){widget.onSelect(item);widget.onSeek(item.tick);focus.requestFocus();}
  }
  @override Widget build(BuildContext context){
    final colors=Theme.of(context).colorScheme;
    final prev=adjacentMarker843(widget.markers,widget.tick,false),next=adjacentMarker843(widget.markers,widget.tick,true);
    return Focus(focusNode:focus,onKeyEvent:(_,e){
      if(!widget.writable||shortcutEventReservedForInput(e))return KeyEventResult.ignored;
      final k=HardwareKeyboard.instance,m=selected;
      final action=markerShortcut843(e.logicalKey,control:k.isControlPressed,shift:k.isShiftPressed,alt:k.isAltPressed,meta:k.isMetaPressed,selected:m!=null);
      if(action==null)return KeyEventResult.ignored;if(e is KeyDownEvent)widget.onAction(action,m);
      return KeyEventResult.handled;
    },child:SizedBox(height:30,child:ColoredBox(color:colors.surfaceContainerHigh,child:Row(children:[
      SizedBox(width:timelineHeaderWidth,child:Row(children:[
        const SizedBox(width:4), Expanded(child:Text(avsMessage822(context,'gui.d5633b967bd72bdc'),overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:11))),
        for(final (label,icon,action) in [('前のマーカー',Icons.chevron_left,prev),('次のマーカー',Icons.chevron_right,next)])
          SizedBox(width:24,height:28,child:IconButton(tooltip:label,onPressed:action==null?null:(){widget.onSelect(action);widget.onSeek(action.tick);focus.requestFocus();},icon:Icon(icon,size:14),
            constraints:const BoxConstraints.tightFor(width:24,height:28),padding:EdgeInsets.zero)),
        SizedBox(width:24,height:28,child:IconButton(tooltip:avsMessage822(context,'gui.1c265a5fb0fb7643'),onPressed:widget.markers.isEmpty?null:list,icon:const Icon(Icons.list,size:14),
          constraints:const BoxConstraints.tightFor(width:24,height:28),padding:EdgeInsets.zero)),
      ])),
      Expanded(child:LayoutBuilder(builder:(context,c){
        final w=c.maxWidth;if(w<=0||widget.span<=0)return const SizedBox.shrink();
        double x(int tick)=>(tick-widget.origin)*w/widget.span;
        final items=[for(final m in widget.markers)if(m.tick>=widget.origin&&m.tick<=widget.origin+widget.span)m];
        if(items.any((m)=>m.id==widget.selected)){items.sort((a,b)=>a.id==widget.selected?1:b.id==widget.selected?-1:0);}
        return GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(d){focus.requestFocus();widget.onSeek(rulerTick(d.localPosition.dx,w,widget.origin,widget.span,widget.total));},
          child:Stack(clipBehavior:Clip.hardEdge,children:[
            if(widget.tick>=widget.origin&&widget.tick<=widget.origin+widget.span)
              Positioned(left:x(widget.tick).clamp(0.0,math.max(0,w-2)).toDouble(),top:0,bottom:0,child:const IgnorePointer(child:SizedBox(width:2,child:ColoredBox(color:Color(0xffffc83d))))),
            for(final m in items)Positioned(left:x(drag?.id==m.id?preview??m.tick:m.tick).clamp(0.0,math.max(0,w-12)).toDouble(),top:2,bottom:2,
              child:Tooltip(message:'${m.name}  ${rulerLabel(m.tick,widget.rate)}',child:GestureDetector(
                key:ValueKey(m.id),behavior:HitTestBehavior.opaque,
                onTap:(){focus.requestFocus();widget.onSelect(m);widget.onSeek(m.tick);},
                onDoubleTap:widget.writable?(){focus.requestFocus();widget.onSelect(m);widget.onAction('rename',m);}:null,
                onSecondaryTapUp:(d){focus.requestFocus();widget.onSelect(m);menu(m,d.globalPosition);},
                onHorizontalDragStart:!widget.writable?null:(_){focus.requestFocus();widget.onSelect(m);setState((){drag=m;preview=m.tick;rev=widget.revision;dragScale=w/widget.span;delta=0;});},
                onHorizontalDragUpdate:!widget.writable?null:(d){if(drag?.id!=m.id||dragScale<=0)return;setState((){delta+=d.delta.dx;preview=(m.tick+(delta/dragScale).round()).clamp(0,3600000000).toInt();});},
                onHorizontalDragCancel:()=>setState(clear),
                onHorizontalDragEnd:(_){final at=preview,r=rev;final valid=drag?.id==m.id&&at!=null&&r==widget.revision&&widget.writable;setState(clear);if(valid&&m.tick!=at)widget.onMove(m,at,r!);},
                child:Semantics(button:true,selected:widget.selected==m.id,label:m.name,
                  child:DecoratedBox(decoration:BoxDecoration(color:widget.selected==m.id?colors.secondaryContainer:colors.surfaceContainerHighest,borderRadius:BorderRadius.circular(3)),
                  child:Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.flag_outlined,color:colors.primary,size:14),ConstrainedBox(constraints:const BoxConstraints(maxWidth:98),child:Text(m.name,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11))),const SizedBox(width:4)]))),
              ))),
          ]));
      })),
    ]))));
  }
}

/// Optional conductor bands must not overflow short timeline docks. Width,
/// ruler geometry and the clip-body scroll remain independent and unchanged.
class TimelineHeaderBands843 extends StatelessWidget {
 const TimelineHeaderBands843({super.key,required this.available,required this.children});
 final double available;
 final List<Widget> children;
 @override Widget build(BuildContext context)=>ConstrainedBox(
  constraints:BoxConstraints(maxHeight:math.max(0,available-math.min(24,available*.3))),
  child:SingleChildScrollView(primary:false,child:Column(mainAxisSize:MainAxisSize.min,children:children)),
 );
}
