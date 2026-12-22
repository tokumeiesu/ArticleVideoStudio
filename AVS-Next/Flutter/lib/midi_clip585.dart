import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'core.dart';

class MidiClipClock585 {
 MidiClipClock585(Json score):ppq=score['ppq'] as int{
  var at=0,us=500000;double seconds=0;
  for(final t in (score['tempos'] as List).cast<Json>()){final tick=t['tick'] as int;seconds+=(tick-at)*us/1000000/ppq;at=tick;us=t['us'] as int;points.add((tick:at,seconds:seconds,us:us));}
 }
 final int ppq;final points=<({int tick,double seconds,int us})>[(tick:0,seconds:0.0,us:500000)];
 double seconds(int tick){var lo=0,hi=points.length;while(lo+1<hi){final mid=(lo+hi)~/2;if(points[mid].tick<=tick){lo=mid;}else{hi=mid;}}final p=points[lo];return p.seconds+(tick-p.tick)*p.us/1000000/ppq;}
}
List<({double a,double b,int pitch})> midiClipNotes585(Json score,double duration,double offset){
 if(duration<=0)return [];final clock=MidiClipClock585(score),notes=(score['notes'] as List).cast<Json>();final visible=<({double a,double b,int pitch})>[];
 for(final n in notes){final start=n['start'] as int,end=start+(n['length'] as int);final a=clock.seconds(start)-offset,b=clock.seconds(end)-offset;if(b<=0||a>=duration)continue;visible.add((a:a.clamp(0.0,duration).toDouble(),b:b.clamp(0.0,duration).toDouble(),pitch:n['pitch'] as int));}return visible;
}

/// Render note positions using source time, including SMF tempo changes and trimming.
class MidiClipPainter585 extends CustomPainter {
 const MidiClipPainter585({required this.asset,required this.node,required this.rate,required this.color});
 final Json asset,node;final int rate;final Color color;
 @override void paint(Canvas canvas,Size size){
  final raw=asset['legacy']?['midi_score'];if(raw is! Map||rate<=0||size.isEmpty)return;
  final score=Map<String,dynamic>.from(raw),duration=(node['duration'] as int)/rate,offset=(node['source_in'] as int)/rate;
  if(duration<=0)return;
  final visible=midiClipNotes585(score,duration,offset);
  if(visible.isEmpty)return;final lo=visible.map((n)=>n.pitch).reduce(math.min),hi=visible.map((n)=>n.pitch).reduce(math.max),span=math.max(12,hi-lo+1),mid=(lo+hi)/2;
  final row=size.height/span,paint=Paint()..color=color.withOpacity(.85);canvas.save();canvas.clipRect(Offset.zero&size);
  for(final n in visible){final x=n.a/duration*size.width,y=size.height/2-(n.pitch-mid)*row-row/2,w=math.max(1.0,(n.b-n.a)/duration*size.width);canvas.drawRect(Rect.fromLTWH(x,y,w,math.max(1.0,row*.75)),paint);}
  canvas.restore();
 }
 @override bool shouldRepaint(covariant MidiClipPainter585 old)=>old.asset['path']!=asset['path']||old.node['duration']!=node['duration']||old.node['source_in']!=node['source_in']||old.rate!=rate||old.color!=color;
}
