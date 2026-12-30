import 'avs_language822.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'dock_registry.dart';
import 'package:flutter/physics.dart';

/// One workspace-local floating placement. Rectangles are logical workspace
/// pixels, never physical screen coordinates. List order is back-to-front.
class FloatingDock {
  const FloatingDock(this.name, this.rect);
  final String name;
  final Rect rect;
  Map<String, dynamic> toJson() => {'dock':name,'x':rect.left,'y':rect.top,
    'width':rect.width,'height':rect.height};
  static List<FloatingDock> parse(dynamic raw, List<String> visible) {
    if (raw is! List || raw.length > visible.length) throw const FormatException('フローティングドック形式不正');
    final seen=<String>{};
    double number(dynamic v, double min, double max) {
      if(v is! num || !v.isFinite || v<min || v>max) throw const FormatException('フローティング座標不正');
      return v.toDouble();
    }
    return [for(final v in raw) (() {
      if(v is! Map || v.length!=5 || v['dock'] is! String || !visible.contains(v['dock']) || !seen.add(v['dock'] as String)) throw const FormatException('フローティングID不正');
      return FloatingDock(v['dock'] as String, Rect.fromLTWH(number(v['x'],0,100000),number(v['y'],0,100000),number(v['width'],1,100000),number(v['height'],1,100000)));
    })()];
  }
}

/// Clamp the whole card, including the return control, into the actual host.
Rect fitFloatingRect(Rect rect, Size area,{double minHeight=220}) {
  final w=rect.width.clamp(math.min(260.0,area.width),area.width).toDouble();
  final h=rect.height.clamp(math.min(minHeight,area.height),area.height).toDouble();
  return Rect.fromLTWH(rect.left.clamp(0.0,math.max(0.0,area.width-w)).toDouble(),
    rect.top.clamp(0.0,math.max(0.0,area.height-h)).toDouble(),w,h);
}
Rect resizeFloatingRect(Rect start, Offset delta, Size area, int dx, int dy,{double minHeight=220}) {
  start=fitFloatingRect(start,area,minHeight:minHeight);
  final minW=math.min(260.0,area.width),minH=math.min(minHeight,area.height);
  final left=dx<0?(start.left+delta.dx).clamp(0.0,math.max(0.0,start.right-minW)).toDouble():start.left;
  final right=dx>0?(start.right+delta.dx).clamp(math.min(area.width,start.left+minW),area.width).toDouble():start.right;
  final bottom=dy>0?(start.bottom+delta.dy).clamp(math.min(area.height,start.top+minH),area.height).toDouble():start.bottom;
  final top=dy<0?(start.top+delta.dy).clamp(0.0,math.max(0.0,start.bottom-minH)).toDouble():start.top;
  return Rect.fromLTRB(left,top,right,bottom);
}

/// Old Avalonia SetDockPreviewV12116: the header owns stack drops;
/// side bands begin below it. Centre body is not a stack target.
const double dockHeaderExtent=48;
String? dockDropZone(Offset point,Size size){
  final w=size.width,h=size.height,x=point.dx,y=point.dy;
  if(w<=0||h<=0||x< -3||x>w+3||y< -3||y>h+3)return null;
  if(y<=dockHeaderExtent)return 'tab';
  final edge=math.min(48.0,math.max(24.0,w*.22));
  if(x<=edge)return 'left';
  if(x>=w-edge)return 'right';
  if(y>=h-math.min(36.0,h*.16))return 'bottom';
  return null;
}
Rect dockDropPreview(Rect r,String zone)=>switch(zone){
  'left'=>Rect.fromLTWH(r.left,r.top,r.width*.5,r.height),
  'right'=>Rect.fromLTWH(r.left+r.width*.5,r.top,r.width*.5,r.height),
  'bottom'=>Rect.fromLTWH(r.left,r.top+r.height*.5,r.width,r.height*.5),
  _=>Rect.fromLTWH(r.left,r.top,r.width,math.min(dockHeaderExtent,r.height)),
};

/// AVS spatial spring approximation, not an official Google token.
class DockEntrySpring extends Curve {
  const DockEntrySpring();
  @override double transformInternal(double t) => SpringSimulation(
    const SpringDescription(mass:1,stiffness:350,damping:26),0,1,0).x(t*.40);
}

/// Leave one slot for overflow rather than shrinking targets or scrolling.
const double dockTabTarget=44;
int dockTabCapacity(double width,int count){
  if(count<=0)return 0;
  if(!width.isFinite)return count;
  return (width/dockTabTarget).floor().clamp(1,count).toInt();
}

/// Thin theme-coloured indicators with a much larger accessible hit target.
class _DockTitles extends InheritedWidget {
  const _DockTitles({required this.titles,required super.child});
  final Map<String,String> titles;
  static String label(BuildContext context,String id)=>dockDisplayTitle822(context,id,context.dependOnInheritedWidgetOfExactType<_DockTitles>()?.titles??const {});
  @override bool updateShouldNotify(_DockTitles old)=>true;
}

class DockThemeStrip extends StatelessWidget {
  const DockThemeStrip({super.key,required this.names,required this.active,required this.onActivate,this.onHover});
  final List<String> names; final String active; final ValueChanged<String> onActivate;final void Function(String,bool)? onHover;
  @override Widget build(BuildContext context) {
    final colors=Theme.of(context).colorScheme;
    final duration=MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:180);
    if(names.isEmpty)return const SizedBox.shrink();
    if(names.length==1)return SizedBox(height:12,child:Align(alignment:Alignment.topCenter,child:Container(height:3,color:colors.primary)));
    Widget marker(bool selected,{bool overflow=false})=>Column(children:[
      AnimatedContainer(duration:duration,curve:Curves.easeOutCubic,
        margin:const EdgeInsets.symmetric(horizontal:2,vertical:2),height:selected?5:3,
        decoration:BoxDecoration(color:selected?colors.primary:colors.primary.withValues(alpha:.48),borderRadius:BorderRadius.circular(8))),
      // Overflow uses the same fixed-height strip; the popup supplies names.
    ]);
    return LayoutBuilder(builder:(context,c){
      final capacity=dockTabCapacity(c.maxWidth,names.length);
      final direct=capacity==names.length?names.length:capacity-1;
      final hidden=names.skip(direct).toList(growable:false);
      return SizedBox(height:12,child:Row(children:[
        for(final name in names.take(direct))Expanded(child:Semantics(
          button:true,selected:name==active,label:_DockTitles.label(context,name),
          child:_DockStripTab(key:ValueKey('dock-tab-$name'),label:_DockTitles.label(context,name),active:name==active,onTap:()=>onActivate(name),onHover:(entered)=>onHover?.call(name,entered)),
        )),
        if(hidden.isNotEmpty)Expanded(child:Semantics(
          button:true,selected:hidden.contains(active),label:avsMessage822(context,'gui.0fd2b15757bb8778'),
          child:PopupMenuButton<String>(key:const ValueKey('dock-tab-overflow'),tooltip:avsFormat822(context,'format.758f28d568d4c4d7',{'v1': (hidden.length).toString()}),
            onSelected:onActivate,itemBuilder:(_)=>[for(final name in hidden)CheckedPopupMenuItem<String>(value:name,checked:name==active,child:Text(_DockTitles.label(context,name)))],
            child:marker(hidden.contains(active),overflow:true)),
        )),
      ]));
    });
  }
}

/// The strip itself is click-only; the card paints the interactive label.
class _DockStripTab extends StatelessWidget {
  const _DockStripTab({super.key,required this.label,required this.active,required this.onTap,required this.onHover});
  final String label;final bool active;final VoidCallback onTap;final ValueChanged<bool> onHover;
  @override Widget build(BuildContext context){final c=Theme.of(context).colorScheme;return MouseRegion(cursor:SystemMouseCursors.click,onEnter:(_)=>onHover(true),onExit:(_)=>onHover(false),child:GestureDetector(behavior:HitTestBehavior.opaque,onTap:onTap,child:Align(alignment:Alignment.topCenter,child:AnimatedContainer(duration:MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:180),margin:const EdgeInsets.symmetric(horizontal:2,vertical:2),height:active?5:3,decoration:BoxDecoration(color:active?c.primary:c.primary.withValues(alpha:.48),borderRadius:BorderRadius.circular(8))))));}
}

/// Only fixed cards register geometry; floating cards never contribute tabs.
class _FixedDockScope extends InheritedWidget {
  const _FixedDockScope({required this.keys,required super.child});
  final Map<String,GlobalKey> keys;
  static _FixedDockScope? of(BuildContext context)=>context.dependOnInheritedWidgetOfExactType<_FixedDockScope>();
  @override bool updateShouldNotify(_FixedDockScope old)=>false;
}

/// Shared card: the title itself is the drag surface, not a row of controls.
class ExpressiveDockCard extends StatefulWidget {
  const ExpressiveDockCard({super.key,required this.name,required this.child,
    this.tabs,this.onActivate,this.onDetach,this.onHide,this.header,this.floating=false,this.front=false,this.onMoveStart,this.onMove,this.onMoveEnd,this.onMoveCancel,this.onReturn,this.onDetachAt});
  final String name; final Widget child;final Widget? header; final List<String>? tabs;
  final ValueChanged<String>? onActivate; final VoidCallback? onDetach,onReturn,onHide;
  final ValueChanged<Offset>? onDetachAt;
  final bool floating,front;
  final void Function(DragStartDetails)? onMoveStart; final void Function(DragUpdateDetails)? onMove;
  final void Function(DragEndDetails)? onMoveEnd;final VoidCallback? onMoveCancel;
  @override State<ExpressiveDockCard> createState()=>_ExpressiveDockCardState();
}
class _ExpressiveDockCardState extends State<ExpressiveDockCard>{
  String? hovered;Timer? exitTimer;
  void hold(){exitTimer?.cancel();exitTimer=null;}
  void hover(String name,bool entered){
    if(entered){hold();if(name==widget.name){if(hovered!=null)setState(()=>hovered=null);return;}if(hovered!=name)setState(()=>hovered=name);}
    else if(hovered==name){hold();exitTimer=Timer(const Duration(milliseconds:140),(){if(mounted&&hovered==name)setState(()=>hovered=null);});}
  }
  void _activateDockTab(String name){hold();if(hovered!=null)setState(()=>hovered=null);widget.onActivate?.call(name);}
  @override void didUpdateWidget(covariant ExpressiveDockCard old){super.didUpdateWidget(old);if(widget.floating||hovered==widget.name||!(widget.tabs?.contains(hovered)??false)){hold();hovered=null;}}
  @override void dispose(){hold();super.dispose();}
  @override Widget build(BuildContext context) {
    final colors=Theme.of(context).colorScheme,name=widget.name,floating=widget.floating;
    final duration=MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:180);
    final title=SizedBox(height:36,child:Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Align(alignment:Alignment.centerLeft,child:Text(_DockTitles.label(context,name),maxLines:1,overflow:TextOverflow.ellipsis,
      style:Theme.of(context).textTheme.titleSmall?.copyWith(color:colors.onSurface,fontWeight:FontWeight.w700)))));
    final dragTitle=MouseRegion(cursor:SystemMouseCursors.move,child:GestureDetector(behavior:HitTestBehavior.opaque,
      onDoubleTap:floating?widget.onReturn:null,onSecondaryTap:floating?widget.onReturn:null,
      onPanStart:widget.onMoveStart,onPanUpdate:widget.onMove,onPanEnd:widget.onMoveEnd,onPanCancel:widget.onMoveCancel,child:title));
    final feedback=Material(elevation:4,borderRadius:BorderRadius.circular(12),child:Padding(padding:const EdgeInsets.all(12),child:Text(_DockTitles.label(context,name))));
    final draggableTitle=floating?dragTitle:Draggable<String>(key:ValueKey('dock-header-$name'),data:name,maxSimultaneousDrags:1,
      dragAnchorStrategy:pointerDragAnchorStrategy,feedback:feedback,child:dragTitle);
    final scope=floating?null:_FixedDockScope.of(context);
    final displayedTabs=floating?[name]:(widget.tabs??[name]);
    return Card.filled(key:scope?.keys.putIfAbsent(name,()=>GlobalKey()),margin:floating?EdgeInsets.zero:const EdgeInsets.all(2),elevation:floating?(widget.front?8:3):0,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(name=='ミキサー'?4:floating?24:16)),clipBehavior:Clip.antiAlias,
      color:floating?colors.surfaceContainerHigh:colors.surfaceContainer,
      child:LayoutBuilder(builder:(ctx,c){
        final count=dockTabCapacity(c.maxWidth,displayedTabs.length),index=displayedTabs.indexOf(hovered??'');
        final direct=count==displayedTabs.length?count:count-1;
        final labelWidth=math.min(220.0,c.maxWidth);
        final left=((index+.5)*c.maxWidth/math.max(1,count)-labelWidth/2).clamp(0.0,math.max(0.0,c.maxWidth-labelWidth)).toDouble();
        return Stack(fit:StackFit.expand,children:[
          Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            DockThemeStrip(names:displayedTabs,active:name,onActivate:_activateDockTab,onHover:floating?null:hover),
            AnimatedContainer(duration:duration,color:widget.front?colors.secondaryContainer:colors.surfaceContainerHigh,child:Row(children:[if(widget.header==null)Expanded(child:draggableTitle)else ...[SizedBox(width:math.min(132.0,c.maxWidth*.30),child:draggableTitle),Expanded(child:widget.header!)],if(widget.onHide!=null)IconButton(key:ValueKey('dock-hide-$name'),tooltip:avsMessage822(context,'gui.7a39dc3468fb7a27'),onPressed:widget.onHide,icon:const Icon(Icons.close,size:18),padding:EdgeInsets.zero,constraints:BoxConstraints.tightFor(width:math.min(48.0,c.maxWidth*.35),height:44))])),
            Expanded(child:LayoutBuilder(builder:(context,body){
              final minimum=name=='音楽トランスポート'||name=='ミキサー'?0.0:name=='タイムライン'||name=='タイムライン 2'?164.0:150.0;
              if(body.maxHeight>=minimum)return widget.child;
              return SingleChildScrollView(child:SizedBox(height:minimum,child:widget.child));
            })),
          ]),
          // Keep the label inside the card hit-test tree, not in a global overlay.
          // This allows the parent DragTarget to keep receiving dock drops.
          if(!floating&&hovered!=null&&index>=0&&index<direct)Positioned(left:left,top:12,width:labelWidth,child:Align(alignment:Alignment.topCenter,child:MouseRegion(cursor:SystemMouseCursors.click,onEnter:(_)=>hold(),onExit:(_){final id=hovered;if(id!=null)hover(id,false);},child:GestureDetector(key:ValueKey('dock-hover-${hovered!}'),behavior:HitTestBehavior.opaque,onTap:(){final id=hovered;if(id!=null)_activateDockTab(id);},child:TweenAnimationBuilder<double>(key:ValueKey(hovered),tween:Tween(begin:0,end:1),duration:MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:220),curve:const DockEntrySpring(),builder:(_,v,child)=>Opacity(opacity:v.clamp(0.0,1.0).toDouble(),child:Transform.scale(scale:.88+.12*v,alignment:Alignment.topCenter,child:child)),child:Material(color:colors.primary,borderRadius:BorderRadius.circular(14),child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:7),child:Text(_DockTitles.label(context,hovered!),maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:colors.onPrimary,fontWeight:FontWeight.w600))))))))),
        ]);
      }));
  }
}

class FloatingDockLayer extends StatefulWidget {
  const FloatingDockLayer({super.key,required this.cards,required this.base,required this.buildDock,
    required this.docked,required this.onRaise,required this.onRect,required this.onDock,this.onHide,this.titles=const {},this.buildHeader});
  final List<FloatingDock> cards; final Widget base; final Map<String,String> titles;
  final Widget Function(String) buildDock;final Widget? Function(String)? buildHeader; final List<String> docked;
  final ValueChanged<String> onRaise;final ValueChanged<String>? onHide;
  final void Function(String,Rect) onRect;
  final void Function(String,String?,String) onDock;
  @override FloatingDockLayerState createState()=>FloatingDockLayerState();
}
class FloatingDockLayerState extends State<FloatingDockLayer> {
  final host=GlobalKey();
  final fixedKeys=<String,GlobalKey>{};
  (String,String,Rect)? preview;
  Map<String,Rect> fixedGeometry(){
    final box=host.currentContext?.findRenderObject();
    if(box is! RenderBox||!box.hasSize)return {};
    final viewport=Offset.zero&box.size;
    final next=<String,Rect>{};
    for(final name in widget.docked){
      final card=fixedKeys[name]?.currentContext?.findRenderObject();
      if(card is! RenderBox||!card.attached||!card.hasSize)continue;
      final origin=box.globalToLocal(card.localToGlobal(Offset.zero));
      final rect=origin&card.size;
      if(!rect.intersect(viewport).isEmpty)next[name]=rect;
    }
    return next;
  }
  (String,String,Rect)? targetAt(Offset global){
    final box=host.currentContext?.findRenderObject();if(box is! RenderBox||!box.hasSize)return null;
    final point=box.globalToLocal(global);
    if(!(Offset.zero&box.size).contains(point))return null;
    for(final e in fixedGeometry().entries){
      if(!e.value.inflate(3).contains(point))continue;
      final zone=dockDropZone(point-e.value.topLeft,e.value.size);
      if(zone!=null)return (e.key,zone,dockDropPreview(e.value,zone).intersect(Offset.zero&box.size));
    }
    return null;
  }
  void previewAt(Offset? point){final next=point==null?null:targetAt(point);if(next!=preview&&mounted)setState(()=>preview=next);}
  void releaseAt(String source,Offset point){final target=targetAt(point);previewAt(null);if(target!=null){widget.onDock(source,target.$1,target.$2);}else if(widget.docked.isEmpty){final box=host.currentContext?.findRenderObject();if(box is RenderBox&&box.hasSize&&(Offset.zero&box.size).contains(box.globalToLocal(point)))widget.onDock(source,null,'bottom');}}
  /// Convert the global drop to a workspace-local rectangle. Retain the
  /// source size when possible, including a dock dragged out of a tab stack.
  Rect placementAt(String name,Offset point){
    final box=host.currentContext?.findRenderObject();
    if(box is! RenderBox||!box.hasSize)return const Rect.fromLTWH(28,28,480,420);
    final local=box.globalToLocal(point);
    final floating=widget.cards.where((f)=>f.name==name).firstOrNull;
    final existing=floating?.rect??fixedGeometry()[name];
    final width=floating==null?math.min(existing?.width??480.0,box.size.width*.8):floating.rect.width;
    final height=floating==null?math.min(existing?.height??420.0,box.size.height*.8):floating.rect.height;
    return fitFloatingRect(Rect.fromLTWH(local.dx-math.min(24.0,width/2),local.dy-18,width,height),box.size);
  }
  void activateDock(String name){if(widget.cards.any((f)=>f.name==name))widget.onRaise(name);}
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(ctx,c){
    final area=Size(c.maxWidth,c.maxHeight);
    if(area.width<=0||area.height<=0)return widget.base;
    final cards=widget.cards;
    fixedKeys.removeWhere((name,key)=>!widget.docked.contains(name));
    return _DockTitles(titles:widget.titles,child:Stack(key:host,clipBehavior:Clip.hardEdge,fit:StackFit.expand,children:[
      _FixedDockScope(keys:fixedKeys,child:widget.base),
      for(var i=0;i<cards.length;i++) _FloatingFrame(key:ValueKey(cards[i].name),card:cards[i],area:area,
        front:i==cards.length-1,onRaise:()=>activateDock(cards[i].name),
        onRect:(r)=>widget.onRect(cards[i].name,r),onDock:(target,side)=>widget.onDock(cards[i].name,target,side),
        onHide:widget.onHide==null?null:()=>widget.onHide!(cards[i].name),onPreview:previewAt,onRelease:(point)=>releaseAt(cards[i].name,point),header:widget.buildHeader?.call(cards[i].name),child:widget.buildDock(cards[i].name)),
      if(preview!=null)Positioned.fromRect(rect:preview!.$3,child:IgnorePointer(child:DockDropHighlight(zone:preview!.$2))),
    ]));
  });
}

class DockDropHighlight extends StatelessWidget{
  const DockDropHighlight({super.key,required this.zone});final String zone;
  @override Widget build(BuildContext context){final c=Theme.of(context).colorScheme;return DecoratedBox(decoration:BoxDecoration(color:c.primary.withValues(alpha:.22),border:Border.all(color:c.primary,width:2),borderRadius:BorderRadius.circular(10)));}
}

class _FloatingFrame extends StatefulWidget {
  const _FloatingFrame({super.key,required this.card,required this.area,required this.front,
    required this.onRaise,required this.onRect,required this.onDock,required this.child,required this.onPreview,required this.onRelease,this.onHide,this.header});
  final FloatingDock card; final Size area; final bool front;
  final VoidCallback onRaise;final VoidCallback? onHide; final ValueChanged<Rect> onRect;
  final ValueChanged<Offset?> onPreview;final ValueChanged<Offset> onRelease;
  final void Function(String?,String) onDock; final Widget child;final Widget? header;
  @override State<_FloatingFrame> createState()=>_FloatingFrameState();
}
class _FloatingFrameState extends State<_FloatingFrame> {
  Rect? start; Offset? pointer,lastPoint;
  double get minHeight=>widget.card.name=='タイムライン'||widget.card.name=='タイムライン 2'?116:220;
  Rect get fitted=>fitFloatingRect(widget.card.rect,widget.area,minHeight:minHeight);
  void begin(DragStartDetails d){start=fitted;pointer=d.globalPosition;widget.onRaise();}
  void update(DragUpdateDetails d,int dx,int dy){
    if(start==null||pointer==null)return;
    final delta=d.globalPosition-pointer!;
    widget.onRect(dx==0&&dy==0?fitFloatingRect(start!.shift(delta),widget.area,minHeight:minHeight):resizeFloatingRect(start!,delta,widget.area,dx,dy,minHeight:minHeight));
  }
  void end([dynamic _]){start=null;pointer=null;lastPoint=null;}
  void move(DragUpdateDetails d){update(d,0,0);lastPoint=d.globalPosition;widget.onPreview(lastPoint);}
  void finish(DragEndDetails d){final point=lastPoint==null?null:d.globalPosition;end();if(point!=null)widget.onRelease(point);else widget.onPreview(null);}
  void cancelMove(){end();widget.onPreview(null);}
  Widget grip(int dx,int dy) => Positioned(left:dx<0?0:dx==0?12:null,right:dx>0?0:dx==0?12:null,
    top:dy<0?0:dy==0?48:null,bottom:dy>0?0:dy==0?12:null,width:dx==0?null:12,height:dy==0?null:dy<0?2:12,
    child:MouseRegion(cursor:dy==0?SystemMouseCursors.resizeLeftRight:dx==0?SystemMouseCursors.resizeUpDown:(dx==dy)?SystemMouseCursors.resizeDownRight:SystemMouseCursors.resizeDownLeft,
      child:GestureDetector(key:ValueKey('float-resize-${widget.card.name}-$dx-$dy'),behavior:HitTestBehavior.opaque,onPanStart:begin,onPanUpdate:(d)=>update(d,dx,dy),onPanEnd:end,onPanCancel:end,
        child:const SizedBox.expand())));
  @override Widget build(BuildContext context){
    final r=fitted, name=widget.card.name;
    final duration=MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:400);
    return Positioned.fromRect(rect:r,child:Listener(behavior:HitTestBehavior.opaque,onPointerDown:(_)=>widget.onRaise(),
      child:TweenAnimationBuilder<double>(tween:Tween<double>(begin:0,end:1),duration:duration,curve:const DockEntrySpring(),
        builder:(ctx,v,child)=>Opacity(opacity:v.clamp(0.0,1.0).toDouble(),child:Transform.scale(scale:.97+.03*v,child:child)),
        child:Stack(fit:StackFit.expand,children:[ExpressiveDockCard(name:name,floating:true,front:widget.front,header:widget.header,child:widget.child,
          onHide:widget.onHide,onMoveStart:begin,onMove:move,onMoveEnd:finish,onMoveCancel:cancelMove,onReturn:()=>widget.onDock(null,'bottom')),
          grip(-1,0),grip(1,0),grip(0,1),grip(-1,1),grip(1,1),grip(0,-1),grip(-1,-1),grip(1,-1),
        ]))));
  }
}
