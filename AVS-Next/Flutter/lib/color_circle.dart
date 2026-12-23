import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

/// Shared HSV picker: hue ring and a saturation/value square, no horizontal scrolling.
double colorCircleHue(Offset p) => (math.atan2(p.dy, p.dx) * 180 / math.pi + 360) % 360;
Offset colorCircleSV(Offset p, Rect bounds) => Offset(
  ((p.dx - bounds.left) / bounds.width).clamp(0.0, 1.0).toDouble(),
  (1.0 - (p.dy - bounds.top) / bounds.height).clamp(0.0, 1.0).toDouble());

Future<Color?> showColorCircle(BuildContext context, Color initial) => showDialog<Color>(
  context: context, builder: (_) => _ColorCircleDialog(initial: initial));

class _ColorCircleDialog extends StatefulWidget {
  const _ColorCircleDialog({required this.initial});
  final Color initial;
  @override State<_ColorCircleDialog> createState() => _ColorCircleDialogState();
}
class _ColorCircleDialogState extends State<_ColorCircleDialog> {
  late HSVColor hsv = HSVColor.fromColor(widget.initial);
  bool? ring;
  int? pointer;
  void update(Offset p, Size size, {bool start = false}) {
    final center = size.center(Offset.zero), radius = size.shortestSide / 2;
    final delta = p - center;
    final square = Rect.fromCenter(center: center, width: radius, height: radius);
    if (start) {
      if (delta.distance >= radius * .77 && delta.distance <= radius) { ring = true; }
      else if (square.contains(p)) { ring = false; }
      else { ring = null; }
    }
    if (ring == true) { setState(() => hsv = hsv.withHue(colorCircleHue(delta))); }
    else if (ring == false) {
      final sv = colorCircleSV(p, square);
      setState(() => hsv = hsv.withSaturation(sv.dx).withValue(sv.dy));
    }
  }
  @override Widget build(BuildContext context) {
    final color = hsv.toColor();
    final hex = (color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0').toUpperCase();
    return AlertDialog(title:  Text(avsMessage822(context,'gui.782c0f48d84208e9')), content: SizedBox(width: 300,
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        LayoutBuilder(builder: (_, c) {
          final side = math.min(c.maxWidth, 260.0); final size = Size.square(side);
          return Center(child: RawGestureDetector(gestures: <Type, GestureRecognizerFactory>{EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(() => EagerGestureRecognizer(), (_) {})}, child: Listener(behavior: HitTestBehavior.opaque,
            onPointerDown: (e) { if (pointer != null) return; pointer = e.pointer; update(e.localPosition, size, start: true); },
            onPointerMove: (e) { if (pointer == e.pointer) update(e.localPosition, size); },
            onPointerUp: (e) { if (pointer == e.pointer) { pointer = null; ring = null; } },
            onPointerCancel: (e) { if (pointer == e.pointer) { pointer = null; ring = null; } },
            child: CustomPaint(size: size, painter: _CirclePainter(hsv)))));
        }),
        Row(children: [Container(width: 32, height: 32, decoration: BoxDecoration(color: color, border: Border.all(color: Theme.of(context).colorScheme.outline))), const SizedBox(width: 8), SelectableText('#$hex')]),
        for (final channel in ['色相', '彩度', '明度'])
          Row(children: [SizedBox(width: 42, child: Text(channel)), Expanded(child: Slider(
            min: 0, max: channel == '色相' ? 360.0 : 1.0,
            value: channel == '色相' ? hsv.hue : channel == '彩度' ? hsv.saturation : hsv.value,
            onChanged: (v) => setState(() => hsv = channel == '色相' ? hsv.withHue(v % 360) : channel == '彩度' ? hsv.withSaturation(v) : hsv.withValue(v))))]),
      ]))), actions: [TextButton(onPressed: () => Navigator.pop(context), child:  Text(avsMessage822(context,'gui.3672b0b92134a106'))),
        FilledButton(onPressed: () => Navigator.pop(context, color), child:  Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))]);
  }
}
class _CirclePainter extends CustomPainter {
  _CirclePainter(this.hsv);
  final HSVColor hsv;
  @override void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero), r = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: center, radius: r);
    final hues = List.generate(7, (i) => HSVColor.fromAHSV(1, ((i * 60) % 360).toDouble(), 1, 1).toColor());
    canvas.drawCircle(center, r * .885, Paint()..style = PaintingStyle.stroke..strokeWidth = r * .23
      ..shader = SweepGradient(colors: hues).createShader(rect));
    final square = Rect.fromCenter(center: center, width: r, height: r);
    final pure = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    canvas.drawRect(square, Paint()..shader = LinearGradient(colors: [Colors.white, pure]).createShader(square));
    canvas.drawRect(square, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Colors.black]).createShader(square));
    final rad = hsv.hue * math.pi / 180;
    final h = center + Offset(math.cos(rad), math.sin(rad)) * (r * .885);
    final sv = Offset(square.left + hsv.saturation * square.width, square.top + (1 - hsv.value) * square.height);
    for (final p in [h, sv]) {
      canvas.drawCircle(p, 5, Paint()..color = Colors.black..style = PaintingStyle.stroke..strokeWidth = 4);
      canvas.drawCircle(p, 5, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2);
    }
  }
  @override bool shouldRepaint(covariant _CirclePainter oldDelegate) => oldDelegate.hsv != hsv;
}

/// Embedded shared picker; changes are immediately visible in other docks.
class ColorCircleControl extends StatefulWidget {
  const ColorCircleControl({super.key,required this.color,required this.onChanged});
  final Color color;final ValueChanged<Color> onChanged;
  @override State<ColorCircleControl> createState()=>_ColorCircleControlState();
}
class _ColorCircleControlState extends State<ColorCircleControl>{
  int? pointer;bool? ring;late HSVColor hsv=HSVColor.fromColor(widget.color);
  @override void didUpdateWidget(covariant ColorCircleControl oldWidget){super.didUpdateWidget(oldWidget);if(widget.color!=hsv.toColor())hsv=HSVColor.fromColor(widget.color);}
  void move(Offset p,Size size,{bool start=false}){
    final center=size.center(Offset.zero),r=size.shortestSide/2,d=p-center;
    final square=Rect.fromCenter(center:center,width:r,height:r);
    if(start)ring=d.distance>=r*.77&&d.distance<=r?true:square.contains(p)?false:null;
    if(ring==null)return;
    setState((){if(ring==true){hsv=hsv.withHue(colorCircleHue(d));}else{final sv=colorCircleSV(p,square);hsv=hsv.withSaturation(sv.dx).withValue(sv.dy);}});
    widget.onChanged(hsv.toColor());
  }
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(_,c){final side=math.min(c.maxWidth,260.0),size=Size.square(side);return Center(child:RawGestureDetector(gestures:<Type,GestureRecognizerFactory>{EagerGestureRecognizer:GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(()=>EagerGestureRecognizer(),(_){})},child:Listener(behavior:HitTestBehavior.opaque,onPointerDown:(e){if(pointer!=null)return;pointer=e.pointer;move(e.localPosition,size,start:true);},onPointerMove:(e){if(pointer==e.pointer)move(e.localPosition,size);},onPointerUp:(e){if(pointer==e.pointer){pointer=null;ring=null;}},onPointerCancel:(e){if(pointer==e.pointer){pointer=null;ring=null;}},child:CustomPaint(size:size,painter:_CirclePainter(hsv)))));});
}
