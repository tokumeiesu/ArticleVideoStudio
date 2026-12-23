import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';
import 'timeline_dock_controls.dart' show rulerLabel,rulerTick,timelineHeaderWidth;
import 'timeline_keys.dart' show adjacentTransformKey,visibleTransformKeyMarkers;
import 'workspace_shortcuts.dart';

class SceneKeyTrack846 {
  SceneKeyTrack846(this.node,this.left,this.right,this.repeat);
  final Json node;
  final int left,right;
  final bool repeat;
  int get start=>node['start'] as int;
  int get span=>node['duration'] as int;
  // Legacy and untrimmed scene nodes may omit source_in; their source starts at zero.
  int get trim=>(node['source_in'] as num?)?.toInt()??0;
  bool contains(int at)=>at>=left&&at<right&&span>0;
  int? sourceAt(int at)=>!contains(at)?null:trim+(repeat?(at-start)%span:at-start);
  List<int> get sourceKeys{
    final legacy=node['legacy'],raw=legacy is Map?legacy['scene_pose_keys_v1']:null;
    final curves=legacy is Map?legacy['scene_curves851']:null;
    final all=<int>{};
    void collect(List points){for(final k in points){if(k is Map&&k['tick'] is int&&k['tick']>=trim&&k['tick']<trim+span)all.add(k['tick'] as int);}}
    if(raw is List&&(curves is! Map||curves.length<9))collect(raw);
    if(curves is Map){for(final track in curves.values){if(track is List)collect(track);}}
    return all.toList()..sort();
  }
  bool hasKey(int at)=>sourceKeys.contains(sourceAt(at));
  List<int> visible(int origin,int end,double width,{List<int>? keys}){
    final a=math.max(origin,left),b=math.min(end,right);
    if(a>=b||width<=0)return const [];
    final out=<int>{};
    final cell=math.max(1,((end-origin)*16/width).ceil());
    final cycles=<int>{};
    for(final key in keys??sourceKeys){
      final k=start+key-trim;
      if(!repeat){if(k>=a&&k<b)out.add(k);continue;}
      // Dense loops draw at most one key per screen cell, without enumerating cycles.
      if(span<cell){cycles.add(k);continue;}
      final first=math.max(0,((a-k+span-1)~/span));
      for(var v=k+first*span;v<b&&out.length<4096;v+=span){if(v>=a)out.add(v);}
    }
    if(cycles.isNotEmpty)for(var x=a;x<b&&out.length<4096;x+=cell){
      int? first;
      for(final k in cycles){final v=k+math.max(0,((x-k+span-1)~/span))*span;if(v>=x&&v<b&&(first==null||v<first))first=v;}
      if(first!=null)out.add(first);
    }
    return visibleTransformKeyMarkers(out.toList()..sort(),origin,end-origin,width);
  }
  int? neighbor(int at,bool next,int end){
    if(!repeat)return adjacentTransformKey([
      for(final k in sourceKeys)if(contains(start+k-trim))start+k-trim,
    ],at,next);
    int? hit;
    final limit=math.min(right,end);
    for(final k in sourceKeys){
      final first=start+k-trim;
      final v=next? first+math.max(0,((math.max(left,at+1)-first+span-1)~/span))*span :
        first+((math.min(limit-1,at-1)-first)~/span)*span;
      if(v<first||v>=limit||!contains(v)|| (next?v<=at:v>=at))continue;
      if(hit==null||(next?v<hit:v>hit))hit=v;
    }
    return hit;
  }
}
SceneKeyTrack846? sceneKeyTrack846(Json project,String? id){
  if(id==null)return null;
  final nodes={for(final n in (project['nodes'] as List? ?? const []))if(n is Map<String,dynamic>)n['id']:n};
  final n=nodes[id];if(n==null||n['asset']==null)return null;
  final native=(project['assets'] as List? ?? const []).any((a)=>a is Map&&a['id']==n['asset']&&a['kind']=='model3d'&&a['legacy'] is Map&&a['legacy']['mesh_profile']==true);
  if(!native)return null;
  final repeat=(project['lanes'] as List? ??const []).any((l)=>l is Map&&l['id']==n['lane']&&l['loop_enabled']==true);
  var left=n['start'] as int,right=repeat?3600000000:left+(n['duration'] as int);
  var parent=n['parent'];final seen={id};
  while(parent!=null){
    if(parent is! String||!seen.add(parent)||seen.length>32)return null;
    final p=nodes[parent];if(p==null)return null;
    final a=p['start'] as int;left=math.max(left,a);right=math.min(right,a+(p['duration'] as int));parent=p['parent'];
  }
  return SceneKeyTrack846(n,left,right,repeat);
}
Json? sceneKeyCommand846(Json snapshot,SceneKeyTrack846? track,Json? pose,{required bool remove}){
  final tick=snapshot['tick'],revision=snapshot['revision'];
  if(track==null||tick is! int||revision is! int||!track.contains(tick)||
    (remove?!track.hasKey(tick):pose==null))return null;
  final ids=snapshot['selection'];
  final id=track.node['id'];
  if(ids is! List||ids.length!=1||ids.single!=id)return null;
  if(!(snapshot['preview'] as List? ?? const []).any((x)=>x is Map&&x['id']==id))return null;
  return {'op':'set_scene_pose_key','id':id,'pose':remove?null:pose,'expected_revision':revision,'expected_tick':tick};
}
String? sceneKeyAction846(KeyEvent e){
 if(e.logicalKey!=LogicalKeyboardKey.keyI||shortcutEventReservedForInput(e))return null;
 final k=HardwareKeyboard.instance;
 return k.isControlPressed||k.isMetaPressed||k.isShiftPressed?null:k.isAltPressed?'remove':'add';
}
class TimelineSceneKeyFocus846 extends StatefulWidget{
 const TimelineSceneKeyFocus846({super.key,required this.child,required this.active,required this.onAction});
 final Widget child;final bool active;final ValueChanged<String> onAction;
 @override State<TimelineSceneKeyFocus846> createState()=>_TimelineSceneKeyFocus846State();
}
class _TimelineSceneKeyFocus846State extends State<TimelineSceneKeyFocus846>{
 final focus=FocusNode(debugLabel:'Shared 3D keyframe timeline');
 @override void dispose(){focus.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Focus(focusNode:focus,onKeyEvent:(_,e){
   final action=widget.active?sceneKeyAction846(e):null;
   if(action==null)return KeyEventResult.ignored;
   if(e is KeyDownEvent)widget.onAction(action);
   return KeyEventResult.handled;
 },child:Listener(onPointerDown:(_){if(widget.active)focus.requestFocus();},child:widget.child));
}
List<int> timelineShapeSource853(Json project,Json node,int rate){
 final all=<int>{};
 for(final a in project['assets'] as List? ?? const []){
   if(a is! Map||a['id']!=node['asset']||a['legacy'] is! Map)continue;
   final times=a['legacy']['shape_key_times853'];
   if(times is List)for(final us in times.take(4096)){if(us is int&&us>=0&&us<=86400000000)all.add((us*rate+500000)~/1000000);}
 }
 final trim=node['source_in'] as int,span=node['duration'] as int;
 return all.where((v)=>v>=trim&&v<trim+span).toList()..sort();
}
class TimelineSceneKeys846 extends StatelessWidget{
 const TimelineSceneKeys846({super.key,required this.track,required this.tick,required this.rate,required this.origin,
 required this.span,required this.total,required this.canAdd,required this.canRemove,required this.onSeek,required this.onAction,this.shapeSource853=const []});
 final SceneKeyTrack846 track;final int tick,rate,origin,span,total;
 final List<int> shapeSource853;
 final bool canAdd,canRemove;final ValueChanged<int> onSeek;final ValueChanged<String> onAction;
 @override Widget build(BuildContext context){
  final color=Theme.of(context).colorScheme;
  final prev=track.neighbor(tick,false,total),next=track.neighbor(tick,true,total);
  Widget op(String id,String label,IconData icon,VoidCallback? enabled)=>SizedBox(width:25,height:32,child:IconButton(
    key:ValueKey('scene-key-$id-846'),onPressed:enabled,tooltip:label,icon:Icon(icon,size:16),padding:EdgeInsets.zero,
    constraints:const BoxConstraints.tightFor(width:25,height:32)));
  return SizedBox(height:32,child:ColoredBox(color:color.surfaceContainerHigh,child:Row(children:[
   SizedBox(width:timelineHeaderWidth,child:Row(children:[
    const SizedBox(width:3),const Expanded(child:Text('3D',overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:10))),
    op('prev','前の3D姿勢キー',Icons.skip_previous,prev==null?null:()=>onSeek(prev)),
    op('add','3D姿勢キーを挿入 (I)',Icons.diamond_outlined,canAdd?()=>onAction('add'):null),
    op('delete','3D姿勢キーを削除 (Alt+I)',Icons.remove_circle_outline,canRemove?()=>onAction('remove'):null),
    op('next','次の3D姿勢キー',Icons.skip_next,next==null?null:()=>onSeek(next)),
   ])),
   Expanded(child:LayoutBuilder(builder:(ctx,c){
    final width=c.maxWidth;
    if(width<=0||span<=0)return const SizedBox.shrink();
    double x(int at)=>((at-origin)*width/span).clamp(0,width).toDouble();
    return GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(d)=>onSeek(rulerTick(d.localPosition.dx,width,origin,span,total)),
      child:Stack(clipBehavior:Clip.hardEdge,children:[
        if(track.right>origin&&track.left<origin+span)Positioned(left:x(track.left),top:6,bottom:6,
          width:x(track.right)-x(track.left),child:ColoredBox(color:color.tertiaryContainer.withValues(alpha:.45))),
        if(tick>=origin&&tick<origin+span)Positioned(left:x(tick).clamp(0,math.max(0,width-2)).toDouble(),top:0,bottom:0,width:2,
          child:const IgnorePointer(child:ColoredBox(color:Color(0xffffdf84)))),
        for(final at in track.visible(origin,math.min(origin+span,total),width))
          Positioned(left:(x(at)-11).clamp(0,math.max(0,width-22)).toDouble(),top:0,bottom:shapeSource853.isEmpty?0:14,width:22,
            child:Tooltip(message:avsFormat822(context,'format.ab610dbf756bd63c',{'v1': (rulerLabel(at,rate)).toString()}),child:InkResponse(
              key:ValueKey(('scene846',at)),onTap:()=>onSeek(at),child:Icon(at==tick?Icons.diamond:Icons.diamond_outlined,
                size:15,color:at==tick?color.primary:color.tertiary)))),
        for(final at in track.visible(origin,math.min(origin+span,total),width,keys:shapeSource853))
          Positioned(left:(x(at)-9).clamp(0,math.max(0,width-18)).toDouble(),top:16,bottom:0,width:18,
            child:Tooltip(message:avsMessage822(context,'gui.3bc80a7117dfacf9')+rulerLabel(at,rate),child:InkResponse(
              key:ValueKey(('shape853',at)),onTap:()=>onSeek(at),child:Icon(at==tick?Icons.diamond:Icons.diamond_outlined,
                size:12,color:Colors.deepOrangeAccent)))),
      ]));
   }))
  ])));
 }
}

