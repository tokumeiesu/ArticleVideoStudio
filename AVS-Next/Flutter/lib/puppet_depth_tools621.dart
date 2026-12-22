import 'dart:math' as math;
import 'dart:ui';

/// Single-ring and plane operations adapted from nijigenerate's BSD-2-Clause
/// viewport/depth/tools/operation.d (Copyright 2024 nijigenerate Project).
/// These are baked edits of the standard depths array, not depth-ops objects.
class PuppetDepthTools621 {
  static void _check(List<Offset> points,List<double> depths,List<double> args){
    if(points.isEmpty||points.length!=depths.length||points.any((p)=>!p.isFinite)||[...depths,...args].any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Invalid depth geometry');
  }
  static double _round(double value){if(!value.isFinite||value.abs()>1e9)throw const FormatException('Depth range');return (value*1000).round()/1000;}
  static double displayScale(List<Offset> points){
    if(points.isEmpty)return 1;
    var l=points.first.dx,r=l,t=points.first.dy,b=t;
    for(final p in points){l=math.min(l,p.dx);r=math.max(r,p.dx);t=math.min(t,p.dy);b=math.max(b,p.dy);}
    return math.max(1.0,math.max(r-l,b-t)*(.42/2.9));
  }
  static List<double> ring(List<Offset> points,List<double> depths,Offset p0,Offset p1,{required double amount,required double width,required double hardness,double angle0=180,double angle1=0}){
    _check(points,depths,[p0.dx,p0.dy,p1.dx,p1.dy,amount,width,hardness,angle0,angle1]);
    if(width<1||hardness<.1||hardness>8)throw const FormatException('Ring settings');
    final horizontal=(p1.dx-p0.dx).abs()>=(p1.dy-p0.dy).abs();
    double along(Offset p)=>horizontal?p.dx:p.dy;
    double cross(Offset p)=>horizontal?p.dy:p.dx;
    final a=along(p0),b=along(p1),span=b-a,mid=(cross(p0)+cross(p1))/2;
    if(span.abs()<1e-6)throw const FormatException('Select two distinct ring endpoints');
    final out=List<double>.of(depths);
    for(var i=0;i<points.length;i++){
      final t=(along(points[i])-a)/span;
      if(t<0||t>1)continue;
      final z=amount*math.sin((angle0+(angle1-angle0)*t)*math.pi/180);
      final v=z*math.exp(-math.pow((cross(points[i])-mid).abs()/width,hardness)*2.2);
      if(v.abs()>1e-6)out[i]=_round(depths[i]+v);
    }
    return out;
  }
  static List<double> plane(List<Offset> points,List<double> depths,Offset center,{required double radiusX,required double radiusY,required double angle,required double target,required double strength}){
    _check(points,depths,[center.dx,center.dy,radiusX,radiusY,angle,target,strength]);
    if(radiusX<1||radiusY<1||strength<0||strength>1)throw const FormatException('Plane settings');
    final a=-angle*math.pi/180,c=math.cos(a),s=math.sin(a);
    final norms=[for(final p in points) math.sqrt(math.pow((c*(p.dx-center.dx)-s*(p.dy-center.dy))/radiusX,2)+math.pow((s*(p.dx-center.dx)+c*(p.dy-center.dy))/radiusY,2))];
    var insideSum=0.0,ringSum=0.0,insideCount=0,ringCount=0;
    for(var i=0;i<norms.length;i++){if(norms[i]<=1){insideSum+=depths[i];insideCount++;}else if(norms[i]<=1.35){ringSum+=depths[i];ringCount++;}}
    final out=List<double>.of(depths);if(insideCount==0||strength==0)return out;
    final value=target!=0?target:ringCount>0?ringSum/ringCount:insideSum/insideCount;
    for(var i=0;i<norms.length;i++){if(norms[i]>1)continue;final w=strength*(.45+(1-norms[i])*.55);out[i]=_round(depths[i]*(1-w)+value*w);}
    return out;
  }
}
