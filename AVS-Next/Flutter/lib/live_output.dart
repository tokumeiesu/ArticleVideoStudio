import 'dart:async';
import 'dart:typed_data';
import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'core.dart';
import 'gpu_frame.dart';
import 'audio_preview.dart';
import 'pcm_buffer_budget.dart';
import 'preview_geometry.dart';

/// Output timestamps are independent of UI ticks. Each stream has its own
/// monotonic integer counter. The sink must consume or copy before returning.
class LiveOutputPacket {
  const LiveOutputPacket(this.ptsUs,this.durationUs,this.units,this.bytes);
  final int ptsUs,durationUs,units;
  final Uint8List bytes;
}
class LiveOutputClock {
  static const sampleRate=48000, micros=1000000;
  static int pts(int index,int rate)=>index*micros~/rate;
  static int dueVideo(int elapsedUs,int fps)=>elapsedUs*fps~/micros;
}
class LiveOutputStats {
  const LiveOutputStats(this.videoFrames,this.droppedVideo,this.audioFrames,this.elapsedUs,this.liveAudio);
  final int videoFrames,droppedVideo,audioFrames,elapsedUs;
  final bool liveAudio;
}
/// Graceful stop is separate from invalidation: finish both streams at the
/// same whole-second boundary with at least 250ms of drain margin.
/// An early stop produces at least one second.
class LiveOutputStop {
  bool _requested=false;
  bool get requested=>_requested;
  void request()=>_requested=true;
}
/// Fixed-size packets for diagnostics and continuous encoder sinks. One
/// pending packet per stream, no queue, no UI playhead or audio device access.
/// Video can skip late slots; audio stays continuous or fails explicitly.
Future<LiveOutputStats> runLiveOutput({required int fps,required int? seconds,LiveOutputStop? stop,int? maxSeconds,Future<Uint8List> Function(int)? readVideoAt,Future<void> Function(int)? nativeVideoAt,Future<void> Function()? onAudioEnd,required bool Function() current,
  required Future<Uint8List> Function() readVideo,required Future<Uint8List> Function(int) readAudio,
  required Future<void> Function(LiveOutputPacket) videoSink,required Future<void> Function(LiveOutputPacket) audioSink,
  required bool liveAudio,required int width,required int height})async{
  if(![24,25,30,50,60].contains(fps)||(seconds==null?stop==null:seconds<1||seconds>10)||(maxSeconds!=null&&maxSeconds<1)||width<1||height<1||width>1920||height>1920)throw ArgumentError('Output test range');
  final clock=Stopwatch()..start();var stopped=false,videoFrames=0,dropped=0,audioFrames=0;
  int? endSecond=seconds??maxSeconds;
  void check(){
    if(stopped||!current())throw StateError('リアルタイム出力が中止されました');
    if(stop?.requested==true){
      final boundary=(clock.elapsedMicroseconds+250000)~/1000000+1;
      endSecond=endSecond==null?boundary:math.min(endSecond!,boundary);
    }
  }
  Future<void> waitUntil(int pts)async{
    check();final remaining=pts-clock.elapsedMicroseconds;
    if(remaining>0)await Future<void>.delayed(Duration(microseconds:remaining));check();
  }
  Future<void> video()async{
    var index=0;
    while(true){
      check();if(endSecond!=null&&index>=endSecond!*fps)break;
      await waitUntil(LiveOutputClock.pts(index,fps));
      final target=endSecond==null?null:endSecond!*fps;
      final now=math.max(index,LiveOutputClock.dueVideo(clock.elapsedMicroseconds,fps));
      final due=target==null?now:math.min(target,now);
      dropped+=due-index;index=due;if(target!=null&&index>=target)break;
      final pts=LiveOutputClock.pts(index,fps),duration=LiveOutputClock.pts(index+1,fps)-pts;
      if(nativeVideoAt!=null){await nativeVideoAt(index);}else{
        final bytes=readVideoAt==null?await readVideo():await readVideoAt(index);check();if(bytes.length!=width*height*4)throw StateError('Output RGBA size');
        await videoSink(LiveOutputPacket(pts,duration,1,bytes));
      }check();videoFrames++;index++;
    }
  }
  Future<void> audio()async{
    while(true){
      check();if(endSecond!=null&&audioFrames>=endSecond!*LiveOutputClock.sampleRate)break;
      final pts=LiveOutputClock.pts(audioFrames,LiveOutputClock.sampleRate);
      await waitUntil(pts);
      if(clock.elapsedMicroseconds-pts>250000)throw StateError('音声出力が250ms以上遅延しました');
      final remaining=endSecond==null?PcmBufferBudget.blockFrames:endSecond!*LiveOutputClock.sampleRate-audioFrames;
      if(remaining<=0)break;
      final n=math.min(PcmBufferBudget.blockFrames,remaining);
      final bytes=await readAudio(n);check();if(bytes.length!=n*8)throw StateError('Output PCM size');
      if(clock.elapsedMicroseconds-pts>250000)throw StateError('音声取得が250ms以上遅延しました');
      await audioSink(LiveOutputPacket(pts,LiveOutputClock.pts(audioFrames+n,LiveOutputClock.sampleRate)-pts,n,bytes));check();
      audioFrames+=n;
    }
    if(onAudioEnd!=null)await onAudioEnd();
  }
  Future<void> branch(Future<void> Function() run)async{try{await run();}catch(_){stopped=true;rethrow;}}
  // Wait for both in-flight operations to settle before their owners close.
  try{await Future.wait<void>([branch(video),branch(audio)]);check();if(videoFrames==0)throw StateError('映像出力がありません');}
  finally{clock.stop();}
  return LiveOutputStats(videoFrames,dropped,audioFrames,clock.elapsedMicroseconds,liveAudio);
}

/// A user-initiated local proof: frozen timeline composite + active live audio.
/// Ordinary file audio is deliberately excluded here; no encoder/network/file.
Future<LiveOutputStats> probeLiveOutput(List<Json> layers,Json audioSnapshot,int rate,bool Function() current)async{
  const width=768,height=432,seconds=2,fps=30;
  if(layers.length>32||layers.any((v)=>v['kind']!='image'&&v['kind']!='photo_adjustment'&&v['source_time']==null&&(!['vector','model3d','scene'].contains(v['kind'])||PreviewGeometry.sourceSize(v)==null)))throw StateError('未対応素材または32素材超過');
  final spec=GpuFrameSpec.from(layers,const Size(768,432));
  final gpu=LiveOutputGpuReader(),pcm=LiveOutputPcmReader();
  final nodes=(audioSnapshot['nodes'] as List).cast<Json>();final hasAudio=nodes.isNotEmpty;
  try{
    if(hasAudio){await pcm.open({...audioSnapshot,'nodes':[for(final n in nodes){...n,'duration':rate*seconds}]},rate*seconds);}
    if(!current())throw StateError('出力検査が中止されました');
    // Warm up the same renderer before starting the output clock.
    await gpu.read(spec,width,height);if(!current())throw StateError('出力検査が中止されました');
    int videoEnd=0,audioEnd=0;
    return await runLiveOutput(fps:fps,seconds:seconds,current:current,width:width,height:height,liveAudio:hasAudio,
      readVideo:()=>gpu.read(spec,width,height),readAudio:(n)=>hasAudio?pcm.pull(n):Future.value(Uint8List(n*8)),
      videoSink:(p)async{if(p.ptsUs<videoEnd||p.units!=1)throw StateError('映像PTS逆行');videoEnd=p.ptsUs+p.durationUs;},
      audioSink:(p)async{if(p.ptsUs!=audioEnd)throw StateError('音声PTS欠落');audioEnd=p.ptsUs+p.durationUs;});
  }finally{try{await pcm.close();}finally{gpu.close();}}
}
