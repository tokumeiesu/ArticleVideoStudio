import 'dart:math' as math;
import 'core.dart';

/// Port of StudioDawTempo362 / StudioMidiClockFix52. Musical ticks are PPQ480,
/// never the project's placement ticks. Tempo changes do not stretch assets.
class TempoPoint {
  const TempoPoint(this.tick,this.bpm,this.n,this.d);
  final int tick,n,d;final double bpm;
  double get secondsPerTick=>(60000000/bpm).round()/480000000;
  Json toJson()=>{'tick':tick,'bpm':bpm,'n':n,'d':d};
}
class MusicalMark {
  const MusicalMark(this.seconds,this.label,this.bar);
  final double seconds;final String label;final bool bar;
}
class TempoMap {
  TempoMap(List<TempoPoint> points):points=List.unmodifiable(points);
  factory TempoMap.fromProject(Json p){final raw=p['tempo_points'];return TempoMap(raw is List&&raw.isNotEmpty?[for(final x in raw)TempoPoint(x['tick'] as int,(x['bpm'] as num).toDouble(),x['n'] as int,x['d'] as int)]:const [TempoPoint(0,120,4,4)]);}
  final List<TempoPoint> points;
  TempoPoint at(double tick)=>points.lastWhere((p)=>p.tick<=math.max(0,tick),orElse:()=>points.first);
  double seconds(double tick){var sum=0.0;final target=math.max(0.0,tick);for(var i=0;i<points.length;i++){final p=points[i];if(target<=p.tick)break;final end=i+1<points.length?math.min(target,points[i+1].tick.toDouble()):target;sum+=(end-p.tick)*p.secondsPerTick;if(end==target)break;}return sum;}
  double tickAt(double seconds){var left=math.max(0.0,seconds);for(var i=0;i<points.length;i++){final p=points[i];if(i+1==points.length)return p.tick+left/p.secondsPerTick;final span=(points[i+1].tick-p.tick)*p.secondsPerTick;if(left<span)return p.tick+left/p.secondsPerTick;left-=span;}return 0;}
  int snappedTick(double seconds)=>(tickAt(seconds)/120).round().clamp(0,100000000~/120).toInt()*120;
  List<MusicalMark> grid(double from,double to,double pxPerSecond){
    if(!from.isFinite||!to.isFinite||!pxPerSecond.isFinite||to<from||pxPerSecond<=0)return [];
    final a=tickAt(from).floor().clamp(0,100000000).toInt(),b=tickAt(to).ceil().clamp(0,100000000).toInt();
    final meters=[for(var i=0;i<points.length;i++)if(i==0||points[i].n!=points[i-1].n||points[i].d!=points[i-1].d)points[i]];
    final result=<MusicalMark>[];var bar=1;
    for(var i=0;i<meters.length;i++){
      final p=meters[i],beat=1920~/meters[i].d;
      if(i>0){final prev=meters[i-1];bar+=((p.tick-prev.tick)/(1920~/prev.d*prev.n)).ceil();}
      final limit=i+1<meters.length?meters[i+1].tick:100000001;
      if(limit<=a||p.tick>b)continue;
      final first=math.max(0,(a-p.tick)~/beat),last=math.min((b-p.tick)~/beat,(limit-p.tick-1)~/beat);
      final beatPx=math.max(.001,(seconds((p.tick+beat).toDouble())-seconds(p.tick.toDouble()))*pxPerSecond);
      final stride=beatPx>=18?1:math.max(p.n,p.n*(18/(beatPx*p.n)).ceil());
      for(var j=first~/stride*stride;j<=last;j+=stride){final sec=seconds((p.tick+j*beat).toDouble());if(sec<from-1e-8||sec>to+1e-8)continue;result.add(MusicalMark(sec,'${bar+j~/p.n}.${1+j%p.n}',j%p.n==0));if(result.length>=3000)return result;}
    }return result;
  }
}
