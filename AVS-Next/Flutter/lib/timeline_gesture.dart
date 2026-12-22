/// Pure tick math shared by touch, pen and mouse. Core validates the final transaction.
class TimelineGesture {
  TimelineGesture({required this.id, required this.ids, required this.revision,
    required this.start, required this.duration, required this.ticksPerPixel,
    required this.trim, this.leftTrim=false,this.allowExtend=false,this.minLaneDelta=0,this.maxLaneDelta=0,this.visibleLaneTargets, this.minMoveDelta, this.maxMoveDelta, this.minTrimDuration=1,this.maxTrimDuration,this.rowHeight=laneHeight});
  final String id;
  final List<String> ids;
  final int revision, start, duration;
  final double ticksPerPixel;
  final bool trim, leftTrim, allowExtend;
  final int minLaneDelta,maxLaneDelta;
  final Map<int,int>? visibleLaneTargets;
  final int? minMoveDelta,maxMoveDelta;
  final int minTrimDuration;
  final int? maxTrimDuration;
  String? dropFolder,dropLane;
  bool newLane=false;
  static const double laneHeight=48;
  static const double compactLaneHeight=24;
  final double rowHeight;
  double pixels = 0, verticalPixels=0;
  int get laneDelta {
    if(trim)return 0;
    final offset=(verticalPixels/rowHeight).round();
    final targets=visibleLaneTargets;
    if(targets!=null){
      // An intervening row belonging to another folder is not a destination.
      return targets[offset]??0;
    }
    return offset.clamp(minLaneDelta,maxLaneDelta).toInt();
  }
  int get rawDelta => (pixels * ticksPerPixel).round();
  // Saturate the displacement, not the pointer: the ghost and the command agree.
  int get delta => trim ? rawDelta : rawDelta.clamp(minMoveDelta ?? -start, maxMoveDelta ?? (3600000000-start-duration)).toInt();
  int get trimmedDuration => (duration + (leftTrim ? -delta : delta)).clamp(minTrimDuration, maxTrimDuration ?? (allowExtend ? (leftTrim ? (start+duration).clamp(1,3600000000) : (3600000000-start).clamp(1,3600000000)) : duration)).toInt();
  int get trimmedStart => leftTrim ? start + duration - trimmedDuration : start;
  Map<String, dynamic> get command => trim
      ? {'op':'trim','id':id,'start':trimmedStart,'duration':trimmedDuration,'expected_revision':revision}
      : {'op':'move','ids':ids,'delta':delta,if(laneDelta!=0)'lane_delta':laneDelta,'expected_revision':revision};
  bool get changed => trim ? trimmedDuration != duration : delta != 0 || laneDelta != 0;
}

/// Same linear extrapolation and source-rounding contract as Rust Core.
int rampTrimLimit({required int duration,required int start,required int source,required int extent,required double s,required double e,required bool left}){
 final slope=(e-s)/duration;
 double area(double t)=>t*(s+slope*t/2);
 bool fits(int d){final a=left?(duration-d).toDouble():0.0,b=left?duration.toDouble():d.toDouble();final x=s+slope*a,y=s+slope*b,offset=source+area(a);return x>=.125&&x<=8&&y>=.125&&y<=8&&offset>=0&&offset.round()+area(b)-area(a)<=extent+1e-7;}
 var lo=duration,hi=left?start+duration:3600000000-start;
 if(hi<lo||!fits(lo))return lo;
 while(lo<hi){final mid=lo+(hi-lo+1)~/2;if(fits(mid)){lo=mid;}else{hi=mid-1;}}
 return lo;
}
