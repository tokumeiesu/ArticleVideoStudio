import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Original, application-owned 24-unit vectors. No icon is sampled from a reference image.
Widget nomadToolGlyph896(
  String name,
  IconData fallback,
  Color tint, {
  bool enabled = true,
}) {
  final key = name.trim().toLowerCase().replaceAll(RegExp(r'[-_ ]'), '');
  const supported = {
    'clay',
    'brush',
    'draw',
    'move',
    'grab',
    'drag',
    'smooth',
    'flatten',
    'pinch',
    'mask',
    'hide',
    'facegroup',
    'sym',
    'symmetry',
    'paint',
    'crease',
    'inflate',
    'view',
  };
  if (!supported.contains(key)) {
    return Icon(
      fallback,
      size: 22,
      color: enabled ? tint : tint.withValues(alpha: .4),
    );
  }
  return CustomPaint(
    size: const Size.square(28),
    painter: _ToolGlyph896(key, tint, enabled),
  );
}

class _ToolGlyph896 extends CustomPainter {
  const _ToolGlyph896(this.kind, this.tint, this.enabled);
  final String kind;
  final Color tint;
  final bool enabled;

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 24, size.height / 24);
    final vivid = enabled ? tint : tint.withValues(alpha: .42);
    final ink = Paint()
      ..color = vivid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = vivid;
    final rim = Paint()
      ..color = const Color(0xff16191e)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15;
    void draw(Path p) => c.drawPath(p, ink);
    void solid(Path p) => c.drawPath(p, fill);
    void base([Color color = const Color(0xff55595e)]) {
      c.drawCircle(
        const Offset(12, 12),
        9,
        Paint()..color = color.withValues(alpha: enabled ? 1 : .5),
      );
      c.drawCircle(const Offset(12, 12), 9, rim);
    }

    void line(double x1, double y1, double x2, double y2) =>
        c.drawLine(Offset(x1, y1), Offset(x2, y2), ink);
    switch (kind) {
      case 'clay':
        base();
        draw(
          Path()
            ..moveTo(5.4, 13.4)
            ..cubicTo(7.2, 9.6, 11.2, 5.4, 17.5, 5.8),
        );
        draw(
          Path()
            ..moveTo(7.2, 17.3)
            ..cubicTo(9.2, 12.2, 14.2, 8.8, 19, 9.3),
        );
        draw(
          Path()
            ..moveTo(10.9, 19)
            ..cubicTo(13, 14.9, 16.1, 12.5, 19.3, 13),
        );
        break;
      case 'brush':
      case 'draw':
        base(const Color(0xff40454b));
        ink.strokeWidth = 3;
        draw(
          Path()
            ..moveTo(4.5, 11.5)
            ..cubicTo(8.6, 19.5, 10.6, 17.2, 11.9, 11.7)
            ..cubicTo(13.4, 5.5, 17.9, 5.9, 19.5, 11.9),
        );
        break;
      case 'move':
      case 'grab':
        base();
        solid(
          Path()
            ..moveTo(6.7, 10.8)
            ..cubicTo(6.8, 7.6, 10.1, 5.1, 16.4, 4.3)
            ..cubicTo(20.6, 3.8, 20.3, 7.5, 18.5, 11.2)
            ..cubicTo(15.3, 18.1, 8, 18.9, 6.7, 10.8)
            ..close(),
        );
        break;
      case 'drag':
        base();
        solid(
          Path()
            ..moveTo(8.1, 18)
            ..cubicTo(4.8, 15.4, 5.1, 10.6, 9.2, 8.6)
            ..cubicTo(12.4, 7, 16.3, 7, 19.5, 3.5)
            ..cubicTo(19.5, 7.6, 18.2, 9.5, 16.1, 11)
            ..cubicTo(14.8, 12, 15.8, 15.5, 15, 17.2)
            ..cubicTo(13.8, 19.8, 10.1, 20.1, 8.1, 18)
            ..close(),
        );
        break;
      case 'smooth':
        base();
        solid(
          Path()
            ..moveTo(5, 11)
            ..cubicTo(4.3, 7.5, 7.8, 4.6, 12.5, 4.7)
            ..cubicTo(18.5, 4.8, 20.6, 9.6, 19, 13.2)
            ..cubicTo(17.9, 16, 15, 15.9, 13.4, 18.5)
            ..cubicTo(11.9, 20.6, 8.4, 18.6, 8.4, 15.7)
            ..cubicTo(8.4, 13.8, 5.7, 14.6, 5, 11)
            ..close(),
        );
        break;
      case 'flatten':
        base();
        ink.strokeWidth = 2.5;
        line(5.5, 17.5, 18.2, 5.5);
        ink.strokeWidth = 1;
        line(7.8, 19, 20, 7.3);
        break;
      case 'pinch':
        base();
        ink.strokeWidth = 1.65;
        draw(
          Path()
            ..moveTo(4.2, 9.2)
            ..lineTo(9.3, 12)
            ..lineTo(5, 15.2),
        );
        draw(
          Path()
            ..moveTo(19.8, 9.2)
            ..lineTo(14.7, 12)
            ..lineTo(19, 15.2),
        );
        draw(
          Path()
            ..moveTo(9.6, 4.8)
            ..lineTo(12, 9)
            ..lineTo(14.4, 4.8),
        );
        c.drawCircle(const Offset(12, 13.5), 1.1, fill);
        break;
      case 'mask':
        draw(
          Path()
            ..moveTo(4.5, 5)
            ..quadraticBezierTo(12, 2.2, 19.5, 5)
            ..quadraticBezierTo(20.8, 15.1, 12, 20.3)
            ..quadraticBezierTo(3.2, 15.1, 4.5, 5)
            ..close(),
        );
        break;
      case 'facegroup':
        final rect = RRect.fromRectAndRadius(
          const Rect.fromLTWH(4, 4, 16, 16),
          const Radius.circular(3),
        );
        c.save();
        c.clipRRect(rect);
        c.drawRect(const Rect.fromLTWH(4, 4, 16, 16), fill);
        c.drawPath(
          Path()
            ..moveTo(4, 8)
            ..lineTo(13, 13)
            ..lineTo(13, 20)
            ..lineTo(4, 20)
            ..close(),
          Paint()
            ..color = const Color(0xffe88763)
                .withValues(alpha: enabled ? 1 : .42),
        );
        c.drawRect(
          const Rect.fromLTWH(13, 13, 7, 7),
          Paint()
            ..color = const Color(0xff65c4c3)
                .withValues(alpha: enabled ? 1 : .42),
        );
        c.restore();
        break;
      case 'hide':
        for (var y = 4; y < 21; y += 2) {
          for (var x = 4; x < 21; x += 2) {
            final dx = x - 12, dy = y - 12;
            if (dx * dx + dy * dy < 85 && (dx + dy).abs() > 2) {
              c.drawCircle(Offset(x.toDouble(), y.toDouble()), .62, fill);
            }
          }
        }
        line(4, 4, 20, 20);
        break;
      case 'sym':
      case 'symmetry':
        draw(
          Path()
            ..moveTo(10, 4)
            ..lineTo(3.5, 18)
            ..lineTo(10, 18)
            ..close(),
        );
        solid(
          Path()
            ..moveTo(14, 4)
            ..lineTo(20.5, 18)
            ..lineTo(14, 18)
            ..close(),
        );
        break;
      case 'paint':
        base();
        line(8, 13, 16.8, 5.2);
        solid(
          Path()
            ..moveTo(9, 12)
            ..quadraticBezierTo(8, 11, 6, 14)
            ..quadraticBezierTo(5, 16, 5, 18)
            ..quadraticBezierTo(11, 17.5, 11, 14)
            ..close(),
        );
        break;
      case 'crease':
        base();
        draw(
          Path()
            ..moveTo(4, 8)
            ..quadraticBezierTo(10, 12, 12, 18)
            ..quadraticBezierTo(15, 10, 20, 7),
        );
        break;
      case 'inflate':
        base();
        c.drawCircle(const Offset(13.8, 9.6), 5.4, fill);
        break;
      case 'view':
        c.drawRRect(
          RRect.fromLTRBR(3, 6, 21, 18, const Radius.circular(2)),
          ink,
        );
        c.drawCircle(const Offset(12, 12), 3.8, ink);
        draw(
          Path()
            ..moveTo(7, 6)
            ..lineTo(9, 3.5)
            ..lineTo(15, 3.5)
            ..lineTo(17, 6),
        );
        break;
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_ToolGlyph896 old) =>
      kind != old.kind || tint != old.tint || enabled != old.enabled;
}

/// The center flip is separate from the face shortcuts and opt-in.

double nomadWrap942(double value)=>(value+180)%360-180;

(double,double) nomadOrbit942(double pitch,double yaw,Offset delta)=>(
  nomadWrap942(pitch-delta.dy*1.15),
  nomadWrap942(yaw+delta.dx*1.15),
);

(double,double)? nomadFlip940(double pitch,double yaw,bool enabled){
 if(!enabled)return null;
 final p=nomadWrap942(pitch),h=nomadWrap942(yaw);
 bool near(double a,double b)=>(a-b).abs()<.001;
 if(near(p,90))return (-90.0,0.0);
 if(near(p,-90))return (90.0,0.0);
 if(!near(p,0)&&!near(p.abs(),180))return null;
 final direction=nomadWrap942(h+(p.abs()>90?180:0));
 if(near(direction,0))return (0.0,180.0);
 if(near(direction.abs(),180))return (0.0,0.0);
 if(near(direction,90))return (0.0,-90.0);
 if(near(direction,-90))return (0.0,90.0);
 return null;
}

/// One projected cube supplies both drawing and hit-testing; an accepted pan
/// wins the gesture arena rather than also activating the face below it.
Widget nomadViewCube896({
  required double pitch,required double yaw,required bool enabled,
  bool flip180=false,required void Function(double,double) orient,
  void Function(Offset)? orbit,required VoidCallback open,
}){
  final faces=_cubeFaces941(pitch,yaw);
  final flip=nomadFlip940(pitch,yaw,flip180);
  return SizedBox.square(dimension:72,child:Stack(children:[
    Positioned.fill(child:MouseRegion(cursor:enabled?SystemMouseCursors.grab:SystemMouseCursors.basic,
      child:GestureDetector(key:const ValueKey('nomad-941-cube'),behavior:HitTestBehavior.opaque,
        onPanUpdate:enabled&&orbit!=null?(d)=>orbit(d.delta):null,
        onLongPress:enabled?(){}:null,
        onTapUp:!enabled?null:(d){
          final pt=d.localPosition;
          if(flip!=null&&(pt-const Offset(36,32)).distance<=12){orient(flip.$1,flip.$2);return;}
          for(final f in faces.reversed){if(f.path.contains(pt)){orient(f.pitch,f.yaw);return;}}
        },
        child:CustomPaint(painter:_ViewCubePainter941(pitch,yaw,enabled,faces))))),
    Positioned(right:0,bottom:0,child:Tooltip(message:'View options',child:Semantics(button:true,label:'View options',
      child:GestureDetector(key:const ValueKey('nomad-896-cube-menu'),behavior:HitTestBehavior.opaque,
        onTap:enabled?open:null,child:const SizedBox(width:20,height:17,child:Icon(Icons.more_horiz,size:16,color:Color(0xffdad7d6))))))),
  ]));
}

typedef _CubeFace941=({String label,double pitch,double yaw,Color color,Path path,Offset center,double depth});
List<_CubeFace941> _cubeFaces941(double pitch,double yaw){
  final p=pitch*math.pi/180,y=yaw*math.pi/180;
  final cp=math.cos(p),sp=math.sin(p),cy=math.cos(y),sy=math.sin(y);
  (Offset,double) project(double x,double h,double z){
    final right=cy*x+sy*z,forward=-sy*x+cy*z;
    return (Offset(36+right*21,32-(cp*h-sp*forward)*21),sp*h+cp*forward);
  }
  final faces=<_CubeFace941>[];
  void add(String label,double p,double y,int color,int axis,double sign){
    (Offset,double) vertex(double u,double v)=>switch(axis){
      0=>project(sign,u,v),1=>project(u,sign,v),_=>project(u,v,sign),
    };
    final center=vertex(0,0);if(center.$2<.02)return;
    final pts=[vertex(-1,-1).$1,vertex(1,-1).$1,vertex(1,1).$1,vertex(-1,1).$1];
    final path=Path();
    for(var i=0;i<4;i++){
      final b=pts[i],x=Offset.lerp(b,pts[(i+3)%4],.15)!,z=Offset.lerp(b,pts[(i+1)%4],.15)!;
      if(i==0){path.moveTo(x.dx,x.dy);}else{path.lineTo(x.dx,x.dy);}
      path.quadraticBezierTo(b.dx,b.dy,z.dx,z.dy);
    }
    path.close();
    faces.add((label:label,pitch:p,yaw:y,color:Color(color),path:path,center:center.$1,depth:center.$2));
  }
  add('Front',0,0,0xffa8bffa,2,1);add('Back',0,180,0xffa8bffa,2,-1);
  add('Right',0,90,0xfff5a698,0,-1);add('Left',0,-90,0xfff5a698,0,1);
  add('Top',90,0,0xffa0e68c,1,1);add('Bottom',-90,0,0xffa0e68c,1,-1);
  return faces..sort((a,b)=>a.depth.compareTo(b.depth));
}

class _ViewCubePainter941 extends CustomPainter{
  const _ViewCubePainter941(this.pitch,this.yaw,this.enabled,this.faces);
  final double pitch,yaw;final bool enabled;final List<_CubeFace941> faces;
  @override void paint(Canvas c,Size size){
    final edge=Paint()..color=const Color(0xff35313c)..style=PaintingStyle.stroke..strokeWidth=1;
    for(final f in faces){
      final bounds=f.path.getBounds();
      c.drawPath(f.path,Paint()..shader=LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[Color.lerp(f.color,Colors.white,.25)!,Color.lerp(f.color,Colors.black,.22)!]).createShader(bounds)
        ..color=Colors.white.withValues(alpha:enabled?1:.45));
      c.drawPath(f.path,edge);
      if(f.depth>.25&&bounds.width>17&&bounds.height>13){
        final p=TextPainter(text:TextSpan(text:f.label,style:TextStyle(fontSize:6+f.depth*4,
          color:const Color(0xff27242c),fontWeight:FontWeight.w700)),textDirection:TextDirection.ltr)..layout();
        c.save();c.clipPath(f.path);p.paint(c,f.center-Offset(p.width/2,p.height/2));c.restore();p.dispose();
      }
    }
  }
  @override bool shouldRepaint(_ViewCubePainter941 old)=>pitch!=old.pitch||yaw!=old.yaw||enabled!=old.enabled;
}
