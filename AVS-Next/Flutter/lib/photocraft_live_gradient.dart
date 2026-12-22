import 'dart:math' as math;
import 'dart:typed_data';

const photoGradientModes=['gradientFill','gradientOverlay'];
const photoGradientShapes=['linear','radial','angle','reflected','diamond'];
/// RGB8 classic ramp geometry. Geometry follows PhotoCraft compose/effects/paint.rs
/// (gradient_units/gradient_t); the full source rectangle is the frame. Whole-pixel
/// snapping, color management and dither are not included.
class PhotoGradientSampler {
  PhotoGradientSampler(this.w,this.h,this.shape,double angle,double scale,this.reverse,this.offsetX,this.offsetY){
    radians=angle*math.pi/180; c=math.cos(radians); s=math.sin(radians);
    chord=math.max(1.0,math.min(w/math.max(c.abs(),1e-6),h/math.max(s.abs(),1e-6)))*scale;
    length=math.max(1.0,math.sqrt(c*c*w*w+s*s*h*h))*scale;
  }
  final int w,h;final String shape;final bool reverse;final double offsetX,offsetY;
  late final double radians,c,s,chord,length;
  double at(int x,int y){
    final dx=x+.5-w*(.5+offsetX),dy=y+.5-h*(.5+offsetY),along=dx*c-dy*s,across=dx*s+dy*c,corner=.5*(c-s);
    final value=switch(shape){
      'linear'=>(along-corner)/chord+.5,
      'reflected'=>((along-corner)/(chord/2)).abs(),
      'radial'=>math.sqrt(dx*dx+dy*dy)/(length/2),
      'diamond'=>(along.abs()+across.abs())/(length/2),
      'angle'=>((radians-math.atan2(-dy,dx))/(2*math.pi))%1.0,
      _=>throw ArgumentError('Unknown gradient shape'),
    };
    final t=value.clamp(0.0,1.0).toDouble();return reverse?1-t:t;
  }
}
/// Each stop is [location, RGB24/opacity, optional outgoing midpoint]. Independent rows,
/// clamped endpoints, strict ordered locations; empty lists mean legacy ramp.
bool photoGradientStopsValid(List<List<double>> stops,{required bool opacity}){
  if(stops.isEmpty)return true;
  if(stops.length<2||stops.length>16)return false;
  double previous=-1;
  for(final s in stops){
    if((s.length!=2&&s.length!=3)||(s.length==3&&(!s[2].isFinite||s[2]<.01||s[2]>.99))||!s[0].isFinite||s[0]<0||s[0]>1||s[0]<=previous||!s[1].isFinite||s[1]<0||s[1]>(opacity?1:0xffffff)||(!opacity&&s[1]!=s[1].truncateToDouble()))return false;
    previous=s[0];
  }
  return true;
}
class PhotoGradientRamp {
  PhotoGradientRamp(int from,int to,double endOpacity,List<List<double>> colors,List<List<double>> opacities):
    colors=colors.isEmpty?[[0,from.toDouble()],[1,to.toDouble()]]:colors,
    opacities=opacities.isEmpty?[[0,1],[1,endOpacity]]:opacities;
  final List<List<double>> colors,opacities;
  static int segment(List<List<double>> stops,double t){
    var lo=0,hi=stops.length-1;
    while(hi-lo>1){final mid=(lo+hi)~/2;if(t<stops[mid][0]){hi=mid;}else{lo=mid;}}
    return lo;
  }
  static double midpoint(List<double> stop)=>stop.length==3?stop[2]:.5;
  static double fraction(List<List<double>> stops,int i,double t){
    final f=((t-stops[i][0])/(stops[i+1][0]-stops[i][0])).clamp(0.0,1.0).toDouble(),m=midpoint(stops[i]);
    if(m==.5)return f;
    return f<=m ? 0.5*f/m : 0.5+0.5*(f-m)/(1-m);
  }
  double channel(int i,double f,int c){final shift=(2-c)*8,a=(colors[i][1].toInt()>>shift)&255,b=(colors[i+1][1].toInt()>>shift)&255;return a+(b-a)*f;}
  int rgb(double t){final i=segment(colors,t),f=fraction(colors,i,t);return (channel(i,f,0).round()<<16)|(channel(i,f,1).round()<<8)|channel(i,f,2).round();}
  double opacity(double t){final i=segment(opacities,t),f=fraction(opacities,i,t);return opacities[i][1]+(opacities[i+1][1]-opacities[i][1])*f;}
}
Uint8List photoGradientPixels(Uint8List raw,int w,int h,Uint8List selection,{required bool overlay,required int from,required int to,required String shape,required double angle,required double scale,required bool reverse,required double offsetX,required double offsetY,required double endOpacity,required double strength,List<List<double>> colorStops=const [],List<List<double>> opacityStops=const []}){
  if(!photoGradientStopsValid(colorStops,opacity:false)||!photoGradientStopsValid(opacityStops,opacity:true)||w<1||h<1||w*h>32*1024*1024||raw.length!=w*h*4||selection.length!=w*h||!photoGradientShapes.contains(shape)||from<0||from>0xffffff||to<0||to>0xffffff||!angle.isFinite||angle<0||angle>360||!scale.isFinite||scale<.01||scale>10||!offsetX.isFinite||offsetX.abs()>1||!offsetY.isFinite||offsetY.abs()>1||!endOpacity.isFinite||endOpacity<0||endOpacity>1||!strength.isFinite||strength<0||strength>1)throw const FormatException('グラデーションの設定が不正です');
  final sampler=PhotoGradientSampler(w,h,shape,angle,scale,reverse,offsetX,offsetY),out=Uint8List.fromList(raw);
  final ramp=PhotoGradientRamp(from,to,endOpacity,colorStops,opacityStops);
  for(var y=0;y<h;y++){for(var x=0;x<w;x++){
    final p=y*w+x,i=p*4;if(selection[p]==0||strength==0)continue;
    final t=sampler.at(x,y),weight=strength*(selection[p]/255)*ramp.opacity(t);
    if(weight<=0)continue;
    final back=raw[i+3]/255*(1-weight),total=weight+back;
    if(overlay&&raw[i+3]==0)continue;
    final index=PhotoGradientRamp.segment(ramp.colors,t),fraction=PhotoGradientRamp.fraction(ramp.colors,index,t);
    for(var c=0;c<3;c++){
      final color=ramp.channel(index,fraction,c);
      out[i+c]=(overlay?raw[i+c]+(color-raw[i+c])*weight:(color*weight+raw[i+c]*back)/total).round().clamp(0,255).toInt();
    }
    if(!overlay)out[i+3]=(total*255).round().clamp(0,255).toInt();
  }}return out;
}
