import 'avs_language822.dart';
import 'material_context_menu.dart';
import 'dart:io';
import 'dart:convert';
import 'vector_editor.dart' show VectorDocument,drawVectorArtwork;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'core.dart';
import 'dock_services.dart';
import 'preview_geometry.dart';
import 'gpu_frame.dart';
import 'live_capture.dart' show liveCapturePath;
import 'layer_blend.dart';

/// Shared raster preview with optional bounded GPU readback; texture sharing remains unconnected.
class RasterPreview extends StatefulWidget {
  const RasterPreview({super.key,required this.visuals,this.renderViewport,this.moveId,this.selectionIds=const [],this.onSelectRange,this.rangeMode=false,this.revision=0,this.onMove,this.onSelect,this.onEditText561,this.playing=false,this.preferGpu,this.onPreferGpuChanged,this.showHints=true,this.showDebugControls=true,this.softwareSlideVectors=false});
  final Size? renderViewport;final List<Json> visuals;final bool playing,showHints,showDebugControls;final bool? preferGpu;final bool softwareSlideVectors;final ValueChanged<bool>? onPreferGpuChanged;
  final String? moveId;
  final List<String> selectionIds;final ValueChanged<List<String>>? onSelectRange;final bool rangeMode;
  final ValueChanged<String?>? onSelect;
  final ValueChanged<String>? onEditText561;
  final int revision;
  final void Function(String id,int revision,Json transform)? onMove;
  @override State<RasterPreview> createState()=>_RasterPreviewState();
}
class _RasterPreviewState extends State<RasterPreview>{
  bool _gpuEnabled=false;
  Offset? rangeStart;Rect? marquee;int? rangeRevision;
  Offset? _doublePoint561;
  void _editText561(Size viewport,List<Json> shown,Map<String,Size> sizes){final point=_doublePoint561;_doublePoint561=null;if(point==null||widget.playing)return;final id=PreviewGeometry.topmost(shown,sizes,viewport,point);if(id!=null)widget.onEditText561?.call(id);}
  String? _id;int _revision=0;Json? _pending,_original;
  Offset _delta=Offset.zero,_press=Offset.zero;
  final Map<String,Size> _sizes={};
  final Map<String,(ImageStream,ImageStreamListener)> _listeners={};
  List<Json> get _shown {final visuals=widget.visuals.where((v)=>(v['kind']=='image'||v['kind']=='photo_adjustment')||v['source_time']!=null||(['vector','model3d','scene','puppet'].contains(v['kind'])&&PreviewGeometry.sourceSize(v)!=null)).toList();return visuals.length>32&&!widget.visuals.any((v)=>v['group_scopes'] is List&&(v['group_scopes'] as List).isNotEmpty)?visuals.sublist(visuals.length-32):visuals;}
  Map<String,Size> get _hitSizes=>{..._sizes,for(final v in _shown)if(PreviewGeometry.sourceSize(v)!=null)(v['path'] as String):PreviewGeometry.sourceSize(v)!};
  Json? get _selected {for(final v in _shown){if(v['id']==widget.moveId&&(v['kind']=='image'||PreviewGeometry.sourceSize(v)!=null))return v;}return null;}
  @override void didChangeDependencies(){super.didChangeDependencies();_resolve();}
  @override void didUpdateWidget(covariant RasterPreview oldWidget){super.didUpdateWidget(oldWidget);
    String? time(List<Json> list){for(final v in list){if(v['id']==_id)return v['source_time']?.toString();}return null;}
    if(widget.playing||oldWidget.moveId!=widget.moveId||oldWidget.revision!=widget.revision||time(oldWidget.visuals)!=time(widget.visuals)||!_shown.any((v)=>v['id']==_id)){_id=null;_pending=null;_original=null;}
    if(widget.playing||oldWidget.rangeMode!=widget.rangeMode||oldWidget.revision!=widget.revision){rangeStart=null;marquee=null;}
    _resolve();
  }
  void _resolve(){
    final paths=_shown.where((v)=>v['kind']=='image'&&!liveCapturePath(v['path'])).map((v)=>v['path'] as String).toSet();
    for(final path in _listeners.keys.toList()){
      if(!paths.contains(path)){final entry=_listeners.remove(path)!;entry.$1.removeListener(entry.$2);_sizes.remove(path);}
    }
    for(final path in paths){
      if(_listeners.containsKey(path))continue;
      final stream=FileImage(File(path)).resolve(createLocalImageConfiguration(context));
      final listener=ImageStreamListener((info,sync){
        final size=Size(info.image.width.toDouble(),info.image.height.toDouble());info.dispose();
        if(!mounted||!_listeners.containsKey(path))return;
        if(_sizes[path]==size)return;
        if(sync){_sizes[path]=size;}else{setState(()=>_sizes[path]=size);}
      },onError:(Object e,StackTrace? s){if(mounted&&_listeners.containsKey(path)&&_sizes.containsKey(path))setState(()=>_sizes.remove(path));});
      _listeners[path]=(stream,listener);stream.addListener(listener);
    }
  }
  @override void dispose(){for(final entry in _listeners.values){entry.$1.removeListener(entry.$2);}_listeners.clear();super.dispose();}
  void _cancel(){if(_id!=null)setState((){_id=null;_pending=null;_original=null;});}
  void _start(Json image,Offset position){
    setState((){_id=image['id'] as String;_revision=widget.revision;_original=Map<String,dynamic>.of(image['transform'] as Json);_pending=Map.of(_original!);_delta=Offset.zero;_press=position;});
  }
  void _update(Offset delta,Size viewport,Size image,int mode){
    final t=_pending,original=_original;if(t==null||original==null||viewport.isEmpty)return;
    _delta+=delta;
    final g=PreviewGeometry(viewport,image,original);
    setState((){
      if(mode==-1){t['x']=((original['x'] as num)+_delta.dx/viewport.width).clamp(-4.0,4.0).toDouble();t['y']=((original['y'] as num)+_delta.dy/viewport.height).clamp(-4.0,4.0).toDouble();}
      else if(mode==8){t['rotation']=g.rotated(_press,_press+_delta);}
      else{final axes=g.resizedAxes(PreviewGeometry.directions[mode],_delta);if(axes.$1==g.scaleX&&axes.$2==g.scaleY){t..clear()..addAll(original);}else{t['scale_x']=axes.$1;t['scale_y']=axes.$2;}}
    });
  }
  void _finish(){final id=_id,t=_pending,original=_original;final rev=_revision;_cancel();if(id!=null&&t!=null&&original!=null&&t.keys.any((k)=>t[k]!=original[k])&&id==widget.moveId&&rev==widget.revision)widget.onMove?.call(id,rev,t);}
  @override Widget build(BuildContext context) {
    final supported=widget.visuals.where((v)=>(v['kind']=='image'||v['kind']=='photo_adjustment')||v['source_time']!=null||(['vector','model3d','scene','puppet'].contains(v['kind'])&&PreviewGeometry.sourceSize(v)!=null)).toList();
    final hasPuppet=supported.any((v)=>v['kind']=='puppet');final hasVideo=supported.any((v)=>v['source_time']!=null&&v['kind']=='video');final hasVector=supported.any((v)=>v['kind']=='vector');final hasMesh=supported.any((v)=>(v['kind']=='model3d'||v['kind']=='scene'));final hasBlend=supported.any((v)=>layerBlendKey((v['transform'] as Json)['blend'])!='normal');final hasLive=supported.any((v)=>liveCapturePath(v['path']));final hasGroup=widget.visuals.any((v)=>v['group_scopes'] is List&&(v['group_scopes'] as List).isNotEmpty);final softVectors=widget.softwareSlideVectors&&!hasBlend&&!hasLive&&!hasVideo&&!hasMesh&&!hasPuppet&&!hasGroup&&supported.every((v)=>v['kind']=='image'||(v['kind']=='vector'&&v['path'].toString().toLowerCase().endsWith('.avsv')));
    final requiresGpu=hasPuppet||hasVideo||(hasVector&&!softVectors)||hasMesh||hasBlend||hasLive||hasGroup;final gpu=!softVectors&&((widget.preferGpu??_gpuEnabled)||requiresGpu);
    final unsupported=widget.visuals.length-supported.length;
    final shown=_shown;
    final gpuLayers=[for(final v in shown)if(v['id']==_id&&_pending!=null){...v,'transform':_pending!}else v];
    final sizes=_hitSizes;final selected=_selected;final size=selected==null?null:sizes[selected['path']];
    return Column(children:[
      if(widget.showDebugControls&&(unsupported>0||supported.length>32)) Text(avsFormat822(context,'format.2081f791137560b0',{'v1': (unsupported).toString()}),style:Theme.of(context).textTheme.bodySmall),
      Expanded(child:LayoutBuilder(builder:(context,c){
        final viewport=Size(c.maxWidth,c.maxHeight);
        return ColoredBox(color:Colors.black,child:Stack(fit:StackFit.expand,children:[
          if(widget.showDebugControls&&shown.isEmpty&&!requiresGpu)  Center(child:Text(avsMessage822(context,'gui.cde4164fe247cec3'),style:TextStyle(color:Colors.white70))),
          if(!hasBlend&&!hasGroup) for(final image in shown.where((v)=>(v['kind']=='image'&&!liveCapturePath(v['path']))||(softVectors&&v['kind']=='vector'))) _image(image,c),
          if(hasGroup&&(unsupported>0||shown.length>32))  Center(child:Text(avsMessage822(context,'gui.c507eef7de63cc34'),style:TextStyle(color:Colors.white)))
          else if(gpu&&gpuLayers.isNotEmpty) GpuLivePreview(key:const ValueKey('common-gpu-preview'),spec:GpuFrameSpec.from(gpuLayers,widget.renderViewport??viewport),suspended:_pending!=null&&!requiresGpu,editing:_pending!=null&&requiresGpu,playing:widget.playing,showDiagnostics:widget.showDebugControls,requiresBlend:hasPuppet||hasBlend||hasLive||hasGroup||shown.any((v)=>v['kind']=='scene')),
          if(selected!=null&&size!=null&&!viewport.isEmpty&&shown.any((v)=>v['id']==selected['id'])) ..._overlay(selected,size,viewport,shown,sizes)
          else if(widget.onSelect!=null) Positioned.fill(child:GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(d)=>widget.onSelect?.call(PreviewGeometry.topmost(shown,sizes,viewport,d.localPosition)),onSecondaryTapUp:(d)=>openPlacementMenu(d.localPosition,d.globalPosition,viewport,shown,sizes),onDoubleTapDown:widget.onEditText561==null?null:(d){_doublePoint561=d.localPosition;},onDoubleTap:widget.onEditText561==null?null:()=>_editText561(viewport,shown,sizes))),
          if(!widget.playing)for(final v in shown)if(widget.selectionIds.contains(v['id'])&&v['id']!=selected?['id']&&sizes[v['path']]!=null)Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_Outline(PreviewGeometry(viewport,sizes[v['path']]!,v['transform'] as Json),handles:false)))),
          if(widget.rangeMode&&widget.onSelectRange!=null&&!widget.playing)Positioned.fill(child:GestureDetector(behavior:HitTestBehavior.opaque,dragStartBehavior:DragStartBehavior.down,onSecondaryTapUp:(d)=>openPlacementMenu(d.localPosition,d.globalPosition,viewport,shown,sizes),onTapUp:(d)=>widget.onSelect?.call(PreviewGeometry.topmost(shown,sizes,viewport,d.localPosition)),onPanStart:(d)=>setState((){rangeStart=d.localPosition;rangeRevision=widget.revision;marquee=Rect.fromPoints(d.localPosition,d.localPosition);}),onPanUpdate:(d){final p=rangeStart;if(p!=null)setState(()=>marquee=Rect.fromPoints(p,Offset(d.localPosition.dx.clamp(0.0,viewport.width).toDouble(),d.localPosition.dy.clamp(0.0,viewport.height).toDouble())));},onPanEnd:(_){final r=marquee;setState((){rangeStart=null;marquee=null;});if(r!=null&&rangeRevision==widget.revision)widget.onSelectRange?.call(previewRange583(shown,sizes,viewport,r));},onPanCancel:()=>setState((){rangeStart=null;marquee=null;}))),
          if(marquee!=null)Positioned.fromRect(rect:marquee!,child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:Colors.amber.withOpacity(.14),border:Border.all(color:Colors.amber))))),
          if(!widget.showDebugControls&&(unsupported>0||supported.length>32)) Positioned(top:4,right:4,child:IgnorePointer(child:Text(avsFormat822(context,'format.1d74d60329264e4f',{'v1': (unsupported).toString()}),style:const TextStyle(color:Colors.white,backgroundColor:Colors.black54,fontSize:10)))),
          if(widget.showDebugControls&&gpuLayers.isNotEmpty) Positioned(right:6,top:6,child:Row(mainAxisSize:MainAxisSize.min,children:[FilterChip(label:Text(hasVideo?avsMessage822(context,'gui.ecca6cee336cee7d'):hasMesh?avsMessage822(context,'gui.076455c9ea895ce3'):hasVector?avsMessage822(context,'gui.bf1798dbf47cb026'):hasBlend?avsMessage822(context,'gui.089de2ac2193da3d'):'GPU'),selected:gpu,onSelected:!requiresGpu&&_pending==null?(v){if(widget.onPreferGpuChanged!=null){widget.onPreferGpuChanged!(v);}else{setState(()=>_gpuEnabled=v);}}:null),if(!gpu) IconButton.filledTonal(tooltip:avsMessage822(context,'gui.5bd9dd19ec109461'),onPressed:_pending==null?()=>showGpuFrame(context,gpuLayers,viewport):null,icon:const Icon(Icons.science_outlined))])),
        ]));
      })),
    ]);
  }
  void openPlacementMenu(Offset local,Offset global,Size viewport,List<Json> shown,Map<String,Size> sizes){
    if(widget.playing||widget.onSelect==null||_pending!=null||context.getInheritedWidgetOfExactType<DockServices>()==null)return;
    final id=PreviewGeometry.topmost(shown,sizes,viewport,local);if(id!=null)placementContextMenu(context,id,global);
  }
  List<Widget> _overlay(Json selected,Size size,Size viewport,List<Json> shown,Map<String,Size> sizes){
    final t=_pending??selected['transform'] as Json;
    final g=PreviewGeometry(viewport,size,t);
    // One full-canvas gesture recognizer remains stationary while handles move.
    // Press mode and revision are captured once, so dragging cannot retarget.
    return [IgnorePointer(child:CustomPaint(painter:_Outline(g))),
      Positioned.fill(child:_TransformGesture(key:ValueKey(selected['id']),geometry:g,onContext:(d)=>openPlacementMenu(d.localPosition,d.globalPosition,viewport,shown,sizes),onTap:widget.onSelect==null?null:(p)=>widget.onSelect?.call(PreviewGeometry.topmost(shown,sizes,viewport,p)),onDoubleTap:widget.onEditText561==null?null:(p){_doublePoint561=p;_editText561(viewport,shown,sizes);},canMove:(p)=>PreviewGeometry.topmost(shown,sizes,viewport,p)==selected['id'],onStart:(p)=>_start(selected,p),onDelta:(d,mode)=>_update(d,viewport,size,mode),onEnd:_finish,onCancel:_cancel)),
      if(widget.showHints)  IgnorePointer(child:Align(alignment:Alignment.topLeft,child:Padding(padding:EdgeInsets.all(6),child:Text(avsMessage822(context,'gui.a550c2446d95caee'),style:TextStyle(color:Colors.amber,backgroundColor:Colors.black54))))),
    ];
  }
  Widget _image(Json image,BoxConstraints c){
    final t=image['id']==_id&&_pending!=null?_pending!:image['transform'] as Json;
    double v(String key)=>(t[key] as num).toDouble();
    final Widget picture=image['kind']=='vector'?SlideVector939(key:ValueKey(image['path']),path:image['path'] as String):Image.file(File(image['path'] as String),fit:BoxFit.contain,alignment:Alignment.center,
      errorBuilder:(context,error,stack)=>Center(child:Text(avsFormat822(context,'format.7648cdc778a3ba48',{'v1': (image['name']).toString()}),style:const TextStyle(color:Colors.white))));
    return ClipRect(key:ValueKey(image['id']),child:Opacity(opacity:v('opacity'),child:Transform.translate(offset:Offset(c.maxWidth*v('x'),c.maxHeight*v('y')),child:Transform.rotate(angle:v('rotation')*math.pi/180,child:Transform.scale(scaleX:((t['scale_x']??t['scale']) as num).toDouble(),scaleY:((t['scale_y']??t['scale']) as num).toDouble(),child:picture)))));
  }
}
class SlideVector939 extends StatefulWidget {
 const SlideVector939({super.key,required this.path});
 final String path;
 @override State<SlideVector939> createState()=>_SlideVector939State();
}
class _SlideVector939State extends State<SlideVector939> {
 late Future<VectorDocument> doc=load();
 Future<VectorDocument> load() async {
  final file=File(widget.path);
  if(await file.length()>128*1024)throw const FormatException('AVSV file limit');
  return VectorDocument.parse(jsonDecode(await file.readAsString()));
 }
 @override void didUpdateWidget(covariant SlideVector939 old){
  super.didUpdateWidget(old);if(old.path!=widget.path)doc=load();
 }
 @override Widget build(BuildContext context)=>FutureBuilder<VectorDocument>(
  future:doc,builder:(_,s)=>s.hasData?CustomPaint(painter:_SlideVectorPainter939(s.data!)):
  s.hasError? Center(child:Text(avsMessage822(context,'gui.0b2e096e18a7d84e'),style:TextStyle(color:Colors.white))):const SizedBox.expand());
}
class _SlideVectorPainter939 extends CustomPainter {
 const _SlideVectorPainter939(this.doc);
 final VectorDocument doc;
 @override void paint(Canvas canvas,Size size){
  final fit=math.min(size.width/960,size.height/540);
  final w=960*fit,h=540*fit;
  canvas.save();canvas.translate((size.width-w)/2,(size.height-h)/2);
  drawVectorArtwork(canvas,Size(w,h),doc.shapes);
  canvas.restore();
 }
 @override bool shouldRepaint(covariant _SlideVectorPainter939 old)=>old.doc!=doc;
}
class _TransformGesture extends StatefulWidget{
  const _TransformGesture({super.key,required this.geometry,this.onTap,this.onDoubleTap,this.onContext,required this.canMove,required this.onStart,required this.onDelta,required this.onEnd,required this.onCancel});
  final PreviewGeometry geometry;final ValueChanged<Offset>? onTap,onDoubleTap;final ValueChanged<TapUpDetails>? onContext;final bool Function(Offset) canMove;final ValueChanged<Offset> onStart;final void Function(Offset,int) onDelta;final VoidCallback onEnd,onCancel;
  @override State<_TransformGesture> createState()=>_TransformGestureState();
}
class _TransformGestureState extends State<_TransformGesture>{
  int mode=-1;bool active=false;Offset? doublePoint;
  @override Widget build(BuildContext context)=>GestureDetector(behavior:HitTestBehavior.opaque,dragStartBehavior:DragStartBehavior.down,
    onSecondaryTapUp:widget.onContext,onTapUp:widget.onTap==null?null:(d)=>widget.onTap?.call(d.localPosition),onDoubleTapDown:widget.onDoubleTap==null?null:(d)=>doublePoint=d.localPosition,onDoubleTap:widget.onDoubleTap==null?null:(){final p=doublePoint;if(p!=null)widget.onDoubleTap?.call(p);},
    onPanStart:(d){final p=d.localPosition,g=widget.geometry;mode=-1;double best=20;
      final points=[for(final v in PreviewGeometry.directions)g.visibleHandle(v),g.rotationHandle];
      for(var i=0;i<points.length;i++){final distance=(p-points[i]).distance;if(distance<best){best=distance;mode=i;}}
      active=mode>=0||(g.contains(p)&&widget.canMove(p));if(active)widget.onStart(p);},onPanUpdate:(d){if(active)widget.onDelta(d.delta,mode);},onPanEnd:(_){if(active)widget.onEnd();active=false;},onPanCancel:(){if(active)widget.onCancel();active=false;});
}
class _Outline extends CustomPainter{
  _Outline(this.g,{this.handles=true});final PreviewGeometry g;final bool handles;
  @override void paint(Canvas canvas,Size size){
    final p=Paint()..color=Colors.amber..strokeWidth=1.5..style=PaintingStyle.stroke;
    final points=[for(final v in PreviewGeometry.directions)g.handle(v)];
    canvas.drawPath(Path()..addPolygon([points[0],points[2],points[4],points[6]],true),p);
    if(!handles)return;
    canvas.drawLine(g.visibleHandle(const Offset(0,-1)),g.rotationHandle,p);canvas.drawCircle(g.rotationHandle,6,p);
    p.style=PaintingStyle.fill;for(final point in PreviewGeometry.directions.map(g.visibleHandle)){canvas.drawRect(Rect.fromCenter(center:point,width:8,height:8),p);}
  }
  @override bool shouldRepaint(covariant _Outline oldDelegate)=>true;
}

/// Inline editing uses the same yellow frame geometry without blocking the text field.
class InlineTransformFrame583 extends StatefulWidget{
 const InlineTransformFrame583({super.key,required this.geometry,required this.revision,required this.enabled,required this.onCommit});
 final PreviewGeometry geometry;final int revision;final bool enabled;final ValueChanged<Json> onCommit;
 @override State<InlineTransformFrame583> createState()=>_InlineTransformFrame583State();
}
class _InlineTransformFrame583State extends State<InlineTransformFrame583>{Json? draft;Offset delta=Offset.zero,press=Offset.zero;int? revision;
 @override void didUpdateWidget(covariant InlineTransformFrame583 old){super.didUpdateWidget(old);if(old.revision!=widget.revision||!widget.enabled)draft=null;}
 @override Widget build(BuildContext context){final base=widget.geometry,g=PreviewGeometry(base.viewport,base.image,draft??base.transform);
  Widget handle(Offset p,int mode)=>Positioned(left:p.dx-9,top:p.dy-9,width:18,height:18,child:GestureDetector(behavior:HitTestBehavior.opaque,onPanStart:widget.enabled?(_){setState((){draft=Map.of(base.transform);delta=Offset.zero;press=p;revision=widget.revision;});}:null,onPanUpdate:widget.enabled?(d){if(draft==null)return;delta+=d.delta;setState((){final next=Map<String,dynamic>.of(base.transform);if(mode==8){next['rotation']=base.rotated(press,press+delta);}else if(mode==9){next['x']=((base.transform['x'] as num)+delta.dx/base.viewport.width).clamp(-4.0,4.0).toDouble();next['y']=((base.transform['y'] as num)+delta.dy/base.viewport.height).clamp(-4.0,4.0).toDouble();}else{final axes=base.resizedAxes(PreviewGeometry.directions[mode],delta);next['scale_x']=axes.$1;next['scale_y']=axes.$2;}draft=next;});}:null,onPanCancel:()=>setState(()=>draft=null),onPanEnd:widget.enabled?(_){final next=draft;setState(()=>draft=null);if(next!=null&&revision==widget.revision)widget.onCommit(next);}:null,child:mode==9? Tooltip(message:avsMessage822(context,'gui.b87be29049727e95'),child:Icon(Icons.open_with,size:14,color:Colors.amber)):const SizedBox.expand()));
  return Stack(clipBehavior:Clip.hardEdge,children:[Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_Outline(g)))),for(var i=0;i<8;i++)handle(g.visibleHandle(PreviewGeometry.directions[i]),i),handle(g.rotationHandle,8),handle(g.visibleHandle(const Offset(0,-1))+g.rotate(const Offset(22,0)),9)]);
 }
}
