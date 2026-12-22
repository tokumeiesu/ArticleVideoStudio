import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
class PhotoBrush927 {
 const PhotoBrush927({this.hardness=1,this.roundness=1,this.angle=0,this.spacing=.20,this.flow=1,this.smoothing=0,this.pressureSize=true,this.pressureOpacity=false,this.pressureFlow=false,this.tip="round",this.minimumSize=.15,this.minimumOpacity=0,this.minimumFlow=0,this.scatter=0,this.direction=false,this.jitter=0,this.buildRate=0,this.pixelScale933=1});
 final double hardness,roundness,angle,spacing,flow,smoothing;
 final bool pressureSize,pressureOpacity,pressureFlow,direction;
 final String tip;
 final double minimumSize,minimumOpacity,minimumFlow,scatter,jitter,buildRate,pixelScale933;
 bool get isClassic=>tip=="round"&&hardness==1&&scatter==0&&!direction&&jitter==0&&buildRate==0&&roundness==1&&angle==0&&spacing==.20&&flow==1&&smoothing==0&&!pressureOpacity&&!pressureFlow;
 PhotoBrush927 withSettings({double? hardness,double? roundness,double? angle,double? spacing,double? flow,double? smoothing,bool? pressureSize,bool? pressureOpacity,bool? pressureFlow,double? pixelScale933})=>
   PhotoBrush927(hardness:hardness??this.hardness,roundness:roundness??this.roundness,angle:angle??this.angle,
    spacing:spacing??this.spacing,flow:flow??this.flow,smoothing:smoothing??this.smoothing,
    pressureSize:pressureSize??this.pressureSize,pressureOpacity:pressureOpacity??this.pressureOpacity,pressureFlow:pressureFlow??this.pressureFlow,tip:tip,minimumSize:minimumSize,minimumOpacity:minimumOpacity,minimumFlow:minimumFlow,scatter:scatter,direction:direction,jitter:jitter,buildRate:buildRate,pixelScale933:pixelScale933??this.pixelScale933);
 PhotoBrush927 withPixelScale933(double v)=>withSettings(pixelScale933:v);
}
const photoBrushPresets927=<String,PhotoBrush927>{
 '硬い円ブラシ':PhotoBrush927(),
 '柔らかい円ブラシ':PhotoBrush927(hardness:.20,spacing:.12),
 '平筆':PhotoBrush927(hardness:.78,roundness:.28,angle:35,spacing:.13),
 '低流量ブラシ':PhotoBrush927(hardness:.35,flow:.16,spacing:.12),
};
typedef PhotoBrushDab927=({Offset center,double radius,double alpha,double direction});
List<PhotoBrushDab927> photoBrushDabs927(List<(Offset,double)> raw,double width,PhotoBrush927 brush){
 if(raw.isEmpty||!width.isFinite||width<=0)return const [];
 final points=<(Offset,double)>[raw.first];
 final lag=brush.smoothing.clamp(0.0,.97).toDouble()*.82;
 for(var i=1;i<raw.length;i++){
   final sample=raw[i],prev=points.last;
   points.add(lag==0?sample:(Offset.lerp(sample.$1,prev.$1,lag)!,sample.$2*(1-lag)+prev.$2*lag));
 }
 if(lag!=0&&points.last.$1!=raw.last.$1)points.add(raw.last);
 final out=<PhotoBrushDab927>[];
 var serial=0;
 var heading=0.0;
 if(points.length>1){final dv=points[1].$1-points[0].$1;heading=math.atan2(dv.dy,dv.dx);}
 double diameter(double p)=>width*(brush.pressureSize?photoPressure933(p,brush.minimumSize):1);
 void add(Offset at,double p){
  final n=serial++;
  double noise(int i)=>((i*196613+i*i*31337+17)%7919)/7919;
  final off=brush.scatter==0?Offset.zero:Offset(noise(n*7+1)-.5,noise(n*7+2)-.5)*width*brush.scatter;
  final amount=(brush.flow*(brush.pressureOpacity?photoPressure933(p,brush.minimumOpacity):1)*(brush.pressureFlow?photoPressure933(p,brush.minimumFlow):1)).clamp(0.0,1.0).toDouble();
  // Stable subpixel quantization removes floating-point differences when
  // identical geometry arrives in differently batched pointer events.
  double q(double x)=>(x*4096).round()/4096;
  if(amount>0)out.add((center:Offset(q(at.dx+off.dx),q(at.dy+off.dy)),radius:q(diameter(p)/2),alpha:q(amount),direction:brush.direction?q(heading):0));
 }
 double step(double p)=>math.max(.6,diameter(p)*brush.spacing.clamp(.02,2.0));
 add(points.first.$1,points.first.$2);
 var until=step(points.first.$2),work=0;
 for(var i=1;i<points.length&&work<24000;i++){
   final a=points[i-1],b=points[i],distance=(b.$1-a.$1).distance;
   if(!distance.isFinite)continue;
   if(distance<=1e-8){if(brush.buildRate>0&&identical(a.$1,b.$1)){add(b.$1,b.$2);work++;}continue;}
   heading=math.atan2(b.$1.dy-a.$1.dy,b.$1.dx-a.$1.dx);
   var cursor=until;
   while(cursor<=distance&&work++<24000){
     final t=cursor/distance,p=a.$2+(b.$2-a.$2)*t;
     add(Offset.lerp(a.$1,b.$1,t)!,p);cursor+=step(p);
   }
   until=cursor-distance;
 }
 return List.unmodifiable(out);
}
double photoPressure933(double p,double minimum){
 final x=p.isFinite?p.clamp(0.0,1.0).toDouble():1.0;
 return minimum+(1-minimum)*x;
}
// PhotoCraft crates/paint/src/lib.rs, measured round-tip shape (MIT OR Apache-2.0).
// AVS uses a sampled Flutter radial shader rather than the source pixel kernel.
const _roundProfile933=[(0.00,.664),(.14,.58),(.28,.50),(.40,.44),(.52,.36),(.63,.29),(.70,.24),(.78,.19),(.84,.15),(.89,.11),(1.0,0.0)];
(double,double) photoRoundShape933(double r,double hardness,double pixelScale){
 final h=10*hardness.clamp(0.0,1.0),i=math.min(9,h.floor()),t=h-i;
 final a=_roundProfile933[i],b=_roundProfile933[i+1];
 final edge=math.max(.25*pixelScale,math.min(1.2*pixelScale,.3*r));
 return (math.max(0.0,math.min(r-edge,r*(a.$1+(b.$1-a.$1)*t))),
   math.max(.001,math.max(edge,r*(a.$2+(b.$2-a.$2)*t))));
}
double _photoShoulder933(double x){
 var y=(1-x*x/64).clamp(0.0,1.0).toDouble();
 for(var i=0;i<6;i++){y*=y;}
 return y;
}
void drawPhotoDab927(ui.Canvas canvas,PhotoBrushDab927 dab,PhotoBrush927 brush,Color color,{bool ceilingMask933=false}){
 final rgb=color.withValues(alpha:dab.alpha),r=dab.radius;
 if(r<=.001)return;
 canvas.save();canvas.translate(dab.center.dx,dab.center.dy);
 final seed=(dab.center.dx*17+dab.center.dy*53).round();
 canvas.rotate(brush.angle*math.pi/180+dab.direction+brush.jitter*math.sin(seed.toDouble())*math.pi);
 canvas.scale(1,brush.roundness.clamp(.05,1.0).toDouble());
 final paint=Paint()..color=rgb;
 if (brush.tip=="round") {
   final (core,shoulder)=photoRoundShape933(r,brush.hardness,brush.pixelScale933);
   final reach=core+2.6*shoulder;
   final stops=<double>[0];
   Color shade(double weight){
     if(!ceilingMask933)return rgb.withValues(alpha:rgb.a*weight);
     final v=(255*rgb.a*weight).round();
     return Color.fromARGB(255,v,v,v);
   }
   final shades=<Color>[shade(1)];
   if(core>0){stops.add(core/reach);shades.add(shade(1));}
   for(var i=1;i<=13;i++){
     final x=i*.2,at=(core+x*shoulder)/reach;
     stops.add(at.clamp(0.0,1.0).toDouble());
     shades.add(shade(i==13?0:_photoShoulder933(x)));
   }
   paint.color=Colors.white;
   if(ceilingMask933)paint.blendMode=BlendMode.lighten;
   paint.shader=ui.Gradient.radial(Offset.zero,reach,shades,stops);
   canvas.drawCircle(Offset.zero,reach,paint);
 } else {
   canvas.scale(r,r);
   _mediaTip(canvas, brush.tip, rgb);
 }
 canvas.restore();
}

class PhotoBrushOutline927 extends CustomPainter {
 PhotoBrushOutline927({required this.cursor,required this.brush,required this.width,
   required this.toArtwork,required this.toDisplay}):super(repaint:cursor);
 final ValueNotifier<Offset?> cursor;
 final PhotoBrush927 brush;
 final double width;
 final Offset Function(Offset) toArtwork,toDisplay;
 @override void paint(Canvas canvas,Size size){
   final pointer=cursor.value;
   if(pointer==null)return;
   final center=toArtwork(pointer),a=brush.angle*math.pi/180;
   final (core,shoulder)=photoRoundShape933(width/2,brush.hardness,brush.pixelScale933);
   final r=brush.tip=='round'?core+.8348*shoulder:width/2;
   final c=math.cos(a),s=math.sin(a),path=Path();
   for(var i=0;i<=48;i++){
     final rad=i*math.pi/24,x=math.cos(rad)*r,y=math.sin(rad)*r*brush.roundness;
     final p=toDisplay(center+Offset(x*c-y*s,x*s+y*c));
     if(i==0){path.moveTo(p.dx,p.dy);}else{path.lineTo(p.dx,p.dy);}
   }
   path.close();
   canvas.drawPath(path,Paint()..style=PaintingStyle.stroke..strokeWidth=2.2..color=Colors.black87);
   canvas.drawPath(path,Paint()..style=PaintingStyle.stroke..strokeWidth=1..color=Colors.white);
 }
 @override bool shouldRepaint(covariant PhotoBrushOutline927 old)=>true;
}


// Original analytic marks, no upstream tip bitmap or third-party asset.
void _mediaTip(Canvas c,String tip,Color color){
 final paint=Paint();
 void dot(double x,double y,double r,double a){
   paint.color=color.withValues(alpha:color.a*a);
   c.drawCircle(Offset(x,y),r,paint);
 }
 double rnd(int i)=>((i*887+i*i*23+37)%1009)/1009;
 if(tip=='confetti'){
   for(var i=0;i<5;i++){
     paint.color=HSVColor.fromColor(color).withHue((rnd(i+22)*360)).withSaturation(.73).withValue(.9).toColor();
     final x=(rnd(i+23)-.5)*1.53,y=(rnd(i+37)-.5)*1.49;
     c.drawRect(Rect.fromCenter(center:Offset(x,y),width:.24+rnd(i+17)*.32,height:.16),paint);
   }
   return;
 }
 if(tip=='star'||tip=='leaf'||tip=='grass'){
   paint.color=color;
   if(tip=='grass'){
     for(var i=0;i<9;i++){
       final x=(i-4)*.18;
       c.drawPath(Path()..moveTo(0,.8)..quadraticBezierTo(x*.8,.25,x,-.80+rnd(i)*.55)
         ..quadraticBezierTo(x+.05,.1,.08,.8)..close(),paint);
     }
   }else if(tip=='leaf'){
     c.drawPath(Path()..moveTo(-.9,.6)..quadraticBezierTo(-.75,-.85,.9,-.65)
       ..quadraticBezierTo(.65,.65,-.9,.6)..close(),paint);
   }else{
     final p=Path();
     for(var i=0;i<8;i++){final a=i*math.pi/4, rr=i.isEven ? .98:.18;
       if(i==0){p.moveTo(math.cos(a)*rr,math.sin(a)*rr);}else{p.lineTo(math.cos(a)*rr,math.sin(a)*rr);}}
     c.drawPath(p..close(),paint);
   }
   return;
 }
 if(tip=='rake'||tip=='bristle'){
   for(var i=0;i<(tip=='rake'?7:15);i++){
     final y=(rnd(i+3)*2-1)*.8;
     paint.color=color.withValues(alpha:color.a*(.24+.7*rnd(i+50)));
     final l=.4+.5*rnd(i+21), h=tip=='rake' ? .055:.03+rnd(i+63)*.05;
     c.drawOval(Rect.fromCenter(center:Offset(0,y),width:l*2,height:h),paint);
   }
   return;
 }
 if(tip.startsWith('wash')){
   for(var i=0;i<13;i++){final a=i*math.pi*2/13, radii=.78+.12*rnd(i);
     dot(math.cos(a)*.16,math.sin(a)*.16,radii,tip=='washLight' ? .022:.045);}
   for(var i=0;i<22;i++){final a=i*math.pi*2/22;
     dot(math.cos(a)*.85,math.sin(a)*.85,.04+rnd(i)*.09,.10);}
   return;
 }
 if(tip=='halftone'||tip=='canvas'){
   for(var x=-4;x<=4;x++){ for(var y=-4;y<=4;y++){
     if(x*x+y*y>20)continue;
     if(tip=='canvas'){
       paint.color=color.withValues(alpha:color.a*(.2+rnd((x+5)*17+y+5)*.7));
       c.drawRect(Rect.fromCenter(center:Offset(x*.20,y*.20),width:.17,height:.09),paint);
     }else{dot(x*.20,y*.20,.064,.9);}
   }}
   return;
 }
 final count=switch(tip){'salt'=>25,'spatter'=>14,'stipple'=>40,'grain'=>47,'sponge'=>42,'pencil'=>31,'charcoal'=>65,_=>54};
 for(var i=0;i<count;i++){
   final a=rnd(i*5+17)*math.pi*2, dist=math.sqrt(rnd(i*7+3));
   final ry=switch(tip){'pencil'=>.69,'charcoal'=>.55,'crayon'=>.83,_=>.94};
   final dr=switch(tip){'spatter'=>.15,'sponge'=>.22,'chalk'=>.16,'pastel'=>.20,'crayon'=>.12,_=>.085};
   dot(math.cos(a)*dist*.9,math.sin(a)*dist*ry,.019+rnd(i*11+5)*dr,.16+rnd(i*17+3)*.75);
 }
}
