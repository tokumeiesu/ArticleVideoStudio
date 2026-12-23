import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';
import 'mesh_editor.dart' show MeshView,MeshRotationRing,meshRingHit,meshWrappedAngle,MeshRotationRingPainter;
import 'modeling_chrome.dart';
import 'blender_tools844.dart';

List<double> sceneVector(dynamic value)=>(value as List).map((v)=>(v as num).toDouble()).toList();

/// GPU fit is in internal Y-up coordinates, before the view's yaw/pitch.
class SceneViewProjection {
 const SceneViewProjection(this.center,this.fit,this.view);
 final List<double> center;final double fit;final MeshView view;
 Offset project(List<double> internal,Size size)=>view.project(view.transform(List<double>.generate(3,(i)=>(internal[i]-center[i])*fit)),size);
 Offset world(List<double> p,Size size)=>project(modelingWorldToMesh(p),size);
 Offset axis(List<double> origin,int axis,Size size){final end=List<double>.of(origin);end[axis]+=1;return world(end,size)-world(origin,size);}
 List<double>? screenMove847(List<double> origin,Size size,Offset delta){
   final axes=[for(var i=0;i<3;i++)axis(origin,i,size)];
   final a=axes.fold<double>(0,(v,e)=>v+e.dx*e.dx);
   final b=axes.fold<double>(0,(v,e)=>v+e.dx*e.dy);
   final d=axes.fold<double>(0,(v,e)=>v+e.dy*e.dy);
   final det=a*d-b*b;
   if(!det.isFinite||det<1e-10)return null;
   final x=(d*delta.dx-b*delta.dy)/det,y=(a*delta.dy-b*delta.dx)/det;
   return [for(final e in axes)e.dx*x+e.dy*y];
 }
 List<double>? viewAxis847(List<double> origin,Size size){
   final v=[for(var i=0;i<3;i++)axis(origin,i,size)];
   final x=v.map((e)=>e.dx).toList(),y=v.map((e)=>-e.dy).toList();
   final n=[x[1]*y[2]-x[2]*y[1],x[2]*y[0]-x[0]*y[2],x[0]*y[1]-x[1]*y[0]];
   final norm=math.sqrt(n.fold<double>(0,(v,e)=>v+e*e));
   return norm<1e-10||!norm.isFinite?null:n.map((e)=>e/norm).toList();
 }

}

/// Compose a world-axis rotation with existing Euler XYZ (Rz Ry Rx).
List<double> sceneWorldRotation(List<double> rotation,int axis,double degrees){
 final delta=List<double>.filled(3,0);delta[axis]=degrees;
 final columns=List.generate(3,(i)=>modelingRotate(modelingRotate(List<double>.generate(3,(j)=>i==j?1.0:0.0),rotation),delta));
 final c=columns[0],b=columns[1],d=columns[2],cy=math.sqrt(c[0]*c[0]+c[1]*c[1]);
 final x=cy>1e-10?math.atan2(b[2],d[2]):0.0;
 final y=math.atan2(-c[2],cy),z=cy>1e-10?math.atan2(c[1],c[0]):math.atan2(-b[0],b[1]);
 return [x*180/math.pi,y*180/math.pi,z*180/math.pi];
}

/// A scene object is addressed by the existing camera name or light slot. Mesh
/// placements keep their existing IDs; no duplicate scene or undo store.
class SceneObjectTransformTarget {
 const SceneObjectTransformTarget({required this.identity,required this.origin,required this.operations,required this.command,this.extended,this.orientation});
 final String identity;final List<double> origin;final Set<String> operations;
 final Json? Function(String operation,int? axis,double amount) command;
 final Json? Function(String operation,int? axis,double amount,bool local,List<double>? vector)? extended;
 final List<double>? orientation;
 Offset projectedAxis(SceneViewProjection view,int a,Size size,{bool local=false}){
   if(!local||orientation==null)return view.axis(origin,a,size);
   final dir=modelingRotate(List<double>.generate(3,(j)=>j==a?1:0),orientation!);
   return view.world(List<double>.generate(3,(j)=>origin[j]+dir[j]),size)-view.world(origin,size);
 }
}

Json? sceneAuxiliaryEdit(Json base,String target,String? cameraName,String folder,int revision,String operation,int? axis,double amount){
 if(!amount.isFinite||axis!=null&&(axis<0||axis>2))return null;
 Json? edit(Json value,String loc,String rot,{bool area=false,bool move=true,bool rotate=true}){
  if(operation=='move'&&move&&axis!=null){final v=sceneVector(value[loc]);v[axis]+=amount;if(v.any((x)=>!x.isFinite||x.abs()>1000))return null;return {...value,loc:v};}
  if(operation=='rotate'&&rotate&&axis!=null)return {...value,rot:sceneWorldRotation(sceneVector(value[rot]),axis,amount)};
  if(operation=='scale'&&area&&amount>0){final size=(value['size'] as num)*amount;if(size<.01||size>1000)return null;return {...value,'size':size};}return null;
 }
 if(target=='camera'&&cameraName!=null){final next=edit(base,'location','rotation');return next==null?null:{'op':'edit_scene_camera','folder':folder,'name':cameraName,'action':'update','settings':next,'expected_revision':revision};}
 Json? next;
 if(target=='light'){next=edit(base,'location','light_rotation',move:false);}
 else if(target.startsWith('light:')){final index=int.tryParse(target.substring(6)),lights=(base['extra_lights'] as List).map((v)=>Map<String,dynamic>.from(v as Map)).toList();if(index==null||index<0||index>=lights.length)return null;final light=lights[index],kind=light['kind'];final changed=edit(light,'location','rotation',move:kind!='directional',rotate:kind!='point',area:kind=='area');if(changed==null)return null;lights[index]=changed;next={...base,'extra_lights':lights};}
 return next==null?null:{'op':'set_scene_render','folder':folder,'settings':next,'expected_revision':revision};
}


Json? sceneGroupTransformCommand(String folder,int revision,List<String> ids,String op,int? axis,double amount,List<double> cursor,
 {bool local=false,List<double>? vector}){
 if(ids.isEmpty||!amount.isFinite||!const ['move','rotate','scale'].contains(op)||axis!=null&&(axis<0||axis>2)||op=='scale'&&amount<=0)return null;
 final validVector=vector?.length==3&&(vector?.every((v)=>v.isFinite&&v.abs()<=2000)??false);
 if(vector!=null&&(!validVector||axis!=null||op=='scale'||local))return null;
 if(axis==null&&op!='scale'&&vector==null)return null;
 final mode=vector!=null?(op=='move'?'move_vector':'rotate_axis'):op+'_'+(axis==null?'uniform':'xyz'[axis]);
 return {'op':'transform_scene_group','folder':folder,'ids':ids,'operation':mode,'amount':amount,
    if(vector!=null)'vector':vector,'pivot':'median','cursor':cursor,'local':local&&axis!=null,'expected_revision':revision};
}
/// Shared Blender-style world-axis controls. A gesture previews its axis/amount
/// and commits exactly once through the native scene command. The native core
/// remains authoritative for mesh group transforms and parent propagation.
class SceneObjectTransformOverlay extends StatefulWidget {
 const SceneObjectTransformOverlay({super.key,required this.target,required this.projection,required this.onCommit,required this.onPreview,required this.requestFocus,this.showShelf=true,this.cursorSelected=false,this.selectCursor,this.selectPointer,this.selectMeasure,this.measureSelected=false,this.annotationSelected=false,this.selectAnnotation,this.addPrimitive});
 final bool showShelf,cursorSelected,measureSelected,annotationSelected;final VoidCallback? selectCursor,selectPointer,selectMeasure,selectAnnotation;final ValueChanged<String>? addPrimitive;
 final SceneObjectTransformTarget? target;final SceneViewProjection projection;final ValueChanged<Json> onCommit;final void Function(String?,Json?) onPreview;final VoidCallback requestFocus;
 @override SceneObjectTransformOverlayState createState()=>SceneObjectTransformOverlayState();
}
class SceneObjectTransformOverlayState extends State<SceneObjectTransformOverlay> {
 String? tool,operation,identity;
 int? axis;
 String numeric='';
 double amount=0,rawAngle=0;
 List<double>? slide;
 Offset delta=Offset.zero,lastMotion=Offset.zero;
 double? previousAngle;
 bool dragging=false,panel=false,local=false;
 Size size=Size.zero;
 Offset? hover,modalOrigin;
 bool get active=>operation!=null;
 double get neutral=>operation=='scale'?1:0;
 @override void didUpdateWidget(covariant SceneObjectTransformOverlay oldWidget){
   super.didUpdateWidget(oldWidget);
   if(oldWidget.target?.identity!=widget.target?.identity){
     reset();if(!(widget.target?.operations.contains(tool)??false))tool=null;
   }
 }
 void reset(){operation=null;axis=null;identity=null;numeric='';amount=0;rawAngle=0;slide=null;
   delta=Offset.zero;lastMotion=Offset.zero;previousAngle=null;dragging=false;panel=false;modalOrigin=null;local=false;}
 void cancel(){if(active){setState(reset);widget.onPreview(null,null);widget.requestFocus();}}
 void start(String op,{int? constrained,bool drag=false,bool inputs=false}){
   final t=widget.target;if(t==null||!t.operations.contains(op))return;widget.requestFocus();
   setState((){reset();operation=op;identity=t.identity;axis=constrained;amount=neutral;dragging=drag;
     panel=inputs;modalOrigin=hover;if(inputs&&op!='scale')axis=0;});
 }
 Json? draftCommand(){
   final t=widget.target,op=operation;
   if(t==null||op==null||identity!=t.identity)return null;
   final v=numeric.isEmpty?amount:double.tryParse(numeric);
   if(v==null||!v.isFinite)return null;
   if(axis==null&&op=='move'){
     final ds=slide,e=t.extended;
     return ds==null||e==null||ds.every((x)=>x.abs()<1e-8)?null:e(op,null,1,false,ds);
   }
   if(v==neutral)return null;
   if(axis==null&&op=='rotate'){
     final n=widget.projection.viewAxis847(t.origin,size);
     return n==null?null:t.extended?.call(op,null,v,false,n);
   }
   final e=t.extended;
   return e!=null?e(op,axis,v,local,null):t.command(op,axis,v);
 }
 void preview()=>widget.onPreview(identity,draftCommand());
 bool get changed=>operation=='move'&&axis==null?(slide?.any((x)=>x.abs()>=1e-8)??numeric.isNotEmpty):
   (numeric.isEmpty?amount:double.tryParse(numeric))!=neutral;
 void finish(){
   final cmd=draftCommand();
   if(cmd==null&&changed){ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.c71cee8c0cb182f2'))));if(dragging)cancel();return;}
   setState(reset);widget.onPreview(null,null);widget.requestFocus();if(cmd!=null)widget.onCommit(cmd);
 }
 void constrain(int? a,{bool? localAxis}){
   final same=axis==a;
   setState((){
     if(localAxis!=null){axis=a;local=localAxis;}
     else if(!same){axis=a;local=false;}
     else if(!local&&widget.target?.extended!=null){local=true;}
     else{axis=null;local=false;}
     amount=neutral;delta=Offset.zero;lastMotion=Offset.zero;rawAngle=0;slide=null;previousAngle=null;modalOrigin=hover;
     if(axis==null&&operation=='move')numeric='';
   });
   preview();
 }
 KeyEventResult key(KeyEvent event){
   if(panel)return KeyEventResult.ignored;
   if(event is! KeyDownEvent&&event is! KeyRepeatEvent)return active?KeyEventResult.handled:KeyEventResult.ignored;
   final k=event.logicalKey,hw=HardwareKeyboard.instance;
   if(active){
     if(k==LogicalKeyboardKey.escape){cancel();return KeyEventResult.handled;}
     if(k==LogicalKeyboardKey.enter||k==LogicalKeyboardKey.numpadEnter){finish();return KeyEventResult.handled;}
     final a=[LogicalKeyboardKey.keyX,LogicalKeyboardKey.keyY,LogicalKeyboardKey.keyZ].indexOf(k);
     if(a>=0&&!dragging){if(event is KeyDownEvent)constrain(a);return KeyEventResult.handled;}
     if(k==LogicalKeyboardKey.backspace){setState(()=>numeric=numeric.isEmpty?'':numeric.substring(0,numeric.length-1));preview();return KeyEventResult.handled;}
     final char=event.character;
     if(!dragging&&char!=null&&RegExp(r'^[0-9.\-]$').hasMatch(char)&&numeric.length<16){
       if(axis==null&&operation=='move'&&widget.target?.extended!=null)return KeyEventResult.handled;
       setState(()=>numeric+=char);preview();return KeyEventResult.handled;
     }
     return KeyEventResult.handled;
   }
   if(hw.isControlPressed||hw.isMetaPressed||hw.isAltPressed||hw.isShiftPressed)return KeyEventResult.ignored;
   final op=k==LogicalKeyboardKey.keyG?'move':k==LogicalKeyboardKey.keyR?'rotate':k==LogicalKeyboardKey.keyS?'scale':null;
   if(op!=null&&widget.target?.operations.contains(op)==true){
     if(event is KeyDownEvent)start(op);
     return KeyEventResult.handled;
   }
   return KeyEventResult.ignored;
 }
 double get fine=>HardwareKeyboard.instance.isShiftPressed ? 0.1 : 1.0;
 void hoverAt(Offset point){
   hover=point;if(!active||dragging||numeric.isNotEmpty||panel)return;
   modalOrigin??=point;
   final t=widget.target;if(t==null)return;
   final a=axis;
   if(a==null&&operation=='rotate'&&t.extended!=null){
     final d=point-widget.projection.world(t.origin,size);
     if(d.distance<6){previousAngle=null;return;}
     final angle=math.atan2(-d.dy,d.dx),prior=previousAngle;previousAngle=angle;
     if(prior!=null){rawAngle+=meshWrappedAngle(angle-prior)*180/math.pi*fine;setState(()=>amount=snap(rawAngle,5));preview();}
     return;
   }
   final p=point-modalOrigin!;
   delta+=(p-lastMotion)*fine;lastMotion=p;
   if(a==null&&operation=='move'){
     final ds=t.extended==null?null:widget.projection.screenMove847(t.origin,size,delta);
     if(ds!=null){setState(()=>slide=[for(final v in ds)snap(v,.1)]);preview();}
     return;
   }
   if(a==null&&operation!='scale')return;
   updateAmount(delta,a==null?const Offset(1,0):t.projectedAxis(widget.projection,a,size,local:local));
 }
 double snap(double v,double step)=>HardwareKeyboard.instance.isControlPressed?(v/step).round()*step:v;
 void updateAmount(Offset d,Offset vector){
   if(vector.distanceSquared<.0001)return;
   final travel=(d.dx*vector.dx+d.dy*vector.dy)/vector.distance;
   final next=operation=='scale'?math.exp((travel/90).clamp(-4.0,4.0)):operation=='rotate'?travel*.5:travel/vector.distance;
   setState(()=>amount=snap(next.toDouble(),operation=='rotate'?5:.1));preview();
 }
 void numericPanel(){
   if(!active){final t=widget.target;if(t==null)return;
     start(tool??(t.operations.contains('move')?'move':t.operations.first),inputs:true);
   }else{
     setState((){panel=true;if(axis==null&&operation=='move'){axis=0;slide=null;numeric='';amount=0;}});
     preview();
   }
 }
 Future<void> addMenu879()async{
   final p=await _toolMenu879(context,const [('plane','平面'),('cube','立方体'),('sphere','UV球'),('cylinder','円柱'),('cone','円錐'),('torus','トーラス')]);
   if(mounted&&p!=null)widget.addPrimitive?.call(p);
 }
 Future<void> transformMenu879()async{
   final t=widget.target;if(t==null)return;
   final op=await _toolMenu879(context,[for(final x in t.operations)(x,switch(x){'move'=>'移動 (G)','rotate'=>'回転 (R)',_=>'拡縮 (S)'})]);
   if(mounted&&op!=null&&widget.target?.identity==t.identity){widget.selectPointer?.call();widget.requestFocus();setState(()=>tool=op);}
 }
 @override Widget build(BuildContext context)=>LayoutBuilder(builder:(context,limits){
   size=Size(limits.maxWidth,limits.maxHeight);
   final t=widget.target;
   if(size.isEmpty)return const SizedBox.shrink();
   if(t==null||widget.cursorSelected||widget.measureSelected||widget.annotationSelected)return Stack(children:[
     if(widget.showShelf)Positioned(left:3,top:4,bottom:42,child:BlenderToolShelf844(
       edit:false,enabled:true,selected:widget.annotationSelected?'annotate':widget.measureSelected?'measure':widget.cursorSelected?'cursor':'select',hidden:const {'box'},
       actions:{if(widget.selectCursor!=null)'cursor':widget.selectCursor!,if(widget.selectMeasure!=null)'measure':widget.selectMeasure!,if(widget.selectAnnotation!=null)'annotate':widget.selectAnnotation!,if(widget.addPrimitive!=null)'add':addMenu879,
         if(t!=null&&t.operations.isNotEmpty)'transform':transformMenu879,
         if(t!=null)for(final op in t.operations)op:(){widget.selectPointer?.call();widget.requestFocus();setState(()=>tool=op);},
         'select':(){widget.requestFocus();widget.selectPointer?.call();setState(()=>tool=null);}}))]);
   final origin=widget.projection.world(t.origin,size),axes=[for(var i=0;i<3;i++)t.projectedAxis(widget.projection,i,size,local:local)];
   final pixelUnit=92*math.min(size.width/960,size.height/540)*widget.projection.fit*widget.projection.view.zoom;
   final shown=operation??tool,ends=[for(final a in axes)a.distance<.01?null:origin+a/a.distance*58];
   final ringAxes=[for(final a in axes)a*(58/math.max(.00001,pixelUnit))];
   final rings=List.generate(3,(i)=>MeshRotationRing(origin,ringAxes[(i+1)%3],ringAxes[(i+2)%3]));
   final visible=(Offset.zero&size).inflate(3).contains(origin);
   final hasExtended=t.extended!=null;
   final shape=slide?.map((v)=>v.toStringAsFixed(2)).join(', ')??(numeric.isEmpty?amount.toStringAsFixed(3):numeric);
   final tag=axis==null?(operation=='scale'?'均等':'ビュー'):'${'XYZ'[axis!]} ${local?'ローカル':'グローバル'}';
   return Stack(clipBehavior:Clip.hardEdge,children:[
     if(visible&&shown=='rotate'&&(!active||dragging))Positioned.fill(child:GestureDetector(behavior:HitTestBehavior.deferToChild,
       onPanDown:(d){final a=meshRingHit(rings,d.localPosition);if(a==null)return;start('rotate',constrained:a,drag:true);previousAngle=rings[a].angle(d.localPosition);},
       onPanUpdate:(d){if(!dragging||axis==null||operation!='rotate')return;final a=rings[axis!].angle(d.localPosition),p=previousAngle;if(a==null||p==null)return;
         rawAngle+=meshWrappedAngle(a-p)*180/math.pi*fine;previousAngle=a;setState(()=>amount=snap(rawAngle,5));preview();},
       onPanEnd:(_){if(dragging)finish();},onPanCancel:cancel,onSecondaryTapDown:(_)=>cancel(),
       child:CustomPaint(painter:MeshRotationRingPainter(rings,active:axis)))),
     if(visible&&(shown=='move'||shown=='scale')&&(!active||dragging))...[
       Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_SceneAxisPainter(origin,ends,shown=='scale')))),
       for(var i=0;i<3;i++)if(ends[i]!=null)Positioned(left:ends[i]!.dx-14,top:ends[i]!.dy-14,width:28,height:28,
         child:GestureDetector(behavior:HitTestBehavior.opaque,onPanStart:(_)=>start(shown!,constrained:i,drag:true),
           onPanUpdate:(d){if(!dragging||axis!=i)return;delta+=d.delta*fine;updateAmount(delta,axes[i]);},
           onPanEnd:(_){if(dragging)finish();},onPanCancel:cancel,onSecondaryTapDown:(_)=>cancel(),child:const SizedBox.expand()))],
     if(active&&!dragging)Positioned.fill(child:MouseRegion(onHover:(e)=>hoverAt(e.localPosition),
       child:GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(_){if(!panel)finish();},onSecondaryTapDown:(_)=>cancel(),
       onPanUpdate:(d)=>hoverAt(d.localPosition),onPanEnd:(_){if(!panel)finish();},onPanCancel:cancel))),
     if(active&&axis!=null)Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_SceneAxisGuide(origin,axes[axis!],axis!)))),
     if(active)Positioned(left:48,top:2,right:10,child:Material(color:const Color(0xec252525),borderRadius:BorderRadius.circular(5),
       child:Padding(padding:const EdgeInsets.all(5),child:Theme(data:ThemeData.dark(),child:CallbackShortcuts(
         bindings:{const SingleActivator(LogicalKeyboardKey.escape):cancel},
         child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Wrap(spacing:6,crossAxisAlignment:WrapCrossAlignment.center,children:[
          Text('${operation=='move'?avsMessage822(context,'gui.38c6a301de332de0'):operation=='rotate'?avsMessage822(context,'gui.cef4c03cb8fd26ec'):avsMessage822(context,'gui.b6d780e2c6873ab3')} $tag: $shape',style:const TextStyle(fontSize:11)),
          if(!panel&&!dragging)TextButton(key:const ValueKey('transform-numeric-resume847'),onPressed:numericPanel,child: Text(avsMessage822(context,'gui.5348c79b9d997eaa'))),
          if(!dragging)TextButton(key:const ValueKey('transform-commit847'),onPressed:finish,child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4'))),
          TextButton(key:const ValueKey('transform-cancel847'),onPressed:cancel,child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
        ]),
        if(panel)Wrap(spacing:6,crossAxisAlignment:WrapCrossAlignment.center,children:[
          for(var i=0;i<3;i++)ChoiceChip(key:ValueKey('transform-axis-$i-847'),label:Text('XYZ'[i]),selected:axis==i,
            onSelected:(_)=>constrain(i,localAxis:local)),
          if(operation=='scale'||operation=='rotate'&&hasExtended)ChoiceChip(label:Text(operation=='scale'?avsMessage822(context,'gui.20daf19d842fc952'):avsMessage822(context,'gui.8f76ff3391eb8568')),
            selected:axis==null,onSelected:(_)=>constrain(null,localAxis:false)),
          if(hasExtended&&axis!=null)FilterChip(key:const ValueKey('transform-local847'),label: Text(avsMessage822(context,'gui.3fc87712ed56affa')),
            selected:local,onSelected:(value)=>constrain(axis,localAxis:value)),
          SizedBox(width:105,child:TextFormField(key:const ValueKey('transform-value847'),initialValue:numeric,
              keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),
              decoration: InputDecoration(isDense:true,labelText:avsMessage822(context,'gui.66ba5033dd080001')),maxLength:16,
              buildCounter:(_, {required currentLength,required isFocused,required maxLength})=>null,
              onChanged:(v){setState(()=>numeric=v.trim());preview();},onFieldSubmitted:(_)=>finish())),
        ]),
       ])))))),
     if(!active&&widget.showShelf)Positioned(left:3,top:4,bottom:42,child:Column(mainAxisSize:MainAxisSize.min,children:[
       Flexible(child:BlenderToolShelf844(edit:false,enabled:true,selected:tool??'select',hidden:const {'box'},
         actions:{if(widget.selectCursor!=null)'cursor':widget.selectCursor!,if(widget.selectMeasure!=null)'measure':widget.selectMeasure!,if(widget.selectAnnotation!=null)'annotate':widget.selectAnnotation!,if(widget.addPrimitive!=null)'add':addMenu879, 'select':(){widget.requestFocus();widget.selectPointer?.call();setState(()=>tool=null);},
           if(t.operations.isNotEmpty)'transform':transformMenu879,for(final op in t.operations)op:(){widget.requestFocus();setState(()=>tool=tool==op?null:op);}})),
       Material(color:const Color(0xd9252525),borderRadius:BorderRadius.circular(4),child:IconButton(
         key:const ValueKey('transform-input847'),tooltip:avsMessage822(context,'gui.b2bcb3f86d61a3f2'),onPressed:numericPanel,icon:const Icon(Icons.dialpad,color:Colors.white70,size:18))),
     ])),
   ]);
 });
}


class _SceneAxisPainter extends CustomPainter{
 const _SceneAxisPainter(this.origin,this.ends,this.scale);final Offset origin;final List<Offset?> ends;final bool scale;
 @override void paint(Canvas c,Size size){for(var i=0;i<3;i++){final e=ends[i];if(e==null)continue;final p=Paint()..color=modelingAxisColors[i]..strokeWidth=2;final v=(e-origin)/(e-origin).distance,n=Offset(-v.dy,v.dx);c.drawLine(origin,e,p);if(scale){c.drawRect(Rect.fromCenter(center:e,width:10,height:10),p);}else{c.drawPath(Path()..moveTo(e.dx,e.dy)..lineTo((e-v*12+n*5).dx,(e-v*12+n*5).dy)..lineTo((e-v*12-n*5).dx,(e-v*12-n*5).dy)..close(),p);}}}
 @override bool shouldRepaint(covariant _SceneAxisPainter old)=>true;
}
class _SceneAxisGuide extends CustomPainter{
 const _SceneAxisGuide(this.origin,this.axis,this.index);final Offset origin,axis;final int index;
 @override void paint(Canvas c,Size size){if(axis.distance<.001)return;final v=axis/axis.distance*size.longestSide*2;c.drawLine(origin-v,origin+v,Paint()..color=modelingAxisColors[index].withAlpha(160)..strokeWidth=1);}
 @override bool shouldRepaint(covariant _SceneAxisGuide old)=>true;
}

Future<String?> _toolMenu879(BuildContext context,List<(String,String)> choices){
 final overlay=Overlay.of(context).context.findRenderObject()! as RenderBox;
 final screen=context.findRenderObject()! as RenderBox;
 final p=overlay.globalToLocal(screen.localToGlobal(const Offset(46,48)));
 return showMenu<String>(context:context,position:RelativeRect.fromSize(p&Size.zero,overlay.size),
   items:[for(final (id,label) in choices)PopupMenuItem(value:id,child:Text(label))]);
}
