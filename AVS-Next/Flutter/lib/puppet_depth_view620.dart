import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'puppet_document.dart';
import 'puppet_depth619.dart';
import 'puppet_depth_tools621.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_path614.dart';
import 'puppet_bone625.dart';

/// Local control cage, not a posed model renderer. Row-major grid order and
/// path point order match the serialized depths array. No pose is baked.
class PuppetDepthCage620 {
  PuppetDepthCage620(this.points,this.edges,this.depths);
  final List<Offset> points;
  final List<(int,int)> edges;
  final List<double> depths;
  static PuppetDepthCage620 read(PuppetPart part){
    final depths=PuppetDepth619.read(part);
    if(part.raw['type']=='GridDeformer'){
      final g=PuppetGridDeformer612.read(part),cols=g.x.length,rows=g.y.length;
      return PuppetDepthCage620([for(final y in g.y)for(final x in g.x)Offset(x,y)],
        [for(var y=0;y<rows;y++)for(var x=0;x<cols;x++)...[
          if(x+1<cols)(y*cols+x,y*cols+x+1),if(y+1<rows)(y*cols+x,(y+1)*cols+x)]],depths??List<double>.filled(cols*rows,0.0));
    }
    final p=PuppetPath614.read(part).points;
    return PuppetDepthCage620(p,[for(var i=1;i<p.length;i++)(i-1,i)],depths??List<double>.filled(p.length,0.0));
  }
  static List<double> offset(List<double> start,Set<int> selected,double delta){
    if(!delta.isFinite||selected.any((i)=>i<0||i>=start.length))throw const FormatException('Depth selection/delta');
    final next=[for(var i=0;i<start.length;i++)start[i]+(selected.contains(i)?delta:0.0)];
    if(next.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Depth range');
    return next;
  }
}

/// One rig endpoint transformed into the target deformer’s local XY space.
/// Z remains in model units; targetToRig converts an XY drag back to the rig.
class PuppetDepthBonePoint620 {
  const PuppetDepthBonePoint620({required this.index,required this.name,required this.head,required this.tail,required this.targetToRig,required this.rigIndex});
  final int index,rigIndex;
  final String name;
  final List<double> head,tail;
  /// [a,b,c,d] maps target-local XY vectors to rig-local XY vectors.
  final List<double> targetToRig;
  List<double> rigDelta(Offset xy,double z){
    if(targetToRig.length!=4||!xy.dx.isFinite||!xy.dy.isFinite||!z.isFinite)throw const FormatException('DepthBone delta');
    final x=targetToRig[0]*xy.dx+targetToRig[2]*xy.dy;
    final y=targetToRig[1]*xy.dx+targetToRig[3]*xy.dy;
    final out=[x,y,z];if(out.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('DepthBone delta range');return out;
  }
  static List<PuppetDepthBonePoint620> read(PuppetDocument doc,int target){
    if(target<0||target>=doc.parts.length)return const [];
    final targetPart=doc.parts[target],targetId=targetPart.raw['uuid'];
    if(targetId is! int)return const [];
    final matches=<PuppetPart>[];
    for(final rig in doc.parts.where((p)=>p.raw['type']=='DepthRigRoot')){
      try{if(PuppetBone625.bindings(rig).any((b)=>b['target']==targetId))matches.add(rig);}catch(_){return const [];}
    }
    // A target with multiple rigs has ambiguous source ownership. Do not draw
    // or edit a guessed skeleton; the normal admission validator rejects it.
    if(matches.length!=1)return const [];
    final rig=matches.single,rm=rig.matrix,tm=targetPart.matrix;
    List<double> toTarget(List<double> v){
      if(v.length!=3||v.any((x)=>!x.isFinite))throw const FormatException('DepthBone endpoint');
      final wx=rm[0]*v[0]+rm[2]*v[1]+rm[4],wy=rm[1]*v[0]+rm[3]*v[1]+rm[5];
      final (x,y)=PuppetGridDeformer612.inverse(tm,wx,wy);
      return [x,y,v[2]];
    }
    late final double a,b,c,d;
    try{final x=PuppetGridDeformer612.inverse(rm,tm[0],tm[1],vector:true),y=PuppetGridDeformer612.inverse(rm,tm[2],tm[3],vector:true);a=x.$1;b=x.$2;c=y.$1;d=y.$2;}catch(_){return const [];}
    final result=<PuppetDepthBonePoint620>[];
    for(final bone in PuppetBone625.bones(doc,rig.index)){
      try{result.add(PuppetDepthBonePoint620(index:bone.index,name:bone.name,head:toTarget(PuppetBone625.head(bone)),tail:toTarget(PuppetBone625.tail(bone)),targetToRig:[a,b,c,d],rigIndex:rig.index));}catch(_){return const [];}
    }
    return List.unmodifiable(result);
  }
}

/// Orthographic yaw/pitch from nijigenerate viewport/depth/camera.d.
/// A frozen projection during a gesture prevents auto-fit feedback.
class PuppetDepthProjection620 {
  PuppetDepthProjection620(this.yaw,this.pitch,this.size,PuppetDepthCage620 cage,double zoom,{List<(Offset,double)> extraPoints=const []}){
    depthUnit=PuppetDepthTools621.displayScale(cage.points);
    final all=[for(var i=0;i<cage.points.length;i++)...[
      project(cage.points[i],0,yaw,pitch),project(cage.points[i],-cage.depths[i]*depthUnit,yaw,pitch)],
      for(final extra in extraPoints)project(extra.$1,-extra.$2*depthUnit,yaw,pitch)];
    var l=all.first.dx,r=l,t=all.first.dy,b=t;
    for(final p in all){l=math.min(l,p.dx);r=math.max(r,p.dx);t=math.min(t,p.dy);b=math.max(b,p.dy);}
    center=Offset((l+r)/2,(t+b)/2);
    scale=math.min(math.max(1.0,size.width-48)/math.max(1.0,r-l),math.max(1.0,size.height-48)/math.max(1.0,b-t))*zoom;
  }
  final double yaw,pitch;final Size size;late final Offset center;late final double scale,depthUnit;
  static Offset project(Offset p,double z,double yaw,double pitch){
    final cy=math.cos(yaw),sy=math.sin(yaw),cp=math.cos(pitch),sp=math.sin(pitch);
    return Offset(p.dx*cy+z*sy,p.dy*cp-(-p.dx*sy+z*cy)*sp);
  }
  Offset screen(Offset p,double z)=>(project(p,-z*depthUnit,yaw,pitch)-center)*scale+size.center(Offset.zero);
  Offset get depthAxis=>project(Offset.zero,-depthUnit,yaw,pitch)*scale;
  double depthDelta(Offset pixels){final a=depthAxis;return a.distanceSquared>1e-8?(pixels.dx*a.dx+pixels.dy*a.dy)/a.distanceSquared:-pixels.dy/(scale*depthUnit);}
  /// Resolve a screen drag on the XY plane (Z fixed) into local model units.
  Offset boneXYDelta(Offset pixels){
    final cy=math.cos(yaw),sy=math.sin(yaw),cp=math.cos(pitch),sp=math.sin(pitch);
    if(scale<=0||cy.abs()<1e-6||cp.abs()<1e-6)throw const FormatException('DepthBone XY projection is edge-on');
    final sx=pixels.dx/scale,syPixels=pixels.dy/scale,x=sx/cy,y=(syPixels-x*sy*sp)/cp;
    final out=Offset(x,y);if(!out.dx.isFinite||!out.dy.isFinite||out.distance>1e9)throw const FormatException('DepthBone XY drag range');return out;
  }
  /// Resolve a screen drag along the projected Z axis into model-space units.
  double boneZDelta(Offset pixels){if(depthAxis.distanceSquared<1e-8)throw const FormatException('DepthBone Z axis is edge-on');final v=depthDelta(pixels)*depthUnit;if(!v.isFinite||v.abs()>1e9)throw const FormatException('DepthBone Z drag range');return v;}
  int? hit(PuppetDepthCage620 cage,Offset p){int? result;var best=144.0;for(var i=0;i<cage.points.length;i++){final d=(screen(cage.points[i],cage.depths[i])-p).distanceSquared;if(d<best){result=i;best=d;}}return result;}
}

class PuppetDepthView620 extends StatefulWidget {
  const PuppetDepthView620({super.key,required this.cage,required this.revision,required this.editable,required this.onCommit,required this.onError,this.bones=const [],this.onBoneMove});
  final PuppetDepthCage620 cage;final int revision;final bool editable;final ValueChanged<List<double>> onCommit;final ValueChanged<Object> onError;
  final List<PuppetDepthBonePoint620> bones;
  final void Function(int bone,bool tail,List<double> rigDelta)? onBoneMove;
  @override State<PuppetDepthView620> createState()=>_PuppetDepthView620State();
}
class _PuppetDepthView620State extends State<PuppetDepthView620>{
  double yaw=.6,pitch=.45,zoom=1;
  final selected=<int>{};String mode='replace',boneAxis='xy';
  Offset? down,rectEnd;PuppetDepthProjection620? frozen;List<double>? working;
  Set<int> initialSelection={};String gestureMode='replace';bool dragging=false,selecting=false;
  (int,bool)? selectedBone,boneDrag;Offset boneScreenDelta=Offset.zero;
  void clearGesture(){down=null;rectEnd=null;frozen=null;working=null;dragging=false;selecting=false;initialSelection={};boneDrag=null;boneScreenDelta=Offset.zero;}
  (int,bool)? hitBone(PuppetDepthProjection620 frame,Offset p){(int,bool)? found;var best=196.0;for(final bone in widget.bones){for(final tail in [false,true]){final v=tail?bone.tail:bone.head,screen=frame.screen(Offset(v[0],v[1]),v[2]/frame.depthUnit),distance=(screen-p).distanceSquared;if(distance<best){best=distance;found=(bone.index,tail);}}}return found;}
  List<(Offset,double)> boneBounds()=>[for(final bone in widget.bones)...[(Offset(bone.head[0],bone.head[1]),bone.head[2]/PuppetDepthTools621.displayScale(widget.cage.points)),(Offset(bone.tail[0],bone.tail[1]),bone.tail[2]/PuppetDepthTools621.displayScale(widget.cage.points))]];
  @override void didUpdateWidget(covariant PuppetDepthView620 old){super.didUpdateWidget(old);if(old.cage.depths.length!=widget.cage.depths.length){selected.clear();clearGesture();}else if(!widget.editable||old.revision!=widget.revision){clearGesture();}if(selectedBone!=null&&!widget.bones.any((b)=>b.index==selectedBone!.$1))selectedBone=null;}
  String modifier(){final k=HardwareKeyboard.instance;return k.isControlPressed&&!k.isShiftPressed?'remove':k.isShiftPressed?'add':mode;}
  void pick(int? i,String m,{bool keepGroup=false}){if(m=='replace'){if(!keepGroup||i==null||!selected.contains(i))selected.clear();if(i!=null)selected.add(i);}else if(i!=null){if(m=='remove')selected.remove(i);else selected.add(i);}}
  void commit(List<double> next){if(!widget.editable)return;try{widget.onCommit(next);}catch(e){widget.onError(e);}}
  Future<void> depthOperation621(bool ring) async {
    if(!widget.editable||frozen!=null||selected.length!=(ring?2:1))return;
    final cage=widget.cage,revision=widget.revision,anchors=selected.toList()..sort();
    final p0=cage.points[anchors.first],p1=cage.points[anchors.last];
    final unit=PuppetDepthTools621.displayScale(cage.points);
    double amount=.5,rx=(unit*3).clamp(1.0,1000.0).toDouble(),ry=(unit*2).clamp(1.0,400.0).toDouble(),shape=ring?2:1,angle=0;
    final result=await showDialog<List<double>>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
      List<double>? next;String? error;
      try{next=ring?PuppetDepthTools621.ring(cage.points,cage.depths,p0,p1,amount:amount,width:ry,hardness:shape):PuppetDepthTools621.plane(cage.points,cage.depths,p0,radiusX:rx,radiusY:ry,angle:angle,target:amount,strength:shape);}catch(e){error='$e';}
      Widget setting(String name,double value,double min,double max,ValueChanged<double> change)=>Row(children:[SizedBox(width:76,child:Text(name,style:const TextStyle(fontSize:11))),Expanded(child:Slider(value:value,min:min,max:max,onChanged:(v)=>refresh(()=>change(v)))),SizedBox(width:54,child:Text(value.toStringAsFixed(2),style:const TextStyle(fontSize:11)))]);
      final values=next;
      return AlertDialog(title:Text(ring?'Depth Ring / Bake':'Flatten Depth Plane / Bake'),content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(ring?avsMessage822(context,'gui.20409acc5e1b7aa9'):avsMessage822(context,'gui.53811147e927b4e7')),
        setting(ring?'Amount':'Target',amount,-2,2,(v)=>amount=v),
        if(!ring)setting('Radius X',rx,1,1000,(v)=>rx=v),
        setting(ring?'Width':'Radius Y',ry,1,400,(v)=>ry=v),
        if(!ring)setting('Angle',angle,-180,180,(v)=>angle=v),
        setting(ring?'Falloff':'Flatten',shape,ring?0.1:0.0,ring?8:1,(v)=>shape=v),
        if(error!=null)Text(error),
        if(values!=null)SizedBox(height:200,child:LayoutBuilder(builder:(ctx,c){final preview=PuppetDepthCage620(cage.points,cage.edges,values);final frame=PuppetDepthProjection620(yaw,pitch,Size(c.maxWidth,c.maxHeight),preview,1);return CustomPaint(painter:_DepthPainter620(preview,frame,values,anchors.toSet(),null,Theme.of(ctx).colorScheme,const [],null,null,Offset.zero),child:const SizedBox.expand());})),
         Text(avsMessage822(context,'gui.b8dd740cdb17b2be'),style:TextStyle(fontSize:11)),
      ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:values==null?null:()=>Navigator.pop(ctx,values),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]);
    }));
    if(!mounted||result==null)return;
    if(widget.revision!=revision||!widget.editable||widget.cage.points.length!=cage.points.length){widget.onError(StateError('深度編集対象が変更されました'));return;}
    if(List<int>.generate(result.length,(i)=>i).any((i)=>result[i]!=cage.depths[i]))commit(result);
  }
  void updateRect(PuppetDepthProjection620 frame,Offset end){final r=Rect.fromPoints(down!,end),c=widget.cage;selected..clear()..addAll(initialSelection);if(gestureMode=='replace')selected.clear();for(var i=0;i<c.points.length;i++){if(r.inflate(.01).contains(frame.screen(c.points[i],c.depths[i]))){if(gestureMode=='remove')selected.remove(i);else selected.add(i);}}rectEnd=end;}
  @override Widget build(BuildContext context){final colors=Theme.of(context).colorScheme;
    Widget slider(String name,double value,double min,double max,ValueChanged<double> change)=>Row(children:[SizedBox(width:42,child:Text(name,style:const TextStyle(fontSize:11))),Expanded(child:Slider(value:value,min:min,max:max,onChanged:frozen!=null?null:change))]);
    PuppetDepthBonePoint620? selectedBoneData;
    if(selectedBone!=null){for(final bone in widget.bones){if(bone.index==selectedBone!.$1){selectedBoneData=bone;break;}}}
    return Column(children:[SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
      const Text('Depth / Adjust Vertex Depth',style:TextStyle(fontSize:12,fontWeight:FontWeight.w600)),
      for(final item in [('replace','選択',Icons.mouse),('add','追加',Icons.add),('remove','解除',Icons.remove)])IconButton(tooltip:item.$2,isSelected:mode==item.$1,onPressed:frozen!=null?null:()=>setState(()=>mode=item.$1),icon:Icon(item.$3,size:17)),
      IconButton(tooltip:avsMessage822(context,'gui.89627108d27d8284'),onPressed:frozen!=null?null:()=>setState(()=>selected.addAll(List<int>.generate(widget.cage.points.length,(i)=>i))),icon:const Icon(Icons.select_all,size:17)),
      IconButton(tooltip:avsMessage822(context,'gui.41295add2251f9ec'),onPressed:frozen!=null?null:()=>setState(selected.clear),icon:const Icon(Icons.deselect,size:17)),
      IconButton(tooltip:'Depth Ring / Bake (2 points)',icon:const Icon(Icons.circle_outlined,size:17),onPressed:widget.editable&&selected.length==2&&frozen==null?()=>depthOperation621(true):null),
      IconButton(tooltip:'Flatten Depth Plane / Bake (1 point)',icon:const Icon(Icons.crop_square,size:17),onPressed:widget.editable&&selected.length==1&&frozen==null?()=>depthOperation621(false):null),
      TextButton(onPressed:widget.editable&&selected.isNotEmpty&&frozen==null?(){final v=List<double>.of(widget.cage.depths);for(final i in selected){v[i]=0;}if(selected.any((i)=>widget.cage.depths[i]!=0))commit(v);}:null,child:const Text('Reset selected Z')),
      if(widget.bones.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(horizontal:5),child:SegmentedButton<String>(segments:const [ButtonSegment(value:'xy',label:Text('Bone XY')),ButtonSegment(value:'z',label:Text('Bone Z'))],selected:{boneAxis},onSelectionChanged:frozen!=null?null:(v)=>setState(()=>boneAxis=v.first),showSelectedIcon:false)),
      TextButton(onPressed:frozen!=null?null:()=>setState((){yaw=.6;pitch=.45;zoom=1;}),child:const Text('Reset view')),
    ])),
    SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[SizedBox(width:180,child:slider('Yaw',yaw,-math.pi,math.pi,(v)=>setState(()=>yaw=v))),SizedBox(width:180,child:slider('Pitch',pitch,-1.35,1.35,(v)=>setState(()=>pitch=v))),SizedBox(width:180,child:slider('Zoom',zoom,.25,4,(v)=>setState(()=>zoom=v)))])),
    Text('${selected.length} / ${widget.cage.points.length} points • ${widget.bones.length} DepthBones${selectedBoneData==null?'':' • ${selectedBoneData.name}'} • ${widget.editable?avsMessage822(context,'gui.4261ec4d5f297122'):avsMessage822(context,'gui.83c5626e6a450d17')}',style:const TextStyle(fontSize:11)),
    Expanded(child:LayoutBuilder(builder:(ctx,c){if(c.maxWidth<1||c.maxHeight<1)return const SizedBox.shrink();final extras=boneBounds(),frame=frozen??PuppetDepthProjection620(yaw,pitch,Size(c.maxWidth,c.maxHeight),widget.cage,zoom,extraPoints:extras);
      return GestureDetector(behavior:HitTestBehavior.opaque,
        onTapUp:(d){final bh=hitBone(frame,d.localPosition);if(bh!=null){setState(()=>selectedBone=bh);return;}setState((){selectedBone=null;pick(frame.hit(widget.cage,d.localPosition),modifier());clearGesture();});},
        onPanDown:(d)=>down=d.localPosition,
        onPanStart:(d){final start=down??d.localPosition,bh=hitBone(frame,start);if(bh!=null&&widget.editable&&widget.onBoneMove!=null){setState((){down=start;frozen=frame;boneDrag=bh;selectedBone=bh;boneScreenDelta=Offset.zero;});return;}final hit=frame.hit(widget.cage,start);setState((){down=start;frozen=frame;gestureMode=modifier();initialSelection=Set<int>.of(selected);if(hit==null){selecting=true;updateRect(frame,d.localPosition);}else{pick(hit,gestureMode,keepGroup:true);dragging=widget.editable&&selected.contains(hit)&&gestureMode!='remove';if(dragging)working=List<double>.of(widget.cage.depths);}});},
        onPanUpdate:(d){if(down==null||frozen==null)return;if(boneDrag!=null){setState(()=>boneScreenDelta+=d.delta);return;}if(selecting){setState(()=>updateRect(frozen!,d.localPosition));}else if(dragging){try{final next=PuppetDepthCage620.offset(widget.cage.depths,selected,frozen!.depthDelta(d.localPosition-down!));setState(()=>working=next);}catch(e){setState(clearGesture);widget.onError(e);}}},
        onPanEnd:(_){final next=working,drag=boneDrag,screenDelta=boneScreenDelta,frame=frozen;setState(clearGesture);if(drag!=null&&frame!=null&&screenDelta!=Offset.zero){try{final bone=widget.bones.firstWhere((b)=>b.index==drag.$1);final xy=boneAxis=='xy'?frame.boneXYDelta(screenDelta):Offset.zero,z=boneAxis=='z'?frame.boneZDelta(screenDelta):0.0;widget.onBoneMove?.call(drag.$1,drag.$2,bone.rigDelta(xy,z));}catch(e){widget.onError(e);}return;}if(next!=null&&List<int>.generate(next.length,(i)=>i).any((i)=>next[i]!=widget.cage.depths[i]))commit(next);},
        onPanCancel:()=>setState((){if(selecting){selected..clear()..addAll(initialSelection);}clearGesture();}),
        child:CustomPaint(painter:_DepthPainter620(widget.cage,frame,working??widget.cage.depths,Set<int>.of(selected),selecting&&rectEnd!=null&&down!=null?Rect.fromPoints(down!,rectEnd!):null,colors,widget.bones,selectedBone,boneDrag,boneScreenDelta),child:const SizedBox.expand()));
    })), Text(avsMessage822(context,'gui.c7211e460b21ec64'),style:TextStyle(fontSize:10))]);
  }
}
class _DepthPainter620 extends CustomPainter{
  _DepthPainter620(this.cage,this.frame,this.depths,this.selected,this.selectionRect,this.colors,this.bones,this.selectedBone,this.boneDrag,this.boneScreenDelta);
  final PuppetDepthCage620 cage;final PuppetDepthProjection620 frame;final List<double> depths;final Set<int> selected;final Rect? selectionRect;final ColorScheme colors;
  final List<PuppetDepthBonePoint620> bones;final (int,bool)? selectedBone,boneDrag;final Offset boneScreenDelta;
  @override void paint(Canvas canvas,Size size){canvas.save();canvas.clipRect(Offset.zero&size);
    Offset p(int i,[bool base=false])=>frame.screen(cage.points[i],base?0:depths[i]);
    final base=Paint()..color=colors.outlineVariant..strokeWidth=1,edge=Paint()..color=colors.primary..strokeWidth=1.3;
    for(final (a,b) in cage.edges){canvas.drawLine(p(a,true),p(b,true),base);canvas.drawLine(p(a),p(b),edge);}
    for(var i=0;i<cage.points.length;i++){canvas.drawLine(p(i,true),p(i),base);canvas.drawCircle(p(i),selected.contains(i)?5:3,Paint()..color=selected.contains(i)?Colors.orange:colors.primary);}
    for(final bone in bones){
      Offset endpoint(bool tail){final v=tail?bone.tail:bone.head,point=frame.screen(Offset(v[0],v[1]),v[2]/frame.depthUnit);return point+(boneDrag==(bone.index,tail)?boneScreenDelta:Offset.zero);}
      final a=endpoint(false),b=endpoint(true),active=selectedBone?.$1==bone.index||boneDrag?.$1==bone.index;
      final pen=Paint()..color=(active?Colors.orange:colors.tertiary)..strokeWidth=active?3:1.7;
      canvas.drawLine(a,b,pen);canvas.drawCircle(a,active?5:3,pen);canvas.drawRect(Rect.fromCenter(center:b,width:active?10:7,height:active?10:7),pen);
      if(active){final label=TextPainter(text:TextSpan(text:bone.name,style:TextStyle(color:colors.onSurface,fontSize:10,backgroundColor:colors.surface.withOpacity(.8))),textDirection:TextDirection.ltr)..layout(maxWidth:180);label.paint(canvas,(a+b)/2+const Offset(5,-14));}
    }
    if(selectionRect!=null){canvas.drawRect(selectionRect!,Paint()..color=colors.primary.withOpacity(.13));canvas.drawRect(selectionRect!,Paint()..color=colors.primary..style=PaintingStyle.stroke);}
    final a=frame.depthAxis;final origin=Offset(22,size.height-22);if(a.distance>1e-8){final end=origin+a/a.distance*24;canvas.drawLine(origin,end,Paint()..color=Colors.blue..strokeWidth=2);final label=TextPainter(text:const TextSpan(text:'Z',style:TextStyle(color:Colors.blue,fontSize:12)),textDirection:TextDirection.ltr)..layout();label.paint(canvas,end+const Offset(3,-6));}
    canvas.restore();
  }
  @override bool shouldRepaint(covariant _DepthPainter620 old)=>true;
}
