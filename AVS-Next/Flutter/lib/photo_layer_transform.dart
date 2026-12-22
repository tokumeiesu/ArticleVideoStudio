import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';

/// The same normalized placement coordinate convention as gpu_composite.wgsl.
class PhotoLayerTransform {
  const PhotoLayerTransform({this.x=0,this.y=0,this.sx=1,this.sy=1,this.rotation=0});
  factory PhotoLayerTransform.fromMap(Map t)=>PhotoLayerTransform(x:(t['x'] as num).toDouble(),y:(t['y'] as num).toDouble(),sx:((t['scale_x']??t['scale']) as num).toDouble(),sy:((t['scale_y']??t['scale']) as num).toDouble(),rotation:(t['rotation'] as num).toDouble());
  final double x,y,sx,sy,rotation;
  static const origin=Offset(480,270);
  Offset get center=>origin+Offset(x*960,y*540);
  double get radians=>rotation*math.pi/180;
  Offset rotate(Offset p)=>Offset(math.cos(radians)*p.dx-math.sin(radians)*p.dy,math.sin(radians)*p.dx+math.cos(radians)*p.dy);
  Offset unrotate(Offset p)=>Offset(math.cos(radians)*p.dx+math.sin(radians)*p.dy,-math.sin(radians)*p.dx+math.cos(radians)*p.dy);
  Offset forward(Offset p){final d=p-origin;return center+rotate(Offset(d.dx*sx,d.dy*sy));}
  Offset inverse(Offset p){final d=unrotate(p-center);return origin+Offset(d.dx/sx,d.dy/sy);}
  Float64List get matrix {final c=math.cos(radians),s=math.sin(radians),p=forward(Offset.zero);return Float64List.fromList([c*sx,s*sx,0,0,-s*sy,c*sy,0,0,0,0,1,0,p.dx,p.dy,0,1]);}
  PhotoLayerTransform withCenter(Offset p)=>PhotoLayerTransform(x:((p.dx-480)/960).clamp(-4,4).toDouble(),y:((p.dy-270)/540).clamp(-4,4).toDouble(),sx:sx,sy:sy,rotation:rotation);
  PhotoLayerTransform moved(Offset delta,{bool constrain=false}){if(constrain)delta=delta.dx.abs()>=delta.dy.abs()?Offset(delta.dx,0):Offset(0,delta.dy);return withCenter(center+delta);}
  PhotoLayerTransform rotated(Offset from,Offset to,{bool snap=false}){final a=from-center,b=to-center;if(a.distanceSquared<1e-8||b.distanceSquared<1e-8)return this;var r=rotation+(math.atan2(b.dy,b.dx)-math.atan2(a.dy,a.dx))*180/math.pi;if(snap)r=(r/15).round()*15.0;r=(r+180)%360-180;return PhotoLayerTransform(x:x,y:y,sx:sx,sy:sy,rotation:r);}
  /// Mirror an ephemeral selected-pixel pose around its local selection center.
  /// Never serialize a signed scale to the common placement ABI.
  PhotoLayerTransform flippedPixels(Offset anchor,{required bool horizontal}){
    final next=PhotoLayerTransform(x:x,y:y,sx:horizontal?-sx:sx,sy:horizontal?sy:-sy,rotation:rotation);
    return next.withCenter(center+forward(anchor)-next.forward(anchor));
  }
  /// Scale a corner/edge about the opposite handle (or center with Alt).
  /// Preserve sign for ephemeral pixel transforms; placement scales stay positive.
  PhotoLayerTransform resized(Offset handle,Offset opposite,Offset delta,{required bool horizontal,required bool vertical,required bool proportional,bool centered=false}){
    final anchor=centered?origin:opposite, d=handle-anchor, shift=unrotate(delta);
    var fx=horizontal&&d.dx.abs()>1e-8?1+shift.dx/(d.dx*sx):1.0,fy=vertical&&d.dy.abs()>1e-8?1+shift.dy/(d.dy*sy):1.0;
    if(proportional&&horizontal&&vertical){final v=Offset(d.dx*sx,d.dy*sy);final f=1+(shift.dx*v.dx+shift.dy*v.dy)/v.distanceSquared;final lower=math.max(.05/sx.abs(),.05/sy.abs()),upper=math.min(16/sx.abs(),16/sy.abs());fx=fy=f.clamp(lower,upper).toDouble();}
    final nx=sx.sign*(sx.abs()*fx).clamp(.05,16).toDouble(),ny=sy.sign*(sy.abs()*fy).clamp(.05,16).toDouble();
    final next=PhotoLayerTransform(x:x,y:y,sx:nx,sy:ny,rotation:rotation);return next.withCenter(center+forward(anchor)-next.forward(anchor));
  }
  Map<String,dynamic> write(Map original)=>{...original,'x':x,'y':y,'scale_x':sx,'scale_y':sy,'rotation':rotation};
  @override bool operator==(Object other)=>other is PhotoLayerTransform&&x==other.x&&y==other.y&&sx==other.sx&&sy==other.sy&&rotation==other.rotation;
  @override int get hashCode=>Object.hash(x,y,sx,sy,rotation);
}
List<Offset> photoTransformHandles(Rect r)=>[r.topLeft,r.topCenter,r.topRight,r.centerRight,r.bottomRight,r.bottomCenter,r.bottomLeft,r.centerLeft];
