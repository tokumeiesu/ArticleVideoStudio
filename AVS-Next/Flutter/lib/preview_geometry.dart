import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'core.dart';

/// Same fitted-image geometry for painting and direct manipulation, in logical pixels.
class PreviewGeometry {
  PreviewGeometry(this.viewport,this.image,this.transform);
  final Size viewport,image;
  final Json transform;
  double get scale=>(transform['scale'] as num).toDouble();
  double get scaleX=>((transform['scale_x']??transform['scale']) as num).toDouble();
  double get scaleY=>((transform['scale_y']??transform['scale']) as num).toDouble();
  double get radians=>(transform['rotation'] as num).toDouble()*math.pi/180;
  Offset get center=>Offset(viewport.width*(.5+(transform['x'] as num)),viewport.height*(.5+(transform['y'] as num)));
  Size get fitted {
    final f=math.min(viewport.width/image.width,viewport.height/image.height);
    return Size(image.width*f,image.height*f);
  }
  Offset rotate(Offset p)=>Offset(p.dx*math.cos(radians)-p.dy*math.sin(radians),p.dx*math.sin(radians)+p.dy*math.cos(radians));
  /// Inverse rotation and fitted image bounds; transparent pixels inside the bounds are selectable.
  bool contains(Offset point){
    if(viewport.isEmpty||image.isEmpty||scaleX<=0||scaleY<=0)return false;
    final d=point-center;
    final local=Offset(d.dx*math.cos(radians)+d.dy*math.sin(radians),-d.dx*math.sin(radians)+d.dy*math.cos(radians));
    return local.dx.abs()<=fitted.width*scaleX/2&&local.dy.abs()<=fitted.height*scaleY/2;
  }
  /// Validated AVI/AVSV dimensions from shared Core metadata, not a guessed aspect ratio.
  static Size? sourceSize(Json visual){
    final dims=visual['source_size'];if((visual['source_time']==null&&!['vector','model3d','scene','puppet'].contains(visual['kind'])&&!(visual['path'] is String&&(visual['path'] as String).startsWith('avs-live://')))||dims is! List||dims.length!=2)return null;
    final w=dims[0],h=dims[1];if(w is! int||h is! int||w<1||h<1||w>1024||h>1024)return null;
    return Size(w.toDouble(),h.toDouble());
  }
  static String? topmost(List<Json> visuals,Map<String,Size> sizes,Size viewport,Offset point){
    for(final v in visuals.reversed){
      final size=sizes[v['path']],t=v['transform'] as Json;
      if(size!=null&&!size.isEmpty&&(t['opacity'] as num)>0&&PreviewGeometry(viewport,size,t).contains(point))return v['id'] as String;
    }
    return null;
  }
  static const directions=[Offset(-1,-1),Offset(0,-1),Offset(1,-1),Offset(1,0),Offset(1,1),Offset(0,1),Offset(-1,1),Offset(-1,0)];
  Offset handle(Offset direction)=>center+rotate(Offset(fitted.width*scaleX*direction.dx/2,fitted.height*scaleY*direction.dy/2));
  Offset _visible(Offset p)=>Offset(p.dx.clamp(math.min(6.0,viewport.width/2),math.max(viewport.width-6,viewport.width/2)).toDouble(),p.dy.clamp(math.min(6.0,viewport.height/2),math.max(viewport.height-6,viewport.height/2)).toDouble());
  Offset visibleHandle(Offset direction)=>_visible(handle(direction));
  Offset get rotationHandle {
    final top=handle(const Offset(0,-1));
    final outside=top+rotate(const Offset(0,-32));
    final inside=top+rotate(const Offset(0,32));
    return _visible(outside)==outside?outside:_visible(inside);
  }
  /// Uniform scale around center; projected pointer displacement avoids a jump at press.
  double resized(Offset direction,Offset displacement){
    final v=handle(direction)-center;final length2=v.distanceSquared;
    if(length2<1e-9)return scale;
    final ratio=1+(displacement.dx*v.dx+displacement.dy*v.dy)/length2;
    return (scale*ratio).clamp(.05,16.0).toDouble();
  }
  /// Side handles adjust one local axis. Corner handles keep the current aspect ratio.
  /// Project onto the rotated local axes, retaining center and clamping both axes.
  (double,double) resizedAxes(Offset direction,Offset displacement){
    if(viewport.isEmpty||image.isEmpty)return (scaleX,scaleY);
    final local=Offset(displacement.dx*math.cos(radians)+displacement.dy*math.sin(radians),-displacement.dx*math.sin(radians)+displacement.dy*math.cos(radians));
    if(direction.dy==0){return ((scaleX+2*local.dx*direction.dx/fitted.width).clamp(.05,16.0).toDouble(),scaleY);}
    if(direction.dx==0){return (scaleX,(scaleY+2*local.dy*direction.dy/fitted.height).clamp(.05,16.0).toDouble());}
    final v=handle(direction)-center;
    if(v.distanceSquared<1e-9)return (scaleX,scaleY);
    final ratio=(1+(displacement.dx*v.dx+displacement.dy*v.dy)/v.distanceSquared).clamp(math.max(.05/scaleX,.05/scaleY),math.min(16/scaleX,16/scaleY)).toDouble();
    return ((scaleX*ratio).clamp(.05,16.0).toDouble(),(scaleY*ratio).clamp(.05,16.0).toDouble());
  }
  double rotated(Offset start,Offset end){
    final a=start-center,b=end-center;
    if(a.distanceSquared<1||b.distanceSquared<1)return (transform['rotation'] as num).toDouble();
    final delta=math.atan2(a.dx*b.dy-a.dy*b.dx,a.dx*b.dx+a.dy*b.dy)*180/math.pi;
    return (((transform['rotation'] as num)+delta+180)%360-180).toDouble();
  }
}

/// Select visible objects whose transformed bounding rectangle intersects the marquee.
List<String> previewRange583(List<Json> visuals,Map<String,Size> sizes,Size viewport,Rect range){
 final out=<String>{};for(final v in visuals){final size=sizes[v['path']],t=v['transform'] as Json;if(size==null||size.isEmpty||(t['opacity'] as num)<=0)continue;final g=PreviewGeometry(viewport,size,t),p=[for(final d in [const Offset(-1,-1),const Offset(1,-1),const Offset(1,1),const Offset(-1,1)])g.handle(d)];final bounds=Rect.fromLTRB(p.map((q)=>q.dx).reduce(math.min),p.map((q)=>q.dy).reduce(math.min),p.map((q)=>q.dx).reduce(math.max),p.map((q)=>q.dy).reduce(math.max));if(bounds.overlaps(range)&&bounds.overlaps(Offset.zero&viewport))out.add(v['id'] as String);}return out.toList();
}
