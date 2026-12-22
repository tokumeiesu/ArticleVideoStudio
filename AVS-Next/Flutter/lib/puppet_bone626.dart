import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_bone625.dart';
import 'puppet_grid_edit613.dart';

/// Rest pose and native binding settings, without recomputing baked keys.
class PuppetBone626 {
  static PuppetDocument moveRest(PuppetDocument d,int index,bool tail,Offset delta){
    PuppetBone625.check(d);
    if(!PuppetBone625.canBone(d,index)||d.parts[index].raw['type']!='DepthBone')throw const FormatException('DepthBone rest');
    final p=d.parts[index],v=tail?PuppetBone625.tail(p):PuppetBone625.head(p);
    if(delta==Offset.zero)return d;
    v[0]+=delta.dx;v[1]+=delta.dy;PuppetBone625.vec(v);
    return d.changed(index,(r)=>r[tail?'restTail':'restHead']=v);
  }
  /// Three-axis rest endpoint edit used by the integrated Depth Edit viewport.
  /// The rig-space delta is already transformed from the target deformer plane.
  static PuppetDocument moveRest3D(PuppetDocument d,int index,bool tail,List<double> delta){
    PuppetBone625.check(d);
    if(!PuppetBone625.canBone(d,index)||d.parts[index].raw['type']!='DepthBone'||delta.length!=3||delta.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('DepthBone 3D rest');
    if(delta.every((v)=>v==0.0))return d;
    final p=d.parts[index],v=tail?PuppetBone625.tail(p):PuppetBone625.head(p);
    for(var axis=0;axis<3;axis++)v[axis]+=delta[axis];PuppetBone625.vec(v);
    return d.changed(index,(r)=>r[tail?'restTail':'restHead']=v);
  }
  static Json binding(PuppetDocument d,int rig,int target){
    if(!PuppetBone625.validIndex(d,rig)||!PuppetBone625.validIndex(d,target)||d.parts[rig].raw['type']!='DepthRigRoot')throw const FormatException('DepthRig binding');
    final b=PuppetBone625.bindings(d.parts[rig]).where((v)=>v['target']==d.parts[target].raw['uuid']).toList();
    if(b.length!=1||!const {'GridDeformer','PathDeformer'}.contains(d.parts[target].raw['type'])||b.single['targetKind']!=(d.parts[target].raw['type']=='GridDeformer'?'grid':'path'))throw const FormatException('DepthRig target');
    return b.single;
  }
  static const defaults=<String,double>{'weight':1,'depthOffset':0,'depthScale':1,'rotation':0};
  static double number(dynamic v,double fallback){if(v==null)return fallback;if(v is! num||!v.isFinite||v.abs()>1e9)throw const FormatException('DepthRig numeric setting');return v.toDouble();}
  static Json rule(Json b){final r=b['influenceRule'];if(r==null)return {};if(r is! Json)throw const FormatException('DepthRig influenceRule');return r;}
  static List<Json> settings(Json b){final ids=PuppetBone625.sources(b),raw=b['sourceSettings'];if(raw==null)return [];if(raw is! List||raw.any((v)=>v is! Json||!ids.contains(v['bone'])))throw const FormatException('DepthRig sourceSettings');final list=raw.cast<Json>();if(list.map((v)=>v['bone']).toSet().length!=list.length)throw const FormatException('Duplicate source settings');return list;}
  static double sourceValue(Json b,int bone,String field){if(!defaults.containsKey(field)||!PuppetBone625.sources(b).contains(bone))throw const FormatException('DepthRig source');final all=settings(b);final match=all.where((v)=>v['bone']==bone);return number(match.isEmpty?null:match.single[field],defaults[field]!);}
  static double normalizeRotation(double v)=>((v+math.pi)%(2*math.pi))-math.pi;
  static PuppetDocument editSource(PuppetDocument d,int rig,int target,int bone,String field,double value){
    PuppetBone625.check(d);final b=binding(d,rig,target);sourceValue(b,bone,field);number(value,0);
    if(!PuppetBone625.bones(d,rig).any((p)=>p.raw['uuid']==bone))throw const FormatException('Missing source bone');
    final v=switch(field){'weight'=>math.max(0.0,value),'depthScale'=>math.max(.01,value),'rotation'=>normalizeRotation(value),_=>value};
    if(sourceValue(b,bone,field)==v)return d;
    return d.changed(rig,(r){final entry=(r['bindings'] as List).cast<Json>().singleWhere((x)=>x['target']==b['target']);final existing=settings(entry);final byId={for(final s in existing)s['bone']:s};final list=<Json>[for(final id in PuppetBone625.sources(entry))byId[id]??{'bone':id,...defaults}];list.singleWhere((s)=>s['bone']==bone)[field]=v;entry['sourceSettings']=list;});
  }
  static PuppetDocument editRule(PuppetDocument d,int rig,int target,String field,dynamic value){
    PuppetBone625.check(d);final b=binding(d,rig,target),old=rule(b);dynamic v;
    switch(field){case 'maxInfluences': final n=number(value,4);if(n!=n.roundToDouble()||n<1||n>64)throw const FormatException('Max influences: 1..64');v=n.toInt();break;
      case 'radiusScale':case 'minimumRadius':v=number(value,1);if(v<0)throw const FormatException('Radius must be nonnegative');break;
      case 'falloff':if(!const {'linear','gaussian'}.contains(value))throw const FormatException('Falloff');v=value;break;
      default:throw const FormatException('Unknown influence field');}
    if(old[field]==v)return d;
    return d.changed(rig,(r){final entry=(r['bindings'] as List).cast<Json>().singleWhere((x)=>x['target']==b['target']);entry['influenceRule']={...rule(entry),field:v};});
  }
}

/// Direct rest endpoint manipulation in the existing model frame. Pan/zoom is
/// deliberately disabled during edits; Z remains unchanged, as do pose keys.
class PuppetBoneOverlay626 extends StatefulWidget {
  const PuppetBoneOverlay626({super.key,required this.doc,required this.rig,required this.selected,required this.editable,required this.onSelect,required this.onMove,required this.onError});
  final PuppetDocument doc;final int rig,selected;final bool editable;
  final ValueChanged<int> onSelect;final void Function(int,bool,Offset) onMove;final ValueChanged<Object> onError;
  @override State<PuppetBoneOverlay626> createState()=>_BoneOverlay626State();
}
class _BoneOverlay626State extends State<PuppetBoneOverlay626>{
  (int,bool)? drag;Offset delta=Offset.zero;Offset? down;PuppetGridFrame613? frozen;
  void reset(){drag=null;delta=Offset.zero;down=null;frozen=null;}
  @override void didUpdateWidget(covariant PuppetBoneOverlay626 old){super.didUpdateWidget(old);if(!widget.editable||old.doc!=widget.doc||old.rig!=widget.rig||old.selected!=widget.selected)reset();}
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(ctx,c){
    if(c.maxWidth<1||c.maxHeight<1)return const SizedBox.shrink();
    final w=PuppetGridFrame613.world(widget.doc);if(w.isEmpty)w.addAll([-180.0,-300.0,180.0,300.0]);
    final frame=frozen??PuppetGridFrame613(widget.doc.parts[widget.rig],Size(c.maxWidth,c.maxHeight),w),bones=PuppetBone625.bones(widget.doc,widget.rig);
    (int,bool)? hit(Offset p){(int,bool)? best;var distance=144.0;for(final b in bones){for(final t in [false,true]){try{final v=t?PuppetBone625.tail(b):PuppetBone625.head(b),d=(frame.screen(v[0],v[1])-p).distanceSquared;if(d<distance||(d==distance&&b.index==widget.selected)){best=(b.index,t);distance=d;}}catch(_){}}}return best;}
    return GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(d){final h=hit(d.localPosition);if(h!=null)widget.onSelect(h.$1);},onPanDown:widget.editable?(d)=>down=d.localPosition:null,onPanStart:widget.editable?(d){final start=down??d.localPosition,h=hit(start);if(h==null)return;try{final v=frame.localDelta(d.localPosition-start);setState((){drag=h;delta=v;frozen=frame;});}catch(e){widget.onError(e);}}:null,onPanUpdate:widget.editable?(d){if(drag==null)return;try{final v=frame.localDelta(d.delta);setState(()=>delta+=v);}catch(e){setState(reset);widget.onError(e);}}:null,onPanEnd:widget.editable?(_){final h=drag,v=delta;setState(reset);if(h!=null&&v!=Offset.zero)widget.onMove(h.$1,h.$2,v);}:null,onPanCancel:()=>setState(reset),child:CustomPaint(painter:_BonePaint626(frame,bones,widget.selected,drag,delta,Theme.of(context).colorScheme.primary),child:const SizedBox.expand()));
  });
}
class _BonePaint626 extends CustomPainter{
  _BonePaint626(this.frame,this.bones,this.selected,this.drag,this.delta,this.color);
  final PuppetGridFrame613 frame;final List<PuppetPart> bones;final int selected;final (int,bool)? drag;final Offset delta;final Color color;
  @override void paint(Canvas c,Size s){for(final b in bones){try{Offset pt(bool t){final p=t?PuppetBone625.tail(b):PuppetBone625.head(b),d=drag==(b.index,t)?delta:Offset.zero;return frame.screen(p[0]+d.dx,p[1]+d.dy);}final a=pt(false),z=pt(true),active=b.index==selected||drag?.$1==b.index,pen=Paint()..color=(active?Colors.orange:color)..strokeWidth=active?2.5:1.5;c.drawLine(a,z,pen);c.drawCircle(a,active?5:3,pen);c.drawRect(Rect.fromCenter(center:z,width:active?9:6,height:active?9:6),pen);}catch(_){}}}
  @override bool shouldRepaint(covariant _BonePaint626 old)=>true;
}
