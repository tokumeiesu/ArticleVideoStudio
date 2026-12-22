/// Preview-only repeat. Native PCM quantizes tick boundaries upward to 48 kHz frames.
int previewTick(int start,int elapsedTicks,int end,{bool repeat=false,int floor=0}){
  if(end<=floor)return floor;
  final t=start+elapsedTicks;
  return repeat?floor+(t-floor)%(end-floor):t.clamp(floor,end).toInt();
}
int pcmRepeatTick(int start,int consumed,int rate,int end,{int floor=0}){
  if(rate<=0||end<=floor||floor<0||start<floor||start>=end||consumed<0)throw ArgumentError('repeat clock range');
  final startFrame=(start*48000+rate-1)~/rate;
  final endFrame=(end*48000+rate-1)~/rate;
  if(endFrame<startFrame)throw ArgumentError('empty PCM range');
  final low=(floor*48000+rate-1)~/rate;
  if(low>=endFrame)throw ArgumentError('empty PCM range');
  final phase=low+(startFrame-low+consumed)%(endFrame-low);
  return (phase*rate~/48000).clamp(floor,end-1).toInt();
}
/// Monotonic clock; timer callbacks only sample it, never accumulate timer jitter.
class PreviewClock {
  final Stopwatch _watch=Stopwatch();
  int _start=0,_rate=1000,_end=0,_floor=0;bool _repeat=false;
  void start(int start,int rate,int end,{bool repeat=false,int floor=0}){_start=start;_rate=rate;_end=end;_floor=floor;_repeat=repeat;_watch..reset()..start();}
  int get tick=>previewTick(_start,_watch.elapsedMicroseconds*_rate~/1000000,_end,repeat:_repeat,floor:_floor);
  bool get ended=>!_repeat&&tick>=_end;
  void stop()=>_watch.stop();
}
