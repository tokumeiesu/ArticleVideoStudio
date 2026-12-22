import 'dart:collection';
import 'dart:typed_data';
import 'daw_live_plugin.dart';

/// Bounded chronological queue. Never hold an entire score or write a spool.
class _Frames {
  _Frames(this.limit);
  final int limit;
  final _blocks=ListQueue<Uint8List>();
  int _head=0,frames=0;
  void add(Uint8List b){
    if(b.length%8!=0||frames+b.length~/8>limit)throw StateError('Lane PDC queue limit');
    if(b.isEmpty)return;
    _blocks.addLast(b);frames+=b.length~/8;
  }
  Uint8List take(int n){
    if(n<0||n>frames)throw StateError('Lane PDC queue underrun');
    final out=Uint8List(n*8);var at=0;
    while(at<out.length){
      final b=_blocks.first,count=(out.length-at).clamp(0,b.length-_head).toInt();
      out.setRange(at,at+count,b,_head);at+=count;_head+=count;
      if(_head==b.length){_blocks.removeFirst();_head=0;}
    }
    frames-=n;return out;
  }
}

/// Per-stage pull lookahead: translate the legacy offline trim/pad rule to a
/// bounded stream. A downstream stage only sees aligned chronological input.
class DawAlignedStage {
  DawAlignedStage(this.frames,this.fx,this.source):latency=fx.latencyFrames{
    if(frames<=0||latency<0||latency>48000)throw RangeError('Lane PDC stage range');
  }
  final int frames,latency;
  final DawLiveEffectSession fx;
  final Future<Uint8List> Function(int) source;
  final _ready=_Frames(1280);
  int _input=0,_offset=0,_produced=0,_read=0;
  Future<Uint8List> read(int n)async{
    if(n<=0||n>1024||n>frames-_read)throw StateError('Lane PDC read range');
    while(_ready.frames<n){
      if(_offset>=frames+latency)throw StateError('Lane PDC incomplete stage');
      final count=(frames-_input).clamp(0,256).toInt(),block=Uint8List(2048);
      if(count>0){final b=await source(count);if(b.length!=count*8)throw StateError('Lane PDC input size');block.setRange(0,b.length,b);_input+=count;}
      final wet=await fx.process(block);if(wet.length!=2048)throw StateError('Lane PDC output size');
      final lo=_offset<latency?latency:_offset;
      final hi=(_offset+256).clamp(0,latency+frames).toInt();
      if(hi>lo){if(lo-latency!=_produced)throw StateError('Lane PDC continuity');_ready.add(Uint8List.sublistView(wet,(lo-_offset)*8,(hi-_offset)*8));_produced+=hi-lo;}
      _offset+=256;
    }
    final out=_ready.take(n);_read+=n;return out;
  }
}

/// One capture clock for all lanes, one independent aligned chain per lane.
/// Worst chain: four 48k stages plus block-rounding; queue hard cap 200k/lane.
class DawLaneStreamPdc {
  DawLaneStreamPdc(this.frames,Map<String,List<DawLiveEffectSession>> chains,this.capture){
    if(frames<=0||chains.isEmpty||chains.length>8)throw RangeError('Lane PDC range');
    for(final entry in chains.entries){
      if(entry.value.length>4)throw RangeError('Lane PDC chain');
      final lane=entry.key;_raw[lane]=_Frames(200000);
      Future<Uint8List> Function(int) read=(n)=>_dry(lane,n);
      for(final fx in entry.value){final stage=DawAlignedStage(frames,fx,read);read=stage.read;}
      _outputs[lane]=read;
    }
  }
  final int frames;
  final Future<int> Function(void Function(String,Uint8List)) capture;
  final _raw=<String,_Frames>{};
  final _outputs=<String,Future<Uint8List> Function(int)>{};
  int _captured=0;
  Future<Uint8List> _dry(String lane,int n)async{
    final q=_raw[lane]!;
    while(q.frames<n){
      final expected=(frames-_captured).clamp(0,1024).toInt();
      if(expected==0)throw StateError('Lane PDC capture EOF');
      final seen=<String>{};
      final got=await capture((id,b){
        if(!_raw.containsKey(id)||!seen.add(id)||b.length!=expected*8)throw StateError('Lane PDC capture packet');
        _raw[id]!.add(b);
      });
      if(got!=expected||seen.length!=_raw.length)throw StateError('Lane PDC capture count');
      _captured+=got;
    }
    return q.take(n);
  }
  Future<Uint8List> read(String lane,int frames)async{
    final fn=_outputs[lane];if(fn==null)throw StateError('Lane PDC route');return fn(frames);
  }
}
